import '../widgets/model_comparison_cards.dart';
import '../widgets/makharij_guidance.dart';
import '../../auth/view_models/auth_view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/index.dart';
import '../models/lesson_assessment_detail.dart';
import '../models/lesson_assessment_launch.dart';
import '../view_models/lesson_view_models.dart';

class Module6AssessmentScreen extends ConsumerWidget {
  const Module6AssessmentScreen({required this.launch, super.key});

  final LessonAssessmentLaunch launch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(lessonAssessmentDetailProvider(launch));

    return detail.when(
      loading: () => const Scaffold(body: AppCenteredLoading()),
      error: (error, _) => Scaffold(
        body: appSafeErrorState(
          error: error,
          debugContext: 'pronunciation-report',
          message:
              'We could not load this pronunciation report. Please try again.',
          onRetry: () => ref
              .read(lessonAssessmentDetailProvider(launch).notifier)
              .refresh(),
        ),
      ),
      data: (state) => _AssessmentContent(
        detail: state,
        masteryThreshold: launch.masteryThreshold,
        showComparison: ref.watch(isDeveloperAccountProvider),
      ),
    );
  }
}

class _AssessmentContent extends StatelessWidget {
  const _AssessmentContent({
    required this.detail,
    required this.masteryThreshold,
    required this.showComparison,
  });

  final LessonAssessmentDetail detail;
  final int masteryThreshold;
  final bool showComparison;

  @override
  Widget build(BuildContext context) {
    final result = detail.result;
    if (result.isDemo) {
      return AppScreenScaffold(
        title: 'Demo feedback',
        subtitle: 'Not assessed',
        children: [
          Text(result.feedback),
          const Text(
            'Demo activity is saved in history and does not count toward mastery or real score trends.',
          ),
        ],
      );
    }
    final showSummary =
        !result.isModel ||
        (showComparison && !result.isReviewed && !result.isReferenceAccepted);
    return AppScreenScaffold(
      title: 'Pronunciation feedback',
      subtitle: showComparison ? result.providerLabel : 'Sound match',
      children: [
        if (showSummary)
          Text(
            result.primaryScoreLabel,
            style: AppTextStyles.headlineSmall(context),
          ),
        const SizedBox(height: 12),
        if (showSummary) Text(result.feedback),
        MakharijGuidance(result: result),
        const SizedBox(height: 20),
        if (result.isModel)
          ModelComparisonCards.saved(
            assessment: result,
            showComparison: showComparison,
          ),
      ],
    );
  }
}
