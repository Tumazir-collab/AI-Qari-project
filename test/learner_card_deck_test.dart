import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/screens/family_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const first = ChildProfile(
  id: 'a',
  parentId: 'p',
  displayName: 'Amina',
  learningPace: LearningPace.standard,
  currentTakhti: 1,
  masteryThreshold: 80,
  isActive: true,
);
const second = ChildProfile(
  id: 'b',
  parentId: 'p',
  displayName: 'Fatima',
  learningPace: LearningPace.standard,
  currentTakhti: 2,
  masteryThreshold: 80,
  isActive: true,
);
const third = ChildProfile(
  id: 'c',
  parentId: 'p',
  displayName: 'Maryam',
  learningPace: LearningPace.standard,
  currentTakhti: 3,
  masteryThreshold: 80,
  isActive: true,
);

void main() {
  setUpAll(() async {
    for (final font in ['Roboto', 'MaterialIcons']) {
      await (FontLoader(font)..addFont(
            rootBundle.load(
              font == 'Roboto'
                  ? 'fonts/Roboto-Regular.ttf'
                  : 'fonts/MaterialIcons-Regular.otf',
            ),
          ))
          .load();
    }
  });
  String? action;
  Widget harness({
    List<ChildProfile> children = const [first, second],
    bool reduced = false,
    double scale = 1,
  }) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ParentLearnerDeck(
              state: FamilyDashboardState(
                settings: FamilySettings.defaults('p'),
                children: children,
              ),
              onStart: (child) => action = 'start-${child.id}',
              onPlan: (child) => action = 'plan-${child.id}',
              onProgress: (child) => action = 'progress-${child.id}',
              onEdit: (child) => action = 'edit-${child.id}',
            ),
          ),
        ),
      ),
    ),
  );

  Transform pose(WidgetTester tester, String id) =>
      tester.widget<Transform>(find.byKey(ValueKey('learner-pose-$id')));
  List<Key?> layers(WidgetTester tester) => tester
      .widget<Stack>(find.byKey(const ValueKey('learner-deck-stack')))
      .children
      .map((child) => child.key)
      .toList();

  testWidgets('named learner selector is visible above the card stack', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    expect(find.text('Amina · 1 / 2').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byTooltip('Next learner')).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('learner-deck-stack'))).dy,
      ),
    );
  });

  testWidgets(
    'shuffle lifts, swaps actual layers, then returns the same card behind',
    (tester) async {
      await tester.pumpWidget(harness());
      final original = tester.element(
        find.byKey(const ValueKey('learner-layer-a')),
      );
      await tester.tap(find.text('Amina').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      final outward = pose(tester, 'a').transform;
      expect(outward.getTranslation().x, greaterThan(0));
      expect(outward.getColumn(0).length, lessThan(1));
      expect(outward.entry(1, 0), greaterThan(0));
      expect(layers(tester).last, const ValueKey('learner-layer-a'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(layers(tester).first, const ValueKey('learner-layer-a'));
      final turnaround = pose(tester, 'a').transform.getTranslation().x;
      expect(turnaround, greaterThan(outward.getTranslation().x));
      expect(
        tester.element(find.byKey(const ValueKey('learner-layer-a'))),
        same(original),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('learner-layer-a')),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        pose(tester, 'a').transform.getTranslation().x,
        lessThan(turnaround),
      );
      await tester.pumpAndSettle();
      expect(
        pose(tester, 'a').transform.getColumn(0).length,
        closeTo(.965, .001),
      );
      expect(pose(tester, 'b').transform.isIdentity(), isTrue);
      expect(layers(tester).last, const ValueKey('learner-layer-b'));
      expect(
        tester.element(find.byKey(const ValueKey('learner-layer-a'))),
        same(original),
      );
    },
  );

  testWidgets(
    'three learners cycle through all motion slots without losing cards',
    (tester) async {
      await tester.pumpWidget(harness(children: [first, second, third]));
      for (var cycle = 0; cycle < 4; cycle++) {
        await tester.tap(find.byTooltip('Next learner'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final outgoing = ['a', 'b', 'c'][cycle % 3];
        expect(
          pose(tester, outgoing).transform.getTranslation().x.sign,
          cycle.isEven ? 1 : -1,
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            '${[first, second, third][(cycle + 1) % 3].displayName} · ${(cycle + 1) % 3 + 1} / 3',
          ),
          findsOneWidget,
        );
        expect(find.byType(ParentLearnerCard), findsNWidgets(3));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'refresh during motion cancels safely; reduced motion finishes immediately',
    (tester) async {
      await tester.pumpWidget(harness());
      await tester.tap(find.byTooltip('Next learner'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpWidget(harness(children: [second, first, third]));
      await tester.pumpAndSettle();
      expect(find.text('Amina · 2 / 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Next learner'));
      await tester.pump();
      await tester.pumpWidget(
        harness(children: [second, first, third], reduced: true),
      );
      await tester.pump();
      expect(find.text('Maryam · 3 / 3'), findsOneWidget);
      expect(pose(tester, 'c').transform.isIdentity(), isTrue);
      await tester.pumpWidget(harness(children: [first]));
      expect(find.text('Amina'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('capture actual shuffle frames', (tester) async {
    if (Platform.environment['QARI_CAPTURE_DECK'] != '1') return;
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    for (var frame = 0; frame < 30; frame++) {
      if (frame == 3) {
        await tester.tap(find.text('Amina').hitTestable());
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 17));
      await _capture(tester, 'shuffle-${frame.toString().padLeft(2, '0')}');
    }
  });

  testWidgets(
    'card tap cycles and wraps; buttons and menu act on the top learner',
    (tester) async {
      await tester.pumpWidget(harness());
      await tester.tap(find.text('Amina').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Fatima · 2 / 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('start-b')).hitTestable());
      expect(action, 'start-b');
      expect(find.text('Fatima · 2 / 2'), findsOneWidget);
      await tester.tap(find.text('View progress').hitTestable());
      expect(action, 'progress-b');
      await tester.tap(find.byTooltip('Options for Fatima').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit learner'));
      await tester.pumpAndSettle();
      expect(action, 'edit-b');
      expect(find.text('Fatima · 2 / 2'), findsOneWidget);
      await tester.tap(find.text('Fatima').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Amina · 1 / 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'refresh preserves learner identity and deletion returns to a valid card',
    (tester) async {
      await tester.pumpWidget(harness(reduced: true));
      await tester.tap(find.byTooltip('Next learner'));
      await tester.pump();
      expect(find.text('Fatima · 2 / 2'), findsOneWidget);
      await tester.pumpWidget(
        harness(children: [second, first], reduced: true),
      );
      expect(find.text('Fatima · 1 / 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('start-b')).hitTestable());
      expect(action, 'start-b');
      await tester.pumpWidget(harness(children: [first], reduced: true));
      expect(find.byTooltip('Next learner'), findsNothing);
      expect(find.text('Amina'), findsOneWidget);
      await tester.pumpWidget(harness(children: [], reduced: true));
      expect(find.byType(ParentLearnerCard), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('swipe and previous control cycle in both directions', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.fling(
      find.text('Amina').hitTestable(),
      const Offset(-220, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(find.text('Fatima · 2 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous learner'));
    await tester.pumpAndSettle();
    expect(find.text('Amina · 1 / 2'), findsOneWidget);
  });

  for (final width in [360.0, 1000.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('deck fits width $width and text scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(harness(scale: scale));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _capture(tester, 'deck-$width-$scale');
      });
    }
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (Platform.environment['QARI_CAPTURE_DECK'] != '1') return;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/learner-deck-review').createSync(recursive: true);
    File(
      'build/learner-deck-review/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
