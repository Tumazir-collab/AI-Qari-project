import '../../../core/localization/app_language.dart';
import '../models/study_plan_item.dart';

extension StudyPlanItemStatusLocalization on StudyPlanItemStatus {
  String localized(AppStrings strings) {
    return switch (this) {
      StudyPlanItemStatus.scheduled => strings.text('planStatusScheduled'),
      StudyPlanItemStatus.completed => strings.text('planStatusCompleted'),
      StudyPlanItemStatus.missed => strings.text('planStatusMissed'),
      StudyPlanItemStatus.rescheduled =>
        strings.text('planStatusRescheduled'),
      StudyPlanItemStatus.skipped => strings.text('planStatusSkipped'),
    };
  }
}
