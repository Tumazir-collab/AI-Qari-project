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

  for (final page in takhtiEightPartOnePages) {
    testWidgets(
      'Takhti 8 Part 1 page ${page.pageNumber} renders written cards',
      (tester) async {
        tester.view.physicalSize = const Size(480, 1900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
          items: takhtiEightLessonItems(),
          currentIndex: 0,
        );
        final itemByLessonId = {
          for (final item in practiceItems) item.lessonId: item,
        };

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              backgroundColor: AppColors.appBackground,
              body: Center(
                child: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: TakhtiEightItemGrid(
                      page: page,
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

        expect(
          find.byType(TakhtiTwoItemTile),
          findsNWidgets(page.cells.length),
        );
        final renderers = tester
            .widgetList<ConnectedQaidaArabic>(find.byType(ConnectedQaidaArabic))
            .toList();
        expect(renderers, hasLength(page.cells.length));
        expect(
          renderers.every((renderer) => renderer.emphasizeMaddForms),
          isTrue,
        );
        expect(
          renderers.every((renderer) => !renderer.emphasizeSpecialMarks),
          isTrue,
        );

        final grid = tester.widget<GridView>(find.byType(GridView));
        final gridDelegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(gridDelegate.crossAxisCount, 3);
        expect(gridDelegate.childAspectRatio, 0.9);
        expect(find.byType(Image), findsNothing);

        final occurrenceCounts = <String, int>{};
        for (final cell in page.cells) {
          occurrenceCounts.update(
            cell.mainArabicDisplay,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        }
        for (final entry in occurrenceCounts.entries) {
          final finder = find.text(entry.key, findRichText: true);
          expect(finder, findsNWidgets(entry.value));
          for (final richText in tester.widgetList<RichText>(finder)) {
            final runeSpans = _leafTextSpans(richText.text as TextSpan);
            expect(runeSpans, hasLength(entry.key.runes.length));
            expect(runeSpans.map((span) => span.style!.fontSize).toSet(), {
              50.0,
            });
            expect(runeSpans.map((span) => span.style!.fontWeight).toSet(), {
              FontWeight.w500,
            });
            expect(runeSpans.map((span) => span.style!.height).toSet(), {1.18});
          }
        }

        await expectLater(
          find.byType(TakhtiEightItemGrid),
          matchesGoldenFile(
            'goldens/takhti8_part1_page_${page.pageNumber}.png',
          ),
        );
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
