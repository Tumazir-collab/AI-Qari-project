import '../../../core/parent_session.dart';
import 'dart:async';
import '../../../core/learning_date.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import 'study_reminder_service.dart';
import '../models/family_settings.dart';
import '../models/study_plan_item.dart';
import '../models/study_planner_state.dart';
import '../models/study_routine.dart';

class StudyPlannerService {
  StudyPlannerService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId => _client.requireParentId;

  Future<StudyPlannerState> fetchPlanner(String childId) async {
    final parentId = currentParentId;
    final (childRow, routineRow, itemRows) = await (
      _client
          .from('children')
          .select()
          .eq('id', childId)
          .eq('parent_id', parentId)
          .single(),
      _client
          .from('child_study_routines')
          .select()
          .eq('child_id', childId)
          .eq('parent_id', parentId)
          .maybeSingle(),
      _client
          .from('study_plan_items')
          .select()
          .eq('child_id', childId)
          .eq('parent_id', parentId)
          .order('lesson_date', ascending: true)
          .order('session_time', ascending: true),
    ).wait;

    unawaited(StudyReminderService.shared.syncQuietly());
    return StudyPlannerState(
      child: ChildProfile.fromJson(Map<String, dynamic>.from(childRow)),
      routine: routineRow == null
          ? null
          : StudyRoutine.fromJson(Map<String, dynamic>.from(routineRow)),
      planItems: visiblePlanItems(
        itemRows
            .map(
              (row) => StudyPlanItem.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList(),
      ),
    );
  }

  static List<StudyPlanItem> visiblePlanItems(List<StudyPlanItem> planItems) =>
      planItems;

  Future<void> refreshForecast(String childId) async {
    await _client.rpc(
      'refresh_study_forecast',
      params: {
        'p_child_id': childId,
        'p_start_date': _dateOnlyString(LearningDate.today()),
      },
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
      sessionTime: '17:00:00',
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
    await _client.rpc(
      'save_study_routine',
      params: {
        'p_child_id': input.childId,
        'p_days': input.normalizedStudyDays,
        'p_time': _normalizeTime(input.sessionTime),
        'p_minutes': input.sessionMinutes,
        'p_reminder': input.reminderMinutesBefore,
        'p_start_date': _dateOnlyString(startDate ?? LearningDate.today()),
      },
    );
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
