class QaidaTakhti {
  const QaidaTakhti({
    required this.takhtiNumber,
    required this.title,
    required this.isActive,
    this.description,
    this.sortOrder = 0,
  });

  final int takhtiNumber;
  final String title;
  final String? description;
  final int sortOrder;
  final bool isActive;

  factory QaidaTakhti.fromJson(Map<String, dynamic> json) {
    final takhtiNumber = json['takhti_number'] as int? ?? 1;
    return QaidaTakhti(
      takhtiNumber: takhtiNumber,
      title: json['title'] as String? ?? 'Takhti $takhtiNumber',
      description: json['description'] as String?,
      sortOrder: json['sort_order'] as int? ?? takhtiNumber,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  factory QaidaTakhti.fallback(int takhtiNumber) {
    return QaidaTakhti(
      takhtiNumber: takhtiNumber,
      title: 'Takhti $takhtiNumber',
      description: 'Structured Qaida content has not been added yet.',
      sortOrder: takhtiNumber,
      isActive: true,
    );
  }
}
