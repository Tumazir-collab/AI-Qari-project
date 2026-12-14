import 'dart:io';
import 'dart:ui';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart'
    show takhtiTwoPages;
import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart'
    show takhtiThreePage;
import 'package:ai_qari_project/features/lessons/data/takhti_4/takhti_4_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pageTwoRows = [
    ['رَ', 'رِ', 'رُ'],
    ['طَ', 'طِ', 'طُ'],
    ['دَ', 'دِ', 'دُ'],
    ['تَ', 'تِ', 'تُ'],
    ['صَ', 'صِ', 'صُ'],
    ['سَ', 'سِ', 'سُ'],
    ['زَ', 'زِ', 'زُ'],
    ['ظَ', 'ظِ', 'ظُ'],
  ];
  const pageTwoItems = [
    'رَ',
    'رِ',
    'رُ',
    'طَ',
    'طِ',
    'طُ',
    'دَ',
    'دِ',
    'دُ',
    'تَ',
    'تِ',
    'تُ',
    'صَ',
    'صِ',
    'صُ',
    'سَ',
    'سِ',
    'سُ',
    'زَ',
    'زِ',
    'زُ',
    'ظَ',
    'ظِ',
    'ظُ',
  ];
  const pageTwoIds = [
    't4_p2_raa_fatha',
    't4_p2_raa_kasra',
    't4_p2_raa_damma',
    't4_p2_taa_emphatic_fatha',
    't4_p2_taa_emphatic_kasra',
    't4_p2_taa_emphatic_damma',
    't4_p2_daal_fatha',
    't4_p2_daal_kasra',
    't4_p2_daal_damma',
    't4_p2_taa_fatha',
    't4_p2_taa_kasra',
    't4_p2_taa_damma',
    't4_p2_saad_fatha',
    't4_p2_saad_kasra',
    't4_p2_saad_damma',
    't4_p2_seen_fatha',
    't4_p2_seen_kasra',
    't4_p2_seen_damma',
    't4_p2_zaa_fatha',
    't4_p2_zaa_kasra',
    't4_p2_zaa_damma',
    't4_p2_zaa_emphatic_fatha',
    't4_p2_zaa_emphatic_kasra',
    't4_p2_zaa_emphatic_damma',
  ];
  const formerPageTwoRows = [
    ['ذَ', 'ذِ', 'ذُ', 'ثَ', 'ثِ', 'ثُ'],
    ['فَ', 'فِ', 'فُ', 'وَ', 'وِ', 'وُ'],
    ['بَ', 'بِ', 'بُ', 'مَ', 'مِ', 'مُ'],
  ];

  test('Takhti 4 runtime mapping has exactly three ordered pages', () {
    expect(takhtiFourPages, hasLength(3));
    expect(takhtiFourPages.map((page) => page.id), [
      'takhti4_page_1',
      'takhti4_page_2',
      'takhti4_page_3',
    ]);
    expect(takhtiFourPages.map((page) => page.pageNumber), [1, 2, 3]);
    expect(takhtiFourPages.map((page) => page.cells.length), [42, 24, 18]);
    expect(takhtiFourPages.map((page) => page.rows.length), [7, 8, 3]);
  });

  test('Takhti 4 page 2 is the exact reset dataset', () {
    final pageTwo = takhtiFourPages[1];
    final actualItems = pageTwo.cells
        .map((cell) => cell.mainArabicDisplay)
        .toList();

    expect(pageTwo.rows, hasLength(8));
    expect(pageTwo.rows.map((row) => row.cells.length), [
      3,
      3,
      3,
      3,
      3,
      3,
      3,
      3,
    ]);
    expect(actualItems, pageTwoItems);
    for (var index = 0; index < pageTwoRows.length; index += 1) {
      expect(
        pageTwo.rows[index].cells.map((cell) => cell.mainArabicDisplay),
        pageTwoRows[index],
      );
    }
  });

  test('Takhti 4 page 2 has no old or extra items', () {
    final actualItems = takhtiFourPages[1].cells
        .map((cell) => cell.mainArabicDisplay)
        .toList();
    const disallowedItems = [
      'شَ',
      'شِ',
      'شُ',
      'فَ',
      'فِ',
      'فُ',
      'وَ',
      'وِ',
      'وُ',
      'بَ',
      'بِ',
      'بُ',
      'مَ',
      'مِ',
      'مُ',
      'ذَ',
      'ذِ',
      'ذُ',
      'ثَ',
      'ثِ',
      'ثُ',
    ];

    expect(actualItems, pageTwoItems);
    for (final item in disallowedItems) {
      expect(actualItems, isNot(contains(item)));
    }
  });

  test('Takhti 4 page 2 uses approved IDs and explicit colors', () {
    final pageTwo = takhtiFourPages[1];

    expect(pageTwo.cells.map((cell) => cell.id), pageTwoIds);
    expect(
      pageTwo.cells.map((cell) => cell.semanticColorData.single.colorGroup),
      [
        p,
        dr,
        b,
        g,
        g,
        g,
        b,
        dr,
        b,
        p,
        dr,
        b,
        g,
        g,
        g,
        g,
        g,
        g,
        p,
        dr,
        b,
        g,
        g,
        g,
      ],
    );
  });

  test('Takhti 4 page 2 preserves harakat and exact letter identity', () {
    const expectedBaseLetters = [
      0x0631,
      0x0631,
      0x0631,
      0x0637,
      0x0637,
      0x0637,
      0x062F,
      0x062F,
      0x062F,
      0x062A,
      0x062A,
      0x062A,
      0x0635,
      0x0635,
      0x0635,
      0x0633,
      0x0633,
      0x0633,
      0x0632,
      0x0632,
      0x0632,
      0x0638,
      0x0638,
      0x0638,
    ];
    const expectedMarks = [
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
      0x064E,
      0x0650,
      0x064F,
    ];
    final pageTwo = takhtiFourPages[1].cells;

    expect(pageTwo, hasLength(24));
    for (var index = 0; index < pageTwo.length; index += 1) {
      final runes = pageTwo[index].mainArabicDisplay.runes.toList();
      expect(runes, [expectedBaseLetters[index], expectedMarks[index]]);
      expect(runes, hasLength(2));
      expect(pageTwo[index].helperGlyphs, isEmpty);
      expect(pageTwo[index].needsManualConfirmation, isFalse);
    }
    expect(expectedMarks.where((mark) => mark == 0x064E), hasLength(8));
    expect(expectedMarks.where((mark) => mark == 0x0650), hasLength(8));
    expect(expectedMarks.where((mark) => mark == 0x064F), hasLength(8));
  });

  test('Takhti 4 page 3 is unchanged and still holds the moved old page', () {
    final pageThree = takhtiFourPages[2];
    expect(pageThree.id, 'takhti4_page_3');
    expect(pageThree.pageNumber, 3);
    expect(
      pageThree.cells.map((cell) => cell.mainArabicDisplay),
      formerPageTwoRows.expand((row) => row).toList(),
    );
    expect(
      pageThree.cells.map((cell) => cell.id),
      everyElement(startsWith('takhti_4/takhti4_page_3/')),
    );
  });

  test('Takhti 4 lesson and practice items render marked display Arabic', () {
    final lessonItems = takhtiFourLessonItems();
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );

    expect(lessonItems, hasLength(84));
    expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {4});
    expect(lessonItems[42].arabicText, 'رَ');
    expect(lessonItems[65].arabicText, 'ظُ');
    expect(practiceItems[42].arabicText, 'رَ');
    expect(practiceItems[65].arabicText, 'ظُ');
    expect(practiceItems.first.displayLabel, 'a');
    expect(
      practiceItems.map((item) => item.displayLabel),
      everyElement(
        allOf(
          isNot(contains('takhti_4/')),
          isNot(contains('_page_')),
          isNot(matches(RegExp(r'r\d+_c\d+'))),
        ),
      ),
    );
  });

  test('Takhti 4 screen uses the card renderer and display Arabic field', () {
    for (final page in takhtiFourPages) {
      for (final cell in page.cells) {
        expect(cell.pageId, page.id);
        expect(cell.audioKey, cell.id);
        expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
        _expectNormalized(cell.normalizedRect);
      }
    }

    final source = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    expect(source, contains('_TakhtiFourScreen'));
    expect(source, contains('takhtiFourPages'));
    expect(source, contains('TakhtiTwoItemGrid'));
    expect(source, contains('takhtiNumber: 4'));
    expect(source, contains('cell.mainArabicDisplay'));
    expect(source, isNot(contains('TakhtiImageOverlay')));
    expect(source, isNot(contains('_ScaledTakhtiHotspot')));
  });

  test('Takhti 4 progress uses current stable content IDs', () {
    final pageTwoIds = takhtiFourPages[1].cells.map((cell) => cell.id);
    final source = File(
      'lib/features/lessons/services/lesson_session_service.dart',
    ).readAsStringSync();

    expect(pageTwoIds, contains('t4_p2_raa_fatha'));
    expect(pageTwoIds.toSet(), hasLength(pageTwoIds.length));
    expect(source, isNot(contains('_migrateTakhtiFourPageTwoSession')));
    expect(source, isNot(contains('_migrateTakhtiFourPageTwoProgressRows')));
  });

  test('Takhti 1, Takhti 2, and Takhti 3 remain unchanged', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
    expect(takhtiThreePage.cells, hasLength(15));
  });
}

void _expectNormalized(Rect rect) {
  expect(rect.left, inInclusiveRange(0, 1));
  expect(rect.top, inInclusiveRange(0, 1));
  expect(rect.right, inInclusiveRange(0, 1));
  expect(rect.bottom, inInclusiveRange(0, 1));
  expect(rect.width, greaterThan(0));
  expect(rect.height, greaterThan(0));
}
