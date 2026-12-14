import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/features/lessons/widgets/evolving_courtyard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/ambient_mascot_motion.dart';

LearnerCurriculum _curriculum({
  int words = 0,
  int mastered = 0,
  int current = 1,
  bool developer = false,
}) => LearnerCurriculum(
  currentTakhti: current,
  takhtis: [
    for (var number = 1; number <= 10; number++)
      TakhtiProgress(
        number: number,
        totalItems: 30,
        masteredItems: number <= mastered
            ? 30
            : number == mastered + 1
            ? words
            : 0,
        mastered: number <= mastered,
        developerUnlocked: developer,
      ),
  ],
);

void main() {
  useReducedMotionForAmbientMascots();
  setUpAll(() async {
    for (final (family, asset) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  test(
    'courtyard grows from saved mastery, not start level or developer access',
    () {
      final empty = CourtyardGrowth.fromCurriculum(
        _curriculum(current: 10, developer: true),
      );
      expect(empty.words, 0);
      expect(empty.takhtis, 0);
      expect(empty.plants, 0);
      final first = CourtyardGrowth.fromCurriculum(_curriculum(words: 1));
      expect(first.plants, 1);
      expect(first.takhtis, 0);
      final earned = CourtyardGrowth.fromCurriculum(
        _curriculum(words: 6, mastered: 5),
      );
      expect(earned.words, 156);
      expect(earned.takhtis, 5);
      expect(earned.plants, 6);
      expect(earned.level, greaterThan(first.level));
      expect(
        CourtyardGrowth.fromCurriculum(_curriculum(mastered: 10)).takhtis,
        10,
      );
    },
  );

  testWidgets(
    'saved growth reveals once and ordinary rebuild preserves its phase',
    (tester) async {
      Widget frame(
        LearnerCurriculum curriculum, {
        bool reduced = false,
        String child = 'one',
        bool visible = true,
      }) => MaterialApp(
        theme: AppTheme.light(),
        builder: (context, content) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: content!,
        ),
        home: Scaffold(
          body: TickerMode(
            enabled: visible,
            child: EvolvingCourtyard(
              key: ValueKey(child),
              curriculum: curriculum,
            ),
          ),
        ),
      );
      await tester.pumpWidget(frame(_curriculum()));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(frame(_curriculum(words: 1)));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      final phase = _reveal(tester);
      await tester.pumpWidget(frame(_curriculum(words: 2)));
      expect(_reveal(tester), closeTo(phase, .001));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.textContaining('2 words mastered'), findsOneWidget);
      await tester.pumpWidget(frame(_curriculum(mastered: 5), reduced: true));
      await tester.pump();
      final courtyard = find.byType(EvolvingCourtyard);
      expect(MediaQuery.disableAnimationsOf(tester.element(courtyard)), isTrue);
      expect(_reveal(tester), 1);
      await tester.pumpAndSettle();
      expect(find.textContaining('5 Takhti mastered'), findsOneWidget);
      await tester.pumpWidget(frame(_curriculum(mastered: 10), child: 'two'));
      await tester.pump();
      expect(
        _reveal(tester),
        1,
        reason:
            'Another learner opens their saved courtyard without a new-reward animation.',
      );
      await tester.pumpWidget(
        frame(_curriculum(), child: 'two', visible: false),
      );
      await tester.pumpWidget(
        frame(_curriculum(words: 1), child: 'two', visible: false),
      );
      await tester.pumpWidget(frame(_curriculum(words: 1), child: 'two'));
      expect(_reveal(tester), 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (size, scale, label) in [
    (const Size(320, 640), 1.0, 'phone'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(1000, 1000), 1.0, 'tablet'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('Learn stays focused on the current Takhti at $label', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = GlobalKey();
      final service = _CurriculumService(
        _curriculum(words: 4, mastered: 5, current: 6),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: ProviderScope(
            overrides: [
              learnerCurriculumServiceProvider.overrideWithValue(service),
              familyDashboardProvider.overrideWith(_Dashboard.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (context, content) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true,
                ),
                child: content!,
              ),
              home: Scaffold(
                appBar: AppBar(title: const Text('Amina')),
                bottomNavigationBar: const SizedBox(height: 64),
                body: const LearnLandingScreen(childId: 'learner'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = find.byKey(const ValueKey('takhti-node-6'));
      expect(node.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(node).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(find.byKey(const PageStorageKey('learn-learner')))
              .bottom,
        ),
      );
      expect(find.byType(EvolvingCourtyard), findsNothing);
      expect(tester.takeException(), isNull);
      if (Platform.environment['QARI_CAPTURE_WOW'] == '1') {
        await tester.runAsync(() async {
          final image =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory('build/wow-review')
            ..createSync(recursive: true);
          File(
            '${directory.path}/learn-clean-$label.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }

  if (Platform.environment['QARI_CAPTURE_WOW'] == '1') {
    testWidgets('capture saved courtyard growth stages', (tester) async {
      tester.view.physicalSize = const Size(680, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    for (final (label, curriculum) in [
                      (
                        'Fixture: no saved mastery',
                        _curriculum(current: 8, developer: true),
                      ),
                      ('Fixture: first mastered word', _curriculum(words: 1)),
                      (
                        'Fixture: five mastered Takhti',
                        _curriculum(mastered: 5),
                      ),
                      (
                        'Fixture: ten mastered Takhti',
                        _curriculum(mastered: 10),
                      ),
                    ]) ...[
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      EvolvingCourtyard(curriculum: curriculum),
                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image =
            await (capture.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('build/wow-review')
          ..createSync(recursive: true);
        File(
          '${directory.path}/courtyard-growth-stages.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}

double _reveal(WidgetTester tester) {
  final dynamic painter = tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(EvolvingCourtyard),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter;
  return painter.reveal as double;
}

class _CurriculumService extends LearnerCurriculumService {
  _CurriculumService(this.curriculum)
    : super(
        client: SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  final LearnerCurriculum curriculum;
  @override
  Future<LearnerCurriculum> fetch(String childId) async => curriculum;
}

class _Dashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: const [],
  );
}
