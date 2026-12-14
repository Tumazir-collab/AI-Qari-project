import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_6/takhti_6_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_7/takhti_7_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_8/takhti_8_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const expectedDisplayArabic = <String>[
    '\u0628\u064e\u0627',
    '\u0628\u064f\u0648\u06e1\u0627',
    '\u0628\u0650\u06cc\u06e1',
    '\u062a\u064e\u0627',
    '\u062a\u064f\u0648\u06e1\u0627',
    '\u062a\u0650\u06cc\u06e1',
    '\u062b\u064e\u0627',
    '\u062b\u064f\u0648\u06e1\u0627',
    '\u062b\u0650\u06cc\u06e1',
    '\u062d\u064e\u0627',
    '\u062d\u064f\u0648\u06e1\u0627',
    '\u062d\u0650\u06cc\u06e1',
    '\u062e\u064e\u0627',
    '\u062e\u064f\u0648\u06e1\u0627',
    '\u062e\u0650\u06cc\u06e1',
    '\u0631\u064e\u0627',
    '\u0631\u064f\u0648\u06e1\u0627',
    '\u0631\u0650\u06cc\u06e1',
    '\u0632\u064e\u0627',
    '\u0632\u064f\u0648\u06e1\u0627',
    '\u0632\u0650\u06cc\u06e1',
    '\u0637\u064e\u0627',
    '\u0637\u064f\u0648\u06e1\u0627',
    '\u0637\u0650\u06cc\u06e1',
    '\u0638\u064e\u0627',
    '\u0638\u064f\u0648\u06e1\u0627',
    '\u0638\u0650\u06cc\u06e1',
    '\u0641\u064e\u0627',
    '\u0641\u064f\u0648\u06e1\u0627',
    '\u0641\u0650\u06cc\u06e1',
    '\u0647\u064e\u0627',
    '\u0647\u064f\u0648\u06e1\u0627',
    '\u0647\u0650\u06cc\u06e1',
    '\u06cc\u064e\u0627',
    '\u06cc\u064f\u0648\u06e1\u0627',
    '\u06cc\u0650\u06cc\u06e1',
    '\u0621\u064e\u0627',
    '\u0627\u064f\u0648\u06e1\u0627',
    '\u0627\u0650\u06cc\u06e1',
    '\u062c\u064e\u0627',
    '\u062c\u064f\u0648\u06e1\u0627',
    '\u062c\u0650\u06cc\u06e1',
    '\u062f\u064e\u0627',
    '\u062f\u064f\u0648\u06e1\u0627',
    '\u062f\u0650\u06cc\u06e1',
    '\u0630\u064e\u0627',
    '\u0630\u064f\u0648\u06e1\u0627',
    '\u0630\u0650\u06cc\u06e1',
    '\u0633\u064e\u0627',
    '\u0633\u064f\u0648\u06e1\u0627',
    '\u0633\u0650\u06cc\u06e1',
    '\u0634\u064e\u0627',
    '\u0634\u064f\u0648\u06e1\u0627',
    '\u0634\u0650\u06cc\u06e1',
    '\u0635\u064e\u0627',
    '\u0635\u064f\u0648\u06e1\u0627',
    '\u0635\u0650\u06cc\u06e1',
    '\u0636\u064e\u0627',
    '\u0636\u064f\u0648\u06e1\u0627',
    '\u0636\u0650\u06cc\u06e1',
    '\u0639\u064e\u0627',
    '\u0639\u064f\u0648\u06e1\u0627',
    '\u0639\u0650\u06cc\u06e1',
    '\u063a\u064e\u0627',
    '\u063a\u064f\u0648\u06e1\u0627',
    '\u063a\u0650\u06cc\u06e1',
    '\u0642\u064e\u0627',
    '\u0642\u064f\u0648\u06e1\u0627',
    '\u0642\u0650\u06cc\u06e1',
    '\u0643\u064e\u0627',
    '\u0643\u064f\u0648\u06e1\u0627',
    '\u0643\u0650\u06cc\u06e1',
    '\u0644\u064e\u0627',
    '\u0644\u064f\u0648\u06e1\u0627',
    '\u0644\u0650\u06cc\u06e1',
    '\u0645\u064e\u0627',
    '\u0645\u064f\u0648\u06e1\u0627',
    '\u0645\u0650\u06cc\u06e1',
    '\u0646\u064e\u0627',
    '\u0646\u064f\u0648\u06e1\u0627',
    '\u0646\u0650\u06cc\u06e1',
    '\u0648\u064e\u0627',
    '\u0648\u064f\u0648\u06e1\u0627',
    '\u0648\u0650\u06cc\u06e1',
  ];

  test('Takhti 8 Part 1 exists as three balanced explicit pages', () {
    expect(takhtiEightPartOnePages, hasLength(3));
    expect(takhtiEightPartOnePages.map((page) => page.id), [
      'takhti8_page_1',
      'takhti8_page_2',
      'takhti8_page_3',
    ]);
    expect(takhtiEightPartOnePages.map((page) => page.pageNumber), [1, 2, 3]);
    expect(takhtiEightPartOnePages.map((page) => page.cells.length), [
      27,
      30,
      27,
    ]);
    expect(takhtiEightPartOnePages.map((page) => page.rows.length), [9, 10, 9]);
    final sizes = takhtiEightPartOnePages.map((page) => page.cells.length);
    expect(
      sizes.reduce((a, b) => a > b ? a : b) -
          sizes.reduce((a, b) => a < b ? a : b),
      3,
    );
  });

  test('all 84 visible forms match the audited RTL transcription exactly', () {
    expect(takhtiEightPartOneItems, hasLength(84));
    expect(
      takhtiEightPartOneItems.map((item) => item.displayArabic).toList(),
      expectedDisplayArabic,
    );
    expect(
      takhtiEightPartOnePages
          .expand((page) => page.cells)
          .map((cell) => cell.mainArabicDisplay)
          .toList(),
      expectedDisplayArabic,
    );
    expect(
      takhtiEightPartOneItems.map((item) => item.order),
      List.generate(84, (index) => index + 1),
    );
  });

  test('the image-only Zay and Taa row is included without reordering', () {
    expect(expectedDisplayArabic.sublist(18, 24), [
      '\u0632\u064e\u0627',
      '\u0632\u064f\u0648\u06e1\u0627',
      '\u0632\u0650\u06cc\u06e1',
      '\u0637\u064e\u0627',
      '\u0637\u064f\u0648\u06e1\u0627',
      '\u0637\u0650\u06cc\u06e1',
    ]);
    expect(takhtiEightPartOneItems[18].originalReferenceRow, 4);
    expect(takhtiEightPartOneItems[23].originalRtlPosition, 6);
  });

  test('every app row contains exactly three RTL cards', () {
    for (final page in takhtiEightPartOnePages) {
      for (final row in page.rows) {
        expect(row.cells, hasLength(3));
        expect(row.cells.map((cell) => cell.rtlColumn), [1, 2, 3]);
        expect(row.cells.map((cell) => cell.row).toSet(), {row.rowNumber});
      }
    }
  });

  test('displayArabic keeps exact vowels, helper letters, and jazm', () {
    var alifFormCount = 0;
    var jazmFormCount = 0;

    for (final item in takhtiEightPartOneItems) {
      final runes = item.displayArabic.runes.toList();
      expect(runes[1], anyOf(0x064e, 0x064f, 0x0650), reason: item.id);
      final helperLetter = runes[2];

      if (helperLetter == 0x0627) {
        alifFormCount += 1;
        expect(runes, hasLength(3), reason: item.id);
        expect(runes[1], 0x064e, reason: item.id);
        expect(runes, isNot(contains(0x06e1)), reason: item.id);
      } else {
        jazmFormCount += 1;
        expect(
          runes,
          hasLength(helperLetter == 0x0648 ? 5 : 4),
          reason: item.id,
        );
        if (helperLetter == 0x0648) expect(runes.last, 0x0627);
        expect(helperLetter, anyOf(0x0648, 0x06cc), reason: item.id);
        expect(runes[3], 0x06e1, reason: item.id);
      }

      if (runes[1] == 0x064f) {
        expect(helperLetter, 0x0648, reason: item.id);
      }
      if (runes[1] == 0x0650) {
        expect(helperLetter, 0x06cc, reason: item.id);
      }
    }

    expect(alifFormCount, 28);
    expect(jazmFormCount, 56);
  });

  test('project-approved choti yeh remains U+06CC without unwanted dots', () {
    final chotiYehItems = takhtiEightPartOneItems.where(
      (item) => item.displayArabic.runes.elementAt(2) == 0x06cc,
    );
    expect(chotiYehItems, hasLength(28));
    for (final item in chotiYehItems) {
      expect(
        item.displayArabic.runes,
        isNot(contains(0x064a)),
        reason: item.id,
      );
      expect(
        item.displayArabic.runes,
        isNot(contains(0x0649)),
        reason: item.id,
      );
      expect(item.displayArabic, isNot(contains('\u0626')), reason: item.id);
    }
  });

  test('instructional colors remain explicit through the card conversion', () {
    final cellsById = {
      for (final page in takhtiEightPartOnePages)
        for (final cell in page.cells) cell.id: cell,
    };
    final usedGroups = <QaidaColorGroup>{};
    for (final item in takhtiEightPartOneItems) {
      expect(item.displayArabic, isNotEmpty);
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
    'real LessonService runtime retains Part 1 as the first 84 items',
    () async {
      final service = LessonService(
        client: SupabaseClient('http://localhost', 'test-anon-key'),
      );
      final lessonItems = await service.fetchLessonItems(8);
      expect(lessonItems, hasLength(140));
      expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {8});
      expect(
        lessonItems.map((item) => item.itemOrder),
        List.generate(140, (index) => index + 1),
      );
      expect(
        lessonItems.take(84).map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );

      final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
        items: lessonItems,
        currentIndex: 0,
      );
      expect(
        practiceItems.take(84).map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );
    },
  );

  test('both Takhti 8 parts are connected to the written-card runtime', () {
    final screenSource = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    final serviceSource = File(
      'lib/features/lessons/services/lesson_service.dart',
    ).readAsStringSync();
    expect(screenSource, contains('state.takhti.takhtiNumber == 8'));
    expect(screenSource, contains('class _TakhtiEightScreen'));
    expect(screenSource, contains('class TakhtiEightItemGrid'));
    expect(screenSource, contains('cell.mainArabicDisplay'));
    expect(
      screenSource,
      contains('Let us practise Maddah and Leen sounds carefully.'),
    );
    expect(screenSource, contains('takhtiEightPages[activePageIndex]'));
    expect(screenSource, contains('takhtiEightPartTwoPages.length'));
    expect(serviceSource, contains('return catalogLessonItems(takhtiNumber);'));
    expect(screenSource, isNot(contains('TakhtiImageOverlay')));
  });

  test('Part 1 remains the unchanged prefix of the complete Takhti 8', () {
    expect(
      takhtiEightPages.take(3).map((page) => page.id),
      takhtiEightPartOnePages.map((page) => page.id),
    );
    expect(takhtiEightPages.map((page) => page.id), [
      'takhti8_page_1',
      'takhti8_page_2',
      'takhti8_page_3',
      'takhti8_page_4',
      'takhti8_page_5',
    ]);
  });

  test('Takhtis 1 through 7 retain their approved snapshots', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
    expect(takhtiThreePages.single.cells, hasLength(15));
    expect(takhtiSixPages.map((page) => page.cells.length), [30, 24]);
    expect(takhtiSevenPages.map((page) => page.cells.length), [54, 45]);
    expect(takhtiSevenPages.expand((page) => page.cells), hasLength(99));
  });
}
