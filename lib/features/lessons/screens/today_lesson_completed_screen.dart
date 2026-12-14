import '../../../app/app_navigation.dart';
import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../models/focused_practice_launch.dart';
import '../widgets/milestone_confetti.dart';

class TodayLessonCompletedScreen extends StatelessWidget {
  const TodayLessonCompletedScreen({required this.launch, super.key});
  final TodayLessonCompletedLaunch launch;
  @override
  Widget build(BuildContext context) => MilestoneConfetti(
    celebration: launch.celebration,
    child: AppScreenScaffold(
      title: 'Lesson complete',
      showHeader: false,
      footer: AppButtonGroup(
        axis: Axis.vertical,
        children: [
          AppButton(
            onPressed: () => Navigator.of(context).pop(),
            iconData: Icons.replay,
            label: 'Practice again',
            variant: AppButtonVariant.outlined,
          ),
          AppButton(
            label: 'Back to learning',
            onPressed: () => AppNavigation.goTo(
              context,
              AppMainDestination.learn,
              childId: launch.lessonLaunch.childId,
            ),
            iconData: Icons.menu_book_rounded,
          ),
        ],
      ),
      children: [
        const SizedBox(height: 24),
        const Center(
          child: QariMascot(
            mood: QariMascotMood.celebration,
            width: 180,
            height: 180,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'MashaAllah, ${launch.childName}!',
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineMedium(context),
        ),
        const SizedBox(height: 24),
        AppCard(
          backgroundColor: AppColors.secondaryContainer,
          borderColor: Colors.transparent,
          child: Text(
            '${launch.completedScheduledItems} of ${launch.totalScheduledItems} items completed.'
            '${launch.skippedItems > 0 ? '\n${launch.skippedItems} skipped. Retry the red words when you are ready.' : ''}',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyLarge(context),
          ),
        ),
      ],
    ),
  );
}
