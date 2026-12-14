enum RecitationAttemptStatus {
  pending('pending'),
  uploaded('uploaded'),
  submitted('submitted'),
  assessed('assessed'),
  failed('failed');

  const RecitationAttemptStatus(this.value);

  final String value;

  static RecitationAttemptStatus fromValue(String? value) {
    return RecitationAttemptStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => RecitationAttemptStatus.pending,
    );
  }
}

class RecitationAttempt {
  RecitationAttempt({
    required this.id,
    required this.parentId,
    required this.childId,
    required this.studyPlanItemId,
    required this.lessonItemId,
    required this.expectedText,
    required this.storagePath,
    required this.status,
  });

  factory RecitationAttempt.fromJson(Map<String, dynamic> json) {
    return RecitationAttempt(
      id: json['id'] as String,
      parentId: json['parent_id'] as String,
      childId: json['child_id'] as String,
      studyPlanItemId: json['study_plan_item_id'] as String,
      lessonItemId: json['lesson_item_id'] as String,
      expectedText: json['expected_text'] as String? ?? '',
      storagePath: json['storage_path'] as String? ?? '',
      status: RecitationAttemptStatus.fromValue(json['status'] as String?),
    );
  }

  final String id;
  final String parentId;
  final String childId;
  final String studyPlanItemId;
  final String lessonItemId;
  final String expectedText;
  final String storagePath;
  final RecitationAttemptStatus status;
}
