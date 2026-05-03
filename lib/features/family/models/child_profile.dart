enum LearningPace {
  relaxed('relaxed', 'Relaxed'),
  standard('standard', 'Standard'),
  accelerated('accelerated', 'Accelerated');

  const LearningPace(this.value, this.label);

  final String value;
  final String label;

  static LearningPace fromValue(String? value) {
    return LearningPace.values.firstWhere(
      (pace) => pace.value == value,
      orElse: () => LearningPace.standard,
    );
  }
}

class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.parentId,
    required this.displayName,
    required this.learningPace,
    required this.currentTakhti,
    required this.masteryThreshold,
    required this.isActive,
    this.birthYear,
  });

  final String id;
  final String parentId;
  final String displayName;
  final int? birthYear;
  final LearningPace learningPace;
  final int currentTakhti;
  final int masteryThreshold;
  final bool isActive;

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    return ChildProfile(
      id: json['id'] as String,
      parentId: json['parent_id'] as String,
      displayName: json['display_name'] as String,
      birthYear: json['birth_year'] as int?,
      learningPace: LearningPace.fromValue(json['learning_pace'] as String?),
      currentTakhti: json['current_takhti'] as int? ?? 1,
      masteryThreshold: json['mastery_threshold'] as int? ?? 80,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class ChildProfileInput {
  const ChildProfileInput({
    required this.displayName,
    required this.learningPace,
    required this.currentTakhti,
    required this.masteryThreshold,
    this.birthYear,
  });

  final String displayName;
  final int? birthYear;
  final LearningPace learningPace;
  final int currentTakhti;
  final int masteryThreshold;

  Map<String, dynamic> toInsertJson(String parentId) {
    return {'parent_id': parentId, ...toUpdateJson()};
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'display_name': displayName.trim(),
      'birth_year': birthYear,
      'learning_pace': learningPace.value,
      'current_takhti': currentTakhti,
      'mastery_threshold': masteryThreshold,
      'is_active': true,
    };
  }
}
