import '../../../core/learning_date.dart';
import '../../../shared/widgets/inputs/setting_stepper.dart';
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
  final ExpansibleController _routineExpansion = ExpansibleController();
  final Set<int> _studyDays = {1, 2, 3, 4, 5};
  TimeOfDay _sessionTime = const TimeOfDay(hour: 17, minute: 0);
  double _sessionMinutes = 30;
  double _reminderMinutes = 60;
  bool _showAllPlanItems = false;
  int _weekOffset = 0;
  int _selectedWeekday = LearningDate.today().weekday;
  bool _seeded = false;
  bool _loadingDefaults = false;
  bool _saving = false;
  String? _mutationError;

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
    } catch (error) {
      debugPrint('Could not load study routine defaults: $error');
      if (mounted) {
        setState(() {
          _mutationError =
              'Could not load saved defaults. You can still set the routine here.';
        });
      }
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
    if (_saving) return;
    if (_studyDays.isEmpty) {
      final strings = ref.read(appStringsProvider);
      showAppMessage(context, strings.text('snackbarSelectStudyDay'));
      return;
    }

    final input = StudyRoutineInput(
      childId: widget.childId,
      studyDays: _studyDays.toList()..sort(),
      sessionTime: _formatTime(_sessionTime),
      sessionMinutes: _sessionMinutes.round(),
      reminderMinutesBefore: _reminderMinutes.round(),
    );
    setState(() {
      _saving = true;
      _mutationError = null;
    });
    try {
      await ref
          .read(studyPlannerProvider(widget.childId).notifier)
          .saveRoutineAndGeneratePlan(input);
      if (mounted) {
        showAppMessage(context, 'Routine saved. Your plan is up to date.');
      }
    } catch (error) {
      debugPrint('Could not save the study routine: $error');
      if (mounted) {
        setState(() {
          _mutationError =
              'Could not save the routine. Your selections are still here.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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

    return planner.when(
      loading: () => planner.value == null
          ? const AppPageLoading()
          : _plan(planner.value!, strings, saving: true),
      error: (error, _) => appSafeErrorState(
        error: error,
        debugContext: 'study-planner',
        message: 'We could not load this study plan. Please try again.',
        onRetry: () =>
            ref.read(studyPlannerProvider(widget.childId).notifier).refresh(),
      ),
      data: (state) => _plan(state, strings, saving: _saving),
    );
  }

  @override
  void dispose() {
    _routineExpansion.dispose();
    super.dispose();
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

  Widget _plan(
    StudyPlannerState state,
    AppStrings strings, {
    required bool saving,
  }) {
    final today = LearningDate.today();
    final weekStart = LearningDate.addDays(
      today,
      1 - today.weekday + 7 * _weekOffset,
    );
    final weekEnd = LearningDate.addDays(weekStart, 7);
    final selectedDate = LearningDate.addDays(weekStart, _selectedWeekday - 1);
    final weekItems = state.planItems
        .where(
          (item) =>
              !item.lessonDate.isBefore(weekStart) &&
              item.lessonDate.isBefore(weekEnd),
        )
        .toList();
    final visiblePlanItems = _showAllPlanItems
        ? state.planItems
        : weekItems
              .where(
                (item) => DateUtils.isSameDay(item.lessonDate, selectedDate),
              )
              .toList();
    final nextItems = weekItems
        .where((item) => item.lessonDate.isAfter(selectedDate))
        .take(2);

    Widget sessionTile(StudyPlanItem item, {bool featured = false}) =>
        _PlanItemTile(
          strings: strings,
          childId: state.child.id,
          item: item,
          featured: featured,
          onOpenLesson: () => Navigator.of(context).pushNamed(
            AppRoutes.lessonPreparation,
            arguments: LessonLaunch.fromPlanItem(item),
          ),
        );
    final disabled = saving || _loadingDefaults;
    return AppScreenScaffold(
      key: PageStorageKey('plan-${state.child.id}'),
      scrollStorageKey: PageStorageKey('plan-scroll-${state.child.id}'),
      title: strings.text('studyPlannerTitle'),
      embedded: true,
      showHeader: false,
      children: [
        if (state.routine == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('Step 3 of 3 · Set a routine'),
          ),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            controller: _routineExpansion,
            key: PageStorageKey(
              'plan-routine-${state.child.id}-${state.routine == null}',
            ),
            initiallyExpanded: state.routine == null,
            leading: const Icon(
              Icons.event_repeat_rounded,
              color: AppColors.primary,
            ),
            title: Text(
              state.routine == null
                  ? 'Create a study routine'
                  : 'Edit study routine',
              style: AppTextStyles.titleMedium(context),
            ),
            subtitle: Text(
              state.routine == null
                  ? 'Choose days, a time and session length'
                  : '${state.routine!.studyDays.length} days a week · ${_parseTimeOfDay(state.routine!.sessionTime).format(context)} · ${state.routine!.sessionMinutes} min',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            children: [
              const Divider(),
              if (_loadingDefaults) const LinearProgressIndicator(),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Study days',
                  style: AppTextStyles.titleMedium(context),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final day in _weekdayLabels(strings).entries)
                    FilterChip(
                      label: Text(day.value),
                      selected: _studyDays.contains(day.key),
                      onSelected: disabled ? null : (_) => _toggleDay(day.key),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Session time (Pakistan)'),
                subtitle: Text(
                  _sessionTime.format(context),
                  style: AppTextStyles.titleMedium(context),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: disabled ? null : _pickTime,
              ),
              const Divider(),
              SettingStepper(
                label: 'Session length',
                value: _sessionMinutes.round(),
                min: 15,
                max: 60,
                step: 5,
                unit: 'min',
                enabled: !disabled,
                onChanged: (value) =>
                    setState(() => _sessionMinutes = value.toDouble()),
              ),
              const Divider(),
              SettingStepper(
                label: 'Reminder lead time',
                value: _reminderMinutes.round(),
                min: 0,
                max: 180,
                step: 30,
                unit: 'min before',
                enabled: !disabled,
                onChanged: (value) =>
                    setState(() => _reminderMinutes = value.toDouble()),
              ),
              const Text(
                'Reminder preference is saved with this routine. Notifications are not enabled yet.',
              ),
              const SizedBox(height: 20),
              AppButton(
                label: state.routine == null
                    ? 'Create routine & plan'
                    : 'Save routine & update plan',
                onPressed: disabled ? null : _saveAndGenerate,
                loading: disabled,
                fullWidth: true,
              ),
              if (_mutationError != null) ...[
                const SizedBox(height: 12),
                AppInlineError(message: _mutationError!),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sectionSpacingLarge),
        Row(
          children: [
            Expanded(
              child: Text(
                _showAllPlanItems
                    ? 'All sessions'
                    : _weekOffset == 0
                    ? 'This week'
                    : 'Weekly sessions',
                style: AppTextStyles.titleLarge(context),
              ),
            ),
            if (state.hasGeneratedPlan)
              TextButton(
                onPressed: () =>
                    setState(() => _showAllPlanItems = !_showAllPlanItems),
                child: Text(_showAllPlanItems ? 'Week view' : 'Full plan'),
              ),
          ],
        ),
        if (!_showAllPlanItems &&
            (_weekOffset != 0 || _selectedWeekday != today.weekday))
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _weekOffset = 0;
                  _selectedWeekday = today.weekday;
                });
              },
              icon: const Icon(Icons.today_rounded),
              label: const Text('Back to this week'),
            ),
          ),
        if (!_showAllPlanItems) ...[
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                onPressed: () => setState(() => _weekOffset--),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${MaterialLocalizations.of(context).formatMediumDate(weekStart)} – ${MaterialLocalizations.of(context).formatMediumDate(weekEnd.subtract(const Duration(days: 1)))}',
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: () => setState(() => _weekOffset++),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PlannerWeekStrip(
            weekStart: weekStart,
            selectedWeekday: _selectedWeekday,
            items: weekItems,
            onSelected: (day) => setState(() => _selectedWeekday = day),
          ),
          const SizedBox(height: 20),
          Text(
            MaterialLocalizations.of(context).formatFullDate(selectedDate),
            style: AppTextStyles.titleMedium(context),
          ),
          const SizedBox(height: 12),
        ],
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Dates are estimates; unfinished work carries forward.',
            style: TextStyle(fontSize: 12, color: AppColors.textBody),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.hasGeneratedPlan && visiblePlanItems.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No sessions on this day. Choose another day or edit your routine above.',
            ),
          ),
        if (!state.hasGeneratedPlan)
          AppEmptyState(
            message: strings.text('plannerNoGeneratedPlanYet'),
            illustrationAsset: AppAssets.emptyLearning,
          )
        else
          for (final item in visiblePlanItems)
            sessionTile(item, featured: !_showAllPlanItems),
        if (!_showAllPlanItems && nextItems.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Next sessions', style: AppTextStyles.titleLarge(context)),
          const SizedBox(height: 12),
          for (final item in nextItems) sessionTile(item),
        ],
        if (state.hasGeneratedPlan)
          ExpansionTile(
            key: PageStorageKey('plan-overview-${state.child.id}'),
            title: const Text('Plan overview'),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: _PlanSummary(strings: strings, state: state),
              ),
            ],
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

class PlannerWeekStrip extends StatelessWidget {
  const PlannerWeekStrip({
    required this.weekStart,
    required this.selectedWeekday,
    required this.items,
    required this.onSelected,
    super.key,
  });

  final DateTime weekStart;
  final int selectedWeekday;
  final List<StudyPlanItem> items;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.5;
      final columns = largeText
          ? 3
          : bounds.maxWidth < 336
          ? 4
          : 7;
      final width = bounds.maxWidth / columns;
      final localizations = MaterialLocalizations.of(context);
      return Wrap(
        runSpacing: 8,
        children: [
          for (var day = 1; day <= 7; day++)
            SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Builder(
                  builder: (context) {
                    final date = LearningDate.addDays(weekStart, day - 1);
                    final selected = day == selectedWeekday;
                    final sessions = items
                        .where(
                          (item) => DateUtils.isSameDay(item.lessonDate, date),
                        )
                        .length;
                    return Semantics(
                      selected: selected,
                      label:
                          '${localizations.formatFullDate(date)}, $sessions ${sessions == 1 ? 'session' : 'sessions'}',
                      button: true,
                      excludeSemantics: true,
                      onTap: () => onSelected(day),
                      child: Material(
                        color: selected ? AppColors.primary : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color:
                                DateUtils.isSameDay(date, LearningDate.today())
                                ? AppColors.secondary
                                : AppColors.borderLight,
                          ),
                        ),
                        child: InkWell(
                          key: ValueKey('plan-date-${LearningDate.iso(date)}'),
                          onTap: () => onSelected(day),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Column(
                              children: [
                                Text(
                                  localizations.narrowWeekdays[day % 7],
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.textBody,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${date.day}',
                                  style: AppTextStyles.titleMedium(context)
                                      .copyWith(
                                        color: selected
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  key: ValueKey(
                                    'plan-date-dot-${LearningDate.iso(date)}',
                                  ),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: sessions == 0
                                        ? Colors.transparent
                                        : AppColors.secondary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      );
    },
  );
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

Color? _planStatusIconColor(BuildContext context, StudyPlanItemStatus status) {
  return switch (status) {
    StudyPlanItemStatus.missed => Theme.of(context).colorScheme.error,
    StudyPlanItemStatus.completed => Theme.of(context).colorScheme.tertiary,
    _ => null,
  };
}

class _PlanItemTile extends ConsumerStatefulWidget {
  const _PlanItemTile({
    required this.strings,
    required this.childId,
    required this.item,
    required this.onOpenLesson,
    this.featured = false,
  });

  final AppStrings strings;
  final String childId;
  final StudyPlanItem item;
  final VoidCallback onOpenLesson;
  final bool featured;

  @override
  ConsumerState<_PlanItemTile> createState() => _PlanItemTileState();
}

class _PlanItemTileState extends ConsumerState<_PlanItemTile> {
  bool _updating = false;
  String? _errorMessage;

  Future<void> _onMenuSelection(
    BuildContext context,
    _PlanMenuAction action,
  ) async {
    if (_updating) return;
    final notifier = ref.read(studyPlannerProvider(widget.childId).notifier);
    setState(() {
      _updating = true;
      _errorMessage = null;
    });
    try {
      switch (action) {
        case _PlanMenuAction.markCompleted:
          await notifier.updatePlanItemStatus(
            itemId: widget.item.id,
            status: StudyPlanItemStatus.completed,
          );
          return;
        case _PlanMenuAction.markMissed:
          await notifier.updatePlanItemStatus(
            itemId: widget.item.id,
            status: StudyPlanItemStatus.missed,
          );
          return;
        case _PlanMenuAction.markSkipped:
          await notifier.updatePlanItemStatus(
            itemId: widget.item.id,
            status: StudyPlanItemStatus.skipped,
          );
          return;
        case _PlanMenuAction.markScheduled:
          await notifier.updatePlanItemStatus(
            itemId: widget.item.id,
            status: StudyPlanItemStatus.scheduled,
          );
          return;
        case _PlanMenuAction.reschedule:
          final picked = await showDatePicker(
            context: context,
            initialDate: widget.item.lessonDate,
            firstDate: LearningDate.today().subtract(const Duration(days: 365)),
            lastDate: LearningDate.today().add(const Duration(days: 365 * 2)),
          );
          if (picked != null && context.mounted) {
            await notifier.reschedulePlanItemDate(
              itemId: widget.item.id,
              newDate: picked,
            );
          }
          return;
      }
    } catch (error) {
      debugPrint('Could not update study plan item: $error');
      if (mounted) {
        setState(() {
          _errorMessage =
              'Could not update this lesson. The current plan is unchanged.';
        });
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final strings = widget.strings;
    final iconColor = _planStatusIconColor(context, item.status);
    final showTime =
        widget.featured && MediaQuery.textScalerOf(context).scale(1) <= 1.5;
    final detail =
        '${MaterialLocalizations.of(context).formatMediumDate(item.lessonDate)} · ${_StudyPlannerScreenState._parseTimeOfDay(item.sessionTime).format(context)} · ${item.sessionMinutes} min';
    return AppMaterialCard(
      onTap: _updating ? null : widget.onOpenLesson,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: showTime ? 72 : 44,
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (iconColor ?? AppColors.primary).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: showTime
                      ? Text(
                          _StudyPlannerScreenState._parseTimeOfDay(
                            item.sessionTime,
                          ).format(context),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.titleMedium(context),
                        )
                      : Icon(
                          _planStatusIcon(item.status),
                          color: iconColor ?? AppColors.primary,
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings
                            .text('takhtiWithNumber')
                            .replaceAll('{number}', '${item.takhtiNumber}'),
                        style: AppTextStyles.titleMedium(context),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(detail, style: AppTextStyles.bodySmall(context)),
                      const SizedBox(height: AppSpacing.xs),
                      _PlanStatusBadge(
                        label: item.status.localized(strings),
                        color: iconColor ?? AppColors.primary,
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _errorMessage!,
                          style: AppTextStyles.bodySmall(
                            context,
                          ).copyWith(color: AppColors.error),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<_PlanMenuAction>(
                  tooltip: strings.text('plannerRescheduleLesson'),
                  enabled: !_updating,
                  onSelected: (action) => _onMenuSelection(context, action),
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
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
            if (widget.featured) ...[
              const Divider(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _updating
                      ? null
                      : () => _onMenuSelection(
                          context,
                          _PlanMenuAction.reschedule,
                        ),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: Text(strings.text('plannerRescheduleLesson')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanStatusBadge extends StatelessWidget {
  const _PlanStatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium(context).copyWith(color: color),
        ),
      ),
    );
  }
}
