import '../../../core/learning_date.dart';
import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../models/learner_rewards_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../view_models/family_view_models.dart';
import '../../../app/app_navigation.dart';
import '../../lessons/models/learner_curriculum.dart';
import '../../lessons/models/qaida_curriculum.dart';
import '../../lessons/view_models/lesson_view_models.dart'
    show learnerCurriculumServiceProvider;
import '../../lessons/widgets/evolving_courtyard.dart';

final achievementCourtyardProvider = FutureProvider.autoDispose
    .family<LearnerCurriculum, String>(
      (ref, childId) =>
          ref.read(learnerCurriculumServiceProvider).fetch(childId),
    );

class LearnerStarsScreen extends ConsumerStatefulWidget {
  const LearnerStarsScreen({required this.childId, super.key});
  final String childId;
  @override
  ConsumerState<LearnerStarsScreen> createState() => _LearnerStarsScreenState();
}

class _LearnerStarsScreenState extends ConsumerState<LearnerStarsScreen> {
  int _replay = 0;
  bool _wasActive = false, _hasEntered = false;

  bool get _active =>
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.isCurrentOf(context) ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = _active;
    if (active && !_wasActive) {
      if (_hasEntered) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _active) {
            ref.invalidate(achievementCourtyardProvider(widget.childId));
          }
        });
      }
      _hasEntered = true;
    }
    _wasActive = active;
  }

  @override
  Widget build(BuildContext context) {
    final childId = widget.childId;
    final family = ref.watch(familyDashboardProvider);
    final rewards = family.value?.summaryFor(childId).rewards;
    final courtyard = ref.watch(achievementCourtyardProvider(childId));
    ref.listen(familyDashboardProvider, (before, after) {
      if (after.hasValue &&
          !after.isLoading &&
          (before?.isLoading == true ||
              before?.value?.learningSummaries[childId] !=
                  after.value?.learningSummaries[childId])) {
        ref.invalidate(achievementCourtyardProvider(childId));
      }
    });
    final calendar = rewards == null
        ? const AsyncData<List<LearnerStudyDay>>([])
        : ref.watch(learnerRewardWeekProvider(childId));
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: () => setState(() => _replay++),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(learnerRewardWeekProvider(childId));
              ref.invalidate(achievementCourtyardProvider(childId));
              await ref.read(familyDashboardProvider.notifier).refresh();
              await ref.read(learnerRewardWeekProvider(childId).future);
              await ref.read(achievementCourtyardProvider(childId).future);
            },
            child: ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              key: PageStorageKey('stars-$childId'),
              padding: const EdgeInsets.all(24),
              children: [
                Semantics(
                  header: true,
                  child: Align(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Achievements',
                        key: const ValueKey('achievements-page-title'),
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.titleLarge(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Your courtyard',
                  style: AppTextStyles.titleMedium(context),
                ),
                const SizedBox(height: 8),
                if (courtyard.isLoading && !courtyard.hasValue)
                  const AppPageLoading(message: 'Preparing your courtyard...'),
                if (courtyard.hasError)
                  AppInlineError(
                    message:
                        'Your courtyard could not be loaded. Your saved progress has not changed.',
                    onRetry: () =>
                        ref.invalidate(achievementCourtyardProvider(childId)),
                  ),
                if (courtyard.value != null)
                  EvolvingCourtyard(
                    key: ValueKey('courtyard-$childId'),
                    curriculum: courtyard.value!,
                    expanded: true,
                  ),
                if (courtyard.value != null) ...[
                  const SizedBox(height: 16),
                  _CourtyardGoal(
                    curriculum: courtyard.value!,
                    onShowMilestones: rewards == null
                        ? null
                        : () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              showDragHandle: true,
                              builder: (context) => FractionallySizedBox(
                                heightFactor: .8,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(24),
                                  child: LearnerMilestones(summary: rewards),
                                ),
                              ),
                            );
                          },
                  ),
                ],
                const SizedBox(height: 20),
                Text('My streak', style: AppTextStyles.titleMedium(context)),
                const SizedBox(height: 8),
                if (family.isLoading && rewards == null)
                  const AppPageLoading(
                    message: 'Preparing your achievements...',
                  )
                else if (rewards == null)
                  AppInlineError(
                    message: 'Your achievements could not be loaded.',
                    onRetry: () =>
                        ref.read(familyDashboardProvider.notifier).refresh(),
                  )
                else ...[
                  LearnerStreakContent(
                    summary: rewards,
                    replayKey: _replay,
                    week: calendar.value,
                    calendarLoading: calendar.isLoading && !calendar.hasValue,
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: rewards.hasActiveRoutine
                        ? 'Keep the streak going!'
                        : 'Start learning',
                    fullWidth: true,
                    onPressed: () => AppNavigation.goTo(
                      context,
                      AppMainDestination.learn,
                      childId: childId,
                    ),
                  ),
                  const SizedBox(height: 20),
                  LearnerMilestones(summary: rewards),
                  const SizedBox(height: 24),
                  ExpansionTile(
                    // Give expansion its own key to avoid reading the list's scroll offset.
                    key: PageStorageKey('streak-explanation-$childId'),
                    tilePadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('How your streak works'),
                    children: const [
                      Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Practise on each planned study day to grow your streak. '
                          'A planned day without a practice check resets it after midnight. '
                          'Days not in your routine are rest days and do not count. '
                          'Your earned stars and milestones stay yours.',
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CourtyardGoal extends StatelessWidget {
  const _CourtyardGoal({
    required this.curriculum,
    required this.onShowMilestones,
  });
  final LearnerCurriculum curriculum;
  final VoidCallback? onShowMilestones;

  @override
  Widget build(BuildContext context) {
    final growth = CourtyardGrowth.fromCurriculum(curriculum);
    final remaining =
        curriculum.takhtis
            .where(
              (stage) =>
                  stage.number >= 1 &&
                  stage.number <= maxCatalogTakhti &&
                  !stage.mastered,
            )
            .toList()
          ..sort((a, b) => a.number.compareTo(b.number));
    final next =
        remaining
            .where((stage) => stage.number == curriculum.currentTakhti)
            .firstOrNull ??
        remaining.firstOrNull;
    final firstWord = growth.words == 0 && growth.takhtis == 0;
    return AppCard(
      key: const ValueKey('courtyard-next-goal'),
      backgroundColor: AppColors.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                next == null
                    ? Icons.auto_awesome_rounded
                    : Icons.local_florist_rounded,
                color: AppColors.secondaryDark,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstWord
                          ? 'Your first seedling'
                          : next == null
                          ? growth.takhtis == maxCatalogTakhti
                                ? 'Your courtyard is complete'
                                : 'Your saved progress'
                          : 'Your next flower',
                      style: AppTextStyles.bodySmall(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      firstWord
                          ? 'Master your first word'
                          : next == null
                          ? '${growth.takhtis} Takhtis mastered'
                          : 'Master Takhti ${next.number}',
                      style: AppTextStyles.titleMedium(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (next != null && next.totalItems > 0 && !firstWord) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: (next.masteredItems / next.totalItems).clamp(0.0, 1.0),
              backgroundColor: AppColors.borderLight,
              borderRadius: BorderRadius.circular(8),
              minHeight: 6,
              semanticsLabel:
                  'Takhti ${next.number}: ${next.masteredItems.clamp(0, next.totalItems)} of ${next.totalItems} words mastered',
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onShowMilestones,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('See milestones'),
            ),
          ),
        ],
      ),
    );
  }
}

class LearnerMilestones extends StatelessWidget {
  const LearnerMilestones({required this.summary, super.key});
  final LearnerRewardsSummary summary;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Your milestones', style: AppTextStyles.titleLarge(context)),
      const SizedBox(height: 8),
      const Text('See what you have earned and what comes next.'),
      const SizedBox(height: 16),
      _MilestoneTile(
        title: 'First Step',
        earned: summary.firstStep,
        icon: Icons.star_rounded,
        detail: summary.firstStep
            ? 'Your first practice check is complete.'
            : 'Complete your first practice check.',
      ),
      _MilestoneTile(
        title: 'Consistent Learner',
        earned: summary.consistentLearner,
        icon: Icons.event_available_rounded,
        detail: summary.consistentLearner
            ? 'Five planned study days in a row.'
            : 'Reach a 5-study-day streak. Best so far: ${summary.bestStreak.clamp(0, 5)} of 5.',
      ),
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Takhti mastery', style: AppTextStyles.titleMedium(context)),
              const SizedBox(height: 6),
              Text(
                '${summary.masteredTakhtis.length} of $maxCatalogTakhti mastered. Earn a badge for each Takhti you master.',
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, bounds) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final columns = (bounds.maxWidth / (96 * scale))
                      .floor()
                      .clamp(1, 5);
                  final width =
                      (bounds.maxWidth - 10 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var number = 1; number <= maxCatalogTakhti; number++)
                        SizedBox(
                          width: width,
                          child: _TakhtiMasteryBadge(
                            number: number,
                            earned: summary.masteredTakhtis.contains(number),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _TakhtiMasteryBadge extends StatelessWidget {
  const _TakhtiMasteryBadge({required this.number, required this.earned});
  final int number;
  final bool earned;

  @override
  Widget build(BuildContext context) => Material(
    color: earned ? AppColors.secondaryContainer : AppColors.appBackground,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: ValueKey('takhti-mastery-$number'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showMilestone(
        context,
        title: 'Takhti $number',
        detail: earned
            ? 'Earned by mastering Takhti $number. This badge stays yours.'
            : 'Master Takhti $number to earn this badge.',
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Icon(
              earned
                  ? Icons.workspace_premium_rounded
                  : Icons.lock_outline_rounded,
              size: 38,
              color: earned ? AppColors.secondaryDark : AppColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text('Takhti $number', style: AppTextStyles.titleSmall(context)),
            const SizedBox(height: 2),
            Text(
              earned ? 'Earned' : 'Not yet',
              style: AppTextStyles.bodySmall(context),
            ),
          ],
        ),
      ),
    ),
  );
}

void _showMilestone(
  BuildContext context, {
  required String title,
  required String detail,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(detail),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  ),
);

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({
    required this.title,
    required this.detail,
    required this.earned,
    required this.icon,
  });
  final String title, detail;
  final bool earned;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: earned ? AppColors.secondaryContainer : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        onTap: () => _showMilestone(
          context,
          title: title,
          detail: '${earned ? 'Earned' : 'Next goal'} · $detail',
        ),
        contentPadding: const EdgeInsets.all(16),
        leading: Icon(
          icon,
          color: earned ? AppColors.secondaryDark : AppColors.textMuted,
          size: 28,
        ),
        title: Text(title, style: AppTextStyles.titleMedium(context)),
        subtitle: Text('${earned ? 'Earned' : 'Next goal'} · $detail'),
      ),
    ),
  );
}

class LearnerStreakContent extends StatelessWidget {
  const LearnerStreakContent({
    required this.summary,
    this.week,
    this.calendarLoading = false,
    this.replayKey,
    super.key,
  });
  final LearnerRewardsSummary summary;
  final List<LearnerStudyDay>? week;
  final bool calendarLoading;
  final Object? replayKey;
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final weekDays = week ?? summary.week;
    final title = Text(
      summary.hasActiveRoutine
          ? '${summary.currentStreak}-day streak'
          : 'Your streak starts here',
      textAlign: TextAlign.start,
      style: AppTextStyles.titleLarge(
        context,
      ).copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          key: const ValueKey('mascot-streak-banner'),
          backgroundColor: AppColors.primaryContainer,
          child: LayoutBuilder(
            builder: (context, bounds) {
              final mascotSize = (bounds.maxWidth * .30).clamp(72.0, 104.0);
              final mascot = QariMascot(
                key: const ValueKey('streak-mascot'),
                mood: summary.todayStatus == 'practiced'
                    ? QariMascotMood.celebration
                    : summary.currentStreak > 0
                    ? QariMascotMood.happy
                    : QariMascotMood.encouraging,
                replayKey: replayKey,
                replayOnReturn: true,
                width: mascotSize,
                height: mascotSize,
              );
              return scale > 1.6 && bounds.maxWidth < 220
                  ? Column(
                      children: [title, const SizedBox(height: 12), mascot],
                    )
                  : Row(
                      children: [
                        Expanded(child: title),
                        const SizedBox(width: 12),
                        mascot,
                      ],
                    );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Planned study days · Best: ${summary.bestStreak}',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium(context),
        ),
        const SizedBox(height: 12),
        if (calendarLoading)
          Semantics(
            label: 'Loading weekly activity',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 76,
                child: Row(
                  children: [
                    for (var day = 0; day < 7; day++)
                      Expanded(
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          )
        else if (weekDays.isEmpty)
          const Text(
            'Weekly activity is unavailable. Pull down to refresh.',
            textAlign: TextAlign.center,
          )
        else
          LayoutBuilder(
            builder: (context, bounds) {
              final days = [for (final day in weekDays) _StudyDay(day: day)];
              return scale > 1.3
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: days,
                    )
                  : Row(
                      children: [for (final day in days) Expanded(child: day)],
                    );
            },
          ),
        const SizedBox(height: 12),
        Text(
          summary.todayLabel,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium(context),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.star_rounded,
              color: AppColors.secondaryDark,
              size: 30,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${summary.totalStars} stars',
                style: AppTextStyles.titleLarge(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StudyDay extends StatelessWidget {
  const _StudyDay({required this.day});
  final LearnerStudyDay day;
  @override
  Widget build(BuildContext context) {
    final done = day.status == 'practiced';
    final today = LearningDate.today();
    final current = DateUtils.isSameDay(day.date, today);
    final label = const [
      'M',
      'T',
      'W',
      'T',
      'F',
      'S',
      'S',
    ][day.date.weekday - 1];
    final icon = switch (day.status) {
      'practiced' => Icons.star_rounded,
      'pending' => Icons.schedule_rounded,
      'future' => Icons.lock_outline_rounded,
      'missed' => Icons.remove_rounded,
      _ => Icons.bedtime_outlined,
    };
    final message =
        '${MaterialLocalizations.of(context).formatFullDate(day.date)}: ${day.status.replaceAll('_', ' ')}';
    void showStatus() {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
    }

    return Semantics(
      label: message,
      button: true,
      onTap: showStatus,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('study-day-${day.date.toIso8601String()}'),
        onTap: showStatus,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: current
              ? BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.primary),
                )
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: AppTextStyles.titleSmall(context)),
              const SizedBox(height: 8),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? AppColors.primary : AppColors.primaryContainer,
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: done
                      ? AppColors.secondaryContainer
                      : AppColors.textBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LearnerRewardsCard extends StatelessWidget {
  const LearnerRewardsCard({
    required this.summary,
    this.compact = false,
    this.onTap,
    super.key,
  });
  final LearnerRewardsSummary? summary;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rewards = summary;
    if (rewards == null) {
      return Text(
        'Rewards are unavailable. Refresh to try again.',
        style: AppTextStyles.bodySmall(context),
      );
    }
    if (compact) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const Icon(
                Icons.star_rounded,
                color: AppColors.secondaryDark,
                size: 22,
              ),
              const SizedBox(width: 6),
              Text(
                '${rewards.totalStars} stars',
                style: AppTextStyles.labelMedium(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  rewards.streakLabel,
                  style: AppTextStyles.bodySmall(context),
                ),
              ),
              if (onTap != null) const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your rewards', style: AppTextStyles.titleLarge(context)),
          const SizedBox(height: 8),
          Text(
            '${rewards.totalStars} stars · ${rewards.streakLabel}',
            style: AppTextStyles.titleMedium(context),
          ),
          Text('Best streak: ${rewards.bestStreak} study days'),
          const SizedBox(height: 8),
          Text(rewards.todayLabel),
          Text(
            rewards.todayEffortEarned
                ? 'Today’s effort star: earned'
                : 'First assessed attempt today: +1 star',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (rewards.firstStep)
                const _RewardBadge(
                  icon: Icons.star_outline,
                  label: 'First Step',
                ),
              if (rewards.consistentLearner)
                const _RewardBadge(
                  icon: Icons.event_available,
                  label: 'Consistent Learner',
                ),
              for (final takhti in rewards.masteredTakhtis)
                _RewardBadge(label: 'Takhti $takhti mastered'),
            ],
          ),
          if (!rewards.firstStep && rewards.masteredTakhtis.isEmpty)
            const Text('Earn a star to unlock First Step.'),
          const Text(
            'Stars stay yours. Days off keep your streak.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// A wrapping badge accommodates large text.
class _RewardBadge extends StatelessWidget {
  const _RewardBadge({required this.label, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.borderDefault),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: AppTextStyles.bodySmall(context),
            ),
          ),
        ],
      ),
    ),
  );
}
