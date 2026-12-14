import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/features/lessons/data/takhti_9/takhti_9_content.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const flagged = [4, 8, 12, 14, 16, 34, 50, 52, 64, 68, 87, 89, 98, 101];

  setUpAll(() async {
    await Future.wait([
      (FontLoader(
        'AmiriQuran',
      )..addFont(rootBundle.load('fonts/AmiriQuran-Regular.ttf'))).load(),
      (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load(),
    ]);
  });

  testWidgets('flagged Takhti 9 words render with their full marks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1240, 1450);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundaryKey = GlobalKey();

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Wrap(
              children: [
                for (final word in flagged)
                  SizedBox(
                    width: 410,
                    height: 280,
                    child: Column(
                      children: [
                        Text('Word $word'),
                        Expanded(
                          child: Center(
                            child: ConnectedQaidaArabic(
                              cell: takhtiNineItems[word - 1].toCell(
                                pageId: 'visual_check',
                                appRow: 1,
                                appRtlPosition: 1,
                                appRowCount: 1,
                              ),
                              locked: false,
                              takhtiNumber: 9,
                              focused: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConnectedQaidaArabic), findsNWidgets(flagged.length));
    expect(tester.takeException(), isNull);

    if (Platform.environment['QARI_CAPTURE_TAKHTI9'] == '1') {
      await tester.runAsync(() async {
        final image =
            await (boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        const path = 'build/reading-qa/takhti9-flagged.png';
        File(path).parent.createSync(recursive: true);
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
