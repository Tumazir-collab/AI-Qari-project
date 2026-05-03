import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../core/localization/app_language.dart';
import '../../lessons/models/lesson_launch.dart';
import '../../../shared/index.dart';
import '../extensions/study_plan_item_status_l10n.dart';
import '../models/study_plan_item.dart';
import '../models/study_planner_state.dart';
import '../models/study_routine.dart';
import '../view_models/family_view_models.dart';
import '../view_models/study_planner_view_models.dart';

Map<int, String> _weekdayLabels(AppStrings strings) {
  return {
    1: strings.text('weekdayMon'),
    2: strings.text('weekdayTue'),
    3: strings.text('weekdayWed'),
    4: strings.text('weekdayThu'),
    5: strings.text('weekdayFri'),
    6: strings.text('weekdaySat'),
    7: strings.text('weekdaySun'),
  };
}

class StudyPlannerScreen extends ConsumerStatefulWidget {
  const StudyPlannerScreen({required this.childId, super.key});

  final String childId;

  @override
  ConsumerState<StudyPlannerScreen> createState() => _StudyPlannerScreenState();
}

class _StudyPlannerScreenState extends ConsumerState<StudyPlannerScreen> {
  final Set<int> _studyDays = {1, 2, 3, 4, 5};
  TimeOfDay _sessionTime = const TimeOfDay(hour: 17, minute: 0);
  double _sessionMinutes = 30;
  double _reminderMinutes = 60;
  bool _seeded = false;
  bool _loadingDefaults = false;

  void _scheduleSeedFromServer(StudyPlannerState state) {
    if (_seeded) {
      return;
    }
    _seeded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final routine = state.routine;
      if (routine != null) {
        setState(() {
          _studyDays
            ..clear()
            ..addAll(routine.studyDays);
          _sessionTime = _parseTimeOfDay(routine.sessionTime);
          _sessionMinutes = routine.sessionMinutes.toDouble();
          _reminderMinutes = routine.reminderMinutesBefore.toDouble();
        });
      } else {
        _loadDefaults();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final current = ref.read(studyPlannerProvider(widget.childId));
      if (current case AsyncData<StudyPlannerState>(:final value)) {
        _scheduleSeedFromServer(value);
      }
    });
  }

  Future<void> _loadDefaults() async {
    setState(() => _loadingDefaults = true);
    try {
      final input = await ref
          .read(studyPlannerProvider(widget.childId).notifier)
          .defaultRoutineInput();
      if (!mounted) {
        return;
      }
      setState(() {
        _studyDays
          ..clear()
          ..addAll(input.normalizedStudyDays);
        _sessionTime = _parseTimeOfDay(input.sessionTime);
        _sessionMinutes = input.sessionMinutes.toDouble();
        _reminderMinutes = input.reminderMinutesBefore.toDouble();
      });
    } finally {
      if (mounted) {
        setState(() => _loadingDefaults = false);
      }
    }
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _sessionTime,
    );
    if (selected != null) {
      setState(() => _sessionTime = selected);
    }
  }

  Future<void> _saveAndGenerate() async {
    if (_studyDays.isEmpty) {
      final strings = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.text('snackbarSelectStudyDay'))),
      );
      return;
    }

    final input = StudyRoutineInput(
      childId: widget.childId,
      studyDays: _studyDays.toList()..sort(),
      sessionTime: _formatTime(_sessionTime),
      sessionMinutes: _sessionMinutes.round(),
      reminderMinutesBefore: _reminderMinutes.round(),
    );
    await ref
        .read(studyPlannerProvider(widget.childId).notifier)
        .saveRoutineAndGeneratePlan(input);
  }

  @override
  Widget build(BuildContext context) {
    final planner = ref.watch(studyPlannerProvider(widget.childId));
    final strings = ref.watch(appStringsProvider);

    ref.listen(studyPlannerProvider(widget.childId), (_, next) {
      if (next case AsyncData<StudyPlannerState>(:final value)) {
        _scheduleSeedFromServer(value);
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(strings.text('studyPlannerTitle'))),
      body: planner.when(
        loading: () {
          if (planner.value != null) {
            return _PlannerBody(
              strings: strings,
              state: planner.value!,
              loadingDefaults: _loadingDefaults,
              studyDays: _studyDays,
              sessionTime: _sessionTime,
              sessionMinutes: _sessionMinutes,
              reminderMinutes: _reminderMinutes,
              saving: true,
              onDayToggled: _toggleDay,
              onPickTime: _pickTime,
              onSessionMinutesChanged: (value) =>
                  setState(() => _sessionMinutes = value),
              onReminderMinutesChanged: (value) =>
                  setState(() => _reminderMinutes = value),
              onSaveAndGenerate: _saveAndGenerate,
            );
          }
          return const AppCenteredLoading();
        },
        error: (error, _) => AppErrorState(
          message: error.toString(),
          onRetry: () =>
              ref.read(studyPlannerProvider(widget.childId).notifier).refresh(),
        ),
        data: (state) => _PlannerBody(
          strings: strings,
          state: state,
          loadingDefaults: _loadingDefaults,
          studyDays: _studyDays,
          sessionTime: _sessionTime,
          sessionMinutes: _sessionMinutes,
          reminderMinutes: _reminderMinutes,
          saving: false,
          onDayToggled: _toggleDay,
          onPickTime: _pickTime,
          onSessionMinutesChanged: (value) =>
              setState(() => _sessionMinutes = value),
          onReminderMinutesChanged: (value) =>
              setState(() => _reminderMinutes = value),
          onSaveAndGenerate: _saveAndGenerate,
        ),
      ),
    );
  }

  void _toggleDay(int day) {
    setState(() {
      if (_studyDays.contains(day)) {
        _studyDays.remove(day);
      } else {
        _studyDays.add(day);
      }
    });
  }

  static TimeOfDay _parseTimeOfDay(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 17,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  static String _formatTime(TimeOfDay value) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}:00';
  }
}

class _PlannerBody extends StatelessWidget {
  const _PlannerBody({
    required this.strings,
    required this.state,
    required this.loadingDefaults,
    required this.studyDays,
    required this.sessionTime,
    required this.sessionMinutes,
    required this.reminderMinutes,
    required this.saving,
    required this.onDayToggled,
    required this.onPickTime,
    required this.onSessionMinutesChanged,
    required this.onReminderMinutesChanged,
    required this.onSaveAndGenerate,
  });

  final AppStrings strings;
  final StudyPlannerState state;
  final bool loadingDefaults;
  final Set<int> studyDays;
  final TimeOfDay sessionTime;
  final double sessionMinutes;
  final double reminderMinutes;
  final bool saving;
  final ValueChanged<int> onDayToggled;
  final VoidCallback onPickTime;
  final ValueChanged<double> onSessionMinutesChanged;
  final ValueChanged<double> onReminderMinutesChanged;
  final VoidCallback onSaveAndGenerate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        AppSectionHeaderBlock(
          title: state.child.displayName,
          subtitle: strings
              .text('planningStartsFromTakhti')
              .replaceAll('{takhti}', '${state.child.currentTakhti}'),
        ),
        const SizedBox(height: AppSpacing.sectionSpacingLarge),
        AppSectionHeader(
          title: strings.text('plannerStudyDays'),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final day in _weekdayLabels(strings).entries)
              AppFilterChip(
                label: day.value,
                selected: studyDays.contains(day.key),
                onSelected: (_) => onDayToggled(day.key),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule_outlined),
          title: Text(strings.text('plannerSessionTime')),
          subtitle: Text(sessionTime.format(context)),
          trailing: TextButton(
            onPressed: onPickTime,
            child: Text(strings.text('edit')),
          ),
        ),
        AppSliderField(
          label: strings.text('plannerSessionLength'),
          value: sessionMinutes,
          min: 15,
          max: 60,
          divisions: 9,
          suffix: strings
              .text('plannerSessionMinutesSuffix')
              .replaceAll('{minutes}', '${sessionMinutes.round()}'),
          onChanged: onSessionMinutesChanged,
        ),
        AppSliderField(
          label: strings.text('reminderBeforeSession'),
          value: reminderMinutes,
          min: 0,
          max: 180,
          divisions: 6,
          suffix: strings
              .text('reminderMinutesBeforeSuffix')
              .replaceAll('{minutes}', '${reminderMinutes.round()}'),
          onChanged: onReminderMinutesChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: strings.text('saveRoutineGeneratePlan'),
          onPressed: saving || loadingDefaults ? null : onSaveAndGenerate,
          iconData: Icons.auto_awesome_motion_outlined,
          loading: saving || loadingDefaults,
          fullWidth: true,
        ),
        const SizedBox(height: AppSpacing.xxl),
        _PlanSummary(strings: strings, state: state),
        const SizedBox(height: AppSpacing.md),
        if (!state.hasGeneratedPlan)
          AppEmptyState(
            message: strings.text('plannerNoGeneratedPlanYet'),
            icon: Icons.calendar_today_outlined,
          )
        else
          for (final item in state.planItems.take(24))
            _PlanItemTile(
              strings: strings,
              childId: state.child.id,
              item: item,
              onOpenLesson: () => Navigator.of(context).pushNamed(
                AppRoutes.lessonPreparation,
                arguments: LessonLaunch.fromPlanItem(item),
              ),
            ),
      ],
    );
  }
}

class _PlanSummary extends StatelessWidget {
  const _PlanSummary({required this.strings, required this.state});

  final AppStrings strings;
  final StudyPlannerState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppCompactStatCard(
            label: strings.text('statPlanned'),
            value: state.planItems.length.toString(),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: AppCompactStatCard(
            label: strings.text('statScheduled'),
            value: state.scheduledCount.toString(),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: AppCompactStatCard(
            label: strings.text('statCompleted'),
            value: state.completedCount.toString(),
          ),
        ),
      ],
    );
  }
}

enum _PlanMenuAction {
  markCompleted,
  markMissed,
  markSkipped,
  markScheduled,
  reschedule,
}

IconData _planStatusIcon(StudyPlanItemStatus status) {
  return switch (status) {
    StudyPlanItemStatus.scheduled => Icons.event_note_outlined,
    StudyPlanItemStatus.completed => Icons.event_available_outlined,
    StudyPlanItemStatus.missed => Icons.event_busy_outlined,
    StudyPlanItemStatus.rescheduled => Icons.update_outlined,
    StudyPlanItemStatus.skipped => Icons.block_outlined,
  };
}

Color? _planStatusIconColor(
  BuildContext context,
  StudyPlanItemStatus status,
) {
  return switch (status) {
    StudyPlanItemStatus.missed => Theme.of(context).colorScheme.error,
    StudyPlanItemStatus.completed =>
      Theme.of(context).colorScheme.tertiary,
    _ => null,
  };
}

class _PlanItemTile extends ConsumerWidget {
  const _PlanItemTile({
    required this.strings,
    required this.childId,
    required this.item,
    required this.onOpenLesson,
  });

  final AppStrings strings;
  final String childId;
  final StudyPlanItem item;
  final VoidCallback onOpenLesson;

  Future<void> _onMenuSelection(
    BuildContext context,
    WidgetRef ref,
    _PlanMenuAction action,
  ) async {
    final notifier = ref.read(studyPlannerProvider(childId).notifier);
    switch (action) {
      case _PlanMenuAction.markCompleted:
        await notifier.updatePlanItemStatus(
          itemId: item.id,
          status: StudyPlanItemStatus.completed,
        );
        return;
      case _PlanMenuAction.markMissed:
        await notifier.updatePlanItemStatus(
          itemId: item.id,
          status: StudyPlanItemStatus.missed,
        );
        return;
      case _PlanMenuAction.markSkipped:
        await notifier.updatePlanItemStatus(
          itemId: item.id,
          status: StudyPlanItemStatus.skipped,
        );
        return;
      case _PlanMenuAction.markScheduled:
        await notifier.updatePlanItemStatus(
          itemId: item.id,
          status: StudyPlanItemStatus.scheduled,
        );
        return;
      case _PlanMenuAction.reschedule:
        final picked = await showDatePicker(
          context: context,
          initialDate: item.lessonDate,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
        );
        if (picked != null && context.mounted) {
          await notifier.reschedulePlanItemDate(
            itemId: item.id,
            newDate: picked,
          );
        }
        return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iconColor = _planStatusIconColor(context, item.status);
    return AppMaterialCard(
      onTap: null,
      child: ListTile(
        onTap: onOpenLesson,
        leading: Icon(
          _planStatusIcon(item.status),
          color: iconColor,
        ),
        title: Text(
          strings.text('takhtiWithNumber').replaceAll(
            '{number}',
            '${item.takhtiNumber}',
          ),
        ),
        subtitle: Text(
          strings
              .text('planItemSubtitleTemplate')
              .replaceAll('{date}', _PlanItemTile._formatDate(item.lessonDate))
              .replaceAll('{time}', _PlanItemTile._formatTime(item.sessionTime))
              .replaceAll('{minutes}', '${item.sessionMinutes}')
              + '\n${item.status.localized(strings)}',
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PopupMenuButton<_PlanMenuAction>(
              onSelected: (action) => _onMenuSelection(context, ref, action),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _PlanMenuAction.markCompleted,
                  child: Text(strings.text('plannerMarkCompleted')),
                ),
                PopupMenuItem(
                  value: _PlanMenuAction.markMissed,
                  child: Text(strings.text('plannerMarkMissed')),
                ),
                PopupMenuItem(
                  value: _PlanMenuAction.markSkipped,
                  child: Text(strings.text('plannerMarkSkipped')),
                ),
                PopupMenuItem(
                  value: _PlanMenuAction.markScheduled,
                  child: Text(strings.text('plannerMarkScheduled')),
                ),
                PopupMenuItem(
                  value: _PlanMenuAction.reschedule,
                  child: Text(strings.text('plannerRescheduleLesson')),
                ),
              ],
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static String _formatTime(String value) {
    final parts = value.split(':');
    if (parts.length < 2) {
      return value;
    }
    return '${parts[0]}:${parts[1]}';
  }
}