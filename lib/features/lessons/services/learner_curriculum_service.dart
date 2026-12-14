import '../../../core/learning_date.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../family/models/study_plan_item.dart';
import '../../family/services/family_service.dart';
import '../../family/services/study_planner_service.dart';
import '../data/practice_catalog.dart';
import '../models/learner_curriculum.dart';
import '../models/focused_practice_launch.dart';
import '../models/lesson_launch.dart';
import '../models/qari_guide.dart';
import 'lesson_service.dart';
import 'published_catalog_service.dart';

class LearnerCurriculumService {
  LearnerCurriculumService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  String get _parent => _client.auth.currentUser!.id;
  static const pageSize = 24;

  Future<LearnerCurriculum> fetch(String childId) async {
    final data = await _client.rpc(
      'learner_curriculum_summary',
      params: {'p_child_id': childId},
    );
    if (data is! Map) throw const AuthException('Learner is unavailable.');
    return LearnerCurriculum.fromJson(Map<String, dynamic>.from(data));
  }

  Future<List<Map<String, dynamic>>> revisionItems(
    String childId, {
    int? takhti,
    int offset = 0,
  }) async {
    var query = _client
        .from('learner_review_items')
        .select()
        .eq('parent_id', _parent)
        .eq('child_id', childId);
    if (takhti != null) query = query.eq('takhti_number', takhti);
    return await query
        .order('takhti_number', ascending: true)
        .order('item_order', ascending: true)
        .order('item_id', ascending: true)
        .range(offset, offset + pageSize);
  }

  Future<FocusedPracticeLaunch> revisionLaunch(
    String childId,
    String itemId,
  ) async {
    final row = await _client
        .from('learner_review_items')
        .select()
        .eq('parent_id', _parent)
        .eq('child_id', childId)
        .eq('item_id', itemId)
        .maybeSingle();
    if (row == null) {
      throw StateError(
        'This item is no longer available for revision. Refresh the list.',
      );
    }
    final skipped = row['word_status'] == 'skipped';
    final plan = StudyPlanItem.fromJson({
      ...row,
      'id': row['study_plan_item_id'],
    });
    // Only start these reads after the parent-scoped review row is confirmed.
    final (child, settings, _) = await (
      LessonService(client: _client).fetchChild(childId),
      FamilyService(client: _client).fetchOrCreateSettings(),
      PublishedCatalogService(client: _client).loadForPlan(plan.id),
    ).wait;
    final item =
        catalogPracticeItems(row['takhti_number'] as int)
            .singleWhere((item) => item.id == itemId)
            .copyWith(
              status: skipped
                  ? QaidaPracticeItemStatus.skipped
                  : QaidaPracticeItemStatus.completed,
            );
    return FocusedPracticeLaunch(
      lessonLaunch: LessonLaunch.fromPlanItem(plan),
      practiceItems: [item],
      selectedIndex: 0,
      currentIndex: 0,
      childName: child.displayName,
      learningPace: child.learningPace,
      qariGuide: QariGuide.byId(child.qariGuideId),
      masteryThreshold: child.masteryThreshold,
      maxAttempts: settings.repetitionsPerLetter,
      purpose: skipped
          ? PracticePurpose.skippedRetry
          : PracticePurpose.revision,
      voiceSessionId: row['session_id'] as String?,
    );
  }

  Future<({StudyPlanItem? next, bool active, bool routine})> _launchContext(
    String childId,
    DateTime today,
  ) async {
    final params = {'p_child_id': childId, 'p_today': LearningDate.iso(today)};
    final Object? data;
    try {
      data = await _client.rpc('lesson_launch_context', params: params);
    } on PostgrestException catch (error) {
      // Older backends have the dashboard RPC but no launch-specific reader.
      if (error.code != 'PGRST202') rethrow;
      await LessonService(client: _client).fetchChild(childId);
      final (summary, sessions) = await (
        _client.rpc('learner_dashboard_summary', params: params),
        _client.from('lesson_sessions').select('study_plan_item_id')
            .eq('child_id', childId).eq('parent_id', _parent)
            .eq('status', 'in_progress').limit(1),
      ).wait;
      final row = summary['next_plan_item'] as Map<String, dynamic>?;
      final next = row == null ? null : StudyPlanItem.fromJson(row);
      final active = sessions.isNotEmpty;
      var routine = false;
      if (!active && (next == null || next.lessonDate.isBefore(today))) {
        routine = await _client.from('child_study_routines').select('id')
            .eq('child_id', childId).eq('parent_id', _parent)
            .eq('is_active', true).maybeSingle() != null;
      }
      return (next: next, active: active, routine: routine);
    }
    if (data is! Map) throw const AuthException('Learner is unavailable.');
    final row = data['next_plan_item'] as Map<String, dynamic>?;
    return (
      next: row == null ? null : StudyPlanItem.fromJson(row),
      active: data['active'] as bool,
      routine: data['routine'] as bool,
    );
  }

  Future<LessonLaunch?> launchLesson(String childId) async {
    final today = LearningDate.today();
    final context = await _launchContext(childId, today);
    var next = context.next;
    if (!context.active && (next == null || next.lessonDate.isBefore(today))) {
      if (!context.routine) return null;
      await StudyPlannerService(client: _client).refreshForecast(childId);
      next = (await _launchContext(childId, today)).next;
    }
    return next == null ? null : LessonLaunch.fromPlanItem(next);
  }
}
