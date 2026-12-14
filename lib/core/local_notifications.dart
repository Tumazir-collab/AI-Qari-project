import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;

final localNotifications = FlutterLocalNotificationsPlugin();
Future<void>? _notificationInitialization;
Future<void> initializeLocalNotifications() =>
    _notificationInitialization ??= _initialize();
Future<void> _initialize() async {
  zones.initializeTimeZones();
  await localNotifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_qari'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );
}
