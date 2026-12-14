import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_8/takhti_8_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final arabicFontLoader = FontLoader('AmiriQuran')
      ..addFont(rootBundle.load('fonts/AmiriQuran-Regular.ttf'));
    final appFontLoader = FontLoader('Roboto')
      ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('fonts/Roboto-Medium.ttf'))
      ..addFont(rootBundle.load('fonts/Roboto-Bold.ttf'))
      ..addFont(rootBundle.load('fonts/Roboto-Black.ttf'));
    await Future.wait([arabicFontLoader.load(), appFontLoader.load()]);
  });

  for (var partPageIndex = 0; partPageIndex < 2; partPageIndex += 1) {
    final page = takhtiEightPartTwoPages[partPageIndex];

    testWidgets(
      'Takhti 8 Part 2 page ${partPageIndex + 1} uses the established card grid',
      (tester) async {
        tester.view.physicalSize = const Size(480, 2200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
          items: takhtiEightLessonItems(),
          currentIndex: 84,
        );
        final itemByLessonId = {
          for (final item in practiceItems) item.lessonId: item,
        };

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              backgroundColor: AppColors.appBackground,
              body: SingleChildScrollView(
                child: TakhtiEightItemGrid(
                  page: page,
                  itemByLessonId: itemByLessonId,
                  onItemTap: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Takhti 8 - Part 2'), findsOneWidget);
        expect(find.text('Page ${partPageIndex + 1} of 2'), findsOneWidget);
        expect(
          find.byType(TakhtiTwoItemTile),
          findsNWidgets(page.cells.length),
        );

        final grid = tester.widget<GridView>(find.byType(GridView));
        final delegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisCount, 3);
        expect(delegate.childAspectRatio, 0.9);

        final renderers = tester
            .widgetList<ConnectedQaidaArabic>(find.byType(ConnectedQaidaArabic))
            .toList();
        expect(renderers, hasLength(page.cells.length));
        expect(
          renderers.every((renderer) => renderer.emphasizeMaddForms),
          isTrue,
        );

        for (final cell in page.cells) {
          final richText = tester.widget<RichText>(
            find.text(cell.mainArabicDisplay, findRichText: true),
          );
          expect(
            _leafTextSpans(richText.text as TextSpan),
            hasLength(cell.mainArabicDisplay.runes.length),
          );
        }
      },
    );
  }
}

List<TextSpan> _leafTextSpans(TextSpan span) {
  final children = span.children?.whereType<TextSpan>().toList() ?? const [];
  if (children.isEmpty) {
    return (span.text ?? '').isEmpty ? const [] : [span];
  }
  return [for (final child in children) ..._leafTextSpans(child)];
}
