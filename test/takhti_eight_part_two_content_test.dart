import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_8/takhti_8_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const expectedDisplayArabic = <String>[
    '\u062a\u064e\u0648\u06e1',
    '\u062a\u064e\u06cc\u06e1',
    '\u062b\u064e\u0648\u06e1',
    '\u062b\u064e\u06cc\u06e1',
    '\u062f\u064e\u0648\u06e1',
    '\u062f\u064e\u06cc\u06e1',
    '\u0630\u064e\u0648\u06e1',
    '\u0630\u064e\u06cc\u06e1',
    '\u0631\u064e\u0648\u06e1',
    '\u0631\u064e\u06cc\u06e1',
    '\u0632\u064e\u0648\u06e1',
    '\u0632\u064e\u06cc\u06e1',
    '\u0633\u064e\u0648\u06e1',
    '\u0633\u064e\u06cc\u06e1',
    '\u0634\u064e\u0648\u06e1',
    '\u0634\u064e\u06cc\u06e1',
    '\u0635\u064e\u0648\u06e1',
    '\u0635\u064e\u06cc\u06e1',
    '\u0636\u064e\u0648\u06e1',
    '\u0636\u064e\u06cc\u06e1',
    '\u0637\u064e\u0648\u06e1',
    '\u0637\u064e\u06cc\u06e1',
    '\u0638\u064e\u0648\u06e1',
    '\u0638\u064e\u06cc\u06e1',
    '\u0644\u064e\u0648\u06e1',
    '\u0644\u064e\u06cc\u06e1',
    '\u0646\u064e\u0648\u06e1',
    '\u0646\u064e\u06cc\u06e1',
    '\u0627\u064e\u0648\u06e1',
    '\u0627\u064e\u06cc\u06e1',
    '\u0628\u064e\u0648\u06e1',
    '\u0628\u064e\u06cc\u06e1',
    '\u062c\u064e\u0648\u06e1',
    '\u062c\u064e\u06cc\u06e1',
    '\u062d\u064e\u0648\u06e1',
    '\u062d\u064e\u06cc\u06e1',
    '\u062e\u064e\u0648\u06e1',
    '\u062e\u064e\u06cc\u06e1',
    '\u0639\u064e\u0648\u06e1',
    '\u0639\u064e\u06cc\u06e1',
    '\u063a\u064e\u0648\u06e1',
    '\u063a\u064e\u06cc\u06e1',
    '\u0641\u064e\u0648\u06e1',
    '\u0641\u064e\u06cc\u06e1',
    '\u0642\u064e\u0648\u06e1',
    '\u0642\u064e\u06cc\u06e1',
    '\u0643\u064e\u0648\u06e1',
    '\u0643\u064e\u06cc\u06e1',
    '\u0645\u064e\u0648\u06e1',
    '\u0645\u064e\u06cc\u06e1',
    '\u0648\u064e\u0648\u06e1',
    '\u0648\u064e\u06cc\u06e1',
    '\u0647\u064e\u0648\u06e1',
    '\u0647\u064e\u06cc\u06e1',
    '\u06cc\u064e\u0648\u06e1',
    '\u06cc\u064e\u06cc\u06e1',
  ];

  test('Takhti 8 Part 2 is two balanced continuation pages', () {
    expect(takhtiEightPartTwoPages, hasLength(2));
    expect(takhtiEightPartTwoPages.map((page) => page.id), [
      'takhti8_page_4',
      'takhti8_page_5',
    ]);
    expect(takhtiEightPartTwoPages.map((page) => page.pageNumber), [4, 5]);
    expect(takhtiEightPartTwoPages.map((page) => page.cells.length), [30, 26]);
    expect(takhtiEightPartTwoPages.map((page) => page.rows.length), [10, 9]);
    expect(takhtiEightPartTwoPageFive.rows.last.cells, hasLength(2));
  });

  test('all 56 supplied forms match the audited RTL transcription exactly', () {
    expect(takhtiEightPartTwoItems, hasLength(56));
    expect(
      takhtiEightPartTwoItems.map((item) => item.displayArabic).toList(),
      expectedDisplayArabic,
    );
    expect(
      takhtiEightPartTwoPages
          .expand((page) => page.cells)
          .map((cell) => cell.mainArabicDisplay)
          .toList(),
      expectedDisplayArabic,
    );
    expect(
      takhtiEightPartTwoItems.map((item) => item.order),
      List.generate(56, (index) => index + 85),
    );
  });

  test('the final centred reference row remains RTL yeh-waw then yeh-yeh', () {
    expect(expectedDisplayArabic.sublist(54), [
      '\u06cc\u064e\u0648\u06e1',
      '\u06cc\u064e\u06cc\u06e1',
    ]);
    expect(takhtiEightPartTwoItems[54].originalReferenceRow, 10);
    expect(takhtiEightPartTwoItems[54].originalRtlPosition, 1);
    expect(takhtiEightPartTwoItems[55].originalRtlPosition, 2);
  });

  test('every item preserves fatha, a Leen letter, and jazm', () {
    var wawCount = 0;
    var yehCount = 0;

    for (final item in takhtiEightPartTwoItems) {
      final runes = item.displayArabic.runes.toList();
      expect(runes, hasLength(4), reason: item.id);
      expect(runes[1], 0x064e, reason: item.id);
      expect(runes[2], anyOf(0x0648, 0x06cc), reason: item.id);
      expect(runes[3], 0x06e1, reason: item.id);
      if (runes[2] == 0x0648) {
        wawCount += 1;
      } else {
        yehCount += 1;
      }
    }

    expect(wawCount, 28);
    expect(yehCount, 28);
  });

  test('instructional colours remain explicit through card conversion', () {
    final cellsById = {
      for (final page in takhtiEightPartTwoPages)
        for (final cell in page.cells) cell.id: cell,
    };
    final usedGroups = <QaidaColorGroup>{};

    for (final item in takhtiEightPartTwoItems) {
      expect(item.colorGroups, hasLength(item.displayArabic.runes.length));
      expect(
        cellsById[item.id]!.semanticColorData
            .map((area) => area.colorGroup)
            .toList(),
        item.colorGroups,
        reason: item.id,
      );
      usedGroups.addAll(item.colorGroups);
    }

    expect(usedGroups, {
      QaidaColorGroup.black,
      QaidaColorGroup.darkRed,
      QaidaColorGroup.purple,
      QaidaColorGroup.green,
    });
  });

  test(
    'LessonService and practice flattening expose the complete Takhti 8',
    () async {
      final service = LessonService(
        client: SupabaseClient('http://localhost', 'test-anon-key'),
      );
      final lessonItems = await service.fetchLessonItems(8);

      expect(lessonItems, hasLength(140));
      expect(
        lessonItems.skip(84).map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );
      expect(
        lessonItems.map((item) => item.itemOrder),
        List.generate(140, (index) => index + 1),
      );

      final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
        items: lessonItems,
        currentIndex: 84,
      );
      expect(
        practiceItems.skip(84).map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );
      for (final item in practiceItems.skip(84)) {
        expect(item.displayLabel, isNot(contains('t8_p2_item_')));
        expect(item.displayLabel, isNot(contains('/')));
      }
    },
  );

  test('Part 2 is wired into the existing Takhti 8 screen and navigation', () {
    final screenSource = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    final serviceSource = File(
      'lib/features/lessons/services/lesson_service.dart',
    ).readAsStringSync();

    expect(screenSource, contains('takhtiEightPages[activePageIndex]'));
    expect(screenSource, contains('pageCount: takhtiEightPages.length'));
    expect(screenSource, contains("'Takhti 8 - Part \${_isPartOne ? 1 : 2}'"));
    expect(screenSource, contains('takhtiEightPartTwoPages.length'));
    expect(serviceSource, contains('return catalogLessonItems(takhtiNumber);'));
  });
}
