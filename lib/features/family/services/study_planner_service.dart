import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import '../models/family_settings.dart';
import '../models/study_plan_item.dart';
import '../models/study_planner_state.dart';
import '../models/study_routine.dart';

class StudyPlannerService {
  StudyPlannerService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('Parent session is required.');
    }
    return id;
  }

  Future<StudyPlannerState> fetchPlanner(String childId) async {
    final parentId = currentParentId;
    final childRow = await _client
        .from('children')
        .select()
        .eq('id', childId)
        .eq('parent_id', parentId)
        .single();
    final routineRow = await _client
        .from('child_study_routines')
        .select()
        .eq('child_id', childId)
        .eq('parent_id', parentId)
        .maybeSingle();
    final itemRows = await _client
        .from('study_plan_items')
        .select()
        .eq('child_id', childId)
        .eq('parent_id', parentId)
        .order('lesson_date', ascending: true)
        .order('session_time', ascending: true);

    return StudyPlannerState(
      child: ChildProfile.fromJson(Map<String, dynamic>.from(childRow)),
      routine: routineRow == null
          ? null
          : StudyRoutine.fromJson(Map<String, dynamic>.from(routineRow)),
      planItems: itemRows
          .map((row) => StudyPlanItem.fromJson(Map<String, dynamic>.from(row)))
          .toList(),
    );
  }

  Future<StudyRoutineInput> defaultRoutineInput(String childId) async {
    final parentId = currentParentId;
    final row = await _client
        .from('family_settings')
        .select()
        .eq('parent_id', parentId)
        .maybeSingle();
    final settings = row == null
        ? FamilySettings.defaults(parentId)
        : FamilySettings.fromJson(Map<String, dynamic>.from(row));
    return StudyRoutineInput(
      childId: childId,
      studyDays: _firstWeekdays(settings.studyDaysPerWeek),
      sessionTime: settings.reminderTime ?? '17:00:00',
      sessionMinutes: settings.sessionMinutes,
      reminderMinutesBefore: 60,
    );
  }

  Future<StudyPlannerState> saveRoutineAndGeneratePlan({
    required StudyRoutineInput input,
    required int startTakhti,
    required LearningPace learningPace,
    DateTime? startDate,
  }) async {
    final parentId = currentParentId;
    final normalizedInput = StudyRoutineInput(
      childId: input.childId,
      studyDays: input.normalizedStudyDays,
      sessionTime: _normalizeTime(input.sessionTime),
      sessionMinutes: input.sessionMinutes,
      reminderMinutesBefore: input.reminderMinutesBefore,
    );
    final routineRow = await _client
        .from('child_study_routines')
        .upsert(
          normalizedInput.toUpsertJson(parentId),
          onConflict: 'child_id,parent_id',
        )
        .select()
        .single();
    final routine = StudyRoutine.fromJson(
      Map<String, dynamic>.from(routineRow),
    );
    final firstDate = _dateOnly(startDate ?? DateTime.now());
    final finalDate = firstDate.add(const Duration(days: 90));

    // Only drops future *scheduled* rows so parent-tagged completed/missed/etc.
    // history from manual updates stays in the plan list.
    await _client
        .from('study_plan_items')
        .delete()
        .eq('child_id', input.childId)
        .eq('parent_id', parentId)
        .eq('status', StudyPlanItemStatus.scheduled.value)
        .gte('lesson_date', _dateOnlyString(firstDate));

    final generatedRows = _generatePlanRows(
      routine: routine,
      parentId: parentId,
      startTakhti: startTakhti,
      startDate: firstDate,
      endDate: finalDate,
      learningPace: learningPace,
    );

    if (generatedRows.isNotEmpty) {
      await _client.from('study_plan_items').insert(generatedRows);
    }

    return fetchPlanner(input.childId);
  }

  Future<void> updatePlanItemStatus({
    required String childId,
    required String itemId,
    required StudyPlanItemStatus status,
  }) async {
    final parentId = currentParentId;
    await _client
        .from('study_plan_items')
        .update({'status': status.value})
        .eq('id', itemId)
        .eq('child_id', childId)
        .eq('parent_id', parentId);
  }

  Future<void> reschedulePlanItemDate({
    required String childId,
    required String itemId,
    required DateTime newDate,
  }) async {
    final parentId = currentParentId;
    final only = _dateOnly(newDate);
    await _client
        .from('study_plan_items')
        .update({
          'lesson_date': _dateOnlyString(only),
          'status': StudyPlanItemStatus.rescheduled.value,
        })
        .eq('id', itemId)
        .eq('child_id', childId)
        .eq('parent_id', parentId);
  }

  List<Map<String, dynamic>> _generatePlanRows({
    required StudyRoutine routine,
    required String parentId,
    required int startTakhti,
    required DateTime startDate,
    required DateTime endDate,
    required LearningPace learningPace,
  }) {
    final rows = <Map<String, dynamic>>[];
    var takhtiNumber = startTakhti;
    var cursor = startDate;
    final activeDays = routine.studyDays.toSet();
    var relaxedSlotsBeforeAdvance = 0;

    while (!cursor.isAfter(endDate)) {
      if (activeDays.contains(cursor.weekday)) {
        rows.add(
          StudyPlanItem.createJson(
            routineId: routine.id,
            childId: routine.childId,
            parentId: parentId,
            takhtiNumber: takhtiNumber,
            lessonDate: cursor,
            sessionTime: routine.sessionTime,
            sessionMinutes: routine.sessionMinutes,
            reminderMinutesBefore: routine.reminderMinutesBefore,
          ),
        );
        switch (learningPace) {
          case LearningPace.relaxed:
            relaxedSlotsBeforeAdvance += 1;
            if (relaxedSlotsBeforeAdvance >= 2) {
              takhtiNumber += 1;
              relaxedSlotsBeforeAdvance = 0;
            }
          case LearningPace.standard:
            takhtiNumber += 1;
          case LearningPace.accelerated:
            takhtiNumber += 2;
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    return rows;
  }

  static List<int> _firstWeekdays(int count) {
    return List<int>.generate(count.clamp(1, 7), (index) => index + 1);
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static String _dateOnlyString(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static String _normalizeTime(String value) {
    final parts = value.split(':');
    if (parts.length < 2) {
      return '17:00:00';
    }
    final hour = int.tryParse(parts[0])?.clamp(0, 23) ?? 17;
    final minute = int.tryParse(parts[1])?.clamp(0, 59) ?? 0;
    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}:00';
  }
}
