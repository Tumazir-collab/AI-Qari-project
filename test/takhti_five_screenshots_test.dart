import 'package:ai_qari_project/features/lessons/data/takhti_5/takhti_5_content.dart';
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

  testWidgets('Takhti 5 renders one complete Tanween card grid', (
    tester,
  ) async {
    await _pumpTakhtiFiveGrid(tester, width: 360, height: 5200);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(84));
    _expectThreeColumnLayout(tester);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Previous'), findsNothing);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Page 1 of 2'), findsNothing);
    expect(find.text('Page 2 of 2'), findsNothing);
    for (final form in ['مًا', 'مٍ', 'مٌ', 'ذًی', 'ةً', 'دًی']) {
      expect(find.text(form), findsOneWidget);
      _expectTextInsideTile(tester, form);
    }
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti5_full_page.png'),
    );
  });

  testWidgets('Takhti 5 close-up Tanween cards render as single Text widgets', (
    tester,
  ) async {
    await _pumpTakhtiFiveCloseUps(tester);

    expect(tester.takeException(), isNull);
    for (final form in ['مًا', 'مٍ', 'مٌ']) {
      expect(find.text(form), findsOneWidget);
      _expectTextInsideTile(tester, form);
      final tileFinder = find.ancestor(
        of: find.text(form),
        matching: find.byType(TakhtiTwoItemTile),
      );
      expect(
        find.descendant(of: tileFinder, matching: find.byType(Text)),
        findsOneWidget,
      );
    }
    await expectLater(
      find.byKey(const ValueKey('takhti5-tanween-closeups')),
      matchesGoldenFile('goldens/takhti5_tanween_closeups.png'),
    );
  });
}

Future<void> _pumpTakhtiFiveGrid(
  WidgetTester tester, {
  required double width,
  required double height,
}) async {
  await tester.binding.setSurfaceSize(Size(width, height));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
    items: takhtiFiveLessonItems(),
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
            width: width,
            child: SingleChildScrollView(
              child: TakhtiTwoItemGrid(
                page: takhtiFivePage,
                title: 'Takhti 5',
                subtitle: 'Tanween Practice',
                takhtiNumber: 5,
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

Future<void> _pumpTakhtiFiveCloseUps(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(480, 210));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
    items: takhtiFiveLessonItems(),
    currentIndex: 0,
  );
  final itemByLessonId = {
    for (final item in practiceItems) item.lessonId: item,
  };
  final cells = takhtiFivePage.cells.take(3).toList();

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: AppColors.appBackground,
        body: Center(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              key: const ValueKey('takhti5-tanween-closeups'),
              width: 464,
              height: 158,
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  for (var index = 0; index < cells.length; index += 1) ...[
                    if (index > 0) const SizedBox(width: 10),
                    SizedBox(
                      width: 148,
                      height: 158,
                      child: TakhtiTwoItemTile(
                        cell: cells[index],
                        item: itemByLessonId[cells[index].id],
                        takhtiNumber: 5,
                        onTap: () {},
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectTextInsideTile(WidgetTester tester, String form) {
  final textFinder = find.text(form);
  final tileFinder = find.ancestor(
    of: textFinder,
    matching: find.byType(TakhtiTwoItemTile),
  );
  final textRect = tester.getRect(textFinder);
  final tileRect = tester.getRect(tileFinder);

  expect(textRect.top, greaterThan(tileRect.top));
  expect(textRect.bottom, lessThan(tileRect.bottom));
  expect(textRect.left, greaterThan(tileRect.left));
  expect(textRect.right, lessThan(tileRect.right));
}

void _expectThreeColumnLayout(WidgetTester tester) {
  final tileFinder = find.byType(TakhtiTwoItemTile);
  final firstTileRect = tester.getRect(tileFinder.at(0));
  final rowTileCount = List.generate(
    6,
    (index) => tester.getRect(tileFinder.at(index)),
  ).where((rect) => (rect.top - firstTileRect.top).abs() < 0.1).length;

  expect(rowTileCount, 3);
  expect(firstTileRect.height, 158);
}
