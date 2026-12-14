import 'dart:io';
import 'dart:ui';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart'
    show takhtiTwoPages;
import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart'
    show takhtiThreePage;
import 'package:ai_qari_project/features/lessons/data/takhti_4/takhti_4_content.dart'
    show takhtiFourPages;
import 'package:ai_qari_project/features/lessons/data/takhti_5/takhti_5_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const approvedGroups = [
    ['مًا', 'مٍ', 'مٌ'],
    ['بًا', 'بٍ', 'بٌ'],
    ['وًا', 'وٍ', 'وٌ'],
    ['فًا', 'فٍ', 'فٌ'],
    ['ثًا', 'ثٍ', 'ثٌ'],
    ['ذًی', 'ذٍ', 'ذٌ'],
    ['ظًا', 'ظٍ', 'ظٌ'],
    ['زًا', 'زٍ', 'زٌ'],
    ['سًا', 'سٍ', 'سٌ'],
    ['صًا', 'صٍ', 'صٌ'],
    ['ةً', 'تٍ', 'تٌ'],
    ['دًی', 'دٍ', 'دٌ'],
    ['طًا', 'طٍ', 'طٌ'],
    ['رًا', 'رٍ', 'رٌ'],
    ['نًا', 'نٍ', 'نٌ'],
    ['لًا', 'لٍ', 'لٌ'],
    ['ضًا', 'ضٍ', 'ضٌ'],
    ['یًا', 'یٍ', 'یٌ'],
    ['شًا', 'شٍ', 'شٌ'],
    ['جًا', 'جٍ', 'جٌ'],
    ['كًا', 'كٍ', 'كٌ'],
    ['قًا', 'قٍ', 'قٌ'],
    ['خًا', 'خٍ', 'خٌ'],
    ['غًا', 'غٍ', 'غٌ'],
    ['حًا', 'حٍ', 'حٌ'],
    ['عًا', 'عٍ', 'عٌ'],
    ['هًا', 'هٍ', 'هٌ'],
    ['ءً', 'ءٍ', 'ءٌ'],
  ];

  test('Takhti 5 has one user-facing page with 84 items', () {
    expect(takhtiFivePages, hasLength(1));
    expect(takhtiFivePage.id, 'takhti5_page_1');
    expect(takhtiFivePage.pageNumber, 1);
    expect(takhtiFivePage.rows, hasLength(14));
    expect(takhtiFivePage.rows.map((row) => row.cells.length), [
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
      6,
    ]);
    expect(takhtiFivePage.cells, hasLength(84));
    expect(takhtiFivePage.cells.first.id, 'takhti_5/takhti5_page_1/item_01');
    expect(takhtiFivePage.cells.last.id, 'takhti_5/takhti5_page_1/item_84');
  });

  test('Takhti 5 approved groups are exact and in runtime order', () {
    final groups = takhtiFiveGroups();
    expect(groups, hasLength(28));
    expect(groups.map((group) => group.length), everyElement(3));
    expect(
      groups
          .map((group) => group.map((cell) => cell.mainArabicDisplay).toList())
          .toList(),
      approvedGroups,
    );
    expect(
      takhtiFivePage.cells.map((cell) => cell.mainArabicDisplay).toList(),
      approvedGroups.expand((group) => group).toList(),
    );
  });

  test('Takhti 5 preserves Tanween order and explicit supports', () {
    for (final group in takhtiFiveGroups()) {
      final forms = group.map((cell) => cell.mainArabicDisplay).toList();
      expect(forms[0].runes, contains(0x064B));
      expect(forms[1].runes, contains(0x064D));
      expect(forms[2].runes, contains(0x064C));
      expect(tanweenTypeForTakhtiFiveCell(group[0]), TanweenType.fathatain);
      expect(tanweenTypeForTakhtiFiveCell(group[1]), TanweenType.kasratain);
      expect(tanweenTypeForTakhtiFiveCell(group[2]), TanweenType.dammatain);
      expect(forms[0].runes.where((rune) => rune == 0x064B), hasLength(1));
      expect(forms[1].runes.where((rune) => rune == 0x064D), hasLength(1));
      expect(forms[2].runes.where((rune) => rune == 0x064C), hasLength(1));
      expect(forms[1].runes, isNot(contains(0x064E)));
      expect(forms[2].runes, isNot(contains(0x064F)));
    }

    const supportingAlifForms = [
      'مًا',
      'بًا',
      'وًا',
      'فًا',
      'ثًا',
      'ظًا',
      'زًا',
      'سًا',
      'صًا',
      'طًا',
      'رًا',
      'نًا',
      'لًا',
      'ضًا',
      'یًا',
      'شًا',
      'جًا',
      'كًا',
      'قًا',
      'خًا',
      'غًا',
      'حًا',
      'عًا',
      'هًا',
    ];
    for (final form in supportingAlifForms) {
      expect(form.runes, contains(0x0627));
      expect(
        takhtiFivePage.cells.map((cell) => cell.mainArabicDisplay),
        contains(form),
      );
    }

    final specialForms = {
      'takhti_5/takhti5_page_1/item_16': 'ذًی',
      'takhti_5/takhti5_page_1/item_31': 'ةً',
      'takhti_5/takhti5_page_1/item_34': 'دًی',
    };
    for (final entry in specialForms.entries) {
      final cell = takhtiFivePage.cells.singleWhere(
        (cell) => cell.id == entry.key,
      );
      expect(cell.mainArabicDisplay, entry.value);
      expect(cell.mainArabicDisplay.runes, contains(0x064B));
      expect(cell.mainArabicDisplay.runes, isNot(contains(0x0627)));
    }
    expect(_codePoints(specialForms['takhti_5/takhti5_page_1/item_16']!), [
      0x0630,
      0x064B,
      0x06CC,
    ]);
    expect(_codePoints(specialForms['takhti_5/takhti5_page_1/item_31']!), [
      0x0629,
      0x064B,
    ]);
    expect(_codePoints(specialForms['takhti_5/takhti5_page_1/item_34']!), [
      0x062F,
      0x064B,
      0x06CC,
    ]);
  });

  test('Takhti 5 uses dedicated Tanween marks with no duplicate Harakat', () {
    for (final group in takhtiFiveGroups()) {
      _expectOnlyExpectedTanween(
        group[0],
        expectedTanween: 0x064B,
        forbiddenSingleMark: 0x064E,
      );
      _expectOnlyExpectedTanween(
        group[1],
        expectedTanween: 0x064D,
        forbiddenSingleMark: 0x0650,
      );
      _expectOnlyExpectedTanween(
        group[2],
        expectedTanween: 0x064C,
        forbiddenSingleMark: 0x064F,
      );
    }
  });

  test('Takhti 5 has explicit colors and no old 24-item page structure', () {
    expect(takhtiFivePage.cells, hasLength(84));
    expect(takhtiFivePages, hasLength(1));
    expect(
      takhtiFivePage.cells.map((cell) => cell.semanticColorData.length),
      everyElement(1),
    );
    expect(takhtiFivePage.cells.map((cell) => cell.tanweenColorGroup).toSet(), {
      r,
    });
    expect(
      takhtiFivePage.cells
          .map((cell) => cell.semanticColorData.single.colorGroup)
          .toSet(),
      containsAll([b, dr, p, g]),
    );
    expect(takhtiFivePage.cells.map((cell) => cell.pageId).toSet(), {
      'takhti5_page_1',
    });
    expect(
      takhtiFivePage.cells.map((cell) => cell.id),
      isNot(contains(startsWith('takhti_5/takhti5_page_2/'))),
    );
  });

  test('Takhti 5 Choti Yaa and special Fathatain code points are exact', () {
    final yLikeItems = takhtiFivePage.cells
        .where(
          (cell) => cell.mainArabicDisplay.runes.any(
            (rune) =>
                rune == 0x064A ||
                rune == 0x06CC ||
                rune == 0x0649 ||
                rune == 0x06D2 ||
                rune == 0x0626,
          ),
        )
        .toList();

    expect(yLikeItems.map((cell) => cell.id).toList(), [
      'takhti_5/takhti5_page_1/item_16',
      'takhti_5/takhti5_page_1/item_34',
      'takhti_5/takhti5_page_1/item_52',
      'takhti_5/takhti5_page_1/item_53',
      'takhti_5/takhti5_page_1/item_54',
    ]);

    for (final cell in yLikeItems) {
      expect(cell.mainArabicDisplay.runes, isNot(contains(0x064A)));
      expect(cell.mainArabicDisplay.runes, isNot(contains(0x0626)));
      expect(cell.mainArabicDisplay.runes, contains(0x06CC));
    }

    final audit = {
      for (final cell in yLikeItems) cell.id: cell.mainArabicDisplay,
    };
    expect(audit['takhti_5/takhti5_page_1/item_16'], 'ذًی');
    expect(audit['takhti_5/takhti5_page_1/item_34'], 'دًی');
    expect(audit['takhti_5/takhti5_page_1/item_52'], 'یًا');
    expect(audit['takhti_5/takhti5_page_1/item_53'], 'یٍ');
    expect(audit['takhti_5/takhti5_page_1/item_54'], 'یٌ');

    final taa = takhtiFivePage.cells.singleWhere(
      (cell) => cell.id == 'takhti_5/takhti5_page_1/item_31',
    );
    expect(taa.mainArabicDisplay, 'ةً');
    expect(_codePoints(taa.mainArabicDisplay), [0x0629, 0x064B]);
    expect(taa.mainArabicDisplay.runes, isNot(contains(0x0627)));
    expect(taa.mainArabicDisplay.runes, contains(0x0629));
  });

  test('Takhti 5 lesson and practice items render display Arabic', () {
    final lessonItems = takhtiFiveLessonItems();
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );

    expect(lessonItems, hasLength(84));
    expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {5});
    expect(lessonItems.first.arabicText, 'مًا');
    expect(lessonItems.last.arabicText, 'ءٌ');
    expect(practiceItems.first.arabicText, 'مًا');
    expect(practiceItems.last.arabicText, 'ءٌ');
  });

  test('Takhti 5 screen uses one card grid and display Arabic field', () {
    for (final cell in takhtiFivePage.cells) {
      expect(cell.mainArabicDisplay.trim(), isNotEmpty);
      expect(cell.mainArabicDisplay.runes.length, greaterThan(1));
      expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
      _expectNormalized(cell.normalizedRect);
    }

    final source = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    expect(source, contains('_TakhtiFiveScreen'));
    expect(source, contains('takhtiFivePage'));
    expect(source, contains('TakhtiTwoItemGrid'));
    expect(source, contains('takhtiNumber: 5'));
    expect(source, contains('cell.mainArabicDisplay'));
    expect(source, contains('maxCrossAxisExtent: 148'));
    expect(source, contains('mainAxisExtent: 158'));
    expect(source, contains('mainAxisSpacing: 10'));
    expect(source, contains('crossAxisSpacing: 10'));
    expect(source, contains('_takhtiFiveArabicFontSize'));
    expect(source, isNot(contains('_takhtiFiveArabicSpans')));
    expect(source, isNot(contains('tanweenOverlay')));
    expect(source, isNot(contains('markOverlay')));
    expect(source, isNot(contains('TakhtiImageOverlay')));
    expect(source, isNot(contains('_ScaledTakhtiHotspot')));
  });

  test('Items requiring manual verification are explicit', () {
    final manualItems = takhtiFivePage.cells
        .where((cell) => cell.needsManualConfirmation)
        .map((cell) => cell.mainArabicDisplay)
        .toList();
    expect(manualItems, ['ءً', 'ءٍ', 'ءٌ']);
  });

  test('Earlier Takhtis remain unchanged', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
    expect(takhtiThreePage.cells, hasLength(15));
    expect(takhtiFourPages.map((page) => page.cells.length), [42, 24, 18]);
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

List<int> _codePoints(String value) => value.runes.toList();

void _expectOnlyExpectedTanween(
  TakhtiCell cell, {
  required int expectedTanween,
  required int forbiddenSingleMark,
}) {
  final runes = cell.mainArabicDisplay.runes.toList();
  expect(runes.where((rune) => rune == expectedTanween), hasLength(1));
  expect(runes, isNot(contains(forbiddenSingleMark)));

  final forbiddenDuplicates = [
    [0x064E, 0x064E],
    [0x0650, 0x0650],
    [0x064F, 0x064F],
  ];
  for (final duplicate in forbiddenDuplicates) {
    expect(_containsAdjacentRunes(runes, duplicate), isFalse);
  }

  const singleMarkForTanween = {0x064B: 0x064E, 0x064D: 0x0650, 0x064C: 0x064F};
  for (final entry in singleMarkForTanween.entries) {
    if (runes.contains(entry.key)) {
      expect(runes, isNot(contains(entry.value)));
    }
  }
}

bool _containsAdjacentRunes(List<int> runes, List<int> pair) {
  for (var index = 0; index < runes.length - 1; index += 1) {
    if (runes[index] == pair[0] && runes[index + 1] == pair[1]) {
      return true;
    }
  }
  return false;
}
