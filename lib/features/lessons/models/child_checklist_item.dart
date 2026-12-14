class ChildChecklistItem {
  const ChildChecklistItem({
    required this.id,
    required this.parentId,
    required this.childId,
    required this.label,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String parentId;
  final String childId;
  final String label;
  final int sortOrder;
  final bool isActive;

  ChildChecklistItem copyWith({String? label}) {
    return ChildChecklistItem(
      id: id,
      parentId: parentId,
      childId: childId,
      label: label ?? this.label,
      sortOrder: sortOrder,
      isActive: isActive,
    );
  }

  factory ChildChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChildChecklistItem(
      id: json['id'] as String,
      parentId: json['parent_id'] as String,
      childId: json['child_id'] as String,
      label: json['label'] as String? ?? '',
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  static Map<String, dynamic> createJson({
    required String parentId,
    required String childId,
    required String label,
    required int sortOrder,
  }) {
    return {
      'parent_id': parentId,
      'child_id': childId,
      'label': label.trim(),
      'sort_order': sortOrder,
      'is_active': true,
    };
  }
}
