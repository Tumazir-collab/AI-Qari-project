import '../../../core/parent_session.dart';
import '../../family/services/family_service.dart';
import '../../family/models/learner_rewards_summary.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pronunciation_result.dart';
import '../models/qaida_lesson_item.dart';
import '../models/recitation_attempt.dart';
import 'package:uuid/uuid.dart';
import 'audio_recording_service.dart';
import 'published_catalog_service.dart';

class AssessmentSubmissionException implements Exception {
  const AssessmentSubmissionException(this.message, {this.code});

  final String? code;

  final String message;

  @override
  String toString() => message;
}

class LessonAssessmentService {
  LessonAssessmentService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  Future<LearnerRewardsSummary?> fetchRewards(String childId) =>
      FamilyService(client: _client).fetchRewards(childId);

  static const bucketId = 'recitation-recordings';
  static const functionName = 'assess-recitation';

  final SupabaseClient _client;

  String get currentParentId => _client.requireParentId;

  Future<int?> attemptsToPass({
    required PronunciationResult result,
    required String studyPlanItemId,
    required String practiceItemId,
    required String expectedReference,
    String purpose = 'lesson',
  }) async {
    if (!result.eligibleForMastery || result.createdAt == null) return null;
    final response = await _client.rpc('assessment_judged_attempt_count',
        params: {'p_attempt_id': result.attemptId});
    final count = (response as num).toInt();
    return count > 0 ? count : null;
  }

  Future<PronunciationResult> submitRecording({
    required String childId,
    required String studyPlanItemId,
    required QaidaLessonItem lessonItem,
    required Uint8List audioBytes,
    String? attemptId,
    String? practiceItemId,
    String purpose = 'lesson',
  }) async {
    if (audioBytes.isEmpty) {
      throw const AssessmentSubmissionException('Recording is empty.');
    }
    if (audioBytes.length > AudioRecordingService.maxPcmBytes + 44) {
      throw const AssessmentSubmissionException(
        'Recording is too long. Please record again for up to 18 seconds.',
        code: 'unusable_speech',
      );
    }
    final saved = await _client.rpc(
      'prepare_recitation',
      params: {
        'p_attempt_id': attemptId ?? const Uuid().v4(),
        'p_plan_id': studyPlanItemId,
        'p_item_id': practiceItemId ?? '${lessonItem.id}-0',
        'p_purpose': purpose,
        'p_catalog_release_id': PublishedCatalogService.forPlan(studyPlanItemId)?.id,
      },
    );
    final attempt = RecitationAttempt.fromJson(
      Map<String, dynamic>.from(saved as Map),
    );
    if (attempt.status == RecitationAttemptStatus.pending) {
      try {
        await _client.storage
            .from(bucketId)
            .uploadBinary(
              attempt.storagePath,
              audioBytes,
              fileOptions: const FileOptions(contentType: 'audio/wav'),
            );
      } on StorageException catch (error) {
        // A lost response may leave an uploaded object.
        if (error.statusCode != '409' && error.error != 'Duplicate') {
          rethrow;
        }
      }
    }
    await _client.rpc(
      'mark_recitation_uploaded',
      params: {'p_attempt_id': attempt.id},
    );
    return _assess(attempt.id);
  }

  Future<PronunciationResult?> recoverLatest({
    required String childId,
    required String studyPlanItemId,
    required String practiceItemId,
    String? expectedReference,
    bool retryIncomplete = true,
  }) async {
    var query = _client
        .from('recitation_attempts')
        .select('id,status,error_message')
        .eq('parent_id', currentParentId)
        .eq('child_id', childId)
        .eq('study_plan_item_id', studyPlanItemId)
        .eq('practice_item_id', practiceItemId)
        .eq('practice_purpose', 'lesson');
    if (expectedReference != null) {
      query = query.eq('expected_text', expectedReference);
    }
    final rows = await query.order('created_at', ascending: false).limit(1);
    if (rows.isEmpty) return null;
    final effective = await _savedResult(rows.first['id'] as String);
    if (effective != null && (rows.first['status'] == 'assessed' || effective.isReviewed || effective.isReferenceAccepted)) {
      return effective;
    }
    if (!retryIncomplete) {
      return rows.first['status'] == 'assessed' ? effective : null;
    }
    if (rows.first['status'] == 'pending') {
      await _client.rpc(
        'mark_recitation_uploaded',
        params: {'p_attempt_id': rows.first['id']},
      );
      final recovered = await _client
          .from('recitation_attempts')
          .select('status')
          .eq('id', rows.first['id'])
          .eq('parent_id', currentParentId)
          .single();
      if (recovered['status'] == 'pending') return null;
    }
    if (rows.first['status'] == 'failed' &&
        rows.first['error_message'] ==
            'No usable speech was assessed. Record again.') {
      return null;
    }
    return _assess(rows.first['id'] as String);
  }

  Future<PronunciationResult> _assess(String attemptId) async {
    try {
      final response = await _client.functions.invoke(
        functionName,
        body: {'attempt_id': attemptId},
      );
      final data = response.data;
      if (data is Map && data['in_progress'] == true) {
        final recovered = await _waitForSavedResult(attemptId);
        if (recovered != null) return recovered;
        throw const AssessmentSubmissionException(
          'Your recording is still being assessed. Check again shortly.',
          code: 'in_progress',
        );
      }
      if (data is Map && data['result'] is Map) {
        return await _savedResult(attemptId, newReward: (data['result'] as Map)['new_reward']) ?? PronunciationResult.fromJson(
          Map<String, dynamic>.from(data['result'] as Map),
        );
      }
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['code'] == 'unusable_speech') {
        throw const AssessmentSubmissionException(
          'No usable speech was assessed. Please record again.',
          code: 'unusable_speech',
        );
      }
      if (details is Map && details['code'] == 'model_unavailable') {
        throw const AssessmentSubmissionException(
          'The pronunciation models are starting or unavailable. Retry this recording shortly.',
          code: 'model_unavailable',
        );
      }
      debugPrint('Assessment response unavailable (HTTP ${error.status}); checking the current recording.');
      final recovered = await _waitForSavedResult(attemptId);
      if (recovered != null) return recovered;
      throw const AssessmentSubmissionException(
        'Assessment interrupted. Retry this recording.',
      );
    } on AssessmentSubmissionException {
      rethrow;
    } catch (error) {
      debugPrint('Assessment response unavailable (${error.runtimeType}); checking the current recording.');
      final recovered = await _waitForSavedResult(attemptId);
      if (recovered != null) return recovered;
      throw const AssessmentSubmissionException(
        'Assessment interrupted. Retry this recording.',
      );
    }
    final recovered = await _waitForSavedResult(attemptId);
    if (recovered != null) return recovered;
    throw const AssessmentSubmissionException(
      'Assessment result was not returned.',
    );
  }

  Future<PronunciationResult?> _waitForSavedResult(String attemptId) async {
    // A lost HTTP response leaves the server's processing lease active.
    for (var check = 0; check < 60; check++) {
      final result = await _savedResult(attemptId);
      if (result != null) return result;
      Map<String, dynamic>? attempt;
      try {
        attempt = await _client.from('recitation_attempts')
            .select('status,error_message,processing_until')
            .eq('id', attemptId)
            .eq('parent_id', currentParentId)
            .maybeSingle();
      } catch (_) {
        // Retry transient status failures until the lease expires.
      }
      if (attempt?['status'] == 'failed') {
        final unusable = attempt?['error_message'] ==
            'No usable speech was assessed. Record again.';
        throw AssessmentSubmissionException(
          unusable
              ? 'No usable speech was assessed. Please record again.'
              : 'Assessment could not finish. Retry this recording.',
          code: unusable ? 'unusable_speech' : 'assessment_interrupted',
        );
      }
      if (attempt != null &&
          attempt['status'] != 'submitted' && attempt['status'] != 'assessed') {
        return null;
      }
      final leaseEnd = DateTime.tryParse(attempt?['processing_until']?.toString() ?? '');
      if (attempt?['status'] == 'submitted' &&
          leaseEnd != null && !leaseEnd.isAfter(DateTime.now())) {
        // Finalization can race the last status read.
        return _savedResult(attemptId);
      }
      if (check < 59) await Future<void>.delayed(const Duration(seconds: 2));
    }
    throw const AssessmentSubmissionException(
      'Your recording is still being assessed. Check again shortly.',
      code: 'in_progress',
    );
  }

  Future<PronunciationResult?> _savedResult(String attemptId, {Object? newReward}) async {
    try {
      final result = await _client.rpc('assessment_effective_result',
          params: {'p_attempt_id': attemptId});
      if (result is Map && result['effective_verdict'] != 'unavailable') {
        return PronunciationResult.fromJson({...Map<String, dynamic>.from(result), 'new_reward': newReward});
      }
    } catch (_) {
      /* Allow retry with the same attempt ID. */
    }
    return null;
  }
}
