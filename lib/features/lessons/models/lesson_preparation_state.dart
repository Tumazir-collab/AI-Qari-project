import 'child_checklist_item.dart';
import 'lesson_launch.dart';
import 'qaida_lesson_item.dart';
import 'qaida_takhti.dart';
import 'study_session_checklist.dart';

class LessonPreparationState {
  const LessonPreparationState({
    required this.launch,
    required this.takhti,
    required this.lessonItems,
    required this.checklistItems,
    this.sessionChecklist,
  });

  final LessonLaunch launch;
  final QaidaTakhti takhti;
  final List<QaidaLessonItem> lessonItems;
  final List<ChildChecklistItem> checklistItems;
  final StudySessionChecklist? sessionChecklist;

  bool get hasLessonContent => lessonItems.isNotEmpty;

  int get completedChecklistCount {
    return sessionChecklist?.checkedItemIds.length ?? 0;
  }

  LessonPreparationState copyWith({
    List<ChildChecklistItem>? checklistItems,
    StudySessionChecklist? sessionChecklist,
  }) {
    return LessonPreparationState(
      launch: launch,
      takhti: takhti,
      lessonItems: lessonItems,
      checklistItems: checklistItems ?? this.checklistItems,
      sessionChecklist: sessionChecklist ?? this.sessionChecklist,
    );
  }
}
