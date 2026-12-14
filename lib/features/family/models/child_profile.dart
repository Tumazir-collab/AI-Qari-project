import '../../lessons/models/qari_guide.dart';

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
    this.learningStarted = false,
    this.qariGuideId = QariGuide.defaultId,
  });

  final String id;
  final String parentId;
  final String displayName;
  final int? birthYear;
  final LearningPace learningPace;
  final int currentTakhti;
  final int masteryThreshold;
  final bool isActive;
  final bool learningStarted;
  final String qariGuideId;

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    return ChildProfile(
      id: json['id'] as String,
      learningStarted: json['learning_started'] == true,
      parentId: json['parent_id'] as String,
      displayName: json['display_name'] as String,
      birthYear: json['birth_year'] as int?,
      learningPace: LearningPace.fromValue(json['learning_pace'] as String?),
      currentTakhti: json['current_takhti'] as int? ?? 1,
      masteryThreshold: json['mastery_threshold'] as int? ?? 80,
      isActive: json['is_active'] as bool? ?? true,
      qariGuideId: _normalizeQariGuideId(json['qari_guide_id'] as String?),
    );
  }

  ChildProfile copyWith({String? qariGuideId}) {
    return ChildProfile(
      id: id,
      parentId: parentId,
      displayName: displayName,
      birthYear: birthYear,
      learningPace: learningPace,
      currentTakhti: currentTakhti,
      masteryThreshold: masteryThreshold,
      isActive: isActive,
      qariGuideId: qariGuideId ?? this.qariGuideId,
      learningStarted: learningStarted,
    );
  }
}

class ChildProfileInput {
  const ChildProfileInput({
    required this.displayName,
    required this.learningPace,
    required this.currentTakhti,
    required this.masteryThreshold,
    this.qariGuideId = QariGuide.defaultId,
    this.birthYear,
  });

  final String displayName;
  final int? birthYear;
  final LearningPace learningPace;
  final int currentTakhti;
  final int masteryThreshold;
  final String qariGuideId;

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
      'qari_guide_id': _normalizeQariGuideId(qariGuideId),
      'is_active': true,
    };
  }
}

String _normalizeQariGuideId(String? value) {
  return QariGuide.byId(value).id;
}
