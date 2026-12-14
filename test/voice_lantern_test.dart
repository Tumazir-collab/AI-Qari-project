import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/widgets/voice_lantern.dart';
import 'package:ai_qari_project/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  testWidgets('real input changes light while reduced motion stays still', (
    tester,
  ) async {
    final key = GlobalKey();
    Future<Uint8List> frame(
      double level, {
      bool reduced = false,
      bool visible = true,
      bool recording = true,
      bool held = false,
      bool checking = false,
      bool enabled = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: TickerMode(
              enabled: visible,
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: VoiceLantern(
                    recording: recording,
                    held: held,
                    assessing: checking,
                    enabled: enabled,
                    level: level,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getSize(find.byType(VoiceLantern)), const Size(112, 112));
      return (await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes!.buffer.asUint8List();
      }))!;
    }

    final idle = await frame(0, recording: false);
    final pressing = await frame(
      0,
      recording: false,
      held: true,
      enabled: false,
    );
    final quiet = await frame(0);
    expect(pressing, isNot(orderedEquals(idle)));
    expect(quiet, orderedEquals(pressing));
    final loud = await frame(1);
    expect(loud, isNot(orderedEquals(quiet)));
    final reducedQuiet = await frame(0, reduced: true);
    final reducedLoud = await frame(1, reduced: true);
    expect(reducedQuiet, orderedEquals(reducedLoud));
    final hiddenQuiet = await frame(0, visible: false);
    final hiddenLoud = await frame(1, visible: false);
    expect(hiddenQuiet, orderedEquals(hiddenLoud));
    await frame(double.nan);
    final checking = await frame(
      0,
      recording: false,
      checking: true,
      enabled: false,
    );
    expect(
      await frame(0, recording: false, checking: true, enabled: false),
      isNot(orderedEquals(checking)),
    );
    final still = await frame(
      0,
      recording: false,
      checking: true,
      reduced: true,
    );
    expect(
      await frame(0, recording: false, checking: true, reduced: true),
      orderedEquals(still),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('lantern states are decorative and fit the existing control', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: const ColoredBox(
                color: AppColors.appBackground,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VoiceLantern(recording: false, assessing: false, level: 0),
                    VoiceLantern(recording: true, assessing: false, level: 1),
                    VoiceLantern(recording: false, assessing: true, level: 0),
                    VoiceLantern(
                      recording: false,
                      assessing: false,
                      level: 0,
                      enabled: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    for (final lantern in find.byType(VoiceLantern).evaluate()) {
      expect(
        find.descendant(
          of: find.byWidget(lantern.widget),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
    }
    expect(find.byIcon(Icons.mic_rounded), findsNWidgets(3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
    if (Platform.environment['QARI_CAPTURE_WOW'] == '1') {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final output = Directory('build/wow-review')
          ..createSync(recursive: true);
        File(
          '${output.path}/voice-lantern-states.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
