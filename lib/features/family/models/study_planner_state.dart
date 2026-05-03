import 'child_profile.dart';
import 'study_plan_item.dart';
import 'study_routine.dart';

class StudyPlannerState {
  const StudyPlannerState({
    required this.child,
    required this.routine,
    required this.planItems,
  });

  final ChildProfile child;
  final StudyRoutine? routine;
  final List<StudyPlanItem> planItems;

  bool get hasGeneratedPlan => planItems.isNotEmpty;

  int get scheduledCount {
    return planItems
        .where((item) => item.status == StudyPlanItemStatus.scheduled)
        .length;
  }

  int get completedCount {
    return planItems
        .where((item) => item.status == StudyPlanItemStatus.completed)
        .length;
  }
}
