import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

void main() {
  useReducedMotionForAmbientMascots();
  testWidgets(
    'all lesson overviews preserve page order, footer and boundaries',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final footer = find.byType(TakhtiPageNavigation);
      final elapsed = Stopwatch()..start();
      var visited = 0;
      for (var n = 1; n <= maxCatalogTakhti; n++) {
        final launch = LessonLaunch(
          childId: preview.previewChild.id,
          studyPlanItemId: 'lesson-$n',
          takhtiNumber: n,
          lessonDate: DateTime(2026, 12, 4),
          status: StudyPlanItemStatus.scheduled,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(n),
            overrides: [
              lessonServiceProvider.overrideWithValue(preview.PreviewLessons()),
            ],
            child: MaterialApp(home: LessonContentScreen(launch: launch)),
          ),
        );
        await tester.pumpAndSettle();
        final pages = catalogTakhtiPages(n);
        for (final (index, page) in pages.indexed) {
          visited++;
          expect(find.byType(LessonProgressHeader), findsOneWidget);
          if (n == 1) {
            expect(find.byType(QaidaItemGrid), findsOneWidget);
          } else {
            final tiles = tester.widgetList<TakhtiTwoItemTile>(
              find.byType(TakhtiTwoItemTile),
            );
            expect(
              tiles.map((tile) => tile.cell.id),
              orderedEquals(page.cells.map((cell) => cell.id)),
              reason: 'Takhti $n, page ${index + 1}',
            );
          }
          if ([1, 3, 5].contains(n)) {
            expect(footer, findsNothing);
            continue;
          }
          final navigation = tester.widget<TakhtiPageNavigation>(footer);
          expect(navigation.activePageIndex, index);
          expect(navigation.pageCount, pages.length);
          expect(navigation.canGoPrevious, index > 0);
          expect(navigation.canGoNext, index + 1 < pages.length);
          if (navigation.canGoNext) {
            await tester.tap(
              find.descendant(of: footer, matching: find.text('Next')),
            );
            await tester.pumpAndSettle();
          }
        }
        if (pages.length > 1) {
          await tester.tap(
            find.descendant(of: footer, matching: find.text('Previous')),
          );
          await tester.pumpAndSettle();
          expect(
            tester.widget<TakhtiPageNavigation>(footer).activePageIndex,
            pages.length - 2,
          );
        }
        expect(tester.takeException(), isNull);
      }
      // ignore: avoid_print
      print(
        'Lesson navigation ($visited pages) ${elapsed.elapsedMilliseconds} ms',
      );
    },
  );
}
