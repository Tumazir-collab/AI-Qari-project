class StudyRoutine {
  const StudyRoutine({
    required this.id,
    required this.childId,
    required this.parentId,
    required this.studyDays,
    required this.sessionTime,
    required this.sessionMinutes,
    required this.reminderMinutesBefore,
    required this.isActive,
  });

  final String id;
  final String childId;
  final String parentId;
  final List<int> studyDays;
  final String sessionTime;
  final int sessionMinutes;
  final int reminderMinutesBefore;
  final bool isActive;

  factory StudyRoutine.fromJson(Map<String, dynamic> json) {
    return StudyRoutine(
      id: json['id'] as String,
      childId: json['child_id'] as String,
      parentId: json['parent_id'] as String,
      studyDays: _parseStudyDays(json['study_days']),
      sessionTime: json['session_time'] as String? ?? '17:00:00',
      sessionMinutes: json['session_minutes'] as int? ?? 30,
      reminderMinutesBefore: json['reminder_minutes_before'] as int? ?? 60,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  static List<int> _parseStudyDays(Object? value) {
    if (value is List) {
      return value
          .map((day) => day is int ? day : int.tryParse(day.toString()))
          .whereType<int>()
          .where((day) => day >= 1 && day <= 7)
          .toSet()
          .toList()
        ..sort();
    }
    return const [1, 2, 3, 4, 5];
  }
}

class StudyRoutineInput {
  const StudyRoutineInput({
    required this.childId,
    required this.studyDays,
    required this.sessionTime,
    required this.sessionMinutes,
    required this.reminderMinutesBefore,
  });

  final String childId;
  final List<int> studyDays;
  final String sessionTime;
  final int sessionMinutes;
  final int reminderMinutesBefore;

  Map<String, dynamic> toUpsertJson(String parentId) {
    return {
      'child_id': childId,
      'parent_id': parentId,
      'study_days': normalizedStudyDays,
      'session_time': sessionTime,
      'session_minutes': sessionMinutes,
      'reminder_minutes_before': reminderMinutesBefore,
      'is_active': true,
    };
  }

  List<int> get normalizedStudyDays {
    return studyDays.where((day) => day >= 1 && day <= 7).toSet().toList()
      ..sort();
  }
}
