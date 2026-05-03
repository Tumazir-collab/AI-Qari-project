class StudySessionChecklist {
  const StudySessionChecklist({
    required this.id,
    required this.parentId,
    required this.childId,
    required this.studyPlanItemId,
    required this.checkedItemIds,
    required this.completedAt,
  });

  final String id;
  final String parentId;
  final String childId;
  final String studyPlanItemId;
  final List<String> checkedItemIds;
  final DateTime completedAt;

  factory StudySessionChecklist.fromJson(Map<String, dynamic> json) {
    return StudySessionChecklist(
      id: json['id'] as String,
      parentId: json['parent_id'] as String,
      childId: json['child_id'] as String,
      studyPlanItemId: json['study_plan_item_id'] as String,
      checkedItemIds: _parseIds(json['checked_item_ids']),
      completedAt: DateTime.parse(json['completed_at'] as String),
    );
  }

  static Map<String, dynamic> upsertJson({
    required String parentId,
    required String childId,
    required String studyPlanItemId,
    required List<String> checkedItemIds,
    DateTime? completedAt,
  }) {
    return {
      'parent_id': parentId,
      'child_id': childId,
      'study_plan_item_id': studyPlanItemId,
      'checked_item_ids': checkedItemIds,
      'completed_at': (completedAt ?? DateTime.now().toUtc()).toIso8601String(),
    };
  }

  static List<String> _parseIds(Object? value) {
    if (value is List) {
      return value.map((id) => id.toString()).toList();
    }
    return const [];
  }
}
