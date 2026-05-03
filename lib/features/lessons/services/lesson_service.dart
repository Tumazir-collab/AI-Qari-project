import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_checklist_item.dart';
import '../models/lesson_launch.dart';
import '../models/lesson_preparation_state.dart';
import '../models/qaida_lesson_item.dart';
import '../models/qaida_takhti.dart';
import '../models/study_session_checklist.dart';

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

  String get currentParentId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('Parent session is required.');
    }
    return id;
  }

  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    final takhti = await fetchTakhti(launch.takhtiNumber);
    final lessonItems = await fetchLessonItems(launch.takhtiNumber);
    final checklistItems = await fetchOrSeedChecklistItems(launch.childId);
    final sessionChecklist = await fetchSessionChecklist(launch);

    return LessonPreparationState(
      launch: launch,
      takhti: takhti,
      lessonItems: lessonItems,
      checklistItems: checklistItems,
      sessionChecklist: sessionChecklist,
    );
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
    final rows = await _client
        .from('qaida_lesson_items')
        .select()
        .eq('takhti_number', takhtiNumber)
        .eq('is_active', true)
        .order('item_order', ascending: true);

    return rows
        .map((row) => QaidaLessonItem.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<ChildChecklistItem>> fetchOrSeedChecklistItems(
    String childId,
  ) async {
    final parentId = currentParentId;
    final existing = await _fetchChecklistItems(parentId, childId);
    if (existing.isNotEmpty) {
      return existing;
    }

    final rows = <Map<String, dynamic>>[
      for (var index = 0; index < defaultChecklistLabels.length; index += 1)
        ChildChecklistItem.createJson(
          parentId: parentId,
          childId: childId,
          label: defaultChecklistLabels[index],
          sortOrder: index + 1,
        ),
    ];

    await _client.from('child_checklist_items').insert(rows);
    return _fetchChecklistItems(parentId, childId);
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

  Future<List<ChildChecklistItem>> _fetchChecklistItems(
    String parentId,
    String childId,
  ) async {
    final rows = await _client
        .from('child_checklist_items')
        .select()
        .eq('parent_id', parentId)
        .eq('child_id', childId)
        .eq('is_active', true)
        .order('sort_order', ascending: true)
        .order('created_at', ascending: true);

    return rows
        .map(
          (row) => ChildChecklistItem.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }
}
