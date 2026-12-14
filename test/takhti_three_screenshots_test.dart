import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart';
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

  testWidgets('Takhti 3 card grid renders larger mobile cards', (tester) async {
    await _pumpTakhtiThreeGrid(tester, width: 360);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(15));
    expect(find.byType(Image), findsNothing);
    expect(find.text('Exercise'), findsNothing);
    expect(find.text('Revision'), findsNothing);
    expect(find.text('كٓهٰيٰعٓصٓ'), findsOneWidget);
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti3_card_grid.png'),
    );
  });

  testWidgets('Takhti 3 card grid expands to wider readable cards', (
    tester,
  ) async {
    await _pumpTakhtiThreeGrid(tester, width: 640);

    expect(tester.takeException(), isNull);
    expect(find.byType(TakhtiTwoItemTile), findsNWidgets(15));
    expect(find.text('كٓهٰيٰعٓصٓ'), findsOneWidget);
    await expectLater(
      find.byType(TakhtiTwoItemGrid),
      matchesGoldenFile('goldens/takhti3_card_grid_wide.png'),
    );
  });
}

Future<void> _pumpTakhtiThreeGrid(
  WidgetTester tester, {
  required double width,
}) async {
  final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
    items: takhtiThreeLessonItems(),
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
                page: takhtiThreePage,
                title: 'Takhti 3',
                subtitle: 'Sample-based Murakkabat',
                takhtiNumber: 3,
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
