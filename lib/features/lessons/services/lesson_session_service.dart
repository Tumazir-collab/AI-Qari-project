import '../../../core/parent_session.dart';
import 'dart:async';
import '../../family/services/study_reminder_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/focused_practice_launch.dart';
import '../models/lesson_session.dart';
import '../models/pronunciation_result.dart';
import 'published_catalog_service.dart';

class LessonSessionService {
  LessonSessionService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId => _client.requireParentId;

  Future<LessonSession> startSession(String planId) async =>
      (await startWithPreparation(planId)).session;

  Future<({LessonSession session, Map<String, dynamic>? preparation})>
  startWithPreparation(String planId) async {
    final saved = await _client.rpc(
      'start_lesson_session',
      params: {'p_plan_id': planId},
    );
    unawaited(StudyReminderService.shared.syncQuietly());
    final row = Map<String, dynamic>.from(saved as Map);
    await PublishedCatalogService(client: _client).loadForPlan(
      row['study_plan_item_id'] as String,
      releaseId: row['catalog_release_id'] as String?,
    );
    return (
      session: LessonSession.fromJson(row),
      preparation: row['preparation'] as Map<String, dynamic>?,
    );
  }

  Future<LessonSession> recordItemResult({
    required LessonSession session,
    required QaidaPracticeItem item,
    required PronunciationResult result,
  }) async {
    return completeItem(sessionId: session.id, itemId: item.id, result: result);
  }

  Future<LessonSession> completeItem({
    required String sessionId,
    required String itemId,
    required PronunciationResult result,
  }) async {
    final saved = await _client.rpc(
      'complete_lesson_item',
      params: {
        'p_session_id': sessionId,
        'p_item_id': itemId,
        'p_result_id': result.id,
      },
    );
    return LessonSession.fromJson(Map<String, dynamic>.from(saved as Map));
  }

  Future<LessonSession> skipItem({
    required String sessionId,
    required String itemId,
  }) async {
    final saved = await _client.rpc(
      'skip_lesson_item',
      params: {'p_session_id': sessionId, 'p_item_id': itemId},
    );
    return LessonSession.fromJson(Map<String, dynamic>.from(saved as Map));
  }
}
