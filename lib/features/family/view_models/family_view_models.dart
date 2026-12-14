import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_language.dart';
import '../models/child_profile.dart';
import '../models/family_dashboard_state.dart';
import '../models/family_settings.dart';
import '../models/learner_rewards_summary.dart';
import '../services/family_service.dart';
import '../services/study_reminder_service.dart';

final familyServiceProvider = Provider<FamilyService>((ref) {
  return FamilyService();
});

final learnerRewardWeekProvider = FutureProvider.autoDispose
    .family<List<LearnerStudyDay>, String>(
      (ref, childId) =>
          ref.read(familyServiceProvider).fetchRewardWeek(childId),
    );

final selectedLearnerProvider = NotifierProvider<SelectedLearner, String?>(
  SelectedLearner.new,
);

class SelectedLearner extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

final familyDashboardProvider =
    AsyncNotifierProvider.autoDispose<
      FamilyDashboardViewModel,
      FamilyDashboardState
    >(FamilyDashboardViewModel.new);

final appStringsProvider = Provider<AppStrings>((ref) {
  return const AppStrings();
});

class FamilyDashboardViewModel extends AsyncNotifier<FamilyDashboardState> {
  final Map<String, int> _summaryRequests = {};
  @override
  Future<FamilyDashboardState> build() async {
    final service = ref.read(familyServiceProvider);
    final (settings, children) = await (
      service.fetchOrCreateSettings(),
      service.fetchChildren(),
    ).wait;
    final learningSummaries = await service.fetchLearningSummaries(children);
    unawaited(StudyReminderService.shared.syncQuietly());
    final selectedId = ref.mounted ? ref.read(selectedLearnerProvider) : null;
    return FamilyDashboardState(
      settings: settings,
      parentName: service.parentName,
      children: children,
      learningSummaries: learningSummaries,
      selectedChildId: children.any((c) => c.id == selectedId)
          ? selectedId
          : children.isEmpty
          ? null
          : children.first.id,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> refreshLearnerSummary(String childId) async {
    final child = state.value?.children
        .where((c) => c.id == childId)
        .firstOrNull;
    if (child == null) return;
    final request = (_summaryRequests[childId] ?? 0) + 1;
    _summaryRequests[childId] = request;
    final summaries = await ref
        .read(familyServiceProvider)
        .fetchLearningSummaries([child]);
    if (!ref.mounted || _summaryRequests[childId] != request) return;
    final current = state.value;
    if (current == null || !current.children.any((c) => c.id == childId)) {
      return;
    }
    state = AsyncData(
      current.copyWith(
        learningSummaries: {...current.learningSummaries, ...summaries},
      ),
    );
    ref.invalidate(learnerRewardWeekProvider(childId));
    unawaited(StudyReminderService.shared.syncQuietly());
  }

  void selectChild(String childId) {
    final current = state.value;
    if (current != null &&
        !current.children.any((child) => child.id == childId)) {
      return;
    }
    ref.read(selectedLearnerProvider.notifier).select(childId);
    if (current == null) return;
    state = AsyncData(current.copyWith(selectedChildId: childId));
  }

  Future<void> addChild(ChildProfileInput input) async {
    final child = await ref.read(familyServiceProvider).addChild(input);
    if (!ref.mounted) return;
    final current = state.value;
    ref.read(selectedLearnerProvider.notifier).select(child.id);
    final children = [...?current?.children, child];
    state = AsyncData(
      FamilyDashboardState(
        settings:
            current?.settings ??
            FamilySettings.defaults(
              ref.read(familyServiceProvider).currentParentId,
            ),
        parentName: current?.parentName,
        children: children,
        learningSummaries: current?.learningSummaries ?? const {},
        selectedChildId: child.id,
      ),
    );
  }

  Future<void> updateChild({
    required String childId,
    required ChildProfileInput input,
  }) async {
    final child = await ref
        .read(familyServiceProvider)
        .updateChild(childId: childId, input: input);
    if (!ref.mounted) return;
    final current = state.value;
    ref.read(selectedLearnerProvider.notifier).select(childId);
    final children = [
      for (final existing in current?.children ?? <ChildProfile>[])
        if (existing.id == childId) child else existing,
    ];
    state = AsyncData(
      FamilyDashboardState(
        settings:
            current?.settings ??
            FamilySettings.defaults(
              ref.read(familyServiceProvider).currentParentId,
            ),
        parentName: current?.parentName,
        children: children,
        learningSummaries: current?.learningSummaries ?? const {},
        selectedChildId: childId,
      ),
    );
  }

  Future<void> saveSettings(FamilySettings settings) async {
    final saved = await ref.read(familyServiceProvider).saveSettings(settings);
    if (!ref.mounted) return;
    final current = state.value;
    state = AsyncData(
      FamilyDashboardState(
        settings: saved,
        parentName: current?.parentName,
        children: current?.children ?? const [],
        learningSummaries: current?.learningSummaries ?? const {},
        selectedChildId: current?.selectedChildId,
      ),
    );
  }

  Future<void> updateParentName(String name) async {
    final saved = await ref.read(familyServiceProvider).updateParentName(name);
    if (!ref.mounted) return;
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(parentName: saved));
    } else {
      ref.invalidateSelf();
    }
  }

  Future<void> deleteChild({required String childId}) async {
    await ref.read(familyServiceProvider).deleteChild(childId: childId);
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    final children = current.children.where((c) => c.id != childId).toList();
    final selected = current.selectedChildId == childId
        ? children.firstOrNull?.id
        : current.selectedChildId;
    ref.read(selectedLearnerProvider.notifier).select(selected);
    state = AsyncData(
      FamilyDashboardState(
        settings: current.settings,
        parentName: current.parentName,
        children: children,
        selectedChildId: selected,
        learningSummaries: {...current.learningSummaries}..remove(childId),
      ),
    );
  }
}
