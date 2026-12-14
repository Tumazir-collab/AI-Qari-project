import 'dart:math';

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/games/picture_puzzle_screen.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_screen.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/screens/tasbih_tree.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/features/lessons/widgets/journey_bush_node.dart';
import 'package:ai_qari_project/shared/widgets/navigation/app_page_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Host framework work only. Fake clock advances are outside the reported time.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreCatalog catalog;
  setUpAll(() async {
    // This opt-in flutter test lives outside the default test directory.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      // The host benchmark has no native audio plugin.
      'dash/v1/guest/sound': false,
    });
    catalog = await ExploreCatalog.load();
  });
  testWidgets('profile local interactions', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final theme = AppTheme.light();
    Future<void> mount(Widget page) => tester.pumpWidget(
      ProviderScope(
        overrides: [
          learnerCurriculumServiceProvider.overrideWithValue(_Curriculum()),
          familyDashboardProvider.overrideWith(_Dashboard.new),
        ],
        child: MaterialApp(theme: theme, home: page),
      ),
    );
    final samples = <int>[];
    void report(String name) {
      samples.sort();
      final middle = samples.length ~/ 2;
      final median = (samples[middle] + samples[(samples.length - 1) ~/ 2]) / 2;
      debugPrint(
        'PROFILE $name n=${samples.length} median_us=$median p95_us=${samples[(samples.length * .95).ceil() - 1]}',
      );
      samples.clear();
    }

    Future<void> frame() async {
      final timer = Stopwatch()..start();
      await tester.pump(const Duration(milliseconds: 16));
      samples.add(timer.elapsedMicroseconds);
    }

    for (var i = 0; i < 23; i++) {
      await tester.pumpWidget(const SizedBox());
      final timer = Stopwatch()..start();
      await mount(const Scaffold(body: LearnLandingScreen(childId: 'child')));
      await tester.pump();
      if (i >= 3) samples.add(timer.elapsedMicroseconds);
      expect(
        find.byKey(const ValueKey('takhti-node-1')).hitTestable(),
        findsOneWidget,
      );
      await tester.pump();
    }
    report('learn_mount');
    debugPrint(
      'PROFILE mounted_nodes=${find.byType(JourneyBushNode, skipOffstage: false).evaluate().length}',
    );
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    for (var i = 1; i <= 120; i++) {
      scroll.jumpTo(scroll.maxScrollExtent * i / 120);
      await frame();
    }
    expect(
      find.byKey(const ValueKey('takhti-node-16')).hitTestable(),
      findsOneWidget,
    );
    report('learn_scroll');
    for (var i = 0; i < 23; i++) {
      await tester.pumpWidget(const SizedBox());
      final timer = Stopwatch()..start();
      await mount(QuranReader(catalog: catalog, surahId: 2, initialAyah: 255));
      await tester.pump();
      if (i >= 3) samples.add(timer.elapsedMicroseconds);
      expect(find.text('Ayah 2:255'), findsOneWidget);
      await tester.pumpAndSettle();
    }
    report('reader_mount');
    await tester.pumpWidget(const SizedBox());
    for (var seed = 0; seed < 210; seed++) {
      final random = Random(seed);
      final timer = Stopwatch()..start();
      final round = PicturePuzzleRound.start(random);
      if (seed >= 10) samples.add(timer.elapsedMicroseconds);
      expect(round.manhattanDistance, greaterThanOrEqualTo(28));
    }
    report('shuffle');
    var round = PicturePuzzleRound.start(Random(24));
    await mount(PicturePuzzleScreen(initialRound: round));
    await tester.pumpAndSettle();
    final moveTimes = <int>[];
    for (final slot in round.shuffleSolution.take(20)) {
      final timer = Stopwatch()..start();
      await tester.tap(
        find.byKey(ValueKey('puzzle-piece-${round.pieces[slot]}')),
      );
      round = round.move(slot);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await frame();
      }
      await tester.pumpAndSettle();
      moveTimes.add(timer.elapsedMicroseconds);
      expect(
        find.text('${round.moves} ${round.moves == 1 ? "move" : "moves"}'),
        findsOneWidget,
      );
    }
    report('puzzle_slide');
    samples.addAll(moveTimes);
    report('puzzle_move');
    await mount(const RunnerGameScreen(initialSeed: 17));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();
    await tester.tap(find.text('Start run'));
    await tester.pump();
    for (var i = 0; i < 200; i++) {
      await frame();
    }
    expect(find.byTooltip('Pause run'), findsOneWidget);
    report('runner');
    final count = ValueNotifier(1000);
    addTearDown(count.dispose);
    await mount(
      Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 340,
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (_, value, _) =>
                  TasbihTree(count: value, target: 2000, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    for (var tap = 0; tap < 10; tap++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      count.value++;
      await tester.pump();
      for (var i = 0; i < 18; i++) {
        await frame();
      }
    }
    expect(find.text('1010'), findsOneWidget);
    report('tree');
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    final pages = {
      for (var i = 0; i < 8; i++) '$i': Center(child: Text('Tab $i')),
    };
    await mount(
      Scaffold(
        body: ValueListenableBuilder(
          valueListenable: tab,
          builder: (_, index, _) => AppPageTransition(
            selectedKey: '$index',
            position: index,
            pages: pages,
          ),
        ),
      ),
    );
    for (var i = 1; i <= 10; i++) {
      tab.value = i % 8;
      await tester.pump();
      for (var j = 0; j < 24; j++) {
        await frame();
      }
      expect(find.text('Tab ${i % 8}'), findsOneWidget);
    }
    report('navigation');
    await tester.pumpWidget(const SizedBox());
  });
}

class _Dashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: const [],
  );
}

class _Curriculum implements LearnerCurriculumService {
  @override
  Future<LearnerCurriculum> fetch(String childId) async => LearnerCurriculum(
    currentTakhti: 1,
    takhtis: [
      for (var i = 1; i <= 16; i++)
        TakhtiProgress(
          number: i,
          totalItems: 30,
          masteredItems: 0,
          mastered: false,
        ),
    ],
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
