import 'dart:ui';
import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Takhti 2 contains three ordered card pages with stable IDs', () {
    expect(takhtiTwoPages, hasLength(3));
    expect(takhtiTwoPages.map((page) => page.id), [
      'takhti2_page_1',
      'takhti2_page_2',
      'takhti2_page_3',
    ]);
    expect(takhtiTwoPages.map((page) => page.pageNumber), [1, 2, 3]);
  });

  test('Takhti 2 card data is stable and normalized', () {
    final ids = <String>{};
    for (final page in takhtiTwoPages) {
      expect(page.cells, isNotEmpty);
      for (final cell in page.cells) {
        expect(ids.add(cell.id), isTrue);
        expect(cell.id, startsWith('takhti_2/${page.id}/'));
        expect(cell.pageId, page.id);
        expect(cell.row, greaterThan(0));
        expect(cell.rtlColumn, inInclusiveRange(1, 5));
        expect(cell.audioKey, cell.id);
        expect(cell.mainArabicDisplay.trim(), isNotEmpty);
        expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
        _expectNormalized(cell.normalizedRect);
      }
    }
  });

  test('Takhti 2 card counts are defined for every page', () {
    expect(takhtiTwoPages[0].cells, hasLength(35));
    expect(takhtiTwoPages[1].cells, hasLength(50));
    expect(takhtiTwoPages[2].cells, hasLength(42));
  });

  test('Takhti 2 lesson items are full connected Arabic display values', () {
    final lessonItems = takhtiTwoLessonItems();
    final cellIds = [
      for (final page in takhtiTwoPages)
        for (final cell in page.cells) cell.id,
    ];
    final mainDisplays = [
      for (final page in takhtiTwoPages)
        for (final cell in page.cells) cell.mainArabicDisplay,
    ];

    expect(lessonItems.map((item) => item.id), cellIds);
    expect(lessonItems.map((item) => item.arabicText), mainDisplays);
    expect(takhtiTwoPages.first.cells[3].mainArabicDisplay, 'با');
    expect(takhtiTwoPages.first.cells[4].mainArabicDisplay, 'لا');
    expect(
      lessonItems.map((item) => item.arabicText).join(' '),
      isNot(contains('  ')),
    );
  });

  test('reviewed Takhti 2 forms keep the requested letter identities', () {
    const expected = <int, String>{
      8: 'لح',
      11: 'ک',
      12: 'ك',
      14: 'كب',
      15: 'كا',
      18: 'تكث',
      33: 'ثس',
      35: 'تح',
      45: 'يى',
      53: 'ثثل',
      58: 'ثثن',
      70: 'بة',
      73: 'نته',
      77: 'بہم',
      81: 'خذ',
      104: 'ء',
      106: 'غر',
      110: 'تغذ',
      123: 'مـ',
      124: 'حم',
      125: 'لم',
      126: 'تمـ',
      127: 'تمت',
    };
    final cells = [for (final page in takhtiTwoPages) ...page.cells];
    for (final entry in expected.entries) {
      final cell = cells[entry.key - 1];
      expect(cell.mainArabicDisplay, entry.value, reason: 'Word ${entry.key}');
      expect(
        cell.semanticColorData,
        hasLength(entry.value.runes.length),
        reason: 'Word ${entry.key} colours',
      );
    }
    expect(cells[10].mainArabicDisplay.runes.single, 0x06A9);
    expect(cells[11].mainArabicDisplay.runes.single, 0x0643);
    expect(cells[122].mainArabicDisplay.runes.last, 0x0640);
  });

  test('Takhti 2 cards remain one tappable practice item each', () {
    final lessonItems = takhtiTwoLessonItems();
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );

    expect(practiceItems, hasLength(lessonItems.length));
    expect(practiceItems.first.lessonId, takhtiTwoPages.first.cells.first.id);
    expect(practiceItems.first.id, '${takhtiTwoPages.first.cells.first.id}-0');
  });

  test('Takhti 2 screen exposes the card grid renderer', () {
    final source = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();

    expect(source, contains('class TakhtiTwoItemGrid'));
    expect(source, contains('class TakhtiTwoItemTile'));
    expect(source, contains('ConnectedQaidaArabic'));
    expect(source, contains('TextSpan'));
    expect(source, isNot(contains('class TakhtiImageOverlay')));
    expect(source, isNot(contains('BoxFit.contain')));
    expect(source, isNot(contains('_ScaledTakhtiHotspot')));
  });

  test('Takhti 1 remains unchanged', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiOneItems.first.arabic, 'ا');
    expect(takhtiOneItems.last.arabic, 'ے');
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
