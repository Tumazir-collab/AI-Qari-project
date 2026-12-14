import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'helpers/ambient_mascot_motion.dart';
import 'dart:io';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/app/app_routes.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/screens/takhti_preview_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:ai_qari_project/shared/widgets/navigation/parent_access_button.dart';

const alice = ChildProfile(
  id: 'alice',
  parentId: 'parent',
  displayName: 'Alice',
  learningPace: LearningPace.standard,
  currentTakhti: 2,
  masteryThreshold: 80,
  isActive: true,
);
const bob = ChildProfile(
  id: 'bob',
  parentId: 'parent',
  displayName: 'Bob',
  learningPace: LearningPace.standard,
  currentTakhti: 5,
  masteryThreshold: 80,
  isActive: true,
);

void main() {
  useReducedMotionForAmbientMascots();
  if (Platform.environment['QARI_CAPTURE_GARDEN'] == '1') {
    for (final variant in [
      (name: 'phone', size: const Size(390, 844), scale: 1.0),
      (name: 'small-phone', size: const Size(320, 740), scale: 1.0),
      (name: 'tablet', size: const Size(1000, 1200), scale: 1.0),
      (name: 'landscape', size: const Size(740, 360), scale: 1.0),
      (name: 'large-text', size: const Size(360, 800), scale: 2.0),
    ]) {
      testWidgets('capture journey garden ${variant.name}', (tester) async {
        tester.view.physicalSize = variant.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final capture = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: _harness(_CurriculumFixture(), textScale: variant.scale),
          ),
        );
        await tester.pumpAndSettle();
        await _enterLearner(tester, 'alice');
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('.impeccable/review/journey-garden')
            ..createSync(recursive: true);
          File(
            '${dir.path}/${variant.name}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }
  for (final start in [1, 2, 3, 4]) {
    testWidgets('starting at Takhti $start unlocks every earlier level', (
      tester,
    ) async {
      final service = _CurriculumFixture(
        startingTakhti: start,
        assumeMastery: false,
      );
      await tester.pumpWidget(_harness(service));
      await tester.pumpAndSettle();
      await _enterLearner(tester, 'alice');
      final guide = find.byKey(ValueKey('takhti-guide-$start'));
      expect(guide, findsOneWidget);
      expect(
        tester
            .getRect(guide)
            .overlaps(
              tester.getRect(find.byKey(ValueKey('takhti-node-$start'))),
            ),
        isTrue,
      );
      for (var earlier = 1; earlier < start; earlier++) {
        final node = find.byKey(ValueKey('takhti-node-$earlier'));
        await _showStage(tester, node, earlier == 1 ? -160 : 160);
        await tester.pumpAndSettle();
        expect(tester.widget<InkWell>(node).onTap, isNotNull);
        expect(find.byIcon(Icons.check_rounded), findsNothing);
        await tester.tap(node);
        await tester.pumpAndSettle();
        expect(find.text('Revisit Takhti $earlier'), findsOneWidget);
        expect(service.launchChildren, isEmpty);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
      }
      final future = find.byKey(ValueKey('takhti-node-${start + 1}'));
      await _showStage(tester, future, 160);
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(future).onTap, isNull);
      final current = find.byKey(ValueKey('takhti-node-$start'));
      await _showStage(tester, current, -160);
      await tester.pumpAndSettle();
      await tester.tap(current);
      await tester.pumpAndSettle();
      expect(find.text('Opened current Takhti $start'), findsOneWidget);
      expect(service.launchChildren, ['alice']);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('the learner journey opens the current Takhti 16', (
    tester,
  ) async {
    final service = _CurriculumFixture(
      startingTakhti: 16,
      assumeMastery: false,
    );
    await tester.pumpWidget(_harness(service));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    final node = find.byKey(const ValueKey('takhti-node-16'));
    await tester.ensureVisible(node);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('takhti-guide-16')), findsOneWidget);
    await tester.tap(node);
    await tester.pumpAndSettle();
    expect(find.text('Opened current Takhti 16'), findsOneWidget);
    expect(service.launchChildren, ['alice']);
  });
  testWidgets(
    'journey builds nearby stages and scrolls both ways past the dock',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _harness(_CurriculumFixture(startingTakhti: 1, assumeMastery: false)),
      );
      await tester.pumpAndSettle();
      await _enterLearner(tester, 'alice');
      final last = find.byKey(const ValueKey('takhti-node-16'));
      expect(
        find.byKey(const ValueKey('takhti-node-16'), skipOffstage: false),
        findsNothing,
      );
      await _showStage(tester, last, 300);
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(last).onTap, isNull);
      expect(
        tester.getRect(find.text('Takhti 16')).bottom,
        lessThan(tester.getRect(find.byType(AppMainNavigationBar)).top),
      );
      final first = find.byKey(const ValueKey('takhti-node-1'));
      await _showStage(tester, first, -300);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('takhti-guide-1')), findsOneWidget);
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(find.text('Opened current Takhti 1'), findsOneWidget);
    },
  );
  testWidgets('Practice only checks lesson completion for an empty list', (
    tester,
  ) async {
    final service = _CurriculumFixture()
      ..revisionRows.add({
        'takhti_number': 1,
        'item_id': 'takhti-1-alif-0',
        'display_text': 'ا',
        'word_status': 'completed',
      });
    await tester.pumpWidget(_harness(service));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    service.readChildren.clear();
    await tester.tap(find.byKey(const ValueKey('nav-practice')));
    await tester.pumpAndSettle();
    expect(find.text('ا'), findsOneWidget);
    expect(service.revisionCalls, 1);
    expect(service.readChildren, isEmpty);

    service.revisionRows.clear();
    final refresh = find.descendant(
      of: find.byType(PracticeLandingScreen),
      matching: find.byType(RefreshIndicator),
    );
    await tester.widget<RefreshIndicator>(refresh).onRefresh();
    await tester.pumpAndSettle();
    expect(service.readChildren, ['alice']);
    expect(find.text('Continue lesson'), findsOneWidget);
    expect(find.text('ا'), findsNothing);
  });
  for (final takhti in [2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, 15, 16]) {
    testWidgets('Takhti $takhti preview exposes its supplied recordings', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TakhtiPreviewScreen(
              launch: TakhtiPreviewLaunch(
                childId: 'alice',
                takhtiNumber: takhti,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Recordings are not available'), findsNothing);
      expect(
        find.textContaining('Audio and progress are paused'),
        findsNothing,
      );
      expect(find.bySemanticsLabel(RegExp('Hear reference:')), findsWidgets);
      expect(
        tester
            .widgetList<TakhtiTwoItemTile>(find.byType(TakhtiTwoItemTile))
            .every((tile) => tile.onTap != null),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'Takhti 11 preview keeps the unrecorded word and pages correctly',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: TakhtiPreviewScreen(
              launch: TakhtiPreviewLaunch(childId: 'alice', takhtiNumber: 11),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final missing = find.byWidgetPredicate(
        (widget) =>
            widget is TakhtiTwoItemTile &&
            widget.cell.mainArabicDisplay == 'ضَبْحًا',
      );
      expect(tester.widget<TakhtiTwoItemTile>(missing).onTap, isNull);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('Page 2 of 7'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Takhti One preview exposes recorded audio in every build mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: TakhtiPreviewScreen(
            launch: TakhtiPreviewLaunch(childId: 'alice', takhtiNumber: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Preview · Tap to listen. No progress is saved.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Hear reference:')), findsNWidgets(30));
    expect(find.bySemanticsLabel(RegExp('Review word:')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  setUpAll(() async {
    for (final font in ['Roboto', 'NotoNaskhArabic']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('preview pages preserve all current content identities and order', () {
    for (var n = 1; n <= 10; n++) {
      final cells = catalogTakhtiPages(n).expand((page) => page.cells).toList();
      expect(
        cells.map((c) => c.id),
        catalogLessonItems(n).map((item) => item.id),
      );
      expect(
        cells.map((c) => c.mainArabicDisplay),
        catalogLessonItems(n).map((item) => item.arabicText),
      );
    }
  });
  testWidgets(
    'Home keeps learner-specific learning actions without a duplicate scene button',
    (tester) async {
      final service = _CurriculumFixture();
      await tester.pumpWidget(_harness(service));
      await tester.pumpAndSettle();
      expect(find.text('Open learning'), findsNothing);
      await _enterLearner(tester, 'alice');
      await tester.pumpAndSettle();
      expect(find.text('Your Takhti Journey'), findsOneWidget);
      expect(service.readChildren, ['alice']);
      expect(service.launchChildren, isEmpty);
    },
  );
  testWidgets('tablet parent overview starts beneath the toolbar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    final hero = tester.getRect(find.byKey(const ValueKey('parent-home-hero')));
    final greeting = tester.getRect(find.text('Assalamu alaikum'));
    expect(hero.top, tester.getBottomLeft(find.byType(AppBar)).dy);
    expect(greeting.top, greaterThan(hero.top));
    expect(greeting.bottom, lessThan(hero.bottom));
    expect(find.text('Your learners').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('parent hold does not leave a tooltip on cached parent pages', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    final parent = find.byType(ParentAccessButton);
    var gesture = await tester.startGesture(tester.getCenter(parent));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Parent area · hold for 2 seconds'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();

    final tooltip = find.descendant(of: parent, matching: find.byType(Tooltip));
    tester.state<TooltipState>(tooltip).ensureTooltipVisible();
    await tester.pumpAndSettle();
    expect(find.text('Parent area · hold for 2 seconds'), findsOneWidget);
    gesture = await tester.startGesture(tester.getCenter(parent));
    await tester.pump(const Duration(seconds: 2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Your learners'), findsOneWidget);
    expect(find.text('Parent area · hold for 2 seconds'), findsNothing);
    expect(find.text('Open learning'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('child toolbar and tabs stay fixed while chapters scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    final toolbar = tester.getRect(find.byType(AppBar));
    final parent = tester.getRect(find.byType(ParentAccessButton));
    final tabs = tester.getRect(find.byType(AppMainNavigationBar));
    final list = find.byKey(const PageStorageKey('learn-alice'));
    await tester.drag(list, const Offset(0, -360));
    await tester.pumpAndSettle();
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    expect(
      tester.state<ScrollableState>(scroll).position.pixels,
      greaterThan(100),
    );
    expect(tester.getRect(find.byType(AppBar)), toolbar);
    expect(tester.getRect(find.byType(ParentAccessButton)), parent);
    expect(tester.getRect(find.byType(AppMainNavigationBar)), tabs);
    expect(find.textContaining('Continue — Takhti'), findsNothing);
    expect(find.text('Assalamu alaikum').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'journey levels open mastered/current Takhti and disable locked levels',
    (tester) async {
      tester.view.physicalSize = const Size(390, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _CurriculumFixture();
      await tester.pumpWidget(_harness(service));
      await tester.pumpAndSettle();
      await _enterLearner(tester, 'alice');
      expect(find.text('Your Takhti Journey'), findsOneWidget);
      expect(find.text('Assalamu alaikum'), findsNothing);
      expect(find.text('Your Qaida journey'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        find.descendant(
          of: find.byType(LearnerJourneyContent),
          matching: find.byType(QariMascot),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Continue — Takhti'), findsNothing);
      final currentNode = find.byKey(const ValueKey('takhti-node-2'));
      expect(
        tester.widget<InkWell>(currentNode).borderRadius,
        BorderRadius.circular(16),
      );
      final nodeBounds = tester.getRect(currentNode);
      expect(nodeBounds.width, greaterThan(nodeBounds.height));
      expect(nodeBounds.height, greaterThanOrEqualTo(48));
      final locked = find.byKey(const ValueKey('takhti-node-3'));
      await tester.ensureVisible(locked);
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(locked).onTap, isNull);
      final semantics = tester.ensureSemantics();
      expect(
        tester
            .getSemantics(locked)
            .getSemanticsData()
            .hasAction(ui.SemanticsAction.tap),
        isFalse,
      );
      semantics.dispose();
      await tester.tap(locked);
      await tester.pumpAndSettle();
      expect(service.launchChildren, isEmpty);
      expect(find.text('Opened current Takhti 2'), findsNothing);
      final mastered = find.byKey(const ValueKey('takhti-node-1'));
      await _showStage(tester, mastered, -160);
      await tester.pumpAndSettle();
      await tester.tap(mastered);
      await tester.pumpAndSettle();
      expect(find.text('Revisit Takhti 1'), findsOneWidget);
      expect(service.launchChildren, isEmpty);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('takhti-node-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
      await tester.pumpAndSettle();
      expect(find.text('Opened current Takhti 2'), findsOneWidget);
      expect(service.launchChildren, ['alice']);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
      await tester.pumpAndSettle();
      expect(find.text('Opened current Takhti 2'), findsOneWidget);
      expect(service.launchChildren, ['alice', 'alice']);
    },
  );
  testWidgets('current circle opens the selected learner on entry', (
    tester,
  ) async {
    final service = _CurriculumFixture();
    await tester.pumpWidget(_harness(service));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'bob');
    expect(find.text('Takhti 5').hitTestable(), findsOneWidget);
    expect(find.textContaining('Continue — Takhti'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('takhti-node-5')));
    await tester.pumpAndSettle();
    expect(find.text('Opened current Takhti 5'), findsOneWidget);
    expect(service.launchChildren, ['bob']);
  });
  testWidgets('landscape keeps the current circle readable beside navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(740, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    expect(find.text('Your Takhti Journey').hitTestable(), findsOneWidget);
    expect(find.text('Takhti 2').hitTestable(), findsOneWidget);
    expect(find.text('Current').hitTestable(), findsOneWidget);
    final node = tester.getRect(find.byKey(const ValueKey('takhti-node-2')));
    final rail = tester.getRect(find.byType(AppMainNavigationRail));
    final readingArea = tester.getRect(
      find.byKey(const PageStorageKey('learn-alice')),
    );
    expect(node.left, greaterThanOrEqualTo(rail.right));
    expect(node.bottom, lessThanOrEqualTo(readingArea.bottom));
    expect(find.byType(AppMainNavigationBar), findsNothing);
    expect(
      tester
          .widget<NavigationRail>(find.byType(NavigationRail))
          .destinations
          .map((destination) => (destination.label as Text).data),
      ['Learn', 'Practice', 'Achievements'],
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'current node blocks duplicate opens; failure remains retryable',
    (tester) async {
      final service = _CurriculumFixture()
        ..pendingLaunch = Completer<LessonLaunch?>();
      await tester.pumpWidget(_harness(service));
      await tester.pumpAndSettle();
      await _enterLearner(tester, 'alice');
      await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
      await tester.pump();
      expect(service.launchChildren, ['alice']);
      expect(
        tester
            .widget<InkWell>(find.byKey(const ValueKey('takhti-node-2')))
            .onTap,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
      expect(service.launchChildren, ['alice']);
      service.pendingLaunch!.completeError(
        StateError('Temporary launch failure'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not open the Takhti. Please try again.'),
        findsOneWidget,
      );
      service.pendingLaunch = null;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
      await tester.pumpAndSettle();
      expect(find.text('Opened current Takhti 2'), findsOneWidget);
      expect(service.launchChildren, ['alice', 'alice']);
    },
  );
  for (final width in [360.0, 430.0, 1000.0]) {
    testWidgets(
      'real Learn/Practice tabs at ${width.toInt()}dp preserve learner state',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final service = _CurriculumFixture();
        await tester.pumpWidget(_harness(service));
        await tester.pumpAndSettle();
        Future<void> tab(String name) async {
          final bar = width >= 840
              ? find.byType(NavigationRail)
              : find.byType(AppMainNavigationBar);
          await tester.tap(
            find.descendant(
              of: bar,
              matching: width >= 840
                  ? find.byIcon(
                      AppMainDestination.values
                          .firstWhere((d) => d.label == name)
                          .icon,
                    )
                  : find.text(name),
            ),
          );
          await tester.pumpAndSettle();
        }

        await _enterLearner(tester, 'alice');
        expect(find.text('Your Takhti Journey'), findsOneWidget);
        expect(find.textContaining('Current'), findsOneWidget);
        await tester.drag(
          find.byKey(const PageStorageKey('learn-alice')),
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
        final scroll = find.descendant(
          of: find.byKey(const PageStorageKey('learn-alice')),
          matching: find.byType(Scrollable),
        );
        final offset = tester
            .state<ScrollableState>(scroll.first)
            .position
            .pixels;
        await tab('Practice');
        expect(
          find.textContaining('Finish a lesson to unlock practice.'),
          findsOneWidget,
        );
        expect(find.byType(FocusedPracticeScreen), findsNothing);
        expect(service.revisionCalls, 1);
        await tab('Learn');
        expect(
          tester.state<ScrollableState>(scroll.first).position.pixels,
          offset,
        );
        await _returnToParent(tester);
        await _enterLearner(tester, 'bob');
        expect(find.text('Locked'), findsWidgets);
        expect(service.readChildren, contains('bob'));
        await _returnToParent(tester);
        await _enterLearner(tester, 'alice');
        expect(
          tester.state<ScrollableState>(scroll.first).position.pixels,
          offset,
        );
        expect(find.byType(MainShellScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'future preview renders without any session or microphone service and preserves page',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final key = GlobalKey();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              home: const TakhtiPreviewScreen(
                launch: TakhtiPreviewLaunch(childId: 'alice', takhtiNumber: 10),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Takhti 10 · Preview'), findsOneWidget);
      expect(find.textContaining('Preview ·'), findsOneWidget);
      expect(find.byType(FocusedPracticeScreen), findsNothing);
      expect(find.byKey(const ValueKey('hold-to-speak-action')), findsNothing);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(container.read(takhtiPageStateProvider)['alice/10/preview'], 1);
      expect(find.text('Page 2 of 2'), findsWidgets);
      if (Platform.environment['QARI_CAPTURE_NAV'] == '1') {
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory('build/navigation-qa').createSync(recursive: true);
          File(
            'build/navigation-qa/preview.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      expect(tester.takeException(), isNull);
    },
  );
  for (final takhti in [2, 10, 16]) {
    testWidgets(
      'development review opens Takhti $takhti preview words without online synthesis',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [isDeveloperAccountProvider.overrideWithValue(true)],
            child: MaterialApp(
              home: TakhtiPreviewScreen(
                launch: TakhtiPreviewLaunch(
                  childId: 'alice',
                  takhtiNumber: takhti,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('open its recording and model check'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(RegExp('Hear reference')), findsNothing);
        expect(find.bySemanticsLabel(RegExp('Review word')), findsWidgets);
        expect(find.byIcon(Icons.volume_up_outlined), findsNothing);
        expect(find.byIcon(Icons.mic_none_rounded), findsWidgets);
        expect(
          tester
              .widgetList<TakhtiTwoItemTile>(find.byType(TakhtiTwoItemTile))
              .every((tile) => tile.onTap != null),
          isTrue,
        );
        await tester.tap(find.byType(TakhtiTwoItemTile).first);
        await tester.pumpAndSettle();
        expect(find.byType(FocusedPracticeScreen), findsOneWidget);
        expect(find.text('Hear example'), findsOneWidget);
      },
    );
  }
  testWidgets('child navigation stays usable with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _harness(_CurriculumFixture(), textScale: 2),
      ),
    );
    await tester.pumpAndSettle();
    await _enterLearner(tester, 'alice');
    await tester.pumpAndSettle();
    expect(find.text('Your Takhti Journey'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-learn')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-practice')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-stars')), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (Platform.environment['QARI_CAPTURE_NAV'] == '1') {
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/navigation-qa').createSync(recursive: true);
        File(
          'build/navigation-qa/learn-large-text.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets(
    'no learner can browse tabs without constructing learner services',
    (tester) async {
      final service = _CurriculumFixture();
      await tester.pumpWidget(_harness(service, children: []));
      await tester.pumpAndSettle();
      for (final label in ['Progress', 'Plan']) {
        await tester.tap(
          find.descendant(
            of: find.byType(AppMainNavigationBar),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Add or select a learner from Home to continue.'),
          findsOneWidget,
        );
      }
      expect(service.readChildren, isEmpty);
      expect(service.revisionCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('named route redirect selects the existing shell', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(MainShellScreen));
    Navigator.of(context).pushNamed(AppRoutes.learn, arguments: 'bob');
    await tester.pumpAndSettle();
    expect(find.byType(MainShellScreen), findsOneWidget);
    expect(find.byType(ShellDestinationRedirect), findsNothing);
    expect(find.text('Your Takhti Journey'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainShellScreen)),
    );
    expect(
      container.read(familyDashboardProvider).requireValue.selectedChildId,
      'bob',
    );
    expect(container.read(appDestinationProvider), AppMainDestination.learn);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(container.read(appDestinationProvider), AppMainDestination.learn);
  });
  testWidgets('child route waits for one Explore audio stop', (tester) async {
    final audio = _BlockingExploreAudio();
    final previous = ExploreAudio.current;
    ExploreAudio.current = audio;
    addTearDown(() => ExploreAudio.current = previous);

    await tester.pumpWidget(_harness(_CurriculumFixture()));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(MainShellScreen));
    final navigator = Navigator.of(context);
    unawaited(navigator.pushNamed(AppRoutes.learn));
    await tester.pump();
    expect(audio.calls, 1);
    expect(navigator.canPop(), isTrue);

    audio.stopped.complete();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(audio.calls, 1);
  });
  testWidgets('navigation state reset clears tab and page memories', (
    tester,
  ) async {
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            return MaterialApp(
              home: Scaffold(
                body: TextButton(
                  onPressed: () => AppNavigation.clear(r),
                  child: const Text('Clear'),
                ),
              ),
            );
          },
        ),
      ),
    );
    ref
        .read(appDestinationProvider.notifier)
        .select(AppMainDestination.practice);
    ref.read(takhtiPageStateProvider.notifier).save('alice/10/preview', 1);
    ref.read(selectedLearnerProvider.notifier).select('alice');
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(ref.read(appDestinationProvider), AppMainDestination.home);
    expect(ref.read(takhtiPageStateProvider), isEmpty);
    expect(ref.read(selectedLearnerProvider), isNull);
  });
}

class _BlockingExploreAudio implements ExploreAudio {
  final stopped = Completer<void>();
  int calls = 0;

  @override
  Future<void> stop() {
    calls++;
    return stopped.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _showStage(WidgetTester tester, Finder node, double delta) =>
    tester.scrollUntilVisible(
      node,
      delta,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('learn-alice')),
        matching: find.byType(Scrollable),
      ),
    );

Future<void> _enterLearner(WidgetTester tester, String id) async {
  final target = find.byKey(ValueKey('start-$id'));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  if (target.hitTestable().evaluate().isEmpty) {
    final next = find.byTooltip('Next learner');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.ensureVisible(target);
  }
  await tester.tap(target.hitTestable());
  await tester.pumpAndSettle();
}

Future<void> _returnToParent(WidgetTester tester) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(ParentAccessButton).first),
  );
  await tester.pump(const Duration(seconds: 2));
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _harness(
  _CurriculumFixture service, {
  List<ChildProfile> children = const [alice, bob],
  double textScale = 1,
}) => ProviderScope(
  overrides: [
    learnerCurriculumServiceProvider.overrideWithValue(service),
    familyDashboardProvider.overrideWith(() => _Dashboard(children)),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    theme: AppTheme.light(),
    home: const MainShellScreen(),
    routes: {
      AppRoutes.lessonPreparation: (context) => Scaffold(
        body: Text(
          'Opened current Takhti ${(ModalRoute.of(context)!.settings.arguments as LessonLaunch).takhtiNumber}',
        ),
      ),
      AppRoutes.takhtiPreview: (context) => Scaffold(
        body: Text(
          'Revisit Takhti ${(ModalRoute.of(context)!.settings.arguments as TakhtiPreviewLaunch).takhtiNumber}',
        ),
      ),
      AppRoutes.learn: (context) => ShellDestinationRedirect(
        destination: AppMainDestination.learn,
        childId: ModalRoute.of(context)?.settings.arguments as String?,
      ),
    },
  ),
);

class _Dashboard extends FamilyDashboardViewModel {
  _Dashboard(this.children);
  final List<ChildProfile> children;
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: children,
    selectedChildId: children.isEmpty ? null : children.first.id,
  );
}

class _CurriculumFixture extends LearnerCurriculumService {
  _CurriculumFixture({this.startingTakhti, this.assumeMastery = true})
    : super(
        client: SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  final int? startingTakhti;
  final bool assumeMastery;
  final readChildren = <String>[];
  int revisionCalls = 0;
  final revisionRows = <Map<String, dynamic>>[];
  final launchChildren = <String>[];
  Completer<LessonLaunch?>? pendingLaunch;
  @override
  Future<LessonLaunch?> launchLesson(String childId) async {
    launchChildren.add(childId);
    if (pendingLaunch != null) return pendingLaunch!.future;
    return LessonLaunch(
      childId: childId,
      studyPlanItemId: 'plan-$childId',
      takhtiNumber: startingTakhti ?? (childId == 'alice' ? 2 : 5),
      lessonDate: DateTime(2026, 10, 7),
      status: StudyPlanItemStatus.scheduled,
    );
  }

  @override
  Future<LearnerCurriculum> fetch(String childId) async {
    readChildren.add(childId);
    return LearnerCurriculum(
      currentTakhti: startingTakhti ?? (childId == 'alice' ? 2 : 5),
      takhtis: [
        for (var n = 1; n <= 16; n++)
          TakhtiProgress(
            number: n,
            totalItems: 30,
            masteredItems: assumeMastery && n == 1 && childId == 'alice'
                ? 30
                : 0,
            mastered: assumeMastery && n == 1 && childId == 'alice',
          ),
      ],
    );
  }

  @override
  Future<List<Map<String, dynamic>>> revisionItems(
    String childId, {
    int? takhti,
    int offset = 0,
  }) async {
    revisionCalls++;
    return revisionRows;
  }
}
