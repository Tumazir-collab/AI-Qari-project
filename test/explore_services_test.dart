import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (var i = 0; i < 2; i++) {
    testWidgets('prayer queue starts in the current widget lifecycle $i', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await PrayerService.selectParent('parent-$i');
        await PrayerService.activate();
        await PrayerService.clear();
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'explore/prayer_active',
          ),
          false,
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
  test(
    'offline Quran is complete and every exposed devotion has an Urdu meaning',
    () async {
      final catalog = await ExploreCatalog.load();
      expect(catalog.surahs.length, 114);
      expect(
        catalog.surahs.fold<int>(0, (n, s) => n + (s['ayahs'] as List).length),
        6236,
      );
      expect(catalog.juz.length, 30);
      final b = catalog.surahs[1];
      expect(
        (b['ayahs'] as List).first['ar'],
        isNot(startsWith(b['bismillah'] as String)),
      );
      expect(
        '${b['bismillah']} ${(b['ayahs'] as List).first['ar']}',
        (b['ayahs'] as List).first['ar_source'],
      );
      expect(catalog.surahs[8].containsKey('bismillah'), false);
      final daily = dailyDuas(catalog);
      expect(daily.length, 30);
      expect(
        daily.every(
          (item) =>
              Uri.tryParse(item['audio'] as String? ?? '')?.scheme == 'https',
        ),
        true,
      );
      expect(daily.map((d) => d['id']).toSet().length, 30);
      for (final item in [
        ...daily,
        ...catalog.items(25),
        ...catalog.items(27),
      ]) {
        expect(item['ar'], isNotEmpty);
        final ur =
            item['ur'] as String? ?? catalog.urdu['${item['id']}'] as String?;
        expect(ur, isNotNull, reason: 'Urdu meaning for ${item['id']}');
        expect(ur, isNotEmpty);
      }
      expect(ExploreCatalog.searchable('ٱلرَّحْمَٰنِ'), 'الرحمن');
    },
  );
  test('offline edits survive restart and stay isolated by parent', () async {
    final a = ExploreStore(parentId: 'parent-a');
    await a.ready;
    await a.toggleSaved('quran:1:1', 'Al-Fatihah 1:1');
    await a.change('reading', 'quran', {'surah': 2, 'ayah': 255});
    await Future.wait([
      for (var i = 0; i < 10; i++)
        a.change('counter', 'session', {'target': 33}, delta: 1),
    ]);
    expect(a.value('counter', 'session')['count'], 10);
    await a.change('counter', 'session', {}, delta: -1);
    await a.toggleSaved('quran:1:1', 'Al-Fatihah 1:1');
    expect(a.saved('quran:1:1'), false);
    a.dispose();
    final restored = ExploreStore(parentId: 'parent-a');
    await restored.ready;
    final b = ExploreStore(parentId: 'parent-b');
    await b.ready;
    expect(restored.value('counter', 'session')['count'], 9);
    expect(restored.value('reading', 'quran')['ayah'], 255);
    expect(restored.value('saved', 'quran:1:1')['saved'], false);
    expect(restored.pending.length, 4);
    expect(restored.pending.map((op) => op['id']).toSet().length, 4);
    expect(
      restored.pending
          .where((op) => op['kind'] == 'counter')
          .map((op) => op['delta']),
      [10, -1],
    );
    expect(b.records, isEmpty);
    restored.dispose();
    b.dispose();
  });
  test('prayer calculations use selected timezone, offsets and Hanafi Asr', () {
    final settings = PrayerSettings(configured: true);
    final times = PrayerService.times(settings, DateTime(2026, 10, 22));
    expect(times.map((t) => t.name), PrayerService.names);
    expect(
      times.every((t) => t.time.timeZoneOffset == const Duration(hours: 5)),
      true,
    );
    for (var i = 1; i < times.length; i++) {
      expect(times[i].time.isAfter(times[i - 1].time), true);
    }
    settings.offsets['Fajr'] = 7;
    expect(
      PrayerService.times(
        settings,
        DateTime(2026, 10, 22),
      ).first.time.difference(times.first.time),
      const Duration(minutes: 7),
    );
    settings.hanafi = false;
    expect(
      PrayerService.times(
        settings,
        DateTime(2026, 10, 22),
      )[3].time.isBefore(times[3].time),
      true,
    );
    settings.latitude = 51.5074;
    settings.longitude = -.1278;
    settings.zone = 'Europe/London';
    expect(
      PrayerService.times(
        settings,
        DateTime(2026, 3, 28),
      ).first.time.timeZoneOffset,
      Duration.zero,
    );
    expect(
      PrayerService.times(
        settings,
        DateTime(2026, 3, 29),
      ).first.time.timeZoneOffset,
      const Duration(hours: 1),
    );
    expect(
      tz.TZDateTime.from(
        times.first.time.toUtc(),
        tz.getLocation('Asia/Karachi'),
      ),
      times.first.time,
    );
  });
  test(
    'Qibla uses a true-north bearing and rejects invalid prayer coordinates',
    () {
      expect(
        PrayerService.bearing(
          PrayerSettings(latitude: 0, longitude: 39.8261818),
        ),
        closeTo(0, .01),
      );
      expect(
        PrayerService.bearing(
          PrayerSettings(latitude: 40, longitude: 39.8261818),
        ),
        closeTo(180, .01),
      );
      expect(
        () => PrayerService.times(
          PrayerSettings(latitude: double.nan),
          DateTime(2026),
        ),
        throwsFormatException,
      );
      expect(
        () => PrayerService.bearing(PrayerSettings(longitude: double.infinity)),
        throwsFormatException,
      );
    },
  );
  test(
    'prayer settings stay isolated and clearing disables refresh on every platform',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await PrayerService.selectParent('parent-a');
      await PrayerService.save(
        PrayerSettings(city: 'Lahore', configured: true),
      );
      await PrayerService.activate();
      await PrayerService.clear();
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'explore/prayer_active',
        ),
        false,
      );
      await PrayerService.selectParent('parent-b');
      expect((await PrayerService.load()).configured, false);
      await PrayerService.selectParent('parent-a');
      expect((await PrayerService.load()).city, 'Lahore');
    },
  );
  test(
    'overlapping prayer owner changes, activation and clear finish in order',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await PrayerService.selectParent('original');
      await Future.wait([
        PrayerService.selectParent('parent-a'),
        PrayerService.activate(),
        PrayerService.clear(),
        PrayerService.selectParent('parent-b'),
        PrayerService.save(
          PrayerSettings(
            city: 'London',
            zone: 'Europe/London',
            configured: true,
          ),
        ),
        PrayerService.activate(),
      ]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('explore/prayer_owner'), 'parent-b');
      expect(prefs.getBool('explore/prayer_active'), true);
      expect((await PrayerService.load()).city, 'London');
      await Future.wait([PrayerService.activate(), PrayerService.clear()]);
      expect(prefs.getBool('explore/prayer_active'), false);
      await PrayerService.selectParent('parent-a');
      expect((await PrayerService.load()).configured, false);
    },
  );
}
