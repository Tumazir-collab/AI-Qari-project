import '../../../core/parent_session.dart';
import '../../../core/learning_date.dart';
import '../models/learner_rewards_summary.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import '../models/family_settings.dart';
import '../models/family_dashboard_state.dart';
import '../models/study_plan_item.dart';
import '../../lessons/models/pronunciation_result.dart';
import '../../auth/utils/auth_validators.dart';

class FamilyService {
  FamilyService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? _savedParentName;
  String? get parentName => _savedParentName ??
      _client.auth.currentUser?.userMetadata?['full_name'] as String?;

  Future<String> updateParentName(String name) async {
    final trimmed = name.trim();
    final validation = validateParentName(trimmed);
    if (validation != null) throw ArgumentError(validation);
    final response = await _client.auth.updateUser(
      UserAttributes(data: {'full_name': trimmed}),
    );
    final saved = response.user?.userMetadata?['full_name'] as String?;
    if (saved == null || saved.trim().isEmpty) {
      throw StateError('The parent name was not saved.');
    }
    _savedParentName = saved;
    return saved;
  }

  String get currentParentId => _client.requireParentId;

  Future<FamilySettings> fetchOrCreateSettings() async {
    final parentId = currentParentId;
    final row = await _client
        .from('family_settings')
        .select()
        .eq('parent_id', parentId)
        .maybeSingle();

    if (row != null) {
      return FamilySettings.fromJson(Map<String, dynamic>.from(row));
    }

    final defaults = Map<String, dynamic>.from(await _client.rpc('app_defaults') as Map);
    final inserted = await _client
        .from('family_settings')
        .upsert(
          {...FamilySettings.defaults(parentId).toJson(), ...defaults},
          onConflict: 'parent_id',
          ignoreDuplicates: true,
        )
        .select();
    if (inserted.isNotEmpty) {
      return FamilySettings.fromJson(Map<String, dynamic>.from(inserted.first));
    }
    // Another device may have inserted settings after the first read.
    final existing = await _client
        .from('family_settings')
        .select()
        .eq('parent_id', parentId)
        .single();
    return FamilySettings.fromJson(Map<String, dynamic>.from(existing));
  }

  Future<FamilySettings> saveSettings(FamilySettings settings) async {
    final saved = await _client
        .from('family_settings')
        .upsert(settings.toJson(), onConflict: 'parent_id')
        .select()
        .single();
    return FamilySettings.fromJson(Map<String, dynamic>.from(saved));
  }

  Future<List<ChildProfile>> fetchChildren() async {
    final parentId = currentParentId;
    final (profile, rows) = await (
      _client.from('profiles').select('full_name').eq('id', parentId).single(),
      _client.from('children').select().eq('parent_id', parentId)
          .eq('is_active', true).order('created_at', ascending: true),
    ).wait;
    _savedParentName = profile['full_name'] as String?;
    return rows
        .map((row) => ChildProfile.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Map<String, ChildLearningSummary>> fetchLearningSummaries(
    List<ChildProfile> children,
  ) async {
    final summaries = <String, ChildLearningSummary>{};
    final today = LearningDate.today();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    await Future.wait(
      children.map((child) async {
        final (raw, rewards) = await (
          _client.rpc(
            'learner_dashboard_summary',
            params: {'p_child_id': child.id, 'p_today': date},
          ),
          fetchRewards(child.id),
        ).wait;
        final value = Map<String, dynamic>.from(raw as Map);
        final progress = value['progress'] as Map;
        final attempts = (progress['assessed_attempts'] as num).toInt();
        final passes = (progress['passed_attempts'] as num).toInt();
        summaries[child.id] = ChildLearningSummary(
          childId: child.id,
          curriculumCompleted: value['curriculum_completed'] == true,
          rewards: rewards,
          scheduledCount: (value['scheduled_count'] as num).toInt(),
          completedCount: (value['completed_count'] as num).toInt(),
          missedCount: (value['missed_count'] as num).toInt(),
          nextPlanItem: value['next_plan_item'] == null
              ? null
              : StudyPlanItem.fromJson(
                  Map<String, dynamic>.from(value['next_plan_item'] as Map),
                ),
          pronunciation: ChildPronunciationSummary(
            attemptCount: attempts,
            passedCount: passes,
            retryCount: (progress['retry_attempts'] as num?)?.toInt() ?? 0,
            latestResult: value['latest_result'] == null
                ? null
                : PronunciationResult.fromJson(
                    Map<String, dynamic>.from(value['latest_result'] as Map),
                  ),
          ),
        );
      }),
    );
    return summaries;
  }

  Future<LearnerRewardsSummary?> fetchRewards(String childId) async {
    try {
      final value = await _client.rpc(
        'learner_rewards_summary',
        params: {'p_child_id': childId},
      );
      return LearnerRewardsSummary.fromJson(
        Map<String, dynamic>.from(value as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<LearnerStudyDay>> fetchRewardWeek(String childId) async {
    // Use the server's Karachi civil date for rewards.
    final today = LearningDate.today();
    final date = DateTime(today.year, today.month, today.day);
    final monday = LearningDate.addDays(date, 1 - date.weekday);
    String iso(DateTime d) => d.toIso8601String().split('T').first;
    try {
      final parentId = currentParentId;
      final (events, routines) = await (
        _client
            .from('learner_reward_events')
            .select('reward_date')
            .eq('parent_id', parentId)
            .eq('child_id', childId)
            .eq('kind', 'daily_effort')
            .gte('reward_date', iso(monday))
            .lte('reward_date', iso(date)),
        _client
            .from('learner_reward_routines')
            .select('effective_from,study_days,is_active')
            .eq('parent_id', parentId)
            .eq('child_id', childId)
            .lte('effective_from', iso(date))
            .order('effective_from', ascending: false)
            .limit(8),
      ).wait;
      return buildRewardWeek(today: date, events: events, routines: routines);
    } catch (_) {
      return const [];
    }
  }

  static List<LearnerStudyDay> buildRewardWeek({
    required DateTime today,
    required List<Map<String, dynamic>> events,
    required List<Map<String, dynamic>> routines,
  }) {
    final date = DateTime(today.year, today.month, today.day);
    final monday = LearningDate.addDays(date, 1 - date.weekday);
    final practiced = events.map((e) => e['reward_date'] as String).toSet();
    final ordered = [...routines]
      ..sort(
        (a, b) => (b['effective_from'] as String).compareTo(
          a['effective_from'] as String,
        ),
      );
    return List.generate(7, (i) {
      final day = LearningDate.addDays(monday, i);
      final iso = day.toIso8601String().split('T').first;
      final routine = ordered
          .where((r) => (r['effective_from'] as String).compareTo(iso) <= 0)
          .firstOrNull;
      final planned =
          routine?['is_active'] == true &&
          (routine?['study_days'] as List).contains(day.weekday);
      final status = day.isAfter(date)
          ? 'future'
          : practiced.contains(iso)
          ? 'practiced'
          : !planned
          ? 'day_off'
          : day == date
          ? 'pending'
          : 'missed';
      return LearnerStudyDay(date: day, status: status);
    });
  }

  Future<ChildProfile> addChild(ChildProfileInput input) async {
    final inserted = await _client
        .from('children')
        .insert(input.toInsertJson(currentParentId))
        .select()
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(inserted));
  }

  Future<ChildProfile> updateChild({
    required String childId,
    required ChildProfileInput input,
  }) async {
    final updated = await _client
        .from('children')
        .update(input.toUpdateJson())
        .eq('id', childId)
        .eq('parent_id', currentParentId)
        .select()
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(updated));
  }

  Future<void> deleteChild({required String childId}) async {
    final response = await _client.functions.invoke(
      'delete-learner',
      body: {'child_id': childId},
    );
    if (response.status != 200 ||
        response.data is! Map ||
        response.data['deleted_child_id'] != childId) {
      throw StateError('Learner deletion was not confirmed.');
    }
  }
}
