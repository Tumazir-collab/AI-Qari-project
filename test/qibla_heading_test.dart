import 'dart:convert';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/prayer_screens.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:ai_qari_project/features/explore/services/qibla_heading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('ai_qari/qibla_compass');
  var listens = 0, cancels = 0;

  setUp(() {
    listens = cancels = 0;
    SharedPreferences.setMockInitialValues({
      'explore/prayer_settings/preview': jsonEncode(
        PrayerSettings(configured: true).toJson(),
      ),
    });
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/explore'),
      (_) async => 2.0,
    );
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'listen') listens++;
      if (call.method == 'cancel') cancels++;
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/explore'),
      null,
    );
  });

  Future<void> emit(
    WidgetTester tester, {
    double heading = -90,
    double tilt = 5,
    int accuracy = 3,
    int timestamp = 1000000,
  }) async {
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'heading': heading,
        'tilt': tilt,
        'accuracy': accuracy,
        'timestamp': timestamp,
      }),
      (_) {},
    );
    await tester.pump();
  }

  test(
    'signed native azimuth stays valid and takes the short turn across north',
    () {
      final reading = QiblaReading.fromPlatform({
        'heading': -90.0,
        'tilt': 4.0,
        'accuracy': 3,
        'timestamp': 1000,
      });
      expect(reading!.heading, 270);
      expect(qiblaTurn(1, 359), 2);
      expect(qiblaTurn(359, 1), -2);
      expect(normalizeHeading(361), 1);
    },
  );

  test('invalid native samples and fabricated error bounds are rejected', () {
    final sample = <String, Object?>{
      'heading': 1.0,
      'tilt': 2.0,
      'accuracy': 3,
      'timestamp': 1000,
    };
    expect(
      QiblaReading.fromPlatform({...sample, 'heading': double.nan}),
      isNull,
    );
    expect(QiblaReading.fromPlatform({...sample, 'tilt': 181}), isNull);
    expect(QiblaReading.fromPlatform({...sample, 'timestamp': -1}), isNull);
    expect(
      QiblaReading.fromPlatform({...sample, 'headingError': -1})!.headingError,
      isNull,
    );
  });

  test(
    'filter crosses 360 without a long spin and catches a fast turn immediately',
    () {
      final filter = QiblaHeadingFilter();
      expect(filter.update(359, 1000000), 359);
      final crossing = filter.update(1, 1020000);
      expect(qiblaTurn(crossing, 359), inExclusiveRange(0, 2));
      final fast = filter.update(90, 1040000);
      expect(qiblaTurn(90, fast).abs(), lessThan(14));
      filter.update(90, 1060000);
      expect(qiblaTurn(90, filter.update(90, 1080000)).abs(), lessThan(2));
      filter.reset();
      expect(filter.update(270, 3000000), 270);
    },
  );

  testWidgets(
    'live signed heading survives, exposes tilt and stops in background',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();
      expect(listens, 1);
      await emit(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(find.textContaining('Turn '), findsOneWidget);
      expect(find.text('Use a known north direction'), findsNothing);
      final dial = find.byKey(const ValueKey('qibla-dial-readiness'));
      expect(tester.widget<Opacity>(dial).opacity, 1);
      expect(find.text('Sensor confidence: high'), findsNothing);
      await emit(tester, tilt: 70, timestamp: 1020000);
      expect(find.text('Keep your phone flat'), findsOneWidget);
      expect(tester.widget<Opacity>(dial).opacity, lessThan(1));
      await tester.ensureVisible(find.text('Sensor details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sensor details'));
      await tester.pumpAndSettle();
      expect(find.text('Sensor confidence: high'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(cancels, 1);
      await tester.runAsync(() async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(listens, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(cancels, 2);
    },
  );

  testWidgets('covered route releases its sensor and restarts when revealed', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(QiblaScreen));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Covered')),
      ),
    );
    await tester.pumpAndSettle();
    expect(cancels, 1);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(listens, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'stalled stream clears its live heading instead of retaining an old arrow',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();
      await emit(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.drag(find.byType(ListView).first, const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(find.text('Use a known north direction'), findsOneWidget);
      expect(find.textContaining('No recent compass reading.'), findsOneWidget);
      await emit(tester, timestamp: 6000000);
      await tester.pumpAndSettle();
      expect(find.textContaining('Turn '), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'unsupported sensor presents an honest static bearing and retry',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeErrorEnvelope(
          code: 'NO_COMPASS',
          message: 'No sensor',
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(find.text('Use a known north direction'), findsOneWidget);
      expect(find.text('Try compass again'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets('configured Qibla fits narrow screens at text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_harness(scale: scale));
      await tester.pumpAndSettle();
      await emit(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

Widget _harness({double scale = 1}) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: const QiblaScreen(),
  ),
);
