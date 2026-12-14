import 'dart:io';
import 'dart:ui';

import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const approvedTakhtiThreeDisplay = [
    'الٓمّٓ',
    'الٓمّٓصٓ',
    'الٓرٰ',
    'الٓمّٓرٰ',
    'كٓهٰيٰعٓصٓ',
    'طٰهٰ',
    'طٰسٓمّٓ',
    'طٰسٓ',
    'يٰسٓ',
    'صٓ',
    'حٰمٓ',
    'حٰمٓ',
    'عٓسٓقٓ',
    'قٓ',
    'نٓ',
  ];

  const approvedTakhtiThreeGuides = [
    'الم',
    'المص',
    'الر',
    'المر',
    'كهيعص',
    'طه',
    'طسم',
    'طس',
    'يس',
    'ص',
    'حم',
    'حم',
    'عسق',
    'ق',
    'ن',
  ];

  test('Takhti 3 contains the ordered sample Murakkabat as card data', () {
    expect(takhtiThreePages, hasLength(1));
    expect(
      takhtiThreePage.cells.map((cell) => cell.mainArabicDisplay),
      approvedTakhtiThreeDisplay,
    );
  });

  test('Takhti 3 display strings preserve madd shadda and khari zabar', () {
    final allText = takhtiThreePage.cells
        .map((cell) => cell.mainArabicDisplay)
        .join();

    expect(allText, contains('\u0653')); // bari madd / maddah
    expect(allText, contains('\u0651')); // shadda
    expect(allText, contains('\u0670')); // khari zabar / dagger alif

    expect(
      takhtiThreePage.cells.first.mainArabicDisplay.runes,
      contains(0x0653),
    );
    expect(
      takhtiThreePage.cells.first.mainArabicDisplay.runes,
      contains(0x0651),
    );
    expect(
      takhtiThreePage.cells.first.mainArabicDisplay.runes,
      isNot(contains(0x0670)),
    );
    expect(takhtiThreePage.cells[6].mainArabicDisplay, 'طٰسٓمّٓ');
    expect(takhtiThreePage.cells[12].mainArabicDisplay, 'عٓسٓقٓ');
  });

  test('Takhti 3 keeps guide Huruf separate from exact display Arabic', () {
    for (var index = 0; index < takhtiThreePage.cells.length; index += 1) {
      final cell = takhtiThreePage.cells[index];
      final guideText = cell.helperGlyphs.map((glyph) => glyph.text).join();

      expect(cell.mainArabicDisplay, approvedTakhtiThreeDisplay[index]);
      expect(guideText, approvedTakhtiThreeGuides[index]);
      expect(cell.helperGlyphs, hasLength(cell.semanticColorData.length));
      expect(cell.needsManualConfirmation, isFalse);
    }
  });

  test('Takhti 3 cell metadata is stable and normalized', () {
    final ids = <String>{};
    for (final cell in takhtiThreePage.cells) {
      expect(ids.add(cell.id), isTrue);
      expect(cell.id, startsWith('takhti_3/takhti3_page_1/'));
      expect(cell.pageId, 'takhti3_page_1');
      expect(cell.audioKey, cell.id);
      expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
      expect(cell.helperGlyphs, isNotEmpty);
      expect(cell.mainArabicDisplay.trim(), isNotEmpty);
      _expectNormalized(cell.normalizedRect);
    }
  });

  test('Takhti 3 colour mapping follows the sample semantic groups', () {
    final colorsByText = {
      for (final cell in takhtiThreePage.cells)
        '${cell.row}:${cell.mainArabicDisplay}': [
          for (final area in cell.semanticColorData) area.colorGroup,
        ],
    };

    expect(colorsByText['1:الٓمّٓ'], [r, b, p]);
    expect(colorsByText['1:الٓمّٓصٓ'], [b, p, p, g]);
    expect(colorsByText['2:كٓهٰيٰعٓصٓ'], [p, b, dr, b, g]);
    expect(colorsByText['3:يٰسٓ'], [p, b]);
    expect(colorsByText['4:عٓسٓقٓ'], [p, b, g]);
  });

  test('Takhti 3 lesson items remain one practice item per card', () {
    final lessonItems = takhtiThreeLessonItems();
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );

    expect(lessonItems, hasLength(takhtiThreePage.cells.length));
    expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {3});
    expect(
      lessonItems.first.arabicText,
      takhtiThreePage.cells.first.mainArabicDisplay,
    );
    expect(lessonItems.first.arabicText.runes, contains(0x0653));
    expect(lessonItems.first.arabicText.runes, contains(0x0651));
    expect(lessonItems.first.arabicText.runes, isNot(contains(0x0670)));
    expect(practiceItems, hasLength(lessonItems.length));
    expect(practiceItems.first.arabicText, 'الٓمّٓ');
    expect(practiceItems.first.id, '${takhtiThreePage.cells.first.id}-0');
  });

  test('Takhti 3 screen uses card renderer without image overlay code', () {
    final source = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();

    expect(source, contains('_TakhtiThreeScreen'));
    expect(source, contains('TakhtiTwoItemGrid'));
    expect(source, contains('ConnectedQaidaArabic'));
    expect(source, contains('maxCrossAxisExtent: 220'));
    expect(source, contains('mainAxisExtent: 190'));
    expect(source, contains('_takhtiThreeArabicFontSize'));
    expect(source, contains('_TakhtiGuideGlyphRow'));
    expect(source, isNot(contains('TakhtiImageOverlay')));
    expect(source, isNot(contains('_ScaledTakhtiHotspot')));
    expect(source, isNot(contains('showCalibrationBorders')));
    expect(source, isNot(contains("label: 'Exercise'")));
    expect(source, isNot(contains("label: 'Revision'")));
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
