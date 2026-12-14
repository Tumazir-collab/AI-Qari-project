import 'dart:convert';
import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';
import '../../../core/local_notifications.dart';

class PrayerSettings {
  PrayerSettings({
    this.city = 'Karachi',
    this.latitude = 24.8607,
    this.longitude = 67.0011,
    this.zone = 'Asia/Karachi',
    this.method = 'karachi',
    this.hanafi = true,
    this.configured = false,
    Map<String, int>? offsets,
    Set<String>? alerts,
  }) : offsets = offsets ?? {},
       alerts = alerts ?? {};
  String city, zone, method;
  double latitude, longitude;
  bool hanafi, configured;
  final Map<String, int> offsets;
  final Set<String> alerts;
  Map<String, dynamic> toJson() => {
    'city': city,
    'latitude': latitude,
    'longitude': longitude,
    'zone': zone,
    'method': method,
    'hanafi': hanafi,
    'configured': configured,
    'offsets': offsets,
    'alerts': alerts.toList(),
  };
  factory PrayerSettings.fromJson(Map<String, dynamic> d) => PrayerSettings(
    city: d['city'] as String,
    latitude: (d['latitude'] as num).toDouble(),
    longitude: (d['longitude'] as num).toDouble(),
    zone: d['zone'] as String,
    method: d['method'] as String,
    hanafi: d['hanafi'] == true,
    configured: d['configured'] == true,
    offsets: (d['offsets'] as Map).map(
      (k, v) => MapEntry(k as String, (v as num).toInt()),
    ),
    alerts: Set<String>.from(d['alerts'] as List),
  );
}

class PrayerEntry {
  const PrayerEntry(this.name, this.time);
  final String name;
  final tz.TZDateTime time;
}

class PrayerService {
  static const names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const methods = {
    'karachi': 'Karachi',
    'muslimWorldLeague': 'Muslim World League',
    'ummAlQura': 'Umm al-Qura',
    'egyptian': 'Egyptian',
    'northAmerica': 'North America',
  };
  static const cities = <String, (double, double, String)>{
    'Karachi': (24.8607, 67.0011, 'Asia/Karachi'),
    'Lahore': (31.5204, 74.3587, 'Asia/Karachi'),
    'Islamabad': (33.6844, 73.0479, 'Asia/Karachi'),
    'Multan': (30.1575, 71.5249, 'Asia/Karachi'),
    'Faisalabad': (31.4504, 73.135, 'Asia/Karachi'),
    'Peshawar': (34.0151, 71.5249, 'Asia/Karachi'),
    'Quetta': (30.1798, 66.975, 'Asia/Karachi'),
    'Makkah': (21.4225, 39.8262, 'Asia/Riyadh'),
    'Madinah': (24.4672, 39.6024, 'Asia/Riyadh'),
    'Dubai': (25.2048, 55.2708, 'Asia/Dubai'),
    'London': (51.5074, -0.1278, 'Europe/London'),
    'New York': (40.7128, -74.006, 'America/New_York'),
    'Toronto': (43.6532, -79.3832, 'America/Toronto'),
    'Sydney': (-33.8688, 151.2093, 'Australia/Sydney'),
    'Delhi': (28.6139, 77.209, 'Asia/Kolkata'),
    'Dhaka': (23.8103, 90.4125, 'Asia/Dhaka'),
  };
  static bool _zonesReady = false;
  static Future<void>? _operations;
  static Future<T> _serialize<T>(Future<T> Function() action) {
    final previous = _operations;
    final next = previous == null
        ? Future<T>.sync(action)
        : previous.then((_) => action());
    late final Future<void> tail;
    void finish() {
      if (identical(_operations, tail)) {
        _operations = null;
      }
    }

    tail = next.then<void>(
      (_) => finish(),
      onError: (Object _, StackTrace __) => finish(),
    );
    _operations = tail;
    return next;
  }

  static void initializeZones() {
    if (!_zonesReady) {
      zones.initializeTimeZones();
      _zonesReady = true;
    }
  }

  static List<PrayerEntry> times(PrayerSettings settings, DateTime date) {
    initializeZones();
    final coordinates = _coordinates(settings);
    final params = switch (settings.method) {
      'muslimWorldLeague' => CalculationMethodParameters.muslimWorldLeague(),
      'ummAlQura' => CalculationMethodParameters.ummAlQura(),
      'egyptian' => CalculationMethodParameters.egyptian(),
      'northAmerica' => CalculationMethodParameters.northAmerica(),
      _ => CalculationMethodParameters.karachi(),
    };
    params.madhab = settings.hanafi ? Madhab.hanafi : Madhab.shafi;
    params.highLatitudeRule = HighLatitudeRule.recommended(coordinates);
    final times = PrayerTimes(
      coordinates: coordinates,
      date: DateTime.utc(date.year, date.month, date.day),
      calculationParameters: params,
    );
    final zone = tz.getLocation(settings.zone);
    final values = [
      times.fajr,
      times.sunrise,
      times.dhuhr,
      times.asr,
      times.maghrib,
      times.isha,
    ];
    return [
      for (var i = 0; i < names.length; i++)
        PrayerEntry(
          names[i],
          tz.TZDateTime.from(
            values[i].add(Duration(minutes: settings.offsets[names[i]] ?? 0)),
            zone,
          ),
        ),
    ];
  }

  static Coordinates _coordinates(PrayerSettings settings) {
    if (!settings.latitude.isFinite ||
        !settings.longitude.isFinite ||
        settings.latitude.abs() > 90 ||
        settings.longitude.abs() > 180) {
      throw const FormatException('Invalid location.');
    }
    return Coordinates(settings.latitude, settings.longitude);
  }

  static double bearing(PrayerSettings settings) =>
      Qibla.qibla(_coordinates(settings));
  static Future<PrayerSettings> load() => _serialize(_load);
  static Future<PrayerSettings> _load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final owner = prefs.getString('explore/prayer_owner') ?? 'preview';
    final raw = prefs.getString('explore/prayer_settings/$owner');
    final settings = raw == null
        ? PrayerSettings()
        : PrayerSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _coordinates(settings);
    initializeZones();
    tz.getLocation(settings.zone);
    return settings;
  }

  static Future<void> save(PrayerSettings settings) =>
      _serialize(() => _save(settings));
  static Future<void> _save(PrayerSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final owner = prefs.getString('explore/prayer_owner') ?? 'preview';
    if (!await prefs.setString(
      'explore/prayer_settings/$owner',
      jsonEncode(settings.toJson()),
    )) {
      throw StateError('Could not save prayer settings on this device.');
    }
  }

  static Future<void> selectParent(String parent) =>
      _serialize(() => _selectParent(parent));
  static Future<void> _selectParent(String parent) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('explore/prayer_owner') == parent) return;
    await prefs.setBool('explore/prayer_active', false);
    if (prefs.getString('explore/prayer_owner') != null) await _clear();
    await prefs.setString('explore/prayer_owner', parent);
  }

  static Future<void> locate(PrayerSettings settings) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Turn on location services or choose a city.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission was not granted. You can choose a city instead.',
      );
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 20),
      ),
    );
    settings.latitude = position.latitude;
    settings.longitude = position.longitude;
    settings.zone = latLngToTimezoneString(
      position.latitude,
      position.longitude,
    );
    settings.city = 'Current location';
    settings.configured = true;
  }

  static Future<bool> requestAlerts() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await initializeLocalNotifications();
    final platform = localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await platform?.requestNotificationsPermission() != true) return false;
    await platform?.requestExactAlarmsPermission();
    return true;
  }

  static Future<bool> schedule(
    PrayerSettings settings, {
    bool background = false,
  }) => _serialize(() => _schedule(settings, background: background));
  static Future<bool> _schedule(
    PrayerSettings settings, {
    bool background = false,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await initializeLocalNotifications();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getBool('explore/prayer_active') != true) return false;
    initializeZones();
    final owner = prefs.getString('explore/prayer_owner');
    final platform = localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact = await platform?.canScheduleExactNotifications() == true;
    final now = DateTime.now().toUtc();
    final today = tz.TZDateTime.from(now, tz.getLocation(settings.zone));
    final entries = <PrayerEntry>[];
    if (settings.configured) {
      for (var d = 0; d < 30; d++) {
        final date = DateTime.utc(today.year, today.month, today.day + d);
        entries.addAll(
          times(settings, date).where(
            (e) =>
                settings.alerts.contains(e.name) &&
                e.name != 'Sunrise' &&
                e.time.isAfter(now),
          ),
        );
      }
    }
    // Prayer and study alarms use separate ID ranges.
    for (var i = 0; i < 150; i++) {
      await prefs.reload();
      if (prefs.getBool('explore/prayer_active') != true ||
          prefs.getString('explore/prayer_owner') != owner) {
        return exact;
      }
      if (i < entries.length) {
        final entry = entries[i];
        await localNotifications.zonedSchedule(
          520000 + i,
          '${entry.name} prayer',
          'Prayer time in ${settings.city}.',
          entry.time,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'prayer_reminders',
              'Prayer reminders',
              channelDescription: 'Optional prayer-time alerts',
              importance: Importance.high,
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } else {
        await localNotifications.cancel(520000 + i);
      }
    }
    if (!background && entries.isNotEmpty) {
      await Workmanager().initialize(explorePrayerBackground);
      await Workmanager().registerPeriodicTask(
        'explore-prayers',
        'explore-prayers',
        frequency: const Duration(hours: 12),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else if (entries.isEmpty) {
      await Workmanager().cancelByUniqueName('explore-prayers');
    }
    return exact;
  }

  static Future<void> activate() => _serialize(_activate);
  static Future<void> _activate() async {
    await (await SharedPreferences.getInstance()).setBool(
      'explore/prayer_active',
      true,
    );
  }

  static Future<void> clear() => _serialize(_clear);
  static Future<void> _clear() async {
    await (await SharedPreferences.getInstance()).setBool(
      'explore/prayer_active',
      false,
    );
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await initializeLocalNotifications();
    await Workmanager().cancelByUniqueName('explore-prayers');
    for (var i = 0; i < 150; i++) {
      await localNotifications.cancel(520000 + i);
    }
  }
}

@pragma('vm:entry-point')
void explorePrayerBackground() {
  Workmanager().executeTask((task, _) async {
    if (task != 'explore-prayers') return true;
    try {
      await PrayerService.schedule(
        await PrayerService.load(),
        background: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  });
}
