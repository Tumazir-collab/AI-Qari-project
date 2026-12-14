import '../../family/models/study_plan_item.dart';

class LessonLaunch {
  const LessonLaunch({
    required this.childId,
    required this.studyPlanItemId,
    required this.takhtiNumber,
    required this.lessonDate,
    required this.status,
    this.sessionMinutes = 30,
  });

  final String childId;
  final String studyPlanItemId;
  final int takhtiNumber;
  final DateTime lessonDate;
  final StudyPlanItemStatus status;
  final int sessionMinutes;

  factory LessonLaunch.fromPlanItem(StudyPlanItem item) {
    return LessonLaunch(
      childId: item.childId,
      studyPlanItemId: item.id,
      takhtiNumber: item.takhtiNumber,
      lessonDate: item.lessonDate,
      status: item.status,
      sessionMinutes: item.sessionMinutes,
    );
  }

  bool get isLocked {
    return status == StudyPlanItemStatus.missed ||
        status == StudyPlanItemStatus.skipped;
  }

  @override
  bool operator ==(Object other) {
    return other is LessonLaunch &&
        other.childId == childId &&
        other.studyPlanItemId == studyPlanItemId &&
        other.takhtiNumber == takhtiNumber &&
        other.lessonDate == lessonDate &&
        other.status == status &&
        other.sessionMinutes == sessionMinutes;
  }

  @override
  int get hashCode {
    return Object.hash(
      childId,
      studyPlanItemId,
      takhtiNumber,
      lessonDate,
      status,
      sessionMinutes,
    );
  }
}
