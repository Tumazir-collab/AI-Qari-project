enum StudyPlanItemStatus {
  scheduled('scheduled'),
  completed('completed'),
  missed('missed'),
  rescheduled('rescheduled'),
  skipped('skipped');

  const StudyPlanItemStatus(this.value);

  final String value;

  static StudyPlanItemStatus fromValue(String? value) {
    return StudyPlanItemStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => StudyPlanItemStatus.scheduled,
    );
  }
}

class StudyPlanItem {
  const StudyPlanItem({
    required this.id,
    required this.routineId,
    required this.childId,
    required this.parentId,
    required this.takhtiNumber,
    required this.lessonDate,
    required this.sessionTime,
    required this.sessionMinutes,
    required this.reminderMinutesBefore,
    required this.status,
  });

  final String id;
  final String routineId;
  final String childId;
  final String parentId;
  final int takhtiNumber;
  final DateTime lessonDate;
  final String sessionTime;
  final int sessionMinutes;
  final int reminderMinutesBefore;
  final StudyPlanItemStatus status;

  factory StudyPlanItem.fromJson(Map<String, dynamic> json) {
    return StudyPlanItem(
      id: json['id'] as String,
      routineId: json['routine_id'] as String,
      childId: json['child_id'] as String,
      parentId: json['parent_id'] as String,
      takhtiNumber: json['takhti_number'] as int? ?? 1,
      lessonDate: DateTime.parse(json['lesson_date'] as String),
      sessionTime: json['session_time'] as String? ?? '17:00:00',
      sessionMinutes: json['session_minutes'] as int? ?? 30,
      reminderMinutesBefore: json['reminder_minutes_before'] as int? ?? 60,
      status: StudyPlanItemStatus.fromValue(json['status'] as String?),
    );
  }

  static Map<String, dynamic> createJson({
    required String routineId,
    required String childId,
    required String parentId,
    required int takhtiNumber,
    required DateTime lessonDate,
    required String sessionTime,
    required int sessionMinutes,
    required int reminderMinutesBefore,
  }) {
    return {
      'routine_id': routineId,
      'child_id': childId,
      'parent_id': parentId,
      'takhti_number': takhtiNumber,
      'lesson_date': _dateOnly(lessonDate),
      'session_time': sessionTime,
      'session_minutes': sessionMinutes,
      'reminder_minutes_before': reminderMinutesBefore,
      'status': StudyPlanItemStatus.scheduled.value,
    };
  }

  static String _dateOnly(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
