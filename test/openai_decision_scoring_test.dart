import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/models/sound_match_decision.dart';
import 'package:ai_qari_project/features/lessons/widgets/model_comparison_cards.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> decision(double score) => {
  'status': 'ok',
  'provider': 'openai_decisions',
  'model': 'gpt-6-luna',
  'rubric': 'qaida-phonetic-match-v1',
  'score': score,
};

Map<String, dynamic> evidence({double? score, bool unavailable = false}) => {
  'status': 'ok',
  'verdict': 'different',
  'expected_phonemes': 'بَااءءَلِف',
  'observed_phonemes': 'بَااءَلِف',
  'zipformer': {
    'status': 'ok',
    'verdict': 'different',
    'expected_phonemes': 'بَااءءَلِف',
    'observed_phonemes': 'بَااَلِف',
  },
  if (score != null) 'decision': decision(score),
  if (unavailable) 'decision': {'status': 'unavailable'},
};

void main() {
  test('retired exception payload cannot supply a score', () {
    expect(
      SoundMatchDecision.fromJson({
        'status': 'ok',
        'provider': 'app_exception',
        'rubric': 'qaida-pronunciation-exceptions-v1',
        'rule': 'thaa-seen',
        'score': 70,
      }),
      isNull,
    );
  });
  for (final (score, passed, yellow) in [
    (0.0, false, false),
    (49.99, false, false),
    (50.0, false, true),
    (69.99, false, true),
    (70.0, true, false),
    (100.0, true, false),
  ]) {
    test(
      'decision $score keeps display bands separate from saved completion',
      () {
        final parsed = SoundMatchDecision.fromJson(decision(score))!;
        expect(parsed.passed, passed);
        expect(parsed.isYellow, yellow);
        final result = PronunciationResult.fromJson({
          'id': 'result',
          'attempt_id': 'attempt',
          'parent_id': 'parent',
          'child_id': 'child',
          'provider': 'modal_ensemble',
          'passed': passed,
          'provider_payload': {
            ...evidence(score: score),
            'combined_verdict': passed ? 'match' : 'different',
          },
        });
        expect(result.primaryScoreLabel, parsed.label);
        expect(result.eligibleForMastery, passed);
        expect(result.needsRetry, !passed);
        expect(result.countsTowardAttemptLimit, isTrue);
      },
    );
  }
  test('malformed decisions cannot display a fabricated percentage', () {
    for (final value in [
      null,
      {},
      {'status': 'unavailable'},
      {...decision(70), 'score': '70'},
      decision(-1),
      decision(101),
      decision(double.nan),
      decision(double.infinity),
      {...decision(70), 'provider': 'other'},
    ]) {
      expect(SoundMatchDecision.fromJson(value), isNull);
    }
  });

  for (final (score, color) in [
    (49.99, AppColors.errorContainer),
    (50.0, AppColors.secondaryLight),
    (69.99, AppColors.secondaryLight),
    (70.0, AppColors.successContainer),
  ]) {
    testWidgets('$score has its requested color, status and accessible label', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ModelComparisonCards(
                    result: evidence(score: score),
                    completionEnabled: true,
                    attemptsToPass: 3,
                  ),
                ),
              ),
            ),
          ),
        );
        final container = tester.widget<Container>(
          find.byKey(const ValueKey('sound-match-score')),
        );
        expect((container.decoration! as BoxDecoration).color, color);
        expect(
          tester
              .widget<FractionallySizedBox>(
                find.byKey(const ValueKey('sound-match-bar-fill')),
              )
              .widthFactor,
          score / 100,
        );
        expect(find.text(SoundMatchDecision(score).label), findsOneWidget);
        expect(
          find.text('Passed in 3 attempts'),
          score >= 70 ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(score >= 70 ? 'Ready to continue' : 'Practise again'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Sound-match estimate')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }
  testWidgets(
    'exact sound match shows a percentage; unavailable scoring can retry',
    (tester) async {
      var retries = 0;
      Widget screen(Map<String, dynamic> result) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ModelComparisonCards(result: result, onRetry: () => retries++),
        ),
      );
      await tester.pumpWidget(
        screen({
          ...evidence(),
          'verdict': 'match',
          'observed_phonemes': 'بَااءءَلِف',
          'differences': [],
        }),
      );
      expect(find.byKey(const ValueKey('sound-match-score')), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Muaalem'), findsNothing);
      await tester.pumpWidget(screen(evidence(unavailable: true)));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText && widget.data == 'Not available',
        ),
        findsOneWidget,
      );
      expect(find.text('0%'), findsNothing);
      await tester.tap(find.text('Try again'));
      expect(retries, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a review score does not claim lesson completion or attempts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ModelComparisonCards(
            result: evidence(score: 100),
            attemptsToPass: 1,
          ),
        ),
      ),
    );
    expect(find.text('Close sound match'), findsOneWidget);
    expect(find.text('Passed in 1 attempt'), findsNothing);
  });

  testWidgets('child result leads with the outcome and expands noise details', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ModelComparisonCards(
            result: evidence(score: 70),
            completionEnabled: true,
            embedded: true,
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Ready to continue')).dy,
      lessThan(tester.getTopLeft(find.text('Word')).dy),
    );
    expect(find.byKey(const ValueKey('background-noise-score')), findsNothing);
    await tester.tap(find.text('Recording details'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('background-noise-score')))
          .data,
      'Not available',
    );
    expect(find.text('Ready to continue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('legacy noise severity is separate from a passing sound score', (
    tester,
  ) async {
    for (final noiseScore in [0, 30, 65, 100]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ModelComparisonCards(
              result: {
                ...evidence(score: 70),
                'noise_analysis': {
                  'status': 'ok',
                  'method': 'webrtc-vad-dsp-v1',
                  'noise_score': noiseScore,
                },
              },
              completionEnabled: true,
              attemptsToPass: 1,
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('background-noise-score')))
            .data,
        '$noiseScore%',
      );
      expect(find.text('Ready to continue'), findsOneWidget);
      expect(find.text('Passed in 1 attempt'), findsOneWidget);
    }
  });

  testWidgets(
    'missing, insufficient or malformed noise never invents a percentage',
    (tester) async {
      for (final noise in [
        null,
        {},
        {'status': 'unavailable'},
        {
          'status': 'uncertain',
          'method': 'gemini-audio-v1',
          'noise_score': null,
        },
        {'status': 'insufficient_audio', 'reason': 'not_enough_background'},
        for (final score in [-1, 101, double.nan, double.infinity, '50'])
          {'status': 'ok', 'method': 'webrtc-vad-dsp-v1', 'noise_score': score},
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: ModelComparisonCards(
                result: {...evidence(score: 70), 'noise_analysis': noise},
              ),
            ),
          ),
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('background-noise-score')),
              )
              .data,
          'Not available',
        );
      }
    },
  );

  testWidgets(
    'Gemini noise advice never changes passing or failed sound scores',
    (tester) async {
      for (final soundScore in [40.0, 70.0]) {
        for (final noiseScore in [0, 25, 100]) {
          final description = noiseScore == 0
              ? 'No noticeable background noise.'
              : 'Possible TV noise.';
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: ModelComparisonCards(
                  result: {
                    ...evidence(score: soundScore),
                    'noise_analysis': {
                      'status': 'ok',
                      'method': 'gemini-audio-v1',
                      'noise_score': noiseScore,
                      'noise_types': noiseScore == 0 ? [] : ['tv'],
                      'description': description,
                    },
                  },
                  completionEnabled: true,
                  attemptsToPass: 2,
                ),
              ),
            ),
          );
          expect(find.text(description), findsOneWidget);
          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('background-noise-score')),
                )
                .data,
            '$noiseScore%',
          );
          expect(find.textContaining('AI severity estimate'), findsNothing);
          expect(
            find.text('Ready to continue'),
            soundScore >= 70 ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Passed in 2 attempts'),
            soundScore >= 70 ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Practise again'),
            soundScore < 70 ? findsOneWidget : findsNothing,
          );
        }
      }
    },
  );

  testWidgets('render score bands on phone and tablet', (tester) async {
    for (final font in ['Roboto', 'NotoNaskhArabic', 'MaterialIcons']) {
      final path = font == 'MaterialIcons'
          ? 'fonts/MaterialIcons-Regular.otf'
          : 'fonts/$font-Regular.ttf';
      await (FontLoader(font)..addFont(rootBundle.load(path))).load();
    }
    final output = Directory('.impeccable/review/gemini-noise')
      ..createSync(recursive: true);
    final key = GlobalKey();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [
      const Size(320, 1000),
      const Size(390, 844),
      const Size(800, 1100),
    ]) {
      tester.view.physicalSize = size;
      for (final score in [49.0, 50.0, 70.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(size.width == 320 ? 2 : 1),
              ),
              child: child!,
            ),
            home: RepaintBoundary(
              key: key,
              child: Scaffold(
                appBar: AppBar(title: const Text('Your reading')),
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ModelComparisonCards(
                    result: {
                      ...evidence(score: score),
                      'noise_analysis': {
                        'status': 'ok',
                        'method': 'gemini-audio-v1',
                        'noise_score': 25,
                        'description':
                            'Possible TV noise and faint background voices.',
                      },
                    },
                    completionEnabled: true,
                    attemptsToPass: 3,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${output.path}/score-${score.toInt()}-${size.width.toInt()}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        });
        expect(tester.takeException(), isNull);
      }
    }
  });
}
