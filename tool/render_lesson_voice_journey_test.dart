import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets('render peek poses, speech mouth and responsive journey', (
    tester,
  ) async {
    final output = Directory('.impeccable/review/lesson-voices-journey')
      ..createSync(recursive: true);
    final capture = GlobalKey();
    Future<void> save(String path) async {
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
        File(path).writeAsBytesSync(bytes);
        image.dispose();
      });
    }

    final composition = LottieComposition.parseJsonBytes(
      File('assets/animations/tumazir_mini/peek.json').readAsBytesSync(),
    );
    expect(composition.duration, const Duration(seconds: 8));
    final controller = AnimationController(
      vsync: tester,
      duration: composition.duration,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: capture,
            child: ClipRect(
              child: Lottie(
                composition: composition,
                controller: controller,
                animate: false,
                repeat: false,
                width: 512,
                height: 512,
              ),
            ),
          ),
        ),
      ),
    );
    for (final frame in [0, 60, 96, 128, 195, 240]) {
      controller.value = frame / 240;
      await tester.pump();
      await save('${output.path}/peek-$frame.png');
      if (frame == 96) {
        await save('assets/animations/tumazir_mini/posters/peek.png');
      }
      if (frame == 0 || frame == 240) {
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          expect(
            [
              for (var i = 3; i < rgba.length; i += 4) rgba[i],
            ].where((v) => v > 0),
            isEmpty,
            reason: 'Hidden pose must completely leave the clipped stage.',
          );
          image.dispose();
        });
      }
    }
    final idle = LottieComposition.parseJsonBytes(
      File('assets/animations/tumazir_mini/idle.json').readAsBytesSync(),
    );
    for (final openness in [0.0, 1.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: capture,
              child: Lottie(
                composition: idle,
                animate: false,
                width: 256,
                height: 256,
                delegates: LottieDelegates(
                  values: [
                    ValueDelegate.transformOpacity([
                      'Mouth / idle',
                    ], value: openness == 0 ? 100 : 0),
                    ValueDelegate.transformOpacity([
                      'Speech mouth',
                    ], value: openness == 0 ? 0 : 100),
                    ValueDelegate.transformScale([
                      'Speech mouth',
                    ], value: Offset(1, openness)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await save('${output.path}/mouth-$openness.png');
    }
    for (final spec in [
      (390.0, 844.0, 1.0),
      (740.0, 390.0, 1.0),
      (800.0, 1100.0, 1.0),
      (390.0, 844.0, 2.0),
    ]) {
      tester.view.physicalSize = Size(spec.$1, spec.$2);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(spec.$1, spec.$2),
              disableAnimations: true,
              textScaler: TextScaler.linear(spec.$3),
            ),
            child: RepaintBoundary(
              key: capture,
              child: Scaffold(
                appBar: AppBar(title: const Text('Your Takhti Journey')),
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: TakhtiJourneyPath(
                      current: 2,
                      onOpen: (_) {},
                      stages: [
                        for (var i = 1; i <= 10; i++)
                          TakhtiProgress(
                            number: i,
                            totalItems: 30,
                            masteredItems: i == 1 ? 30 : 0,
                            mastered: i == 1,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await save(
        '${output.path}/journey-${spec.$1.toInt()}-${spec.$2.toInt()}-${spec.$3}.png',
      );
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
