import 'helpers/ambient_mascot_motion.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/shared/widgets/inputs/setting_stepper.dart';
import '../tool/courtyard_preview.dart' as preview;

class _SettingsFixture extends preview.PreviewDashboard {
  bool fail = true;
  FamilySettings? saved;
  @override
  Future<void> saveSettings(FamilySettings value) async {
    if (fail) throw StateError('Offline');
    saved = value;
    state = AsyncData(state.requireValue.copyWith(settings: value));
  }
}

void main() {
  useReducedMotionForAmbientMascots();
  TestWidgetsFlutterBinding.ensureInitialized();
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
  testWidgets(
    'defaults stepper saves exact values; failure retains changes for retry',
    (tester) async {
      final fixture = _SettingsFixture();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [familyDashboardProvider.overrideWith(() => fixture)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Consumer(
              builder: (context, ref, _) {
                ref.watch(familyDashboardProvider);
                return Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LearningDefaultsScreen(
                          settings: preview.previewFamily.settings,
                        ),
                      ),
                    ),
                    child: const Text('Open defaults'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open defaults'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      await tester.tap(find.byTooltip('Increase Study days per week'));
      await tester.tap(find.byTooltip('Increase Session length'));
      await tester.tap(find.byTooltip('Decrease Repetitions per letter'));
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) =>
                    w is IconButton &&
                    w.tooltip == 'Increase Study days per week',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Save defaults'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save.'), findsOneWidget);
      expect(find.text('35 min'), findsOneWidget);
      fixture.fail = false;
      await tester.tap(find.text('Save defaults'));
      await tester.pumpAndSettle();
      expect(fixture.saved?.studyDaysPerWeek, 6);
      expect(fixture.saved?.sessionMinutes, 35);
      expect(fixture.saved?.repetitionsPerLetter, 4);
      expect(find.text('Open defaults'), findsOneWidget);
    },
  );

  testWidgets(
    'milestones show pending goals and retain earned badges after a streak reset',
    (tester) async {
      Future<void> show(LearnerRewardsSummary summary) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearnerMilestones(summary: summary),
            ),
          ),
        ),
      );
      await show(const LearnerRewardsSummary());
      expect(find.textContaining('Next goal'), findsNWidgets(2));
      expect(find.textContaining('0 of 16 mastered'), findsOneWidget);
      await show(
        const LearnerRewardsSummary(
          firstStep: true,
          bestStreak: 5,
          currentStreak: 0,
          masteredTakhtis: [1, 2],
        ),
      );
      expect(find.textContaining('Earned ·'), findsNWidgets(2));
      expect(find.textContaining('2 of 16 mastered'), findsOneWidget);
      expect(find.textContaining('Next goal'), findsNothing);
    },
  );

  for (final size in [const Size(320, 740), const Size(740, 360)]) {
    for (final screen in ['account', 'defaults', 'learner-settings', 'plan']) {
      testWidgets('$screen works with 2x text at $size', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          preview.CourtyardPreview(initialScreen: screen),
        );
        await tester.pumpAndSettle(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        if (screen == 'plan') {
          await tester.scrollUntilVisible(
            find.text('Edit study routine').hitTestable(),
            100,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(find.text('Edit study routine'));
          await tester.pumpAndSettle();
          expect(find.byType(SettingStepper), findsNWidgets(2));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  testWidgets(
    'Plan keeps one routine editor without a duplicate scene action',
    (tester) async {
      await tester.pumpWidget(
        const preview.CourtyardPreview(initialScreen: 'plan'),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byType(SettingStepper), findsNothing);
      expect(find.text('Adjust routine'), findsNothing);
      expect(find.text('Set study days'), findsNothing);
      await tester.tap(find.text('Edit study routine'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingStepper), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    },
  );
  testWidgets(
    'Plan restores scrolled panels without confusing expansion and scroll state',
    (tester) async {
      tester.view.physicalSize = const Size(390, 750);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const preview.CourtyardPreview(initialScreen: 'plan'),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.tap(find.text('Full plan'));
      await tester.pumpAndSettle();
      final list = find.byType(ListView).last;
      await tester.drag(list, const Offset(0, -1600));
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, 1600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Edit study routine'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    },
  );

  if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
    for (final screen in ['plan-editor', 'chooser', 'milestones']) {
      testWidgets('capture $screen interactions', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: screen == 'milestones'
                ? MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.light(),
                    home: const Scaffold(
                      body: SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: LearnerMilestones(
                          summary: LearnerRewardsSummary(),
                        ),
                      ),
                    ),
                  )
                : const preview.CourtyardPreview(initialScreen: 'plan'),
          ),
        );
        await tester.pumpAndSettle(const Duration(seconds: 1));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        if (screen == 'plan-editor') {
          await tester.tap(find.text('Edit study routine'));
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView).last, const Offset(0, -300));
        } else if (screen == 'chooser') {
          await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('.impeccable/review/settings-plan')
            ..createSync(recursive: true);
          File(
            '${dir.path}/$screen-390.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }
}
