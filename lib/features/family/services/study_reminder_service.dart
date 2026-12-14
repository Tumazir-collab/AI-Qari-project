import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class StudyReminderService {
  static final shared = StudyReminderService();
  final _notifications = localNotifications;
  Future<void> _pending = Future.value();
  bool _initialized = false;
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  static const _firstId = 410000;
  String _key(String parent) => 'study_reminders/$parent';

  Future<void> _initialize() async {
    if (_initialized) return;
    await initializeLocalNotifications();
    _initialized = true;
  }

  Future<bool> enabled() async {
    final parent = Supabase.instance.client.auth.currentUser?.id;
    return parent != null &&
        (await SharedPreferences.getInstance()).getBool(_key(parent)) == true;
  }

  Future<void> setEnabled(bool value) async {
    final parent = Supabase.instance.client.auth.currentUser?.id;
    if (!supported || parent == null) return;
    await _initialize();
    if (value) {
      final granted = defaultTargetPlatform == TargetPlatform.android
          ? await _notifications
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission()
          : await _notifications
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true, badge: false);
      if (granted != true) {
        throw StateError(
          'Allow notifications in your phone settings to enable reminders.',
        );
      }
    }
    await (await SharedPreferences.getInstance()).setBool(_key(parent), value);
    await sync();
  }

  Future<void> _cancel() async {
    for (final entry in await _notifications.pendingNotificationRequests()) {
      if (entry.id >= _firstId && entry.id < _firstId + 60) {
        await _notifications.cancel(entry.id);
      }
    }
  }

  Future<void> clear() => _queue(() async {
    if (!supported) return;
    await _initialize();
    await _cancel();
  });

  Future<void> _queue(Future<void> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.catchError((Object _) {});
    return next;
  }

  Future<void> syncQuietly() async {
    try {
      await sync();
    } catch (_) {
      /* Preserve existing reminders while offline. */
    }
  }

  Future<void> sync() => _queue(() async {
    if (!supported) return;
    final client = Supabase.instance.client;
    final parent = client.auth.currentUser?.id;
    await _initialize();
    if (parent == null || !await enabled()) {
      await _cancel();
      return;
    }
    final now = DateTime.now().toUtc();
    final today = tz.TZDateTime.from(now, tz.getLocation('Asia/Karachi'));
    final rows = await client
        .from('study_plan_items')
        .select(
          'id,lesson_date,session_time,reminder_minutes_before,status,children!inner(is_active),child_study_routines!inner(is_active),lesson_sessions(id)',
        )
        .eq('parent_id', parent)
        .eq('children.is_active', true)
        .eq('child_study_routines.is_active', true)
        .isFilter('lesson_sessions', null)
        .inFilter('status', ['scheduled', 'rescheduled'])
        .gte('lesson_date', today.toIso8601String().substring(0, 10))
        .order('lesson_date')
        .order('session_time')
        .limit(1000);
    if (client.auth.currentUser?.id != parent) return;
    final reminders = reminderTimes(rows, now);
    await _cancel();
    for (var i = 0; i < reminders.length; i++) {
      await _notifications.zonedSchedule(
        _firstId + i,
        'Time for AI.QARI',
        'Your study session is coming up. Open AI.QARI to see the latest plan.',
        reminders[i],
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'study_reminders',
            'Study reminders',
            channelDescription: 'Upcoming study sessions',
            visibility: NotificationVisibility.private,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  });
}

List<tz.TZDateTime> reminderTimes(
  List<Map<String, dynamic>> rows,
  DateTime now,
) {
  final location = tz.getLocation('Asia/Karachi');
  final times = <tz.TZDateTime>[];
  for (final row in rows) {
    if (!['scheduled', 'rescheduled'].contains(row['status'])) continue;
    if ((row['children'] as Map?)?['is_active'] == false ||
        (row['child_study_routines'] as Map?)?['is_active'] == false) {
      continue;
    }
    final date = DateTime.parse(row['lesson_date'] as String);
    final time = (row['session_time'] as String)
        .split(':')
        .map(int.parse)
        .toList();
    final reminder = tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
      time[0],
      time[1],
    ).subtract(Duration(minutes: row['reminder_minutes_before'] as int));
    if (reminder.isAfter(now)) times.add(reminder);
  }
  times.sort();
  return times.take(60).toList();
}
