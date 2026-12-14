import '../../../core/parent_session.dart';
import '../../family/models/study_plan_item.dart';
import '../../family/models/family_settings.dart';
import '../data/practice_catalog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../family/models/child_profile.dart';
import '../../family/services/family_service.dart';
import '../models/child_checklist_item.dart';
import '../models/lesson_launch.dart';
import '../models/lesson_preparation_state.dart';
import '../models/qaida_lesson_item.dart';
import '../models/qaida_takhti.dart';
import '../models/study_session_checklist.dart';
import 'lesson_session_service.dart';

class LessonService {
  LessonService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const defaultChecklistLabels = <String>[
    'Wudu completed',
    'Qaida is ready',
    'Quiet place selected',
    'Sitting properly',
    'Parent is nearby',
  ];

  String get currentParentId => _client.requireParentId;

  Future<LessonPreparationState> fetchPreparationSettings(
    LessonLaunch launch,
  ) async {
    final child = await fetchChild(launch.childId);
    final (takhti, checklist) = await (
      fetchTakhti(child.currentTakhti),
      fetchOrSeedChecklistItems(child.id),
    ).wait;
    return LessonPreparationState(
      launch: launch,
      child: child,
      takhti: takhti,
      lessonItems: const [],
      checklistItems: checklist,
      maxAttempts: 3,
      sessionChecklist: null,
    );
  }

  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    final (
      session: lessonSession,
      preparation: snapshot,
    ) = await LessonSessionService(
      client: _client,
    ).startWithPreparation(launch.studyPlanItemId);
    if (snapshot != null) {
      final resolved = LessonLaunch.fromPlanItem(
        StudyPlanItem.fromJson(snapshot['plan']),
      );
      final checklist = snapshot['checklist_items'] as List?;
      final family = snapshot['settings'] as Map<String, dynamic>?;
      final takhti = snapshot['takhti'] as Map<String, dynamic>?;
      final progress = snapshot['session_checklist'] as Map<String, dynamic>?;
      final (items, settings) = await (
        checklist == null
            ? fetchOrSeedChecklistItems(resolved.childId)
            : Future.value(
                checklist
                    .map((row) => ChildChecklistItem.fromJson(row))
                    .toList(),
              ),
        family == null
            ? FamilyService(client: _client).fetchOrCreateSettings()
            : Future.value(FamilySettings.fromJson(family)),
      ).wait;
      return LessonPreparationState(
        launch: resolved,
        child: ChildProfile.fromJson(snapshot['child']),
        takhti: takhti == null
            ? QaidaTakhti.fallback(lessonSession.takhtiNumber)
            : QaidaTakhti.fromJson(takhti),
        lessonItems: await fetchLessonItems(lessonSession.takhtiNumber),
        checklistItems: items,
        maxAttempts: settings.repetitionsPerLetter,
        sessionChecklist: progress == null
            ? null
            : StudySessionChecklist.fromJson(progress),
        lessonSession: lessonSession,
      );
    }
    // Backends predating the preparation snapshot return only the session.

    final plan = await _client
        .from('study_plan_items')
        .select()
        .eq('id', lessonSession.studyPlanItemId)
        .single();
    final resolved = LessonLaunch.fromPlanItem(StudyPlanItem.fromJson(plan));
    final (
      child,
      takhti,
      lessonItems,
      checklistItems,
      sessionChecklist,
      settings,
    ) = await (
      fetchChild(resolved.childId),
      fetchTakhti(lessonSession.takhtiNumber),
      fetchLessonItems(lessonSession.takhtiNumber),
      fetchOrSeedChecklistItems(resolved.childId),
      fetchSessionChecklist(resolved),
      FamilyService(client: _client).fetchOrCreateSettings(),
    ).wait;

    return LessonPreparationState(
      launch: resolved,
      child: child,
      takhti: takhti,
      lessonItems: lessonItems,
      checklistItems: checklistItems,
      maxAttempts: settings.repetitionsPerLetter,
      sessionChecklist: sessionChecklist,
      lessonSession: lessonSession,
    );
  }

  Future<ChildProfile> fetchChild(String childId) async {
    final row = await _client
        .from('children')
        .select()
        .eq('id', childId)
        .eq('parent_id', currentParentId)
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<QaidaTakhti> fetchTakhti(int takhtiNumber) async {
    final row = await _client
        .from('qaida_takhtis')
        .select()
        .eq('takhti_number', takhtiNumber)
        .eq('is_active', true)
        .maybeSingle();

    if (row == null) {
      return QaidaTakhti.fallback(takhtiNumber);
    }
    return QaidaTakhti.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<QaidaLessonItem>> fetchLessonItems(int takhtiNumber) async {
    return catalogLessonItems(takhtiNumber);
  }

  Future<List<ChildChecklistItem>> fetchOrSeedChecklistItems(
    String childId,
  ) async {
    final rows =
        await _client.rpc(
              'lesson_checklist_items',
              params: {'p_child_id': childId},
            )
            as List;
    return rows
        .map(
          (row) => ChildChecklistItem.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  Future<ChildChecklistItem> addChecklistItem({
    required String childId,
    required String label,
    required int sortOrder,
  }) async {
    final inserted = await _client
        .from('child_checklist_items')
        .insert(
          ChildChecklistItem.createJson(
            parentId: currentParentId,
            childId: childId,
            label: label,
            sortOrder: sortOrder,
          ),
        )
        .select()
        .single();
    return ChildChecklistItem.fromJson(Map<String, dynamic>.from(inserted));
  }

  Future<void> deactivateChecklistItem(String itemId) async {
    await _client
        .from('child_checklist_items')
        .update({'is_active': false})
        .eq('id', itemId)
        .eq('parent_id', currentParentId);
  }

  Future<ChildProfile> updateChildQariGuide({
    required String childId,
    required String qariGuideId,
  }) async {
    final updated = await _client
        .from('children')
        .update({'qari_guide_id': qariGuideId})
        .eq('id', childId)
        .eq('parent_id', currentParentId)
        .select()
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(updated));
  }

  Future<ChildChecklistItem> updateChecklistItemLabel({
    required String itemId,
    required String label,
  }) async {
    final updated = await _client
        .from('child_checklist_items')
        .update({'label': label.trim()})
        .eq('id', itemId)
        .eq('parent_id', currentParentId)
        .select()
        .single();
    return ChildChecklistItem.fromJson(Map<String, dynamic>.from(updated));
  }

  Future<StudySessionChecklist?> fetchSessionChecklist(
    LessonLaunch launch,
  ) async {
    final row = await _client
        .from('study_session_checklists')
        .select()
        .eq('study_plan_item_id', launch.studyPlanItemId)
        .eq('parent_id', currentParentId)
        .maybeSingle();

    if (row == null) {
      return null;
    }
    return StudySessionChecklist.fromJson(Map<String, dynamic>.from(row));
  }

  Future<StudySessionChecklist> saveSessionChecklist({
    required LessonLaunch launch,
    required List<String> checkedItemIds,
  }) async {
    final saved = await _client
        .from('study_session_checklists')
        .upsert(
          StudySessionChecklist.upsertJson(
            parentId: currentParentId,
            childId: launch.childId,
            studyPlanItemId: launch.studyPlanItemId,
            checkedItemIds: checkedItemIds,
          ),
          onConflict: 'study_plan_item_id,parent_id',
        )
        .select()
        .single();
    return StudySessionChecklist.fromJson(Map<String, dynamic>.from(saved));
  }
}
