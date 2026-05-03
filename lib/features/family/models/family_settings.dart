class FamilySettings {
  const FamilySettings({
    required this.parentId,
    required this.studyDaysPerWeek,
    required this.sessionMinutes,
    required this.repetitionsPerLetter,
    this.reminderTime,
  });

  final String parentId;
  final int studyDaysPerWeek;
  final int sessionMinutes;
  final int repetitionsPerLetter;
  final String? reminderTime;

  factory FamilySettings.defaults(String parentId) {
    return FamilySettings(
      parentId: parentId,
      studyDaysPerWeek: 5,
      sessionMinutes: 30,
      repetitionsPerLetter: 5,
    );
  }

  factory FamilySettings.fromJson(Map<String, dynamic> json) {
    return FamilySettings(
      parentId: json['parent_id'] as String,
      studyDaysPerWeek: json['study_days_per_week'] as int? ?? 5,
      sessionMinutes: json['session_minutes'] as int? ?? 30,
      repetitionsPerLetter: json['repetitions_per_letter'] as int? ?? 5,
      reminderTime: json['reminder_time'] as String?,
    );
  }

  FamilySettings copyWith({
    int? studyDaysPerWeek,
    int? sessionMinutes,
    int? repetitionsPerLetter,
    String? reminderTime,
  }) {
    return FamilySettings(
      parentId: parentId,
      studyDaysPerWeek: studyDaysPerWeek ?? this.studyDaysPerWeek,
      sessionMinutes: sessionMinutes ?? this.sessionMinutes,
      repetitionsPerLetter: repetitionsPerLetter ?? this.repetitionsPerLetter,
      reminderTime: reminderTime ?? this.reminderTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'parent_id': parentId,
      'study_days_per_week': studyDaysPerWeek,
      'session_minutes': sessionMinutes,
      'repetitions_per_letter': repetitionsPerLetter,
      'reminder_time': reminderTime,
    };
  }
}
