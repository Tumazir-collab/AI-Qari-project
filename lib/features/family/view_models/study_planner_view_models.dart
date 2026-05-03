import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/child_profile.dart';
import '../models/study_plan_item.dart';
import '../models/study_planner_state.dart';
import '../models/study_routine.dart';
import '../services/study_planner_service.dart';

final studyPlannerServiceProvider = Provider<StudyPlannerService>((ref) {
  return StudyPlannerService();
});

final studyPlannerProvider =
    AsyncNotifierProvider.family<
      StudyPlannerViewModel,
      StudyPlannerState,
      String
    >(StudyPlannerViewModel.new);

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
    state = const AsyncLoading();
    state = await AsyncValue.guard(() {
      final startTakhti = current?.child.currentTakhti ?? 1;
      return ref.read(studyPlannerServiceProvider).saveRoutineAndGeneratePlan(
            input: input,
            startTakhti: startTakhti,
            learningPace: pace,
          );
    });
  }

  Future<void> updatePlanItemStatus({
    required String itemId,
    required StudyPlanItemStatus status,
  }) async {
    await ref.read(studyPlannerServiceProvider).updatePlanItemStatus(
          childId: childId,
          itemId: itemId,
          status: status,
        );
    await refresh();
  }

  Future<void> reschedulePlanItemDate({
    required String itemId,
    required DateTime newDate,
  }) async {
    await ref.read(studyPlannerServiceProvider).reschedulePlanItemDate(
          childId: childId,
          itemId: itemId,
          newDate: newDate,
        );
    await refresh();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }
}
