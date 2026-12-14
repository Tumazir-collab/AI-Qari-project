import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/child_profile.dart';
import '../models/study_plan_item.dart';
import '../models/study_planner_state.dart';
import '../models/study_routine.dart';
import '../services/study_planner_service.dart';
import 'family_view_models.dart';

final studyPlannerServiceProvider = Provider<StudyPlannerService>((ref) {
  return StudyPlannerService();
});

final studyPlannerProvider = AsyncNotifierProvider.autoDispose
    .family<StudyPlannerViewModel, StudyPlannerState, String>(
      StudyPlannerViewModel.new,
    );

class StudyPlannerViewModel extends AsyncNotifier<StudyPlannerState> {
  StudyPlannerViewModel(this.childId);

  final String childId;

  @override
  Future<StudyPlannerState> build() async {
    return ref.read(studyPlannerServiceProvider).fetchPlanner(childId);
  }

  Future<StudyRoutineInput> defaultRoutineInput() {
    return ref.read(studyPlannerServiceProvider).defaultRoutineInput(childId);
  }

  Future<void> saveRoutineAndGeneratePlan(StudyRoutineInput input) async {
    final current = state.value;
    final pace = current?.child.learningPace ?? LearningPace.standard;
    final startTakhti = current?.child.currentTakhti ?? 1;
    final updated = await ref
        .read(studyPlannerServiceProvider)
        .saveRoutineAndGeneratePlan(
          input: input,
          startTakhti: startTakhti,
          learningPace: pace,
        );
    if (!ref.mounted) return;
    state = AsyncData(updated);
    ref.invalidate(familyDashboardProvider);
  }

  Future<void> updatePlanItemStatus({
    required String itemId,
    required StudyPlanItemStatus status,
  }) async {
    await ref
        .read(studyPlannerServiceProvider)
        .updatePlanItemStatus(childId: childId, itemId: itemId, status: status);
    if (!ref.mounted) return;
    final updated = await ref
        .read(studyPlannerServiceProvider)
        .fetchPlanner(childId);
    if (!ref.mounted) return;
    state = AsyncData(updated);
    ref.invalidate(familyDashboardProvider);
  }

  Future<void> reschedulePlanItemDate({
    required String itemId,
    required DateTime newDate,
  }) async {
    await ref
        .read(studyPlannerServiceProvider)
        .reschedulePlanItemDate(
          childId: childId,
          itemId: itemId,
          newDate: newDate,
        );
    if (!ref.mounted) return;
    final updated = await ref
        .read(studyPlannerServiceProvider)
        .fetchPlanner(childId);
    if (!ref.mounted) return;
    state = AsyncData(updated);
    ref.invalidate(familyDashboardProvider);
  }

  Future<void> refresh() async {
    final updated = await build();
    if (!ref.mounted) return;
    state = AsyncData(updated);
  }
}
