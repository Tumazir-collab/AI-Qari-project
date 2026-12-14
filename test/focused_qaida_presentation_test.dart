import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';

void main() {
  setUpAll(() async {
    for (final font in ['Roboto', 'NotoNaskhArabic', 'AmiriQuran']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
    }
  });

  test(
    'Takhti 12 kasra paints below the letter when paired with shadda',
    () async {
      const size = 280;
      const padding = 12.0;
      const style = ConnectedQaidaArabic.focusedTextStyle;

      Future<({List<int> alpha, double baseline})> paint(String text) async {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.rtl,
        )..layout();
        final baseline =
            padding +
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), const Offset(padding, padding));
        painter.dispose();
        final picture = recorder.endRecording();
        final image = picture.toImageSync(size, size);
        try {
          final rgba = (await image.toByteData())!.buffer.asUint8List();
          return (
            alpha: [for (var i = 3; i < rgba.length; i += 4) rgba[i]],
            baseline: baseline,
          );
        } finally {
          image.dispose();
          picture.dispose();
        }
      }

      final shadda = await paint('بّ');
      final both = await paint('بِّ');
      final addedRows = <int>{};
      for (var i = 0; i < both.alpha.length; i++) {
        if (both.alpha[i] - shadda.alpha[i] > 64) addedRows.add(i ~/ size);
      }
      expect(addedRows, isNotEmpty);
      expect(addedRows, everyElement(greaterThan(both.baseline)));
    },
  );

  for (final width in [360.0, 430.0]) {
    for (final selection in [0, 4]) {
      testWidgets(
        'Takhti 3 group $selection preserves names/colors at ${width.toInt()}dp',
        (tester) async {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final item = catalogPracticeItems(3)[selection];
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                home: Scaffold(
                  appBar: AppBar(title: Text('Practice ${item.displayLabel}')),
                  body: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FocusedLetterDisplay(item: item, height: 300),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final renderer = tester.widget<ConnectedQaidaArabic>(
            find.byType(ConnectedQaidaArabic),
          );
          final source = catalogCell(3, item.lessonId)!;
          expect(renderer.cell, same(source));
          expect(renderer.focused, isTrue);
          expect(renderer.locked, isFalse);
          expect(find.text(item.displayLabel), findsOneWidget);
          final text = tester
              .widgetList<Text>(
                find.descendant(
                  of: find.byType(ConnectedQaidaArabic),
                  matching: find.byType(Text),
                ),
              )
              .firstWhere((t) => t.textSpan != null);
          final spans = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
          expect(
            spans.map((span) => span.style?.color),
            source.semanticColorData.map(
              (area) =>
                  QaidaHurufColorResolver.hurufColorForGroup(area.colorGroup),
            ),
          );
          final glyph = tester.getRect(
            find.byKey(const ValueKey('focused-letter-glyph-region')),
          );
          final label = tester.getRect(
            find.byKey(const ValueKey('focused-letter-label-region')),
          );
          expect(glyph.bottom, lessThan(label.top));
          expect(tester.takeException(), isNull);
          if (Platform.environment['QARI_CAPTURE_READING_FIX'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory('build/reading-qa').createSync(recursive: true);
              File(
                'build/reading-qa/takhti3-$selection-${width.toInt()}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        },
      );
    }
  }
  for (final takhti in [2, 4, 5, 6, 7, 8, 9, 10]) {
    testWidgets('Takhti $takhti focused card retains source presentation', (
      tester,
    ) async {
      final item = catalogPracticeItems(takhti).first;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: FocusedLetterDisplay(item: item, height: 300)),
        ),
      );
      await tester.pumpAndSettle();
      final renderer = tester.widget<ConnectedQaidaArabic>(
        find.byType(ConnectedQaidaArabic),
      );
      expect(renderer.cell.mainArabicDisplay, item.arabicText);
      expect(renderer.cell.semanticColorData, isNotEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  test('Takhtis 11–16 have one color per rune and use the Qaida palette', () {
    for (var number = 11; number <= 16; number++) {
      for (final cell in catalogTakhtiPages(
        number,
      ).expand((page) => page.cells)) {
        expect(
          cell.semanticColorData,
          hasLength(cell.mainArabicDisplay.runes.length),
        );
        final colors = cell.semanticColorData
            .map((area) => area.colorGroup)
            .toSet();
        expect(colors, isNot(contains(QaidaColorGroup.black)), reason: cell.id);
        if (cell.mainArabicDisplay.characters.length > 1) {
          expect(colors.length, greaterThan(1), reason: cell.id);
        }
      }
    }
  });

  for (final (takhti, index, width, height) in [
    (11, 4, 320.0, 240.0),
    (12, 1, 320.0, 240.0),
    (13, 18, 320.0, 240.0),
    (13, 24, 320.0, 240.0),
    (13, 45, 320.0, 240.0),
    (13, 51, 320.0, 240.0),
    (16, 6, 320.0, 240.0),
    (16, 0, 320.0, 240.0),
    (16, 0, 390.0, 285.0),
    (16, 10, 390.0, 285.0),
  ]) {
    testWidgets(
      'Takhti $takhti item $index centers its colored Arabic at ${width.toInt()}dp',
      (tester) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final boundary = GlobalKey();
        final item = catalogPracticeItems(takhti)[index];
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: RepaintBoundary(
                  key: boundary,
                  child: FocusedLetterDisplay(item: item, height: height),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final measurement = tester.widget<FutureBuilder<double>>(
          find.byWidgetPredicate((widget) => widget is FutureBuilder<double>),
        );
        await tester.runAsync(() => measurement.future!);
        await tester.pumpAndSettle();
        final card = tester.getRect(
          find.byKey(const ValueKey('focused-letter-display')),
        );
        final label = find.byKey(const ValueKey('focused-letter-label-region'));
        expect(label, findsNothing);
        final ink = await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
          final image = await render.toImage();
          try {
            if (Platform.environment['QARI_CAPTURE_CARD_FIX']
                case final directory?) {
              final png = (await image.toByteData(
                format: ui.ImageByteFormat.png,
              ))!;
              Directory(directory).createSync(recursive: true);
              File(
                '$directory/takhti$takhti-$index-${width.toInt()}.png',
              ).writeAsBytesSync(png.buffer.asUint8List());
            }
            final pixels = (await image.toByteData())!.buffer.asUint8List();
            final palette = QaidaHurufColors.legend
                .map((color) => color.displayColor.toARGB32() & 0xffffff)
                .toSet();
            final paintedColors = <int>{};
            var top = image.height;
            var bottom = -1;
            for (var y = 2; y < image.height - 2; y++) {
              for (var x = 8; x < image.width - 8; x++) {
                final pixel = 4 * (y * image.width + x);
                final rgb =
                    (pixels[pixel] << 16) |
                    (pixels[pixel + 1] << 8) |
                    pixels[pixel + 2];
                if (palette.contains(rgb)) paintedColors.add(rgb);
                if (pixels[pixel] + pixels[pixel + 1] + pixels[pixel + 2] <
                    500) {
                  if (y < top) top = y;
                  bottom = y;
                }
              }
            }
            return (
              top: top.toDouble(),
              bottom: bottom.toDouble(),
              colors: paintedColors,
            );
          } finally {
            image.dispose();
          }
        });
        expect(ink, isNotNull);
        expect(ink!.bottom, greaterThan(ink.top));
        expect(ink.colors.length, greaterThan(1));
        expect(ink.top, greaterThanOrEqualTo(12));
        expect((ink.top + ink.bottom) / 2, closeTo(card.height / 2, 24));
        expect(ink.bottom, lessThan(card.height - 12));
      },
    );
  }

  for (final ordinal in [46, 52]) {
    testWidgets('Takhti 13 word $ordinal keeps its full hamza in both cards', (
      tester,
    ) async {
      final item = catalogPracticeItems(13)[ordinal - 1];
      final cell = catalogCell(13, item.lessonId)!;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 288,
                  height: 106,
                  child: TakhtiTwoItemTile(
                    cell: cell,
                    item: item,
                    takhtiNumber: 13,
                    isPreview: true,
                  ),
                ),
                SizedBox(width: 288, child: FocusedLetterDisplay(item: item)),
              ],
            ),
          ),
        ),
      );
      final arabicWidgets = find.byType(ConnectedQaidaArabic);
      expect(arabicWidgets, findsNWidgets(2));
      for (var index = 0; index < 2; index++) {
        final text = tester.widget<Text>(
          find.descendant(
            of: arabicWidgets.at(index),
            matching: find.byType(Text),
          ),
        );
        final span = text.textSpan! as TextSpan;
        final style = span.children!.first.style!;
        expect(span.toPlainText(), item.arabicText);
        final measured = await tester.runAsync(() async {
          final expected = await _inkBelowBaseline(
            TextSpan(text: item.arabicText, style: style),
            style.fontSize!,
          );
          final actual = await _inkBelowBaseline(span, style.fontSize!);
          return (actual, expected);
        });
        final (actual, expected) = measured!;
        expect(expected, isNotEmpty);
        expect(actual.containsAll(expected), isTrue);
      }
    });
  }
}

Future<Set<int>> _inkBelowBaseline(TextSpan span, double fontSize) async {
  const padding = 24.0;
  final painter = TextPainter(text: span, textDirection: TextDirection.rtl)
    ..layout();
  final width = (painter.width + 2 * padding).ceil();
  final height = (painter.height + 2 * padding).ceil();
  final baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final firstRow = (padding + baseline + fontSize * 0.08).ceil();
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Offset(padding, padding));
  final picture = recorder.endRecording();
  painter.dispose();
  final image = picture.toImageSync(width, height);
  try {
    final pixels = (await image.toByteData())!.buffer.asUint8List();
    return {
      for (var offset = firstRow * width; offset < width * height; offset++)
        if (pixels[4 * offset + 3] >= 120) offset,
    };
  } finally {
    image.dispose();
    picture.dispose();
  }
}
