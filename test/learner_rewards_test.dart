import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_success_celebration_dialog.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('Roboto')
      ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'));
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('older response has no new-award animation; new grant is parsed', () {
    final json = <String, dynamic>{
      'id': 'r',
      'attempt_id': 'a',
      'parent_id': 'p',
      'child_id': 'c',
      'passed': false,
      'provider': 'modal_ensemble',
      'pronunciation_score': 65,
    };
    expect(PronunciationResult.fromJson(json).newReward, isNull);
    json['new_reward'] = {'id': 'event', 'stars': 1, 'kind': 'daily_effort'};
    final result = PronunciationResult.fromJson(json);
    expect(result.eligibleForMastery, isFalse);
    expect(result.newReward?.stars, 1);
  });
  test('best streak retains badge while current streak resets', () {
    final summary = LearnerRewardsSummary.fromJson({
      'total_stars': 6,
      'current_streak': 0,
      'best_streak': 5,
      'has_active_routine': true,
      'first_step': true,
      'mastered_takhtis': [3],
      'today_status': 'pending',
    });
    expect(summary.consistentLearner, isTrue);
    expect(summary.masteredTakhtis, [3]);
    expect(summary.streakLabel, '0 planned-day streak');
  });
  test('empty and paused routines do not pretend to have active streaks', () {
    expect(const LearnerRewardsSummary().streakLabel, 'Set a study routine');
    expect(
      const LearnerRewardsSummary(todayStatus: 'starts_tomorrow').streakLabel,
      'Routine starts tomorrow',
    );
  });
  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('rewards fit ${width.toInt()}dp at text scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final captureKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: captureKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 800),
                  textScaler: TextScaler.linear(scale),
                ),
                child: const Scaffold(
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          LearnerRewardsCard(
                            compact: true,
                            summary: LearnerRewardsSummary(
                              totalStars: 125,
                              currentStreak: 12,
                              bestStreak: 12,
                              hasActiveRoutine: true,
                            ),
                          ),
                          LearnerRewardsCard(
                            summary: LearnerRewardsSummary(
                              totalStars: 125,
                              currentStreak: 12,
                              bestStreak: 12,
                              hasActiveRoutine: true,
                              firstStep: true,
                              todayStatus: 'day_off',
                              masteredTakhtis: [
                                1,
                                2,
                                3,
                                4,
                                5,
                                6,
                                7,
                                8,
                                9,
                                10,
                                11,
                                12,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (Platform.environment['QARI_CAPTURE_REWARDS'] == '1') {
          await tester.runAsync(() async {
            final boundary =
                captureKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            Directory('build/rewards-qa').createSync(recursive: true);
            File(
              'build/rewards-qa/rewards-${width.toInt()}-$scale.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(find.text('First Step'), findsOneWidget);
        expect(find.text('Consistent Learner'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets(
    'new reward animates but reduced motion and recovery remain static',
    (tester) async {
      Future<void> show({required bool reduced, required bool animate}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: Scaffold(
                  body: EarnedStarsNotice(
                    key: ValueKey('$reduced-$animate'),
                    grant: const LearnerRewardGrant(
                      id: 'event',
                      stars: 1,
                      kind: 'daily_effort',
                    ),
                    animate: animate,
                  ),
                ),
              ),
            ),
          );
      await show(reduced: false, animate: true);
      var tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(tween.duration, const Duration(milliseconds: 360));
      await show(reduced: true, animate: true);
      tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(tween.duration, Duration.zero);
      await show(reduced: false, animate: false);
      tween = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(tween.duration, Duration.zero);
      expect(find.textContaining('+1 effort star'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
