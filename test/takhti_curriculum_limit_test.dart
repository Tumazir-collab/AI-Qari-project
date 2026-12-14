import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

void main() {
  useReducedMotionForAmbientMascots();

  test('Takhti 16 is the final stage and Takhti 17 is unavailable', () async {
    final client = SupabaseClient('http://localhost', 'test');
    addTearDown(client.dispose);
    final service = LessonService(client: client);
    expect(await service.fetchLessonItems(16), hasLength(11));
    expect(await service.fetchLessonItems(17), isEmpty);
    expect(catalogTakhtiPages(17), isEmpty);
    LearnerCurriculum curriculum(int masteredThrough) =>
        LearnerCurriculum.fromJson({
          'current_takhti': 16,
          'takhtis': [
            for (final n in [10, 11, 16, 17])
              {
                'takhti_number': n,
                'total_items': 48,
                'mastered_items': n <= masteredThrough ? 48 : 0,
                'mastered': n <= masteredThrough,
              },
          ],
        });
    expect(curriculum(10).completed, isFalse);
    expect(curriculum(16).completed, isTrue);
    expect(curriculum(16).takhtis.map((t) => t.number), [10, 11, 16]);
  });

  test(
    'paginated exercises match the scheduling catalog, including phrases',
    () {
      expect(maxCatalogTakhti, 16);
      expect(
        catalogItemCounts.keys,
        orderedEquals(List.generate(16, (i) => i + 1)),
      );
      expect(catalogItemCounts.values.skip(10), [148, 69, 55, 24, 10, 11]);
      expect(
        catalogItemCounts.values.reduce((sum, count) => sum + count),
        1099,
      );
      for (var takhti = 1; takhti <= 16; takhti++) {
        final words = catalogPracticeItems(takhti);
        final cells = catalogTakhtiPages(takhti).expand((page) => page.cells);
        expect(
          words.map((word) => word.lessonId),
          cells.map((cell) => cell.id),
          reason: 'Takhti $takhti',
        );
        expect(
          words.map((word) => word.arabicText),
          cells.map((cell) => cell.mainArabicDisplay),
          reason: 'Takhti $takhti',
        );
        expect(
          words.every(
            (item) => item.copyWith(developerUnlocked: true).isClickable,
          ),
          isTrue,
        );
      }
      final finalPhrase = catalogPracticeItems(16).last;
      expect(finalPhrase.id, 'takhti_16/item_011-0');
      expect(
        finalPhrase.spokenReference,
        'فَاِذَا جَآءَتِ الطَّآمَّةُ الۡكُبۡرٰى',
      );
    },
  );

  test('Takhti 11 displays revised spelling with the same spoken targets', () {
    final words = catalogPracticeItems(11);
    final cup = words[27];
    final read = words[48];
    expect(cup.id, 'takhti_11/item_028-0');
    expect(cup.arabicText, 'كَـاۡسًا');
    expect(cup.spokenReference, 'كَاۡسًا');
    expect(read.id, 'takhti_11/item_049-0');
    expect(read.arabicText, 'اِقْرَأ');
    expect(read.spokenReference, 'اِقْرَأْ');
    expect(words[135].arabicText, 'وَاِذَاالۡمَؤُدَةُ');
    expect(words[135].spokenReference, 'وَاِذَا الۡمَوۡءُوۡدَةُ');
    expect(words[141].arabicText, 'مِنۡ اَهۡلِ الۡكِتَابِ');
    expect(words[141].spokenReference, 'مِنْ أَهْلِ الْكِتَابِ');
  });

  test('Takhti 13 joins the phrase without changing later recording IDs', () {
    final active = catalogPracticeItems(13);
    expect(active[11].arabicText, 'قُوَّةٍ');
    expect(active[24].arabicText, 'نُيَسِّرُهُمـُ الۡبَيِّنَةُ');
    expect(catalogReferenceAudioAsset(13, active[24].lessonId), isNull);
    expect(active[25].id, 'takhti_13/item_027-0');
    expect(active[45].id, 'takhti_13/item_047-0');
    expect(active[51].id, 'takhti_13/item_053-0');
    expect(active.any((item) => item.id == 'takhti_13/item_026-0'), isFalse);
  });

  testWidgets('new takhtis open in the normal paged lesson screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (var number = 11; number <= 16; number++) {
      final launch = LessonLaunch(
        childId: preview.previewChild.id,
        studyPlanItemId: 'takhti-$number',
        takhtiNumber: number,
        lessonDate: DateTime(2026, 12, 4),
        status: StudyPlanItemStatus.scheduled,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(number),
          overrides: [
            lessonServiceProvider.overrideWithValue(preview.PreviewLessons()),
          ],
          child: MaterialApp(home: LessonContentScreen(launch: launch)),
        ),
      );
      await tester.pumpAndSettle();
      final grid = tester.widget<TakhtiTwoItemGrid>(
        find.byType(TakhtiTwoItemGrid),
      );
      expect(grid.takhtiNumber, number);
      expect(grid.page, same(catalogTakhtiPages(number).first));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('dense Takhti 13 and 16 entries receive a full row on phones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final (takhti, id) in [
      (13, 'takhti_13/item_047'),
      (13, 'takhti_13/item_053'),
      (16, 'takhti_16/item_007'),
    ]) {
      final page = catalogTakhtiPages(
        takhti,
      ).singleWhere((page) => page.cells.any((cell) => cell.id == id));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TakhtiTwoItemGrid(
                page: page,
                title: 'Takhti $takhti',
                subtitle: 'Practice',
                takhtiNumber: takhti,
              ),
            ),
          ),
        ),
      );
      final tile = find.byWidgetPredicate(
        (widget) => widget is TakhtiTwoItemTile && widget.cell.id == id,
      );
      expect(tester.getSize(tile).width, greaterThan(250));
      expect(tester.takeException(), isNull);
    }
  });
}
