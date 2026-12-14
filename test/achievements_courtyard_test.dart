import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/features/lessons/widgets/evolving_courtyard.dart';
import 'package:ai_qari_project/shared/widgets/navigation/app_main_navigation.dart';
import 'package:ai_qari_project/shared/widgets/indicators/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/ambient_mascot_motion.dart';

LearnerCurriculum _curriculum(int mastered) => LearnerCurriculum(
  currentTakhti: 10,
  takhtis: [
    for (var number = 1; number <= 10; number++)
      TakhtiProgress(
        number: number,
        totalItems: 30,
        masteredItems: number <= mastered ? 30 : 0,
        mastered: number <= mastered,
        developerUnlocked: true,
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
    'Achievements renames the visible child destination while preserving its identity',
    () {
      expect(AppMainDestination.stars.name, 'stars');
      expect(AppMainDestination.stars.label, 'Achievements');
      expect(
        AppMainDestination.stars.peers.map((destination) => destination.label),
        ['Learn', 'Practice', 'Achievements'],
      );
      expect(AppMainDestination.stars.icon, Icons.emoji_events_outlined);
    },
  );

  testWidgets('courtyard loads saved mastery alongside existing rewards', (
    tester,
  ) async {
    final gate = Completer<LearnerCurriculum>();
    final service = _CurriculumService()..gate = gate;
    await tester.pumpWidget(_frame(service));
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppPageLoading &&
            widget.message == 'Preparing your courtyard...',
      ),
      findsOneWidget,
    );
    expect(find.byType(EvolvingCourtyard), findsNothing);
    gate.complete(_curriculum(5));
    await tester.pumpAndSettle();
    expect(find.text('Achievements'), findsOneWidget);
    expect(find.text('Your courtyard'), findsOneWidget);
    expect(find.textContaining('5 Takhti mastered'), findsOneWidget);
    expect(find.text('My streak'), findsOneWidget);
    expect(find.byType(LearnerStreakContent), findsOneWidget);
    expect(find.byKey(const PageStorageKey('stars-one')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed courtyard load offers retry without inventing empty progress',
    (tester) async {
      final service = _CurriculumService()..fail = true;
      await tester.pumpWidget(_frame(service));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your courtyard could not be loaded.'),
        findsOneWidget,
      );
      expect(find.byType(EvolvingCourtyard), findsNothing);
      expect(
        find.text('Your first mastered word plants a seed.'),
        findsNothing,
      );
      expect(find.text('My streak'), findsOneWidget);
      service.fail = false;
      final retry = find.widgetWithText(TextButton, 'Retry');
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.textContaining('5 Takhti mastered'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'courtyard goal uses the current saved level and explains badges',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final service = _CurriculumService();
        await tester.pumpWidget(_frame(service));
        await tester.pumpAndSettle();
        expect(find.text('Master Takhti 10'), findsOneWidget);
        expect(find.text('Your next flower'), findsOneWidget);
        final goal = find.byKey(const ValueKey('courtyard-next-goal'));
        final progress = find.descendant(
          of: goal,
          matching: find.byType(LinearProgressIndicator),
        );
        expect(tester.widget<LinearProgressIndicator>(progress).value, 0);
        final progressSemantics = tester
            .getSemantics(progress)
            .getSemanticsData();
        expect(progressSemantics.value, '0');
        expect(
          progressSemantics.label,
          contains('Takhti 10: 0 of 30 words mastered'),
        );
        await tester.ensureVisible(find.text('See milestones'));
        await tester.tap(find.text('See milestones'));
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        expect(sheet, findsOneWidget);
        final badge = find.descendant(
          of: sheet,
          matching: find.byKey(const ValueKey('takhti-mastery-1')),
        );
        await tester.ensureVisible(badge);
        await tester.tap(badge);
        await tester.pumpAndSettle();
        expect(
          find.text('Earned by mastering Takhti 1. This badge stays yours.'),
          findsOneWidget,
        );
        expect(service.mastered, 5);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'reentry refreshes saved growth and child changes remain isolated',
    (tester) async {
      final service = _CurriculumService();
      await tester.pumpWidget(_frame(service));
      await tester.pumpAndSettle();
      expect(find.textContaining('5 Takhti mastered'), findsOneWidget);
      service.mastered = 7;
      await tester.pumpWidget(_frame(service, visible: false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_frame(service));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 Takhti mastered'), findsOneWidget);
      await tester.pumpWidget(_frame(service, child: 'two'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 Takhti mastered'), findsNothing);
      expect(
        find.text('Your first mastered word plants a seed.'),
        findsOneWidget,
      );
      expect(service.children, containsAll(['one', 'two']));
      expect(find.byKey(const PageStorageKey('stars-two')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'saved progress refreshes the courtyard without replacing mastery on failure',
    (tester) async {
      final service = _CurriculumService();
      await tester.pumpWidget(_frame(service));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LearnerStarsScreen)),
      );
      final dashboard =
          container.read(familyDashboardProvider.notifier) as _Dashboard;
      service.mastered = 6;
      dashboard.savedProgress();
      await tester.pumpAndSettle();
      expect(find.textContaining('6 Takhti mastered'), findsOneWidget);
      service.fail = true;
      dashboard.savedProgress();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your courtyard could not be loaded.'),
        findsOneWidget,
      );
      expect(
        find.text('Your first mastered word plants a seed.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Achievements heading stays on one readable line at narrow large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final service = _CurriculumService();
      double? normalHeight;
      try {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(_frame(service, scale: scale));
          await tester.pumpAndSettle();
          final title = find.byKey(const ValueKey('achievements-page-title'));
          final paragraph = tester.renderObject<RenderParagraph>(title);
          final lines = paragraph.getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 12),
          );
          expect(lines.map((box) => box.top).toSet(), hasLength(1));
          expect(paragraph.didExceedMaxLines, isFalse);
          final painted = MatrixUtils.transformRect(
            paragraph.getTransformTo(null),
            Offset.zero & paragraph.size,
          );
          expect(painted.left, greaterThanOrEqualTo(24));
          expect(painted.right, lessThanOrEqualTo(296));
          if (normalHeight == null) {
            normalHeight = painted.height;
          } else {
            expect(painted.height, greaterThan(normalHeight));
          }
          expect(
            tester.getSemantics(title),
            matchesSemantics(label: 'Achievements', isHeader: true),
          );
          expect(tester.takeException(), isNull);
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final (size, scale, label) in [
    (const Size(320, 640), 1.0, 'phone'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(1000, 1000), 1.0, 'tablet'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('Achievements remains readable at $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: _frame(_CurriculumService(), scale: scale),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EvolvingCourtyard), findsOneWidget);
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
            '${directory.path}/achievements-$label.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
}

Widget _frame(
  _CurriculumService service, {
  String child = 'one',
  bool visible = true,
  double scale = 1,
}) => ProviderScope(
  overrides: [
    learnerCurriculumServiceProvider.overrideWithValue(service),
    familyDashboardProvider.overrideWith(_Dashboard.new),
    learnerRewardWeekProvider('one').overrideWith((ref) async => []),
    learnerRewardWeekProvider('two').overrideWith((ref) async => []),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    builder: (context, content) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(disableAnimations: true, textScaler: TextScaler.linear(scale)),
      child: content!,
    ),
    home: Scaffold(
      body: TickerMode(
        enabled: visible,
        child: LearnerStarsScreen(key: ValueKey(child), childId: child),
      ),
    ),
  ),
);

class _CurriculumService extends LearnerCurriculumService {
  _CurriculumService()
    : super(
        client: SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  int mastered = 5;
  bool fail = false;
  Completer<LearnerCurriculum>? gate;
  final children = <String>[];
  @override
  Future<LearnerCurriculum> fetch(String childId) async {
    children.add(childId);
    if (fail) throw StateError('Offline');
    return gate?.future ?? _curriculum(childId == 'two' ? 0 : mastered);
  }
}

class _Dashboard extends FamilyDashboardViewModel {
  void savedProgress() {
    final current = state.requireValue;
    final prior = current.summaryFor('one');
    state = AsyncData(
      current.copyWith(
        learningSummaries: {
          ...current.learningSummaries,
          'one': ChildLearningSummary(
            childId: 'one',
            scheduledCount: prior.scheduledCount,
            completedCount: prior.completedCount + 1,
            missedCount: prior.missedCount,
            rewards: prior.rewards,
          ),
        },
      ),
    );
  }

  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: const [
      ChildProfile(
        id: 'one',
        parentId: 'parent',
        displayName: 'Amina',
        learningPace: LearningPace.standard,
        currentTakhti: 10,
        masteryThreshold: 80,
        isActive: true,
      ),
      ChildProfile(
        id: 'two',
        parentId: 'parent',
        displayName: 'Maryam',
        learningPace: LearningPace.standard,
        currentTakhti: 10,
        masteryThreshold: 80,
        isActive: true,
      ),
    ],
    selectedChildId: 'one',
    learningSummaries: const {
      'one': ChildLearningSummary(
        childId: 'one',
        scheduledCount: 0,
        completedCount: 4,
        missedCount: 0,
        rewards: LearnerRewardsSummary(
          totalStars: 42,
          currentStreak: 3,
          bestStreak: 5,
          firstStep: true,
          hasActiveRoutine: true,
          masteredTakhtis: [1, 2, 3, 4, 5],
        ),
      ),
      'two': ChildLearningSummary(
        childId: 'two',
        scheduledCount: 0,
        completedCount: 0,
        missedCount: 0,
        rewards: LearnerRewardsSummary(totalStars: 0),
      ),
    },
  );
}
