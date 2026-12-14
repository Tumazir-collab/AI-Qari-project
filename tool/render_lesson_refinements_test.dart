import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/branded_splash_screen.dart';
import 'package:ai_qari_project/shared/widgets/indicators/app_loading_indicator.dart';
import 'package:ai_qari_project/features/lessons/widgets/journey_bush_node.dart';
import 'package:ai_qari_project/features/lessons/widgets/model_comparison_cards.dart';

void main() {
  setUpAll(() async {
    for (final name in ['Roboto', 'NotoNaskhArabic']) {
      await (FontLoader(
        name,
      )..addFont(rootBundle.load('fonts/$name-Regular.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  testWidgets(
    'guide never leaks below foliage throughout the eight second loop',
    (tester) async {
      final boundaryKey = GlobalKey();
      final output = Directory('.impeccable/review/lesson-refinements')
        ..createSync(recursive: true);
      Future<List<int>> bottomPixels({String? screenshot}) async =>
          (await tester.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final pixels = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            final bottom = pixels.sublist(96 * image.width * 4);
            if (screenshot != null) {
              File('${output.path}/$screenshot.png').writeAsBytesSync(
                (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!.buffer.asUint8List(),
              );
            }
            image.dispose();
            return bottom;
          }))!;
      Widget node(bool current) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: boundaryKey,
              child: JourneyBushNode(
                number: 2,
                current: current,
                mastered: false,
                locked: false,
                compact: false,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(node(false));
      await tester.pumpAndSettle();
      final baseline = await bottomPixels();
      await tester.pumpWidget(node(true));
      await tester.pump();
      await tester.runAsync(() async {
        await AssetLottie('assets/animations/tumazir_mini/peek.json').load();
      });
      await tester.pump(const Duration(milliseconds: 100));
      final controller =
          tester.widget<LottieBuilder>(find.byType(LottieBuilder)).controller!
              as AnimationController;
      controller.stop();
      for (var frame = 0; frame <= 240; frame += 4) {
        controller.value = frame / 240;
        await tester.pump();
        expect(
          await bottomPixels(
            screenshot: [0, 96, 128, 172, 180, 188, 240].contains(frame)
                ? 'bush-frame-$frame'
                : null,
          ),
          orderedEquals(baseline),
          reason:
              'Character pixels must not appear below foliage at frame $frame',
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'capture readable skeleton, round splash and compact reading card',
    (tester) async {
      final output = Directory('.impeccable/review/lesson-refinements')
        ..createSync(recursive: true);
      final capture = GlobalKey();
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(390, 844), const Size(800, 1100)]) {
        tester.view.physicalSize = size;
        for (final surface in [
          'loading',
          'splash',
          'comparison',
          'comparison-large',
        ]) {
          Widget child;
          if (surface == 'loading') {
            child = const Scaffold(body: SafeArea(child: AppPageLoading()));
          } else if (surface == 'splash') {
            child = const BrandedSplashScreen();
          } else {
            child = Scaffold(
              appBar: AppBar(title: const Text('Your reading')),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ModelComparisonCards(
                  result: {
                    'status': 'ok',
                    'verdict': 'different',
                    'observed_phonemes': 'سَ',
                    'expected_phonemes': 'ثَا',
                    'feedback': 'INTERNAL TEXT MUST NOT APPEAR',
                    'zipformer': {
                      'status': 'ok',
                      'verdict': 'different',
                      'observed_phonemes': 'سَ',
                      'expected_phonemes': 'ثَا',
                    },
                  },
                ),
              ),
            );
          }
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  disableAnimations: true,
                  textScaler: TextScaler.linear(
                    surface == 'comparison-large' ? 2 : 1,
                  ),
                ),
                child: RepaintBoundary(key: capture, child: child),
              ),
            ),
          );
          if (surface == 'splash') {
            await tester.runAsync(() async {
              await precacheImage(
                const AssetImage('assets/images/qari-mint-mark.webp'),
                capture.currentContext!,
              );
              await precacheImage(
                const AssetImage('assets/images/courtyard-masthead-mint.webp'),
                capture.currentContext!,
              );
            });
            await tester.pump(const Duration(milliseconds: 400));
          } else {
            await tester.pumpAndSettle();
          }
          expect(find.text('Preparing your page…'), findsNothing);
          expect(find.text('INTERNAL TEXT MUST NOT APPEAR'), findsNothing);
          if (surface == 'splash') {
            expect(find.byType(ClipOval), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
          await tester.runAsync(() async {
            final image =
                await (capture.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            File(
              '${output.path}/$surface-${size.width.toInt()}.png',
            ).writeAsBytesSync(
              (await image.toByteData(
                format: ui.ImageByteFormat.png,
              ))!.buffer.asUint8List(),
            );
            image.dispose();
          });
        }
      }
    },
  );
}
