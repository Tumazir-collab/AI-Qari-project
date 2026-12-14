import 'dart:ui' show Rect;

import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter/material.dart' hide Rect;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Arabic color runs follow each lesson and preserve joined hamza', (
    tester,
  ) async {
    const groups = [
      QaidaColorGroup.red,
      QaidaColorGroup.black,
      QaidaColorGroup.purple,
      QaidaColorGroup.blue,
      QaidaColorGroup.green,
    ];
    const cases = [
      (3, 'ئَتِب', ['ئَ', 'تِ', 'ب'], [0, 1, 2]),
      (7, 'ئَتِب', ['ئ', 'َ', 'ت', 'ِ', 'ب'], [0, 1, 2, 3, 4]),
      (11, 'ئَتِب', ['ئَتِ', 'ب'], [0, 4]),
      (11, 'ئَ ب', ['ئَ', ' ', 'ب'], [0, 2, 3]),
      (11, 'بئَ', ['ب', 'ئَ'], [0, 1]),
      (3, 'بَتُثِج حخ', ['بَ', 'تُ', 'ثِ', 'ج', ' ', 'ح', 'خ'], [0, 1, 2, 3, 4, 4, 4]),
    ];
    for (final (number, text, pieces, colors) in cases) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: ConnectedQaidaArabic(
              cell: TakhtiCell(
                id: 'test',
                pageId: 'first',
                row: 1,
                rtlColumn: 1,
                normalizedRect: Rect.zero,
                audioKey: 'key',
                mainArabicDisplay: text,
                semanticColorData: [
                  for (final color in groups) TakhtiColorArea(colorGroup: color),
                ],
              ),
              locked: false,
              takhtiNumber: number,
            ),
          ),
        ),
      );
      final rich = tester.widget<Text>(find.byType(Text));
      final spans = (rich.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(spans.map((span) => span.text), pieces, reason: text);
      expect(
        spans.map((span) => span.style!.color),
        colors.map((i) => QaidaHurufColorResolver.hurufColorForGroup(groups[i])),
        reason: text,
      );
    }
  });
}
