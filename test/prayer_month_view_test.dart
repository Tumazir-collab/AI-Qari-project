import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/prayer_screens.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in [
      'Roboto',
      'Merienda',
      'MaterialIcons',
      'NotoNaskhArabic',
    ]) {
      final path = font == 'Merienda'
          ? 'fonts/Merienda.ttf'
          : font == 'MaterialIcons'
          ? 'fonts/MaterialIcons-Regular.otf'
          : 'fonts/$font-Regular.ttf';
      await (FontLoader(font)..addFont(rootBundle.load(path))).load();
    }
  });

  testWidgets('month agenda names its location and year and marks today', (
    tester,
  ) async {
    await tester.pumpWidget(
      _monthApp(DateTime(2026, 10), DateTime(2026, 10, 23)),
    );

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Karachi'), findsOneWidget);
    expect(find.byKey(const ValueKey('prayer-month-day-31')), findsOneWidget);
    expect(find.text('Fri, Oct 23'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Fajr'), findsNWidgets(31));
    expect(find.text('Sunrise'), findsNWidgets(31));
    expect(find.text('Dhuhr'), findsNWidgets(31));
    expect(find.text('Asr'), findsNWidgets(31));
    expect(find.text('Maghrib'), findsNWidgets(31));
    expect(find.text('Isha'), findsNWidgets(31));
    expect(find.text('5:12 AM'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('prayer clocks honor the device 24-hour preference', (
    tester,
  ) async {
    for (final use24 in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(alwaysUse24HourFormat: use24),
            child: Builder(
              builder: (context) =>
                  Text(prayerClock(context, DateTime(2026, 10, 23, 17, 12))),
            ),
          ),
        ),
      );
      expect(find.text(use24 ? '17:12' : '5:12 PM'), findsOneWidget);
    }
  });

  testWidgets('February uses leap and common year day counts', (tester) async {
    await tester.pumpWidget(
      _monthApp(DateTime(2024, 2), DateTime(2024, 2, 29)),
    );
    expect(find.byKey(const ValueKey('prayer-month-day-29')), findsOneWidget);
    expect(find.byKey(const ValueKey('prayer-month-day-30')), findsNothing);
    expect(find.text('Thu, Feb 29'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(
      _monthApp(DateTime(2025, 2), DateTime(2026, 10, 23)),
    );
    expect(find.byKey(const ValueKey('prayer-month-day-28')), findsOneWidget);
    expect(find.byKey(const ValueKey('prayer-month-day-29')), findsNothing);
    expect(find.byTooltip('Jump to today'), findsNothing);
  });

  for (final (size, scale, name) in [
    (const Size(320, 760), 2.0, '320dp large text'),
    (const Size(390, 844), 1.0, '390dp phone'),
    (const Size(900, 900), 1.0, 'tablet'),
    (const Size(740, 360), 2.0, '740dp landscape large text'),
  ]) {
    testWidgets('month agenda fits $name without horizontal scrolling', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final captureKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: _monthApp(
            DateTime(2026, 10),
            DateTime(2026, 10, 23),
            scale: scale,
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(PrayerMonthView),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection != AxisDirection.down &&
                widget.axisDirection != AxisDirection.up,
          ),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, captureKey, 'month-${name.replaceAll(' ', '-')}');
      if (name == '390dp phone') {
        await tester.tap(find.byTooltip('Jump to today'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('prayer-month-day-23')).hitTestable(),
          findsOneWidget,
        );
        await _capture(tester, captureKey, 'month-390dp-today');
      }
    });
  }

  testWidgets('Prayer Times switches Today to month and back', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    PrayerService.initializeZones();
    SharedPreferences.setMockInitialValues({});
    await PrayerService.save(PrayerSettings(configured: true));
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: captureKey, child: _screenApp(const PrayerScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fajr'), findsOneWidget);
    await tester.tap(find.text('This month'));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerMonthView), findsOneWidget);
    expect(find.byKey(const ValueKey('prayer-month-title')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('prayer-month-title')),
    );
    await tester.pumpAndSettle();
    await _capture(tester, captureKey, 'prayer-screen-month-390dp');

    final prayerScroll = find
        .descendant(
          of: find.byType(PrayerScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final todaySegment = find.descendant(
      of: find.byType(SegmentedButton<bool>),
      matching: find.text('Today'),
    );
    await tester.scrollUntilVisible(
      todaySegment,
      -200,
      scrollable: prayerScroll,
    );
    await tester.tap(todaySegment);
    await tester.pumpAndSettle();
    expect(find.byType(PrayerMonthView), findsNothing);
    expect(find.text('Fajr'), findsOneWidget);
    expect(find.text('This month'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _monthApp(DateTime month, DateTime today, {double scale = 1}) {
  PrayerService.initializeZones();
  final zone = tz.getLocation('Asia/Karachi');
  final count = DateTime.utc(month.year, month.month + 1, 0).day;
  return _screenApp(
    PrayerMonthHarness(
      month: DateTime.utc(month.year, month.month),
      today: today,
      location: 'Karachi',
      schedules: [
        for (var day = 1; day <= count; day++)
          [
            for (var i = 0; i < PrayerService.names.length; i++)
              PrayerEntry(
                PrayerService.names[i],
                tz.TZDateTime(zone, month.year, month.month, day, 5 + i, 12),
              ),
          ],
      ],
    ),
    scale: scale,
  );
}

class PrayerMonthHarness extends StatelessWidget {
  const PrayerMonthHarness({
    required this.month,
    required this.today,
    required this.location,
    required this.schedules,
    super.key,
  });

  final DateTime month;
  final DateTime today;
  final String location;
  final List<List<PrayerEntry>> schedules;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: PrayerMonthView(
        month: month,
        today: today,
        location: location,
        schedules: schedules,
      ),
    ),
  );
}

Widget _screenApp(Widget page, {double scale = 1}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: ProviderScope(child: page),
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.impeccable/review/explore-v10044')
      ..createSync(recursive: true);
    File(
      '${directory.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
