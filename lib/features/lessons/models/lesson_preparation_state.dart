import '../../family/models/child_profile.dart';
import 'child_checklist_item.dart';
import 'lesson_launch.dart';
import 'lesson_session.dart';
import 'qaida_lesson_item.dart';
import 'qaida_takhti.dart';
import 'study_session_checklist.dart';

class LessonPreparationState {
  const LessonPreparationState({
    required this.launch,
    required this.child,
    required this.takhti,
    required this.lessonItems,
    required this.checklistItems,
    required this.maxAttempts,
    this.sessionChecklist,
    this.lessonSession,
  });

  final LessonLaunch launch;
  final ChildProfile child;
  final QaidaTakhti takhti;
  final List<QaidaLessonItem> lessonItems;
  final List<ChildChecklistItem> checklistItems;
  final int maxAttempts;
  final StudySessionChecklist? sessionChecklist;
  final LessonSession? lessonSession;

  int get requiredChecklistCount {
    return checklistItems.length;
  }

  int get completedChecklistCount {
    final checkedIds = sessionChecklist?.checkedItemIds.toSet() ?? const {};
    return checklistItems.where((item) => checkedIds.contains(item.id)).length;
  }

  bool get isChecklistComplete {
    return requiredChecklistCount > 0 &&
        completedChecklistCount == requiredChecklistCount;
  }

  LessonPreparationState copyWith({
    ChildProfile? child,
    List<ChildChecklistItem>? checklistItems,
    StudySessionChecklist? sessionChecklist,
    LessonSession? lessonSession,
  }) {
    return LessonPreparationState(
      launch: launch,
      child: child ?? this.child,
      takhti: takhti,
      lessonItems: lessonItems,
      checklistItems: checklistItems ?? this.checklistItems,
      maxAttempts: maxAttempts,
      sessionChecklist: sessionChecklist ?? this.sessionChecklist,
      lessonSession: lessonSession ?? this.lessonSession,
    );
  }
}
