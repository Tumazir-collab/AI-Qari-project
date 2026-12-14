import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:ai_qari_project/features/family/services/study_reminder_service.dart';

Map<String, dynamic> plan({
  String day = '2026-10-18',
  String time = '00:30:00',
  int before = 60,
  String status = 'scheduled',
  bool active = true,
}) => {
  'lesson_date': day,
  'session_time': time,
  'reminder_minutes_before': before,
  'status': status,
  'children': {'is_active': true},
  'child_study_routines': {'is_active': active},
};
void main() {
  setUpAll(zones.initializeTimeZones);
  test('Karachi midnight reminder lands on the previous UTC date', () {
    final times = reminderTimes([plan()], DateTime.utc(2026, 10, 17, 18));
    expect(times.single.toUtc(), DateTime.utc(2026, 10, 17, 18, 30));
  });
  test('past, completed and paused lessons never create reminders', () {
    expect(
      reminderTimes([
        plan(),
        plan(status: 'completed'),
        plan(active: false),
      ], DateTime.utc(2026, 10, 19)),
      isEmpty,
    );
    expect(
      reminderTimes([
        plan(status: 'completed'),
        plan(active: false),
      ], DateTime.utc(2026, 10, 17)),
      isEmpty,
    );
  });
  test(
    'rescheduling replaces the old time and upcoming queue stays bounded',
    () {
      final now = DateTime.utc(2026, 10, 17);
      expect(
        reminderTimes([
          plan(time: '18:00:00', status: 'rescheduled'),
        ], now).single.toUtc(),
        DateTime.utc(2026, 10, 18, 12),
      );
      final rows = List.generate(
        80,
        (i) => plan(day: '2026-10-${18 + i % 10}', time: '18:00:00'),
      );
      final times = reminderTimes(rows.reversed.toList(), now);
      expect(times.length, 60);
      expect(times.first.isBefore(times.last), isTrue);
    },
  );
}
