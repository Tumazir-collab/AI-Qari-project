import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    for (final family in ['AmiriQuran', 'NotoNaskhArabic']) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('fonts/$family-Regular.ttf'))).load();
    }
  });

  test('Takhti 2 screenshot source pages are structured card data', () {
    expect(takhtiTwoPages, hasLength(3));
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
  });

  for (final page in takhtiTwoPages) {
    testWidgets('Takhti 2 page ${page.pageNumber} card grid loads', (
      tester,
    ) async {
      final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
        items: takhtiTwoLessonItems(),
        currentIndex: 0,
      );
      final itemByLessonId = {
        for (final item in practiceItems) item.lessonId: item,
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: AppColors.appBackground,
            body: Center(
              child: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: TakhtiTwoItemGrid(
                    page: page,
                    title: 'Takhti 2',
                    subtitle: 'Page ${page.pageNumber} of 3',
                    takhtiNumber: 2,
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

      expect(find.text('Takhti page could not be loaded.'), findsNothing);
      expect(find.byType(TakhtiTwoItemTile), findsNWidgets(page.cells.length));
      expect(find.byType(Image), findsNothing);
      await expectLater(
        find.byType(TakhtiTwoItemGrid),
        matchesGoldenFile('goldens/takhti2_page_${page.pageNumber}.png'),
      );
    });
  }
}
