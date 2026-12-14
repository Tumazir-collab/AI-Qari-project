import 'package:ai_qari_project/features/lessons/data/takhti_4/takhti_4_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final fontLoader = FontLoader('AmiriQuran')
      ..addFont(rootBundle.load('fonts/AmiriQuran-Regular.ttf'));
    await fontLoader.load();
  });

  testWidgets('Takhti 4 page 1 renders marked cards without labels', (
    tester,
  ) async {
    await _pumpTakhtiFourGrid(tester, pageIndex: 0, width: 360);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(42));
    expect(find.byType(Image), findsNothing);
    expect(find.text('Exercise'), findsNothing);
    expect(find.text('Revision'), findsNothing);
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti4_page_1.png'),
    );
  });

  testWidgets('Takhti 4 page 2 renders marked cards without clipping', (
    tester,
  ) async {
    await _pumpTakhtiFourGrid(tester, pageIndex: 1, width: 360, height: 1500);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(24));
    expect(find.text('Exercise'), findsNothing);
    expect(find.text('Revision'), findsNothing);
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti4_page_2.png'),
    );
  });

  testWidgets('Takhti 4 moved page 3 renders marked cards without clipping', (
    tester,
  ) async {
    await _pumpTakhtiFourGrid(tester, pageIndex: 2, width: 360);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(18));
    expect(find.text('Exercise'), findsNothing);
    expect(find.text('Revision'), findsNothing);
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti4_page_3.png'),
    );
  });

  testWidgets('Takhti 4 page navigation moves 1 to 2 to 3', (tester) async {
    var activePageIndex = 0;

    Future<void> pumpNavigation() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return TakhtiPageNavigation(
                  activePageIndex: activePageIndex,
                  pageCount: takhtiFourPages.length,
                  onPageChanged: (index) {
                    setState(() => activePageIndex = index);
                  },
                );
              },
            ),
          ),
        ),
      );
    }

    await pumpNavigation();
    expect(find.text('Page 1 of 3'), findsOneWidget);
    expect(
      tester
          .widget<AppButton>(find.widgetWithText(AppButton, 'Previous'))
          .onPressed,
      isNull,
    );

    await tester.tap(find.widgetWithText(AppButton, 'Next'));
    await tester.pump();
    expect(find.text('Page 2 of 3'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, 'Next'));
    await tester.pump();
    expect(find.text('Page 3 of 3'), findsOneWidget);
    final finalNext = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Next'),
    );
    expect(finalNext.onPressed, isNull);
    expect(find.text('Continue'), findsNothing);

    await tester.tap(find.widgetWithText(AppButton, 'Previous'));
    await tester.pump();
    expect(find.text('Page 2 of 3'), findsOneWidget);
  });
}

Future<void> _pumpTakhtiFourGrid(
  WidgetTester tester, {
  required int pageIndex,
  required double width,
  double? height,
}) async {
  if (height != null) {
    await tester.binding.setSurfaceSize(Size(width, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
    items: takhtiFourLessonItems(),
    currentIndex: 0,
  );
  final itemByLessonId = {
    for (final item in practiceItems) item.lessonId: item,
  };
  final page = takhtiFourPages[pageIndex];

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: AppColors.appBackground,
        body: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: TakhtiTwoItemGrid(
                page: page,
                title: 'Takhti 4',
                subtitle:
                    'Page ${page.pageNumber} of ${takhtiFourPages.length}',
                takhtiNumber: 4,
                itemByLessonId: itemByLessonId,
                onItemTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
