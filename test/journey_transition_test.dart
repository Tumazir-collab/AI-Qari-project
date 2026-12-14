import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_progress.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_voice_controller.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/features/lessons/widgets/takhti_journey_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/courtyard_preview.dart' as preview;

void main() {
  testWidgets(
    'word progress animates changes while reporting the current step',
    (tester) async {
      Future<void> show(
        int index, {
        bool reduced = false,
        int takhti = 1,
      }) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Scaffold(
              body: LessonProgressHeader(
                progress: LessonProgress(currentIndex: index, totalItems: 4),
                practiceItems: catalogPracticeItems(takhti).take(4).toList(),
              ),
            ),
          ),
        ),
      );
      LinearProgressIndicator bar() =>
          tester.widget(find.byType(LinearProgressIndicator));
      await show(1);
      expect(bar().value, .5);
      await show(3);
      await tester.pump(const Duration(milliseconds: 60));
      final forward = bar().value!;
      expect(forward, inExclusiveRange(.5, 1.0));
      expect(bar().semanticsValue, '100');
      await show(0);
      expect(bar().value, closeTo(forward, .001));
      await tester.pump(const Duration(milliseconds: 60));
      expect(bar().value, inExclusiveRange(.25, forward));
      expect(bar().semanticsValue, '25');
      await show(0, reduced: true);
      expect(bar().value, .25);
      await show(2, reduced: true);
      expect(bar().value, .75);
      await show(2);
      expect(bar().value, .75);
      await show(0, takhti: 2);
      expect(bar().value, .25);
    },
  );

  testWidgets('the learner sign flies through lesson steps and native Back', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: const _Step(name: 'Courtyard', alignment: Alignment.topLeft),
      ),
    );
    final source = tester.getCenter(find.text('4'));
    final pushed = navigator.currentState!.push<int>(
      LessonJourneyRoute<int>(
        settings: const RouteSettings(
          name: '/preparation',
          arguments: 'child-a',
        ),
        builder: (_) =>
            const _Step(name: 'Preparation', alignment: Alignment.bottomRight),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('4'), findsOneWidget);
    final inFlight = tester.getCenter(find.text('4'));
    await tester.pumpAndSettle();
    final destination = tester.getCenter(find.text('4'));
    expect((inFlight - source).distance, greaterThan(5));
    expect((destination - inFlight).distance, greaterThan(5));
    expect(find.text('Preparation'), findsOneWidget);

    navigator.currentState!.push<void>(
      LessonJourneyRoute<void>(
        settings: const RouteSettings(name: '/practice'),
        builder: (_) =>
            const _Step(name: 'Practice', alignment: Alignment.topRight),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Practice'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Preparation'), findsOneWidget);
    navigator.currentState!.pop(7);
    await tester.pumpAndSettle();
    expect(await pushed, 7);
    expect(find.text('Courtyard'), findsOneWidget);
    expect(tester.getCenter(find.text('4')), source);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the sign and makes lesson routes instant', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const _Step(name: 'Courtyard', alignment: Alignment.topLeft),
      ),
    );
    final route = LessonJourneyRoute<void>(
      builder: (_) =>
          const _Step(name: 'Preparation', alignment: Alignment.bottomRight),
    );
    navigator.currentState!.push<void>(route);
    await tester.pumpAndSettle();
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(route.animation!.value, 1);
    expect(
      tester.widget<HeroMode>(find.byType(HeroMode).last).enabled,
      isFalse,
    );
    expect(find.text('4'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Courtyard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('different learners cannot share a flight identity', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TakhtiJourneyMarker(childId: 'child-a', number: 4),
              TakhtiJourneyMarker(childId: 'child-b', number: 4),
              TakhtiJourneyMarker(childId: 'child-a', number: 5),
            ],
          ),
        ),
      ),
    );
    final tags = tester.widgetList<Hero>(find.byType(Hero)).map((h) => h.tag);
    expect(tags.toSet(), hasLength(3));
    expect(tags, contains(TakhtiJourneyMarker.heroTag('child-b', 4)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('preparation and all ten overviews have one learner sign', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final font in ['Roboto', 'NotoNaskhArabic']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
    }
    final voice = LessonVoiceSession.shared;
    if (!voice.muted) voice.toggleMute();
    for (final preparation in [true, false]) {
      for (final number
          in preparation ? [1] : List.generate(10, (i) => i + 1)) {
        final launch = LessonLaunch(
          childId: preview.previewChild.id,
          studyPlanItemId: 'journey-$number',
          takhtiNumber: number,
          lessonDate: preview.previewLaunch.lessonDate,
          status: preview.previewLaunch.status,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('$preparation/$number'),
            overrides: [
              lessonServiceProvider.overrideWithValue(preview.PreviewLessons()),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: preparation
                  ? LessonPreparationScreen(launch: launch)
                  : LessonContentScreen(launch: launch),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TakhtiJourneyMarker), findsOneWidget);
        final marker = tester.widget<TakhtiJourneyMarker>(
          find.byType(TakhtiJourneyMarker),
        );
        expect(marker.childId, launch.childId);
        expect(marker.number, number);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}

class _Step extends StatelessWidget {
  const _Step({required this.name, required this.alignment});

  final String name;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: Padding(
      padding: const EdgeInsets.all(32),
      child: Align(
        alignment: alignment,
        child: const TakhtiJourneyMarker(childId: 'child-a', number: 4),
      ),
    ),
  );
}
