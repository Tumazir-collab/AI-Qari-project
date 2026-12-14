import 'learner_rewards_summary.dart';
import 'child_profile.dart';
import 'family_settings.dart';
import 'study_plan_item.dart';
import '../../lessons/models/pronunciation_result.dart';

class ChildPronunciationSummary {
  const ChildPronunciationSummary({
    required this.attemptCount,
    required this.passedCount,
    required this.retryCount,
    this.latestResult,
  });

  final int attemptCount;
  final int passedCount;
  final int retryCount;
  final PronunciationResult? latestResult;

  static const empty = ChildPronunciationSummary(
    attemptCount: 0,
    passedCount: 0,
    retryCount: 0,
  );
}

class ChildLearningSummary {
  const ChildLearningSummary({
    required this.childId,
    required this.scheduledCount,
    required this.completedCount,
    required this.missedCount,
    this.pronunciation = ChildPronunciationSummary.empty,
    this.rewards,
    this.nextPlanItem,
    this.curriculumCompleted = false,
  });

  final String childId;
  final int scheduledCount;
  final int completedCount;
  final int missedCount;
  final ChildPronunciationSummary pronunciation;
  final LearnerRewardsSummary? rewards;
  final StudyPlanItem? nextPlanItem;
  final bool curriculumCompleted;

  static const empty = ChildLearningSummary(
    childId: '',
    scheduledCount: 0,
    completedCount: 0,
    missedCount: 0,
  );
}

class FamilyDashboardState {
  const FamilyDashboardState({
    required this.settings,
    this.parentName,
    required this.children,
    this.learningSummaries = const {},
    this.selectedChildId,
  });

  final FamilySettings settings;
  final String? parentName;
  final List<ChildProfile> children;
  final Map<String, ChildLearningSummary> learningSummaries;
  final String? selectedChildId;

  ChildProfile? get selectedChild {
    for (final child in children) {
      if (child.id == selectedChildId) {
        return child;
      }
    }
    return children.isEmpty ? null : children.first;
  }

  ChildLearningSummary summaryFor(String childId) {
    return learningSummaries[childId] ??
        ChildLearningSummary.empty.copyWithChild(childId);
  }

  FamilyDashboardState copyWith({
    FamilySettings? settings,
    String? parentName,
    List<ChildProfile>? children,
    Map<String, ChildLearningSummary>? learningSummaries,
    String? selectedChildId,
  }) {
    return FamilyDashboardState(
      settings: settings ?? this.settings,
      parentName: parentName ?? this.parentName,
      children: children ?? this.children,
      learningSummaries: learningSummaries ?? this.learningSummaries,
      selectedChildId: selectedChildId ?? this.selectedChildId,
    );
  }
}

extension on ChildLearningSummary {
  ChildLearningSummary copyWithChild(String childId) {
    return ChildLearningSummary(
      childId: childId,
      scheduledCount: scheduledCount,
      completedCount: completedCount,
      missedCount: missedCount,
      pronunciation: pronunciation,
      nextPlanItem: nextPlanItem,
    );
  }
}
