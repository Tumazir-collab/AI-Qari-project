import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ai_qari_project/shared/theme/app_assets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/main.dart';
import 'package:ai_qari_project/app/branded_splash_screen.dart';
import 'package:ai_qari_project/app/ai_qari_app.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'header and splash emblems have a round transparent silhouette',
    () async {
      for (final asset in [AppAssets.brandMark, AppAssets.splashMark]) {
        final data = await rootBundle.load(asset);
        final decoder = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        final image = (await decoder.getNextFrame()).image;
        try {
          expect(image.width, image.height);
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int alpha(double x, double y) => rgba.getUint8(
            ((image.height * y).floor() * image.width +
                        (image.width * x).floor()) *
                    4 +
                3,
          );
          for (final x in [.1, .9]) {
            for (final y in [.1, .9]) {
              expect(
                alpha(x, y),
                0,
                reason: '$asset retains its square matte at ($x,$y)',
              );
            }
          }
          for (final point in [
            const Offset(.5, .1),
            const Offset(.1, .5),
            const Offset(.9, .5),
            const Offset(.5, .9),
          ]) {
            expect(alpha(point.dx, point.dy), 255);
          }
        } finally {
          image.dispose();
          decoder.dispose();
        }
      }
    },
  );

  testWidgets(
    'splash follows actual startup completion and preserves error handling',
    (tester) async {
      final pending = Completer<String?>();
      var calls = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: AiQariStartupApp(
            initialize: () {
              calls++;
              return pending.future;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BrandedSplashScreen), findsOneWidget);
      expect(find.byType(StartupStateScreen), findsNothing);
      pending.complete('Test initialization failure');
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
      expect(find.byType(BrandedSplashScreen), findsNothing);
      expect(find.text('Authentication service unavailable'), findsOneWidget);
      expect(find.text('Test initialization failure'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a cold first frame leaves the full greeting time visible', (
    tester,
  ) async {
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: ValueListenableBuilder<bool>(
          valueListenable: ready,
          builder: (context, visible, _) => AiQariStartupApp(
            initialize: () async => null,
            launchFrameReady: visible,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(BrandedSplashScreen), findsOneWidget);
    expect(tester.widget<QariMascot>(find.byType(QariMascot)).animate, isFalse);
    ready.value = true;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.widget<QariMascot>(find.byType(QariMascot)).animate, isTrue);
    await tester.pump(const Duration(milliseconds: 105));
    await tester.pump();
    expect(find.byType(AiQariApp), findsOneWidget);
  });

  testWidgets('fast startup shows one short character greeting', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(child: AiQariStartupApp(initialize: () async => null)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final guide = tester.widget<QariMascot>(find.byType(QariMascot));
    expect(guide.mood, QariMascotMood.greeting);
    expect(guide.loop, isFalse);
    await tester.pump(const Duration(milliseconds: 599));
    expect(find.byType(BrandedSplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 17));
    await tester.pump();
    await tester.pump();
    expect(find.byType(BrandedSplashScreen), findsNothing);
    expect(find.byType(AiQariApp), findsOneWidget);
  });

  testWidgets(
    'slow startup stays on the final pose until initialization finishes',
    (tester) async {
      final pending = Completer<String?>();
      await tester.pumpWidget(
        ProviderScope(
          child: AiQariStartupApp(initialize: () => pending.future),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(
        find.text('Opening your learning space…').hitTestable(),
        findsOneWidget,
      );
      expect(find.byType(AiQariApp), findsNothing);
      pending.complete(null);
      await tester.pump();
      await tester.pump();
      expect(find.byType(AiQariApp), findsOneWidget);
    },
  );

  testWidgets('reduced motion opens a ready app immediately', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(child: AiQariStartupApp(initialize: () async => null)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(BrandedSplashScreen), findsNothing);
    expect(find.byType(AiQariApp), findsOneWidget);
  });
  for (final size in [const Size(320, 740), const Size(740, 360)]) {
    testWidgets('branded splash fits $size with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: const BrandedSplashScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
