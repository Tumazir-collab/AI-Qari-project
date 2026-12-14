import '../../../core/parent_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/lesson_assessment_detail.dart';
import '../models/pronunciation_result.dart';

class LessonAssessmentDetailService {
  LessonAssessmentDetailService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId => _client.requireParentId;

  Future<LessonAssessmentDetail> fetchByResultId(String resultId) async {
    final parentId = currentParentId;
    final row = await _client
        .from('pronunciation_results')
        .select('attempt_id')
        .or('id.eq.$resultId,attempt_id.eq.$resultId')
        .eq('parent_id', parentId)
        .maybeSingle();
    return _effectiveDetail(row?['attempt_id'] as String? ?? resultId);
  }

  Future<LessonAssessmentDetail> fetchLatestForChild(String childId) async {
    final parentId = currentParentId;
    final rows = await _client
        .from('learner_attempt_history')
        .select('id')
        .eq('child_id', childId)
        .eq('parent_id', parentId)
        .neq('effective_verdict', 'unavailable')
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(1);
    if (rows.isEmpty) throw StateError('No assessment is available yet.');
    return _effectiveDetail(rows.first['id'] as String);
  }

  Future<LessonAssessmentDetail> _effectiveDetail(String attemptId) async {
    final effective = await _client.rpc(
      'assessment_effective_result',
      params: {'p_attempt_id': attemptId},
    );
    final result = PronunciationResult.fromJson(
      Map<String, dynamic>.from(effective as Map),
    );
    return LessonAssessmentDetail(result: result);
  }
}
