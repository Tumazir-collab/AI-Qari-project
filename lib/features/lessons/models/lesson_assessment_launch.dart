import 'lesson_assessment_detail.dart';

class LessonAssessmentLaunch {
  const LessonAssessmentLaunch.forResult({
    required this.resultId,
    required this.childId,
    required this.masteryThreshold,
  }) : fetchLatestForChild = false,
       previewDetail = null;

  const LessonAssessmentLaunch.latestForChild({
    required this.childId,
    required this.masteryThreshold,
  }) : resultId = null,
       fetchLatestForChild = true,
       previewDetail = null;

  const LessonAssessmentLaunch.preview({
    required this.childId,
    required this.masteryThreshold,
    required this.previewDetail,
  }) : resultId = null,
       fetchLatestForChild = false;

  final String? resultId;
  final String childId;
  final int masteryThreshold;
  final bool fetchLatestForChild;
  final LessonAssessmentDetail? previewDetail;
}
