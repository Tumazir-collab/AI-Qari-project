import '../../../app/app_navigation.dart';
import '../widgets/practice_success_celebration_dialog.dart';
import 'package:flutter/material.dart';

import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../models/focused_practice_launch.dart';
import '../widgets/milestone_confetti.dart';

class TakhtiCompletionScreen extends StatelessWidget {
  const TakhtiCompletionScreen({required this.launch, super.key});

  final TakhtiCompletionLaunch launch;

  @override
  Widget build(BuildContext context) {
    return MilestoneConfetti(
      celebration: launch.celebration,
      child: AppScreenScaffold(
        title: 'MashaAllah!',
        showHeader: false,
        footer: AppButton(
          label: 'Back to learning',
          onPressed: () => _continueToStudyPlanner(context),
          iconData: Icons.arrow_forward_rounded,
          variant: AppButtonVariant.filled,
          fullWidth: true,
        ),
        children: [
          const Center(
            child: QariMascot(
              mood: QariMascotMood.celebration,
              width: 160,
              height: 160,
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            backgroundColor: AppColors.successContainer,
            borderColor: Colors.transparent,
            child: Column(
              children: [
                Text(
                  'Takhti completed',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineSmall(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'You completed ${launch.completedItems} of ${launch.totalItems} items',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          if (launch.newReward != null)
            EarnedStarsNotice(grant: launch.newReward!, animate: true),
          const SizedBox(height: AppSpacing.lg),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Practice again',
            onPressed: () => _returnToLesson(context),
            iconData: Icons.replay_rounded,
            variant: AppButtonVariant.outlined,
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  void _continueToStudyPlanner(BuildContext context) {
    AppNavigation.goTo(
      context,
      AppMainDestination.learn,
      childId: launch.lessonLaunch.childId,
    );
  }

  void _returnToLesson(BuildContext context) {
    Navigator.of(context).popUntil(
      (route) =>
          route.settings.name == AppRoutes.lessonContent || route.isFirst,
    );
  }
}
