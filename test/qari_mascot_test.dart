import 'dart:convert';
import 'dart:io';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_mascot_feedback.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

PronunciationResult result(
  String id, {
  String verdict = 'different',
  bool demo = false,
}) => PronunciationResult.fromJson({
  'id': id,
  'attempt_id': id,
  'parent_id': 'parent',
  'child_id': 'child',
  'passed': verdict == 'match',
  'provider': demo ? 'demo_fallback' : 'modal_ensemble',
  'provider_payload': {'combined_verdict': verdict},
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'confirmed misses encourage, then express concern; a match resets them',
    () {
      final feedback = PracticeMascotFeedback();
      feedback.record(result('first'));
      expect(feedback.mood, QariMascotMood.encouraging);
      feedback.record(result('second'));
      expect(feedback.mood, QariMascotMood.encouraging);
      feedback.record(result('third'));
      expect(feedback.mood, QariMascotMood.sad);
      feedback.record(result('match', verdict: 'match'));
      expect(feedback.mood, QariMascotMood.excited);
      expect(feedback.consecutiveMisses, 0);
    },
  );

  test(
    'uncertain/demo results and duplicate responses do not escalate concern',
    () {
      final feedback = PracticeMascotFeedback();
      feedback.record(result('first'));
      feedback.record(result('first'));
      expect(feedback.consecutiveMisses, 1);
      expect(feedback.reaction, 1);
      feedback.record(result('uncertain', verdict: 'uncertain'));
      expect(feedback.mood, QariMascotMood.idle);
      expect(feedback.consecutiveMisses, 0);
      feedback.record(result('demo', demo: true));
      expect(feedback.mood, QariMascotMood.idle);
      expect(feedback.consecutiveMisses, 0);
    },
  );

  setUpAll(() async {
    for (final mood in QariMascotMood.values) {
      final composition = await AssetLottie(QariMascot.assetFor(mood)).load();
      expect(
        composition.duration,
        Duration(
          seconds: switch (mood) {
            QariMascotMood.greeting => 1,
            QariMascotMood.butterfly => 10,
            QariMascotMood.peek => 8,
            _ => 3,
          },
        ),
      );
    }
  });

  test('all looping reactions have matching visible start/end keyframes', () {
    Iterable<Map> properties(Object? value) sync* {
      if (value is Map) {
        if (value['a'] == 1 && value['k'] is List) yield value;
        for (final child in value.values) {
          yield* properties(child);
        }
      } else if (value is List) {
        for (final child in value) {
          yield* properties(child);
        }
      }
    }

    for (final mood in QariMascotMood.values) {
      final clip =
          jsonDecode(File(QariMascot.assetFor(mood)).readAsStringSync()) as Map;
      for (final layer in clip['layers'] as List) {
        final opacity = layer['ks']['o'] as Map;
        if (opacity['a'] == 1 &&
            opacity['k'].first['s'][0] == 0 &&
            opacity['k'].last['s'][0] == 0) {
          continue;
        }
        for (final prop in properties(layer)) {
          expect(
            prop['k'].first['s'],
            prop['k'].last['s'],
            reason: '${mood.name}: ${layer['nm']}',
          );
        }
      }
    }
  });

  Widget harness({
    bool loop = true,
    bool enabled = true,
    bool reduced = false,
    int reaction = 0,
    bool replayOnReturn = false,
    QariMascotMood mood = QariMascotMood.excited,
  }) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Scaffold(
        body: TickerMode(
          enabled: enabled,
          child: QariMascot(
            key: const ValueKey('mascot'),
            mood: mood,
            loop: loop,
            replayKey: reaction,
            replayOnReturn: replayOnReturn,
          ),
        ),
      ),
    ),
  );

  AnimationController controller(WidgetTester tester) =>
      tester.widget<LottieBuilder>(find.byType(LottieBuilder)).controller!
          as AnimationController;

  testWidgets('reduced motion uses the matching poster and skips the player', (
    tester,
  ) async {
    await tester.pumpWidget(harness(reduced: true));
    await tester.pumpAndSettle();
    Finder poster(QariMascotMood mood) =>
        find.image(AssetImage(QariMascot.posterFor(mood)));
    expect(find.byType(LottieBuilder), findsNothing);
    expect(poster(QariMascotMood.excited), findsOneWidget);
    await tester.pumpWidget(harness(reduced: true, mood: QariMascotMood.sad));
    expect(poster(QariMascotMood.sad), findsOneWidget);
    await tester.pumpWidget(harness(mood: QariMascotMood.sad));
    await tester.pump();
    expect(controller(tester).isAnimating, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the splash greeting holds its finish until explicitly replayed',
    (tester) async {
      await tester.pumpWidget(
        harness(mood: QariMascotMood.greeting, loop: false),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(controller(tester).isCompleted, isTrue);
      expect(controller(tester).isAnimating, isFalse);
      await tester.pumpWidget(
        harness(mood: QariMascotMood.greeting, loop: false),
      );
      expect(controller(tester).value, 1);
      await tester.pumpWidget(
        harness(mood: QariMascotMood.greeting, loop: false, reaction: 1),
      );
      expect(controller(tester).value, 0);
      expect(controller(tester).isAnimating, isTrue);
    },
  );

  testWidgets(
    'reactions loop, keep their phase on rebuild, pause hidden and replay deliberately',
    (tester) async {
      await tester.pumpWidget(harness());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller(tester).isAnimating, isTrue);
      final beforeRebuild = controller(tester).value;
      await tester.pumpWidget(harness());
      expect(controller(tester).value, closeTo(beforeRebuild, .001));
      await tester.pump(const Duration(seconds: 4));
      expect(controller(tester).isAnimating, isTrue);
      await tester.pumpWidget(harness(enabled: false));
      final held = controller(tester).value;
      await tester.pump(const Duration(seconds: 1));
      expect(controller(tester).isAnimating, isFalse);
      expect(controller(tester).value, held);
      await tester.pumpWidget(harness());
      expect(controller(tester).value, closeTo(held, .001));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller(tester).isAnimating, isTrue);
      await tester.pumpWidget(harness(reaction: 1));
      expect(controller(tester).value, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller(tester).isAnimating, isTrue);
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a page return replays only when requested by the surface', (
    tester,
  ) async {
    await tester.pumpWidget(harness(replayOnReturn: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpWidget(harness(enabled: false, replayOnReturn: true));
    expect(controller(tester).isAnimating, isFalse);
    await tester.pumpWidget(harness(replayOnReturn: true));
    expect(controller(tester).value, 0);
    expect(controller(tester).isAnimating, isTrue);
  });

  testWidgets(
    'butterfly visit loops, retains its phase and respects reduced motion',
    (tester) async {
      await tester.pumpWidget(harness(mood: QariMascotMood.butterfly));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller(tester).duration, const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 11));
      expect(controller(tester).isAnimating, isTrue);
      final held = controller(tester).value;
      await tester.pumpWidget(
        harness(mood: QariMascotMood.butterfly, enabled: false),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(controller(tester).isAnimating, isFalse);
      expect(controller(tester).value, closeTo(held, .001));
      await tester.pumpWidget(harness(mood: QariMascotMood.butterfly));
      expect(controller(tester).value, closeTo(held, .001));
      expect(controller(tester).isAnimating, isTrue);
      final playback = controller(tester);
      await tester.pumpWidget(
        harness(mood: QariMascotMood.butterfly, reduced: true),
      );
      expect(find.byType(LottieBuilder), findsNothing);
      expect(playback.isAnimating, isFalse);
      expect(playback.value, .4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('scrolling the character out of view pauses its reaction', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: const Column(
              children: [QariMascot(), SizedBox(height: 1600)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller(tester).isAnimating, isTrue);
    scroll.jumpTo(700);
    await tester.pump();
    expect(controller(tester).isAnimating, isFalse);
    final held = controller(tester).value;
    scroll.jumpTo(0);
    await tester.pump();
    expect(controller(tester).value, closeTo(held, .001));
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller(tester).isAnimating, isTrue);
    expect(tester.takeException(), isNull);
  });
}
