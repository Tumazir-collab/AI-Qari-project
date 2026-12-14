import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  testWidgets('render and verify the butterfly visitor timeline', (
    tester,
  ) async {
    final bytes = File(
      'assets/animations/tumazir_mini/butterfly.json',
    ).readAsBytesSync();
    final composition = LottieComposition.parseJsonBytes(bytes);
    expect(composition.duration, const Duration(seconds: 10));
    final controller = AnimationController(
      vsync: tester,
      duration: composition.duration,
    );
    addTearDown(controller.dispose);
    final capture = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: capture,
            child: Lottie(
              composition: composition,
              controller: controller,
              animate: false,
              repeat: false,
              width: 512,
              height: 512,
              fit: BoxFit.contain,
              frameRate: FrameRate.max,
            ),
          ),
        ),
      ),
    );
    final dir = Directory('.impeccable/review/butterfly-visitor/frames')
      ..createSync(recursive: true);
    final images = <String>{};
    for (var frame = 0; frame <= 300; frame += 2) {
      controller.value = frame / 300;
      await tester.pump();
      await tester.runAsync(() async {
        final image =
            await (capture.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        expect(image.width, 512);
        expect(image.height, 512);
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        for (var pixel = 0; pixel < 512; pixel++) {
          for (final index in [
            pixel,
            511 * 512 + pixel,
            pixel * 512,
            pixel * 512 + 511,
          ]) {
            expect(
              rgba[index * 4 + 3],
              0,
              reason: 'Clipped artwork at frame $frame',
            );
          }
        }
        final occupied = rgba.where((channel) => channel != 0).length;
        expect(occupied, greaterThan(1000));
        var visitorPixels = 0;
        for (var y = 0; y < 230; y++) {
          for (var x = 376; x < 512; x++) {
            if (rgba[(y * 512 + x) * 4 + 3] > 0) visitorPixels++;
          }
        }
        if (frame <= 60 || frame >= 196) {
          expect(
            visitorPixels,
            0,
            reason: 'Visitor must be absent during waiting',
          );
        } else if (frame == 84) {
          expect(
            visitorPixels,
            greaterThan(100),
            reason: 'Visitor must arrive visibly',
          );
        }
        final png = (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
        images.add(base64Encode(png));
        File(
          '${dir.path}/frame-${frame.toString().padLeft(3, '0')}.png',
        ).writeAsBytesSync(png);
        if (frame == 120) {
          File(
            'assets/animations/tumazir_mini/posters/butterfly.png',
          ).writeAsBytesSync(png);
        }
        image.dispose();
      });
    }
    expect(
      images.length,
      greaterThan(100),
      reason: 'The native timeline must visibly animate',
    );
    expect(tester.takeException(), isNull);
    File(
      '.impeccable/review/butterfly-visitor/render-validation.json',
    ).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'renderer': 'Flutter native Lottie',
        'duration_seconds': 10,
        'frames_checked': 151,
        'unique_frames': images.length,
        'unclipped_transparent_edges': true,
        'visitor_arrives_and_leaves': true,
        'poster_frame': 120,
        'physical_device_tested': false,
      }),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
