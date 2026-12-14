import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_6/takhti_6_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/takhti_page.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/widgets/buttons/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const expectedPageOneList = [
    'اَبَدًا',
    'اَحَدٌ',
    'اَخَذَ',
    'اَذِنَ',
    'اَمَرَ',
    'اَنَا',
    'بَخِلَ',
    'بَرَرَةٍ',
    'جَعَلَ',
    'جَمَعَ',
    'حَسَدَ',
    'حَشَرَ',
    'خَشِيَ',
    'خَلَقَ',
    'خُلِقَ',
    'ذَكَرَ',
    'رَفَعَ',
    'رَقَبَةٍ',
    'سُرُرٌ',
    'سَفَرَةٍ',
    'صُحُفًا',
    'وَسَطًا',
    'طَبَقٍ',
    'طَبَقًا',
    'طُوًى',
    'عَبَسَ',
    'عَدَلَ',
    'عَلَقٍ',
    'عَمَدٍ',
    'عِنَبًا',
  ];

  const expectedPageOneRows = [
    [
      'اَبَدًا',
      'اَحَدٌ',
      'اَخَذَ',
      'اَذِنَ',
      'اَمَرَ',
      'اَنَا',
      'بَخِلَ',
      'بَرَرَةٍ',
      'جَعَلَ',
      'جَمَعَ',
    ],
    [
      'حَسَدَ',
      'حَشَرَ',
      'خَشِيَ',
      'خَلَقَ',
      'خُلِقَ',
      'ذَكَرَ',
      'رَفَعَ',
      'رَقَبَةٍ',
      'سُرُرٌ',
      'سَفَرَةٍ',
    ],
    [
      'صُحُفًا',
      'وَسَطًا',
      'طَبَقٍ',
      'طَبَقًا',
      'طُوًى',
      'عَبَسَ',
      'عَدَلَ',
      'عَلَقٍ',
      'عَمَدٍ',
      'عِنَبًا',
    ],
  ];

  const expectedPageTwoRows = [
    [
      'غَبَرَةٌ',
      'فَعَلَ',
      'قَتَرَةٌ',
      'قُتِلَ',
      'قَدَرَ',
      'قُرِئَ',
      'قَسَمٌ',
      'كَبَدٍ',
    ],
    [
      'كُتُبٌ',
      'كَسَبَ',
      'كَفَرَ',
      'كُفُوًا',
      'لُبَدًا',
      'لُمَزَةٍ',
      'لَهَبٍ',
      'مَسَدٍ',
    ],
    [
      'نَخِرَةً',
      'وَجَدَ',
      'وَسَقَ',
      'وَقَبَ',
      'وَلَدَ',
      'وَهَبَ',
      'هُمَزَةٍ',
      'هُدًى',
    ],
  ];

  const expectedPageTwoList = [
    'غَبَرَةٌ',
    'فَعَلَ',
    'قَتَرَةٌ',
    'قُتِلَ',
    'قَدَرَ',
    'قُرِئَ',
    'قَسَمٌ',
    'كَبَدٍ',
    'كُتُبٌ',
    'كَسَبَ',
    'كَفَرَ',
    'كُفُوًا',
    'لُبَدًا',
    'لُمَزَةٍ',
    'لَهَبٍ',
    'مَسَدٍ',
    'نَخِرَةً',
    'وَجَدَ',
    'وَسَقَ',
    'وَقَبَ',
    'وَلَدَ',
    'وَهَبَ',
    'هُمَزَةٍ',
    'هُدًى',
  ];

  test('Takhti 6 contains exactly two pages and no Page 3', () {
    expect(takhtiSixPages, hasLength(2));
    expect(takhtiSixPages.map((page) => page.id), [
      'takhti6_page_1',
      'takhti6_page_2',
    ]);
    expect(takhtiSixPages.map((page) => page.pageNumber), [1, 2]);
    expect(
      takhtiSixPages.map((page) => page.id),
      isNot(contains('takhti6_page_3')),
    );
  });

  test('Takhti 6 Page 1 approved content is rebuilt from scratch', () {
    expect(takhtiSixPageOne.rows, hasLength(3));
    expect(takhtiSixPageOne.cells, hasLength(30));
    for (final row in takhtiSixPageOne.rows) {
      expect(row.cells, hasLength(10));
    }
    expect(
      takhtiSixPageOne.rows
          .map(
            (row) => row.cells.map((cell) => cell.mainArabicDisplay).toList(),
          )
          .toList(),
      expectedPageOneRows,
    );
    expect(
      takhtiSixPageOne.cells.map((cell) => cell.mainArabicDisplay).toList(),
      expectedPageOneList,
    );
  });

  test('Takhti 6 Page 1 preserves Harakat and is not normalized', () {
    expect(takhtiSixPageOne.cells.first.mainArabicDisplay, 'اَبَدًا');
    expect(takhtiSixPageOne.cells[7].mainArabicDisplay, 'بَرَرَةٍ');
    expect(takhtiSixPageOne.cells[19].mainArabicDisplay, 'سَفَرَةٍ');
    expect(takhtiSixPageOne.cells[24].mainArabicDisplay, 'طُوًى');
    expect(takhtiSixPageOne.cells[29].mainArabicDisplay, 'عِنَبًا');
    expect(takhtiSixPageOne.cells.first.mainArabicDisplay, isNot('ابدا'));
    expect(takhtiSixPageOne.cells[19].mainArabicDisplay, isNot('سفرة'));
    expect(takhtiSixPageOne.cells[24].mainArabicDisplay, isNot('طوى'));
  });

  test('Takhti 6 Page 2 has exactly three rows and twenty-four items', () {
    expect(takhtiSixPageTwo.id, 'takhti6_page_2');
    expect(takhtiSixPageTwo.pageNumber, 2);
    expect(takhtiSixPageTwo.rows, hasLength(3));
    expect(takhtiSixPageTwo.cells, hasLength(24));
    for (final row in takhtiSixPageTwo.rows) {
      expect(row.cells, hasLength(8));
    }
  });

  test('Takhti 6 Page 2 row and flattened order matches the reference', () {
    expect(
      takhtiSixPageTwo.rows
          .map(
            (row) => row.cells.map((cell) => cell.mainArabicDisplay).toList(),
          )
          .toList(),
      expectedPageTwoRows,
    );
    expect(
      takhtiSixPageTwo.cells.map((cell) => cell.mainArabicDisplay).toList(),
      expectedPageTwoList,
    );
    expect(takhtiSixPageTwo.cells.first.mainArabicDisplay, 'غَبَرَةٌ');
    expect(takhtiSixPageTwo.cells.last.mainArabicDisplay, 'هُدًى');
  });

  test(
    'Takhti 6 Page 2 preserves Harakat and Tanween without simplification',
    () {
      expect(takhtiSixPageTwo.cells.map((cell) => cell.mainArabicDisplay), [
        'غَبَرَةٌ',
        'فَعَلَ',
        'قَتَرَةٌ',
        'قُتِلَ',
        'قَدَرَ',
        'قُرِئَ',
        'قَسَمٌ',
        'كَبَدٍ',
        'كُتُبٌ',
        'كَسَبَ',
        'كَفَرَ',
        'كُفُوًا',
        'لُبَدًا',
        'لُمَزَةٍ',
        'لَهَبٍ',
        'مَسَدٍ',
        'نَخِرَةً',
        'وَجَدَ',
        'وَسَقَ',
        'وَقَبَ',
        'وَلَدَ',
        'وَهَبَ',
        'هُمَزَةٍ',
        'هُدًى',
      ]);
      expect(takhtiSixPageTwo.cells[0].mainArabicDisplay, isNot('غبرة'));
      expect(takhtiSixPageTwo.cells[2].mainArabicDisplay, isNot('قدرة'));
      expect(takhtiSixPageTwo.cells[23].mainArabicDisplay, isNot('هدى'));
    },
  );

  test('Takhti 6 Page 2 metadata and colors are explicit', () {
    final ids = <String>{};
    for (final row in takhtiSixPageTwo.rows) {
      for (final cell in row.cells) {
        expect(ids.add(cell.id), isTrue);
        expect(cell.id, startsWith('takhti_6/takhti6_page_2/'));
        expect(cell.pageId, 'takhti6_page_2');
        expect(cell.row, row.rowNumber);
        expect(cell.rtlColumn, inInclusiveRange(1, 8));
        expect(cell.mainArabicDisplay.trim(), isNotEmpty);
        expect(cell.semanticColorData, isNotEmpty);
        expect(
          cell.semanticColorData.length,
          cell.mainArabicDisplay.runes.length,
        );
        expect(cell.audioKey, cell.id);
        expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
        _expectNormalized(cell.normalizedRect);
      }
    }
  });

  test('Takhti 6 Page 1 metadata and colors are explicit', () {
    final ids = <String>{};
    for (final row in takhtiSixPageOne.rows) {
      for (final cell in row.cells) {
        expect(ids.add(cell.id), isTrue);
        expect(cell.id, startsWith('takhti_6/takhti6_page_1/'));
        expect(cell.pageId, 'takhti6_page_1');
        expect(cell.row, row.rowNumber);
        expect(cell.rtlColumn, inInclusiveRange(1, 10));
        expect(cell.mainArabicDisplay.trim(), isNotEmpty);
        expect(cell.semanticColorData, isNotEmpty);
        expect(
          cell.semanticColorData.length,
          cell.mainArabicDisplay.runes.length,
        );
        expect(cell.audioKey, cell.id);
        expect(cell.displayMode, ArabicDisplayMode.singleConnectedUnit);
        _expectNormalized(cell.normalizedRect);
      }
    }
  });

  test('Takhti 6 lesson items flatten Page 1 then Page 2 exactly', () {
    final lessonItems = takhtiSixLessonItems();
    expect(lessonItems, hasLength(54));
    expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {6});
    expect(lessonItems.map((item) => item.arabicText).toList(), [
      ...expectedPageOneList,
      ...expectedPageTwoList,
    ]);
  });

  testWidgets('Takhti 6 Page 2 wraps every three items onto the next row', (
    tester,
  ) async {
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: takhtiSixLessonItems(),
      currentIndex: 0,
    );
    final itemByLessonId = {
      for (final item in practiceItems) item.lessonId: item,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              TakhtiSixPagedRows(
                page: takhtiSixPageTwo,
                title: 'Takhti 6',
                subtitle: 'Page 2 of 2',
                takhtiNumber: 6,
                itemByLessonId: itemByLessonId,
                onItemTap: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(grid.physics, isA<NeverScrollableScrollPhysics>());
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(24));
    for (final word in expectedPageTwoList) {
      expect(find.text(word, findRichText: true), findsOneWidget);
    }
  });

  testWidgets('Takhti 6 Page 1 wraps all thirty items into ten rows of three', (
    tester,
  ) async {
    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: takhtiSixLessonItems(),
      currentIndex: 0,
    );
    final itemByLessonId = {
      for (final item in practiceItems) item.lessonId: item,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              TakhtiSixPagedRows(
                page: takhtiSixPageOne,
                title: 'Takhti 6',
                subtitle: 'Page 1 of 2',
                takhtiNumber: 6,
                itemByLessonId: itemByLessonId,
                onItemTap: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(grid.physics, isA<NeverScrollableScrollPhysics>());
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(30));
    for (final word in expectedPageOneList) {
      expect(find.text(word, findRichText: true), findsOneWidget);
    }
  });

  testWidgets('Takhti 6 page navigation exposes two-page flow', (tester) async {
    var pageIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TakhtiPageNavigation(
            activePageIndex: pageIndex,
            pageCount: 2,
            onPageChanged: (index) => pageIndex = index,
          ),
        ),
      ),
    );
    expect(find.text('Page 1 of 2'), findsOneWidget);
    final previousButton = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Previous'),
    );
    expect(previousButton.onPressed, isNull);

    await tester.tap(find.widgetWithText(AppButton, 'Next'));
    expect(pageIndex, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TakhtiPageNavigation(
            activePageIndex: 1,
            pageCount: 2,
            onPageChanged: (index) => pageIndex = index,
          ),
        ),
      ),
    );
    expect(find.text('Page 2 of 2'), findsOneWidget);
    final finalNext = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Next'),
    );
    expect(finalNext.onPressed, isNull);
    expect(find.text('Continue'), findsNothing);

    await tester.tap(find.widgetWithText(AppButton, 'Previous'));
    expect(pageIndex, 0);
  });

  test('Takhti 6 runtime source is connected without image overlay code', () {
    final service = File(
      'lib/features/lessons/services/lesson_service.dart',
    ).readAsStringSync();
    final screen = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();

    expect(service, contains('catalogLessonItems'));
    expect(screen, contains('_TakhtiSixScreen'));
    expect(screen, contains('takhtiSixPages'));
    expect(screen, contains('TakhtiSixPagedRows'));
    expect(screen, contains('SliverGridDelegateWithFixedCrossAxisCount'));
    expect(screen, contains('ConnectedQaidaArabic'));
    expect(screen, isNot(contains('TakhtiImageOverlay')));
    expect(screen, isNot(contains('_ScaledTakhtiHotspot')));
  });

  test('Earlier Takhtis keep their approved item counts and anchors', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiOneItems.first.arabic, 'ا');
    expect(takhtiOneItems.last.arabic, 'ے');
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
    expect(takhtiThreePage.cells, hasLength(15));
    expect(takhtiThreePage.cells.first.mainArabicDisplay, 'الٓمّٓ');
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
