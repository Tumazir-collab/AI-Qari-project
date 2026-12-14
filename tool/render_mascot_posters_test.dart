import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  testWidgets('render every expression poster at its authored still pose', (
    tester,
  ) async {
    final capture = GlobalKey();
    final pose = AlwaysStoppedAnimation<double>(.4);
    for (final mood in QariMascotMood.values) {
      final clip = LottieComposition.parseJsonBytes(
        File(QariMascot.assetFor(mood)).readAsBytesSync(),
      );
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: capture,
            child: Lottie(
              composition: clip,
              controller: pose,
              width: 512,
              height: 512,
              frameRate: FrameRate.composition,
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          QariMascot.posterFor(mood),
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
