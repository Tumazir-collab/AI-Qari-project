import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_10/takhti_10_content.dart';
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

  for (var pageIndex = 0; pageIndex < takhtiTenPages.length; pageIndex += 1) {
    final page = takhtiTenPages[pageIndex];

    testWidgets(
      'Takhti 10 page ${pageIndex + 1} renders three items per RTL row',
      (tester) async {
        tester.view.physicalSize = const Size(480, 2800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
          items: takhtiTenLessonItems(),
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
              body: SingleChildScrollView(
                child: TakhtiTenItemGrid(
                  page: page,
                  itemByLessonId: itemByLessonId,
                  onItemTap: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Takhti 10'), findsOneWidget);
        expect(
          find.text('Page ${pageIndex + 1} of ${takhtiTenPages.length}'),
          findsOneWidget,
        );
        expect(
          find.byType(TakhtiTwoItemTile),
          findsNWidgets(page.cells.length),
        );

        final grid = tester.widget<GridView>(find.byType(GridView));
        final delegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisCount, 3);
        expect(delegate.mainAxisSpacing, AppSpacing.md);
        expect(delegate.crossAxisSpacing, AppSpacing.md);
        expect(delegate.childAspectRatio, 0.82);

        final renderers = tester
            .widgetList<ConnectedQaidaArabic>(find.byType(ConnectedQaidaArabic))
            .toList();
        expect(renderers, hasLength(page.cells.length));
        expect(
          renderers.every((renderer) => renderer.emphasizeSukunPairs),
          isTrue,
        );

        final firstRowCenters = page.cells
            .take(3)
            .map(
              (cell) => tester.getCenter(
                find.text(cell.mainArabicDisplay, findRichText: true),
              ),
            )
            .toList();
        expect(firstRowCenters[0].dx, greaterThan(firstRowCenters[1].dx));
        expect(firstRowCenters[1].dx, greaterThan(firstRowCenters[2].dx));

        final tiles = find.byType(TakhtiTwoItemTile);
        for (var index = 0; index < page.cells.length; index += 1) {
          final cell = page.cells[index];
          final tileRect = tester.getRect(tiles.at(index));
          final textRect = tester.getRect(
            find.text(cell.mainArabicDisplay, findRichText: true),
          );
          expect(
            tileRect.contains(textRect.topLeft) &&
                tileRect.contains(textRect.bottomRight),
            isTrue,
            reason: '${cell.mainArabicDisplay} must not clip',
          );

          final richText = tester.widget<RichText>(
            find.text(cell.mainArabicDisplay, findRichText: true),
          );
          final spans = _leafTextSpans(richText.text).toList();
          final item = itemByLessonId[cell.id]!;
          final locked = item.status == QaidaPracticeItemStatus.locked;
          expect(spans, hasLength(cell.semanticColorData.length));
          for (var runeIndex = 0; runeIndex < spans.length; runeIndex += 1) {
            final group = cell.semanticColorData[runeIndex].colorGroup;
            final expectedColor = locked
                ? QaidaHurufColorResolver.mutedHurufColorForLockedState(group)
                : QaidaHurufColorResolver.hurufColorForGroup(group);
            expect(
              spans[runeIndex].style?.color,
              expectedColor,
              reason: '${cell.mainArabicDisplay} rune $runeIndex colour',
            );
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Iterable<TextSpan> _leafTextSpans(InlineSpan span) sync* {
  if (span is! TextSpan) {
    return;
  }
  if (span.text != null) {
    yield span;
  }
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _leafTextSpans(child);
  }
}
