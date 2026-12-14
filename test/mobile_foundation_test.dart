import 'package:record/record.dart';
import 'lesson_voice_controller_test.dart' show VoicePlayer;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_voice_controller.dart';
import 'helpers/ambient_mascot_motion.dart';
import 'package:ai_qari_project/shared/widgets/inputs/setting_stepper.dart';
import 'package:ai_qari_project/features/family/widgets/learner_chooser.dart';
import 'package:ai_qari_project/app/app_routes.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_success_celebration_dialog.dart';

import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/auth/services/auth_service.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/models/study_planner_state.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/family/screens/family_dashboard_screen.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/services/study_planner_service.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/view_models/study_planner_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_session.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_assessment_detail.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_assessment_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/module6_assessment_screen.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_session_service.dart';
import 'package:ai_qari_project/features/lessons/widgets/hold_to_skip_button.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_feedback_card.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_assessment_service.dart';
import 'package:ai_qari_project/features/lessons/services/local_pronunciation_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show StringCodec, FontLoader, LogicalKeyboardKey, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  useReducedMotionForAmbientMascots();
  for (final failSave in [false, true]) {
    testWidgets(
      'Next ${failSave ? "keeps feedback on save failure" : "saves once and opens the queued word"}',
      (tester) async {
        _setViewport(tester, const Size(360, 800));
        final service = _SkipSessionFixture()..fail = failSave;
        final assessment = _FakeLessonAssessmentService();
        final launch = FocusedPracticeLaunch(
          lessonLaunch: _practiceLaunch.lessonLaunch,
          practiceItems: [
            _practiceItem,
            const QaidaPracticeItem(
              id: 'next-word',
              lessonId: 'baa',
              takhtiNumber: 1,
              arabicText: 'ب',
              orderIndex: 1,
              status: QaidaPracticeItemStatus.scheduledNext,
            ),
          ],
          selectedIndex: 0,
          currentIndex: 0,
          childName: 'Mona',
          learningPace: LearningPace.standard,
          qariGuide: QariGuide.tumazir,
          masteryThreshold: 80,
          maxAttempts: 3,
          voiceSessionId: 'session-1',
        );
        FocusedPracticeOutcome? outcome;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonSessionServiceProvider.overrideWithValue(service),
              lessonAssessmentServiceProvider.overrideWithValue(assessment),
              isDeveloperAccountProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    child: const Text('Open practice'),
                    onPressed: () async {
                      outcome = await Navigator.of(context)
                          .push<FocusedPracticeOutcome>(
                            MaterialPageRoute(
                              builder: (_) => FocusedPracticeScreen(
                                launch: launch,
                                audioService: _HoldAudioService(),
                              ),
                            ),
                          );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open practice'));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text('View word'), findsOneWidget);
        await tester.tap(find.text('View word'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('focused-letter-display')));
        await tester.pumpAndSettle();
        expect(find.text('View word'), findsOneWidget);
        await tester.tap(find.widgetWithText(AppButton, 'Next'));
        await tester.pumpAndSettle();
        expect(service.completions, 1);
        expect(assessment.submissionCount, 1);
        if (failSave) {
          expect(find.text('View word'), findsOneWidget);
          expect(find.widgetWithText(AppButton, 'Next'), findsOneWidget);
        } else {
          expect(find.text('View word'), findsNothing);
          expect(
            find.byKey(const ValueKey('focused-letter-value')),
            findsOneWidget,
          );
          final second = await tester.startGesture(await _holdCenter(tester));
          await tester.pump();
          await tester.pump();
          await second.up();
          await tester.pumpAndSettle();
          expect(assessment.lastPracticeItemId, 'next-word');
          expect(assessment.submissionCount, 2);
          await tester.tap(find.widgetWithText(AppButton, 'Done'));
          await tester.pumpAndSettle();
          expect(service.completions, 2);
          expect(outcome?.completed, isTrue);
          expect(outcome?.session?.status, LessonSessionStatus.completed);
          expect(outcome?.session?.currentItemId, isNull);
          expect(find.text('Open practice'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final fail in [false, true]) {
    testWidgets(
      'holding Skip ${fail ? 'keeps the word retryable on save failure' : 'returns the saved queue without an assessment'}',
      (tester) async {
        final service = _SkipSessionFixture()..fail = fail;
        final assessment = _FakeLessonAssessmentService();
        final launch = FocusedPracticeLaunch(
          lessonLaunch: _practiceLaunch.lessonLaunch,
          practiceItems: [_practiceItem],
          selectedIndex: 0,
          currentIndex: 0,
          childName: 'Mona',
          learningPace: LearningPace.standard,
          qariGuide: QariGuide.tumazir,
          masteryThreshold: 80,
          maxAttempts: 3,
          voiceSessionId: 'session-1',
        );
        FocusedPracticeOutcome? outcome;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonSessionServiceProvider.overrideWithValue(service),
              lessonAssessmentServiceProvider.overrideWithValue(assessment),
              isDeveloperAccountProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    child: const Text('Open word'),
                    onPressed: () async {
                      outcome = await Navigator.of(context)
                          .push<FocusedPracticeOutcome>(
                            MaterialPageRoute(
                              builder: (_) => FocusedPracticeScreen(
                                launch: launch,
                                audioService: _FakeAudioService(
                                  MicrophonePermissionState.granted,
                                ),
                              ),
                            ),
                          );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open word'));
        await tester.pumpAndSettle();
        final hold = await tester.startGesture(
          tester.getCenter(find.byType(HoldToSkipButton)),
        );
        await tester.pump(const Duration(milliseconds: 1999));
        expect(service.skips, 0);
        await tester.pump(const Duration(milliseconds: 1));
        await hold.up();
        await tester.pumpAndSettle();
        expect(service.skips, 1);
        expect(service.lastItem, _practiceItem.id);
        expect(service.lastSession, 'session-1');
        expect(assessment.submissionCount, 0);
        if (fail) {
          expect(outcome, isNull);
          expect(find.byType(FocusedPracticeScreen), findsOneWidget);
          expect(
            find.textContaining('Could not skip this word'),
            findsOneWidget,
          );
          expect(find.byType(HoldToSkipButton), findsOneWidget);
        } else {
          expect(outcome?.skipped, isTrue);
          expect(outcome?.completed, isFalse);
          expect(outcome?.session?.currentItemId, 'next-word');
          expect(outcome?.session?.skippedWordIds, [_practiceItem.id]);
          expect(find.text('Open word'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'a skipped retry saves passing evidence before leaving and never restores an old result',
    (tester) async {
      final service = _SkipSessionFixture();
      final assessment = _FakeLessonAssessmentService();
      final launch = FocusedPracticeLaunch(
        lessonLaunch: _practiceLaunch.lessonLaunch,
        practiceItems: [
          _practiceItem.copyWith(status: QaidaPracticeItemStatus.skipped),
        ],
        selectedIndex: 0,
        currentIndex: 0,
        childName: 'Mona',
        learningPace: LearningPace.standard,
        qariGuide: QariGuide.tumazir,
        masteryThreshold: 80,
        maxAttempts: 3,
        voiceSessionId: 'session-1',
        purpose: PracticePurpose.skippedRetry,
      );
      FocusedPracticeOutcome? outcome;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonSessionServiceProvider.overrideWithValue(service),
            lessonAssessmentServiceProvider.overrideWithValue(assessment),
            isDeveloperAccountProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  child: const Text('Retry word'),
                  onPressed: () async {
                    outcome = await Navigator.of(context)
                        .push<FocusedPracticeOutcome>(
                          MaterialPageRoute(
                            builder: (_) => FocusedPracticeScreen(
                              launch: launch,
                              audioService: _HoldAudioService(),
                            ),
                          ),
                        );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Retry word'));
      await tester.pumpAndSettle();
      expect(assessment.recoveryCount, 0);
      expect(find.byType(HoldToSkipButton), findsNothing);
      final press = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();
      expect(assessment.lastPurpose, 'lesson');
      expect(service.completions, 0);
      await tester.tap(find.widgetWithText(AppButton, 'Done'));
      await tester.pumpAndSettle();
      expect(service.completions, 1);
      expect(outcome?.session?.completedItemIds, [_practiceItem.id]);
      expect(outcome?.session?.skippedWordIds, isEmpty);
      expect(outcome?.completed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  setUp(() {
    LessonVoiceSession.shared.consumed.clear();
    if (!LessonVoiceSession.shared.muted) {
      LessonVoiceSession.shared.toggleMute();
    }
  });
  if (Platform.environment['QARI_CAPTURE_MASCOT'] == '1') {
    setUpAll(() async {
      for (final name in ['Roboto', 'NotoNaskhArabic']) {
        await (FontLoader(
          name,
        )..addFont(rootBundle.load('fonts/$name-Regular.ttf'))).load();
      }
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
  for (final purpose in [PracticePurpose.lesson, PracticePurpose.revision]) {
    testWidgets('final word success speaks in $purpose with one top guide', (
      tester,
    ) async {
      _setViewport(tester, const Size(390, 844));
      final events = <LessonVoiceEvent>[];
      final voice = LessonVoiceController(
        player: VoicePlayer(),
        session: LessonVoiceSession(),
        loadClip: (event) async {
          events.add(event);
          return const LessonVoiceClip('test.mp3', 'Not displayed', [
            0,
            .6,
            0,
          ], 40);
        },
      );
      addTearDown(voice.dispose);
      final launch = FocusedPracticeLaunch(
        lessonLaunch: _practiceLaunch.lessonLaunch,
        practiceItems: [_practiceItem],
        selectedIndex: 0,
        currentIndex: 0,
        childName: 'Mona',
        learningPace: LearningPace.standard,
        qariGuide: QariGuide.tumazir,
        masteryThreshold: 80,
        maxAttempts: 3,
        purpose: purpose,
      );
      final service = _FakeLessonAssessmentService()..modelVerdict = 'match';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            home: FocusedPracticeScreen(
              launch: launch,
              audioService: _HoldAudioService(),
              voiceController: voice,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(events.where((v) => v == LessonVoiceEvent.success), hasLength(1));
      expect(find.byType(QariMascot), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(QariMascot)).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('practice-result-face')))
              .dy,
        ),
      );
      expect(find.text('Not displayed'), findsNothing);
      expect(find.byTooltip('Mute character voice'), findsNothing);
      expect(find.byTooltip('Replay character voice'), findsNothing);
      await _captureMascotReaction(
        tester,
        'word-success-${purpose.name}-390.png',
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final (takhti, purpose, interrupt) in [
    for (final takhti in [1, 2, 3, 4, 5, 6, 7, 9, 10])
      for (final purpose in [
        PracticePurpose.lesson,
        PracticePurpose.modelReview,
      ])
        (takhti, purpose, false),
    (1, PracticePurpose.lesson, true),
  ]) {
    final description = interrupt
        ? 'leaving focused practice in the background cancels a pending example'
        : 'Takhti $takhti Hear plays the bundled recording in $purpose';
    testWidgets(description, (tester) async {
      _setViewport(tester, const Size(360, 800));
      final items = catalogPracticeItems(takhti);
      final loadGate = interrupt ? Completer<void>() : null;
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final path = const StringCodec().decodeMessage(message)!;
          if (!path.startsWith('assets/audio/') &&
              !path.startsWith('assets/audio_lossless/')) {
            return tester.binding.defaultBinaryMessenger.delegate.send(
              'flutter/assets',
              message,
            );
          }
          if (loadGate != null &&
              path ==
                  catalogReferenceAudioAsset(takhti, items.first.lessonId)) {
            await loadGate.future;
          }
          return ByteData.sublistView(File(path).readAsBytesSync());
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          'flutter/assets',
          null,
        ),
      );
      final audio = _HoldAudioService();
      final assessment = _FakeLessonAssessmentService();
      final selectedIndex = purpose == PracticePurpose.lesson
          ? 0
          : items.length - 1;
      final launch = FocusedPracticeLaunch(
        lessonLaunch: _practiceLaunch.lessonLaunch,
        practiceItems: items,
        selectedIndex: selectedIndex,
        currentIndex: selectedIndex,
        childName: 'Mona',
        learningPace: LearningPace.standard,
        qariGuide: QariGuide.tumazir,
        masteryThreshold: 80,
        maxAttempts: 3,
        purpose: purpose,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(assessment),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FocusedPracticeScreen(
              launch: launch,
              audioService: audio,
              modelService: _FakeLocalModel(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final hear = find.byKey(const ValueKey('listen-action'));
      expect(hear, findsOneWidget);
      await tester.ensureVisible(hear);
      await tester.tap(hear);
      if (loadGate != null) {
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        loadGate.complete();
        await tester.pumpAndSettle();
        expect(audio.replayCount, 0);
        await tester.tap(hear);
      }
      await tester.pumpAndSettle();
      expect(audio.replayCount, 1);
      final expected = File(
        catalogReferenceAudioAsset(takhti, items[selectedIndex].lessonId)!,
      ).readAsBytesSync();
      expect(audio.lastReplayBytes, orderedEquals(expected));
      expect(audio.permissionRequests, 0);
      expect(audio.startCount, 0);
      expect(tester.takeException(), isNull);
    });
  }

  test('all 1099 practice items have canonical model references', () {
    final targets = <String, dynamic>{
      for (final range in ['1_10', '11_16'])
        ...Map<String, dynamic>.from(
          jsonDecode(
                File(
                  'services/pronunciation/takhti_${range}_references.json',
                ).readAsStringSync(),
              )
              as Map,
        ),
    };
    expect(targets.length, 1099);
    for (var takhti = 1; takhti <= 16; takhti++) {
      for (final item in catalogPracticeItems(takhti)) {
        final target = Map<String, dynamic>.from(targets[item.id] as Map);
        expect(target['takhti'], takhti, reason: item.id);
        expect(target['text'], item.spokenReference, reason: item.id);
      }
    }
  });

  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 1.4]) {
      testWidgets(
        'Muqattaat keeps full names with recorded audio at $width dp and text scale $scale',
        (tester) async {
          _setViewport(tester, Size(width, 800));
          final service = _FakeLessonAssessmentService();
          final audio = _HoldAudioService();
          final items = catalogPracticeItems(3);
          final launch = FocusedPracticeLaunch(
            lessonLaunch: LessonLaunch(
              childId: 'learner-1',
              studyPlanItemId: 'plan-1',
              takhtiNumber: 3,
              lessonDate: DateTime(2026, 9, 6),
              status: StudyPlanItemStatus.scheduled,
            ),
            practiceItems: items,
            selectedIndex: 4,
            currentIndex: 4,
            childName: 'Mona',
            learningPace: LearningPace.standard,
            qariGuide: QariGuide.tumazir,
            masteryThreshold: 80,
            maxAttempts: 3,
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                lessonAssessmentServiceProvider.overrideWithValue(service),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: FocusedPracticeScreen(
                  launch: launch,
                  audioService: audio,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Kaaf Haa Yaa Ayn Saad'), findsOneWidget);
          expect(service.lastRecoveryReference, 'كَاف هَا يَا عَيْن صَاد');
          expect(find.byKey(const ValueKey('listen-action')), findsOneWidget);
          expect(audio.replayCount, 0);
          expect(audio.permissionRequests, 0);
          expect(audio.startCount, 0);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'revision starts fresh and can finish after a failed assessment',
    (tester) async {
      final service = _FakeLessonAssessmentService()
        ..score = 65
        ..recovered = PronunciationResult.fromJson({
          'id': 'old-pass',
          'attempt_id': 'old',
          'parent_id': 'p',
          'child_id': 'c',
          'passed': true,
          'provider': 'modal_ensemble',
          'pronunciation_score': 95,
        });
      final audio = _HoldAudioService();
      final launch = FocusedPracticeLaunch(
        lessonLaunch: _practiceLaunch.lessonLaunch,
        practiceItems: _practiceLaunch.practiceItems,
        selectedIndex: 0,
        currentIndex: 0,
        childName: _practiceLaunch.childName,
        learningPace: _practiceLaunch.learningPace,
        qariGuide: _practiceLaunch.qariGuide,
        masteryThreshold: 80,
        maxAttempts: 5,
        purpose: PracticePurpose.revision,
      );
      FocusedPracticeOutcome? outcome;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    outcome = await Navigator.of(context)
                        .push<FocusedPracticeOutcome>(
                          MaterialPageRoute(
                            builder: (_) => FocusedPracticeScreen(
                              launch: launch,
                              audioService: audio,
                            ),
                          ),
                        );
                  },
                  child: const Text('Open revision'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open revision'));
      await tester.pumpAndSettle();
      expect(service.recoveryCount, 0);
      final gesture = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(service.lastPurpose, 'revision');
      expect(service.submissionCount, 1);
      await tester.tap(find.widgetWithText(AppButton, 'Finish revision'));
      await tester.pumpAndSettle();
      expect(outcome?.completed, isFalse);
      expect(outcome?.result?.passed, isFalse);
      expect(find.text('Open revision'), findsOneWidget);
    },
  );
  for (final purpose in PracticePurpose.values) {
    testWidgets('resume keeps recovery within $purpose', (tester) async {
      _setViewport(tester, const Size(360, 800));
      final service = _FakeLessonAssessmentService()..score = 65;
      final launch = FocusedPracticeLaunch(
        lessonLaunch: _practiceLaunch.lessonLaunch,
        practiceItems: _practiceLaunch.practiceItems,
        selectedIndex: 0,
        currentIndex: 0,
        childName: _practiceLaunch.childName,
        learningPace: _practiceLaunch.learningPace,
        qariGuide: _practiceLaunch.qariGuide,
        masteryThreshold: _practiceLaunch.masteryThreshold,
        maxAttempts: _practiceLaunch.maxAttempts,
        purpose: purpose,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            home: FocusedPracticeScreen(
              launch: launch,
              audioService: _HoldAudioService(),
              modelService: _FakeLocalModel()..verdict = 'different',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final press = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();
      final previousResult = tester
          .widget<PracticeFeedbackCard>(find.byType(PracticeFeedbackCard))
          .resultId;
      service.recovered = PronunciationResult.fromJson({
        'id': 'old-lesson-pass',
        'attempt_id': 'old',
        'parent_id': 'p',
        'child_id': 'c',
        'passed': true,
        'provider': 'modal_ensemble',
      });
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final normalLesson = purpose == PracticePurpose.lesson;
      expect(service.recoveryCount, normalLesson ? 2 : 0);
      expect(
        tester
            .widget<PracticeFeedbackCard>(find.byType(PracticeFeedbackCard))
            .resultId,
        normalLesson ? 'old-lesson-pass' : previousResult,
      );
      expect(
        service.submissionCount,
        purpose == PracticePurpose.modelReview ? 0 : 1,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'keyboard records and sends once without repeated or busy activation',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      final gate = Completer<void>();
      final service = _FakeLessonAssessmentService()..submissionGate = gate;
      final audio = _HoldAudioService(waitForPermission: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: audio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      bool microphoneFocused() =>
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<HoldToSpeakButton>() !=
          null;
      for (var i = 0; i < 12 && !microphoneFocused(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(microphoneFocused(), isTrue);
      final rim = find.byKey(const ValueKey('letter-card-hold-light'));
      final word = find.byKey(const ValueKey('focused-letter-display'));
      final wordSize = tester.getSize(word);
      expect(rim, findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Opening mic…'), findsOneWidget);
      expect(tester.getRect(rim), tester.getRect(word));
      expect(tester.getSize(word), wordSize);
      expect(microphoneFocused(), isTrue);
      audio.grantPermission();
      await tester.pumpAndSettle();
      expect(audio.startCount, 1);
      expect(
        tester.widget<QariMascot>(find.byType(QariMascot)).mood,
        QariMascotMood.listening,
      );
      expect(rim, findsOneWidget);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(audio.stopCount, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.pump();
      expect(audio.stopCount, 1);
      expect(service.submissionCount, 1);
      expect(
        tester.widget<QariMascot>(find.byType(QariMascot)).mood,
        QariMascotMood.thinking,
      );
      expect(rim, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(audio.startCount, 1);
      expect(service.submissionCount, 1);
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'late assessment flips to feedback in foreground without locking or resubmitting',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      final gate = Completer<void>();
      final service = _FakeLessonAssessmentService()..submissionGate = gate;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: _HoldAudioService(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initialRecoveryCount = service.recoveryCount;
      final gesture = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(service.submissionCount, 1);
      expect(
        find.text('Assessment interrupted. Retry this recording.'),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('practice-result-face')), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('practice-result-face')),
        findsOneWidget,
      );
      expect(find.widgetWithText(AppButton, 'Done'), findsOneWidget);
      expect(service.submissionCount, 1);
      expect(service.recoveryCount, initialRecoveryCount);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed pronunciation shows the newly earned effort star', (
    tester,
  ) async {
    final service = _FakeLessonAssessmentService()
      ..score = 65
      ..grant = const LearnerRewardGrant(
        id: 'reward-1',
        stars: 1,
        kind: 'daily_effort',
      )
      ..rewards = const LearnerRewardsSummary(
        totalStars: 1,
        todayEffortEarned: true,
        firstStep: true,
      );
    final audio = _HoldAudioService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [lessonAssessmentServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: audio,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(service.submissionCount, 1);
    await tester.scrollUntilVisible(
      find.byType(EarnedStarsNotice),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(EarnedStarsNotice), findsOneWidget);
    expect(
      tester.widget<EarnedStarsNotice>(find.byType(EarnedStarsNotice)).animate,
      isTrue,
    );
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Let’s try that sound again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'opening practice hides a historical recovery failure before recording',
    (tester) async {
      final service = _FakeLessonAssessmentService()
        ..recoveryError = const AssessmentSubmissionException(
          'Assessment interrupted. Retry this recording.',
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: _FakeAudioService(
                MicrophonePermissionState.granted,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(service.recoveryCount, 1);
      expect(service.lastRecoveryRetryIncomplete, isFalse);
      expect(service.submissionCount, 0);
      expect(find.byType(AppInlineError), findsNothing);
      expect(find.text('Check result'), findsNothing);
      expect(
        find.textContaining('Could not refresh saved progress.'),
        findsOneWidget,
      );
      service.recoveryError = null;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not refresh saved progress.'),
        findsNothing,
      );
      expect(service.submissionCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'three confirmed practice misses drive the guide from encouragement to concern',
    (tester) async {
      _setViewport(tester, const Size(390, 844));
      final service = _FakeLessonAssessmentService()
        ..score = 65
        ..modelVerdict = 'different';
      final audio = _HoldAudioService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: audio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var attempt = 1; attempt <= 3; attempt++) {
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        final mascots = tester.widgetList<QariMascot>(find.byType(QariMascot));
        expect(mascots, isNotEmpty);
        expect(
          mascots.every(
            (mascot) =>
                mascot.mood ==
                (attempt < 3 ? QariMascotMood.encouraging : QariMascotMood.sad),
          ),
          isTrue,
        );
        expect(service.submissionCount, attempt);
      }
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Ask a parent or Qari for help'), findsOneWidget);
      await _captureMascotReaction(tester, 'practice-repeated-misses-390.png');
      expect(tester.takeException(), isNull);
    },
  );

  for (final verdict in [
    'match',
    'uncertain',
    'unavailable',
    'rewards-unavailable',
  ]) {
    testWidgets('practice $verdict selects an appropriate mascot reaction', (
      tester,
    ) async {
      _setViewport(tester, const Size(390, 844));
      final matched = verdict == 'match' || verdict == 'rewards-unavailable';
      final service = _FakeLessonAssessmentService()
        ..score = matched ? 92 : 65
        ..modelVerdict = matched ? 'match' : verdict
        ..rewardsError = verdict == 'rewards-unavailable'
            ? StateError('Rewards offline')
            : null
        ..submissionError = verdict == 'unavailable'
            ? const AssessmentSubmissionException(
                'Model temporarily unavailable',
              )
            : null;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: _HoldAudioService(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<QariMascot>(find.byType(QariMascot))
            .every(
              (mascot) =>
                  mascot.mood ==
                  (matched ? QariMascotMood.excited : QariMascotMood.idle),
            ),
        isTrue,
      );
      expect(service.submissionCount, 1);
      if (Platform.environment['QARI_CAPTURE_MASCOT'] == '1') {
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await _captureMascotReaction(tester, 'practice-$verdict-390.png');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('recovered reward is shown without awarding or animating again', (
    tester,
  ) async {
    final service = _FakeLessonAssessmentService()
      ..recovered = PronunciationResult.fromJson({
        'id': 'old',
        'attempt_id': 'old',
        'parent_id': 'p',
        'child_id': 'c',
        'passed': false,
        'provider': 'modal_ensemble',
        'pronunciation_score': 65,
        'new_reward': {'id': 'existing', 'stars': 1, 'kind': 'daily_effort'},
      })
      ..rewards = const LearnerRewardsSummary(
        totalStars: 1,
        todayEffortEarned: true,
        firstStep: true,
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [lessonAssessmentServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: _FakeAudioService(MicrophonePermissionState.granted),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EarnedStarsNotice), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Today’s effort star: earned'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Today’s effort star: earned'), findsOneWidget);
    expect(service.submissionCount, 0);
    expect(tester.takeException(), isNull);
  });
  for (final (source, verdict, score, label) in [
    ('admin_review', 'correct', 35, 'Reviewed and accepted'),
    ('admin_review', 'incorrect', 95, 'Practice again'),
    ('admin_review', 'cannot_judge', 95, 'Record again'),
    ('reference', 'correct', 35, 'Reference accepted'),
  ]) {
    testWidgets('$source $verdict governs the report and the practice action', (
      tester,
    ) async {
      final result = PronunciationResult.fromJson({
        'id': 'result',
        'attempt_id': 'attempt',
        'parent_id': 'parent',
        'child_id': 'child',
        'provider': 'modal_ensemble',
        'passed': score >= 70,
        'effective_source': source,
        'effective_verdict': verdict,
        'learner_feedback': 'Feedback from the effective result.',
        'provider_payload': {
          'decision': {
            'status': 'ok',
            'provider': 'openai_decisions',
            'model': 'gpt-6-luna',
            'rubric': 'qaida-phonetic-match-v1',
            'score': score,
          },
        },
      });
      final service = _FakeLessonAssessmentService()..recovered = result;
      for (final practice in [false, true]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonAssessmentServiceProvider.overrideWithValue(service),
              isDeveloperAccountProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              home: practice
                  ? FocusedPracticeScreen(
                      launch: _practiceLaunch,
                      audioService: _HoldAudioService(),
                    )
                  : Module6AssessmentScreen(
                      launch: LessonAssessmentLaunch.preview(
                        childId: result.childId,
                        masteryThreshold: 80,
                        previewDetail: LessonAssessmentDetail(result: result),
                      ),
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        expect(find.text(result.feedback), findsOneWidget);
        expect(find.text('Original model score: $score%'), findsOneWidget);
        expect(find.text('Ready to continue'), findsNothing);
        expect(find.text('Practise again'), findsNothing);
        if (practice) {
          final done = find.widgetWithText(AppButton, 'Done');
          if (verdict == 'correct') {
            expect(tester.widget<AppButton>(done).onPressed, isNotNull);
          } else {
            expect(done, findsNothing);
            expect(
              find.widgetWithText(AppButton, 'Back to lesson'),
              findsOneWidget,
            );
          }
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
  testWidgets('reopening a failed result keeps a fresh visit allowance', (
    tester,
  ) async {
    final service = _FakeLessonAssessmentService()
      ..recovered = PronunciationResult.fromJson({
        'id': 'old-result',
        'attempt_id': 'old-attempt',
        'parent_id': 'parent-1',
        'child_id': 'child-1',
        'pronunciation_score': 65,
        'passed': false,
        'provider': 'modal_ensemble',
        'provider_payload': {'combined_verdict': 'different'},
      });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [lessonAssessmentServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: _FakeAudioService(MicrophonePermissionState.granted),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.byType(HoldToSpeakButton),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<HoldToSpeakButton>(find.byType(HoldToSpeakButton))
          .onHoldStart,
      isNotNull,
    );
    expect(find.textContaining('tries used'), findsNothing);
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Let’s try that sound again'), findsOneWidget);
  });
  const learner = ChildProfile(
    id: 'learner-1',
    parentId: 'parent-1',
    displayName: 'Mona',
    learningPace: LearningPace.standard,
    currentTakhti: 2,
    masteryThreshold: 80,
    isActive: true,
  );
  const settings = FamilySettings(
    parentId: 'parent-1',
    studyDaysPerWeek: 5,
    sessionMinutes: 30,
    repetitionsPerLetter: 5,
  );
  final lesson = StudyPlanItem(
    id: 'plan-1',
    routineId: 'routine-1',
    childId: learner.id,
    parentId: learner.parentId,
    takhtiNumber: 2,
    lessonDate: DateTime(2026, 8, 28),
    sessionTime: '17:00:00',
    sessionMinutes: 30,
    reminderMinutesBefore: 60,
    status: StudyPlanItemStatus.scheduled,
  );
  final dashboard = FamilyDashboardState(
    settings: settings,
    children: const [learner],
    selectedChildId: learner.id,
    learningSummaries: {
      learner.id: ChildLearningSummary(
        childId: learner.id,
        rewards: const LearnerRewardsSummary(
          totalStars: 12,
          currentStreak: 3,
          bestStreak: 5,
          hasActiveRoutine: true,
          firstStep: true,
        ),
        scheduledCount: 3,
        completedCount: 1,
        missedCount: 0,
        nextPlanItem: lesson,
      ),
    },
  );

  testWidgets('360x800 Home keeps learner, lesson, and navigation visible', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    await tester.pumpWidget(_shellHarness(dashboard));
    await tester.pumpAndSettle();

    expect(find.byType(ParentLearnerCard), findsOneWidget);
    expect(find.text('Start learning'), findsOneWidget);
    expect(find.byType(AppMainNavigationBar), findsOneWidget);
    expect(find.text('No pronunciation result yet'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(FamilyDashboardScreen),
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    expect(find.byTooltip('Account and settings'), findsNothing);
    await tester.tap(_navigationLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('parent@example.com'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('parent@example.com'), findsOneWidget);
    expect(find.text('Parent account'), findsOneWidget);
    expect(find.text('Learning defaults'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FamilySettingsScreen),
        matching: find.byType(ListView),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('shell preserves Plan state and Back returns Home', (
    tester,
  ) async {
    _setViewport(tester, const Size(412, 915));
    await tester.pumpWidget(_shellHarness(dashboard));
    await tester.pumpAndSettle();

    await tester.tap(_navigationLabel('Plan'));
    await tester.pumpAndSettle();
    final increase = find.byTooltip('Increase Session length').hitTestable();
    await tester.scrollUntilVisible(
      increase,
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(increase);
    await tester.pump();
    final changedValue = tester
        .widget<SettingStepper>(find.byType(SettingStepper).first)
        .value;

    await tester.tap(_navigationLabel('Home'));
    await tester.pumpAndSettle();
    await tester.tap(_navigationLabel('Plan'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SettingStepper>(find.byType(SettingStepper).first).value,
      changedValue,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('AI.QARI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Study Plan binds to the learner selected on Home', (
    tester,
  ) async {
    _setViewport(tester, const Size(412, 915));
    const secondLearner = ChildProfile(
      id: 'learner-2',
      parentId: 'parent-1',
      displayName: 'Ahmed',
      learningPace: LearningPace.standard,
      currentTakhti: 4,
      masteryThreshold: 75,
      isActive: true,
    );
    final twoLearners = dashboard.copyWith(
      children: const [learner, secondLearner],
      learningSummaries: {
        ...dashboard.learningSummaries,
        'learner-2': const ChildLearningSummary(
          childId: 'learner-2',
          scheduledCount: 0,
          completedCount: 0,
          missedCount: 0,
        ),
      },
    );
    await tester.pumpWidget(_shellHarness(twoLearners));
    await tester.pumpAndSettle();

    await tester.tap(_navigationLabel('Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LearnerChooser));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahmed').last);
    await tester.pumpAndSettle();

    expect(find.text('Ahmed'), findsOneWidget);
    expect(find.text('Takhti 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('increased text scale uses overflow without layout errors', (
    tester,
  ) async {
    _setViewport(tester, const Size(412, 915));
    await tester.pumpWidget(
      _shellHarness(dashboard, textScaler: const TextScaler.linear(1.4)),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(FamilyDashboardScreen),
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pinned footer stays above the configured system inset', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(bottom: 28),
            viewPadding: const EdgeInsets.only(bottom: 28),
          ),
          child: child!,
        ),
        home: AppScreenScaffold(
          title: 'Safe footer',
          showHeader: false,
          scrollable: false,
          footer: const AppButton(label: 'Continue', onPressed: _noop),
          children: const [Expanded(child: SizedBox())],
        ),
      ),
    );

    final buttonBottom = tester.getBottomRight(find.text('Continue')).dy;
    expect(buttonBottom, lessThanOrEqualTo(772));
    expect(tester.takeException(), isNull);
  });

  testWidgets('microphone denial and permanent denial have recovery states', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(
            _FakeLessonAssessmentService(),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: _FakeAudioService(
              MicrophonePermissionState.permanentlyDenied,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Microphone blocked in Android settings'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(
            _FakeLessonAssessmentService(),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            key: const ValueKey('denied-practice'),
            launch: _practiceLaunch,
            audioService: _FakeAudioService(MicrophonePermissionState.denied),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Allow the microphone to practise'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back during a recording discards the take once', (tester) async {
    _setViewport(tester, const Size(360, 800));
    final gate = Completer<void>();
    final audio = _HoldAudioService()..stopGate = gate;
    final assessment = _FakeLessonAssessmentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(assessment),
        ],
        child: MaterialApp(
          initialRoute: '/practice',
          routes: {
            '/': (_) => const Scaffold(body: Text('Lesson')),
            '/practice': (_) => FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: audio,
            ),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    await tester.pump();
    await tester.binding.handlePopRoute();
    expect(audio.stopCount, 1);
    await gesture.up();
    await tester.pump();
    await tester.binding.handlePopRoute();
    gate.complete();
    await tester.pumpAndSettle();
    expect(audio.stopCount, 1);
    expect(assessment.submissionCount, 0);
    expect(find.text('Lesson'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final background in [false, true]) {
    testWidgets(
      background
          ? 'background cancels recording without submission'
          : 'long hold automatically stops and submits only once at 18 seconds',
      (tester) async {
        _setViewport(tester, const Size(360, 800));
        final audio = _HoldAudioService();
        final assessment = _FakeLessonAssessmentService();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonAssessmentServiceProvider.overrideWithValue(assessment),
            ],
            child: MaterialApp(
              home: FocusedPracticeScreen(
                launch: _practiceLaunch,
                audioService: audio,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        expect(audio.startCount, 1);
        if (background) {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        } else {
          await tester.pump(const Duration(seconds: 17));
          expect(audio.stopCount, 0);
          expect(
            find.byKey(const ValueKey('recording-duration')),
            findsOneWidget,
          );
          expect(
            tester
                .getBottomLeft(find.byKey(const ValueKey('recording-duration')))
                .dy,
            lessThan(
              tester
                  .getTopLeft(
                    find.widgetWithText(OutlinedButton, 'Back to lesson'),
                  )
                  .dy,
            ),
          );
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pump();
        expect(audio.stopCount, 1);
        expect(assessment.submissionCount, background ? 0 : 1);
        await gesture.up();
        await tester.pump(const Duration(seconds: 20));
        expect(audio.stopCount, 1);
        expect(assessment.submissionCount, background ? 0 : 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'uncertain results allow more than the configured mistake limit',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      final audio = _HoldAudioService();
      final assessment = _FakeLessonAssessmentService()
        ..score = 0
        ..modelVerdict = 'uncertain';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(assessment),
          ],
          child: MaterialApp(
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: audio,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < _practiceLaunch.maxAttempts + 1; i++) {
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        await gesture.up();
        await tester.pump();
        await tester.pump();
      }
      expect(assessment.submissionCount, _practiceLaunch.maxAttempts + 1);
      expect(find.text('Ask a parent or Qari for help'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('releasing hold-to-speak stops and submits automatically', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    final audio = _HoldAudioService(waitForPermission: true);
    final assessment = _FakeLessonAssessmentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(assessment),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: audio,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final hold = find.byKey(const ValueKey('hold-to-speak-action'));
    final focusCard = find.byKey(const ValueKey('focused-letter-display'));
    expect(find.text('Hear example'), findsNothing);
    expect(find.text('Hear mine'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    expect(tester.getSize(focusCard).height, greaterThanOrEqualTo(295));
    expect(tester.getCenter(hold).dy, greaterThan(500));
    expect(
      tester.getBottomLeft(hold).dy,
      lessThan(
        tester
            .getTopLeft(find.widgetWithText(OutlinedButton, 'Back to lesson'))
            .dy,
      ),
    );
    expect(tester.takeException(), isNull);
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    expect(audio.startCount, 0);
    expect(find.text('Opening mic…'), findsOneWidget);
    expect(tester.takeException(), isNull);

    audio.grantPermission();
    await tester.pump();
    await tester.pump();
    expect(audio.startCount, 1);
    expect(find.text('Release to send'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(audio.stopCount, 1);
    expect(assessment.submissionCount, 1);
    expect(assessment.lastAudio, orderedEquals([1, 2, 3, 4]));
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    expect(find.text('MashaAllah! Well done.'), findsOneWidget);
    expect(find.text('Submit for feedback'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Done'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final takhti in [1, 2, 7, 10]) {
    testWidgets(
      'Takhti $takhti lesson recording uses one saved paired-model request',
      (tester) async {
        _setViewport(tester, const Size(360, 800));
        final item = catalogPracticeItems(takhti).first;
        final model = _FakeLocalModel();
        final assessment = _FakeLessonAssessmentService();
        final launch = FocusedPracticeLaunch(
          lessonLaunch: LessonLaunch(
            childId: 'learner-1',
            studyPlanItemId: 'plan-1',
            takhtiNumber: takhti,
            lessonDate: DateTime(2026, 9, 26),
            status: StudyPlanItemStatus.scheduled,
          ),
          practiceItems: [item],
          selectedIndex: 0,
          currentIndex: 0,
          childName: 'Mona',
          learningPace: LearningPace.standard,
          qariGuide: QariGuide.tumazir,
          masteryThreshold: 80,
          maxAttempts: 3,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonAssessmentServiceProvider.overrideWithValue(assessment),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: FocusedPracticeScreen(
                launch: launch,
                audioService: _HoldAudioService(),
                modelService: model,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(model.lastItemId, isNull);
        expect(assessment.lastPracticeItemId, item.id);
        expect(assessment.submissionCount, 1);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('model-comparison-card')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('model-comparison-card')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('unavailable local model cannot block the lesson assessment', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    final assessment = _FakeLessonAssessmentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(assessment),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: _HoldAudioService(),
            modelService: _FakeLocalModel()..fail = true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(assessment.submissionCount, 1);
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    expect(find.text('MashaAllah! Well done.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unusable model assessment stays retryable without a duplicate model request',
    (tester) async {
      _setViewport(tester, const Size(360, 800));
      final assessment = _FakeLessonAssessmentService()..unusable = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonAssessmentServiceProvider.overrideWithValue(assessment),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FocusedPracticeScreen(
              launch: _practiceLaunch,
              audioService: _HoldAudioService(),
              modelService: _FakeLocalModel(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final gesture = await tester.startGesture(await _holdCenter(tester));
      await tester.pump();
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(assessment.submissionCount, 1);
      expect(find.text('Local model comparison'), findsNothing);
      expect(find.text('MashaAllah! Well done.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final takhti in [1, 3, 10]) {
    testWidgets(
      'Takhti $takhti development Done exits without saved progress',
      (tester) async {
        _setViewport(tester, const Size(360, 800));
        final item = catalogPracticeItems(takhti).first;
        final assessment = _FakeLessonAssessmentService();
        FocusedPracticeOutcome? outcome;
        final launch = FocusedPracticeLaunch(
          lessonLaunch: LessonLaunch(
            childId: 'learner-1',
            studyPlanItemId: 'development-review',
            takhtiNumber: takhti,
            lessonDate: DateTime(2026, 9, 26),
            status: StudyPlanItemStatus.scheduled,
          ),
          practiceItems: [item],
          selectedIndex: 0,
          currentIndex: 0,
          childName: 'Learner',
          learningPace: LearningPace.standard,
          qariGuide: QariGuide.tumazir,
          masteryThreshold: 80,
          maxAttempts: 3,
          purpose: PracticePurpose.modelReview,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonAssessmentServiceProvider.overrideWithValue(assessment),
              isDeveloperAccountProvider.overrideWithValue(true),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    child: const Text('Open review'),
                    onPressed: () async => outcome = await Navigator.of(context)
                        .push<FocusedPracticeOutcome>(
                          MaterialPageRoute(
                            builder: (_) => FocusedPracticeScreen(
                              launch: launch,
                              audioService: _HoldAudioService(),
                              modelService: _FakeLocalModel()
                                ..verdict = takhti == 1 ? 'different' : 'match',
                            ),
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open review'));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(await _holdCenter(tester));
        await tester.pump();
        await tester.pump();
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(assessment.submissionCount, 0);
        expect(assessment.recoveryCount, 0);
        {
          await tester.scrollUntilVisible(
            find.text('Zipformer'),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Muaalem'), findsOneWidget);
          expect(find.text('Zipformer'), findsOneWidget);
        }
        if (takhti == 1) {
          await tester.scrollUntilVisible(
            find.text('Muaalem'),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          final sounds = tester
              .widgetList<SelectableText>(find.byType(SelectableText))
              .map((widget) => widget.data);
          expect(sounds, containsAll(['بَاا', 'ءَلِف']));
        }
        await tester.tap(find.widgetWithText(AppButton, 'Done'));
        await tester.pumpAndSettle();
        expect(outcome?.completed, isFalse);
        expect(outcome?.result, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('removing practice while held does not submit or rebuild', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    final audio = _HoldAudioService();
    final assessment = _FakeLessonAssessmentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(assessment),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: audio,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    await tester.pump();
    expect(audio.startCount, 1);

    await tester.pumpWidget(
      const MaterialApp(debugShowCheckedModeBanner: false, home: SizedBox()),
    );
    await tester.pump();
    await gesture.cancel();
    await tester.pump();

    expect(assessment.submissionCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled hold discards audio without assessment', (
    tester,
  ) async {
    _setViewport(tester, const Size(360, 800));
    final audio = _HoldAudioService();
    final assessment = _FakeLessonAssessmentService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonAssessmentServiceProvider.overrideWithValue(assessment),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FocusedPracticeScreen(
            launch: _practiceLaunch,
            audioService: audio,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final gesture = await tester.startGesture(await _holdCenter(tester));
    await tester.pump();
    await tester.pump();
    expect(audio.startCount, 1);

    final rim = find.byKey(const ValueKey('letter-card-hold-light'));
    expect(rim, findsOneWidget);
    await gesture.cancel();
    await tester.pump();
    await tester.pump();

    expect(audio.stopCount, 1);
    expect(assessment.submissionCount, 0);
    expect(rim, findsNothing);
    await tester.pumpAndSettle();
    expect(
      find.text('Recording cancelled. Hold to try again.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test(
    'email-confirmation signup is success state, not an auth error',
    () async {
      final container = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(_ConfirmationAuthService()),
        ],
      );
      addTearDown(container.dispose);

      final result = await container
          .read(signupViewModelProvider.notifier)
          .signUpWithEmail(
            email: 'parent@example.com',
            password: 'secret123',
            fullName: 'Parent',
            termsAccepted: true,
          );

      expect(result.status, SignupSubmitStatus.emailVerificationRequired);
      expect(result.message, contains('Account created'));
      expect(container.read(signupViewModelProvider).errorMessage, isNull);
    },
  );

  test(
    'planner save failure preserves data and a later success replaces it',
    () async {
      final service = _FakeStudyPlannerService(
        StudyPlannerState(child: learner, routine: null, planItems: [lesson]),
      );
      final container = ProviderContainer(
        overrides: [studyPlannerServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        studyPlannerProvider(learner.id),
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(studyPlannerProvider(learner.id).future);
      final before = container
          .read(studyPlannerProvider(learner.id))
          .requireValue;
      final input = StudyRoutineInput(
        childId: learner.id,
        studyDays: const [1, 3, 5],
        sessionTime: '18:00:00',
        sessionMinutes: 35,
        reminderMinutesBefore: 30,
      );

      service.failSave = true;
      await expectLater(
        container
            .read(studyPlannerProvider(learner.id).notifier)
            .saveRoutineAndGeneratePlan(input),
        throwsException,
      );
      expect(
        container.read(studyPlannerProvider(learner.id)).requireValue,
        same(before),
      );

      service.failSave = false;
      service.state = StudyPlannerState(
        child: learner,
        routine: null,
        planItems: const [],
      );
      await container
          .read(studyPlannerProvider(learner.id).notifier)
          .saveRoutineAndGeneratePlan(input);
      expect(
        container.read(studyPlannerProvider(learner.id)).requireValue.planItems,
        isEmpty,
      );
    },
  );

  test(
    'planner status and reschedule failures keep the current plan',
    () async {
      final initial = StudyPlannerState(
        child: learner,
        routine: null,
        planItems: [lesson],
      );
      final service = _FakeStudyPlannerService(initial);
      final container = ProviderContainer(
        overrides: [studyPlannerServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        studyPlannerProvider(learner.id),
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(studyPlannerProvider(learner.id).future);
      final notifier = container.read(
        studyPlannerProvider(learner.id).notifier,
      );

      service.failUpdate = true;
      await expectLater(
        notifier.updatePlanItemStatus(
          itemId: lesson.id,
          status: StudyPlanItemStatus.completed,
        ),
        throwsException,
      );
      expect(
        container.read(studyPlannerProvider(learner.id)).requireValue,
        same(initial),
      );

      service.failUpdate = false;
      await notifier.updatePlanItemStatus(
        itemId: lesson.id,
        status: StudyPlanItemStatus.completed,
      );
      expect(service.statusUpdates, 2);

      final beforeReschedule = container
          .read(studyPlannerProvider(learner.id))
          .requireValue;
      service.failReschedule = true;
      await expectLater(
        notifier.reschedulePlanItemDate(
          itemId: lesson.id,
          newDate: DateTime(2026, 9, 1),
        ),
        throwsException,
      );
      expect(
        container.read(studyPlannerProvider(learner.id)).requireValue,
        same(beforeReschedule),
      );

      service.failReschedule = false;
      await notifier.reschedulePlanItemDate(
        itemId: lesson.id,
        newDate: DateTime(2026, 9, 2),
      );
      expect(service.reschedules, 2);
    },
  );
}

const _practiceItem = QaidaPracticeItem(
  id: 'item-1',
  lessonId: 'lesson-1',
  takhtiNumber: 1,
  arabicText: 'ا',
  transliteration: 'Alif',
  orderIndex: 0,
  status: QaidaPracticeItemStatus.current,
);

Future<void> _captureMascotReaction(
  WidgetTester tester,
  String filename,
) async {
  if (Platform.environment['QARI_CAPTURE_MASCOT'] != '1') return;
  final mascots = tester
      .widgetList<QariMascot>(find.byType(QariMascot))
      .toList();
  await tester.runAsync(() async {
    for (final mascot in mascots) {
      if (tester.element(find.byWidget(mascot)).mounted) {
        await precacheImage(
          AssetImage(QariMascot.posterFor(mascot.mood)),
          tester.element(find.byWidget(mascot)),
        );
      }
    }
  });
  await tester.pump(const Duration(milliseconds: 20));
  if (find.byType(QariMascot).evaluate().isNotEmpty) {
    await tester.ensureVisible(find.byType(QariMascot).first);
  }
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(
      Platform.environment['QARI_MASCOT_CAPTURE_DIR'] ??
          '.impeccable/review/mascot-integration',
    )..createSync(recursive: true);
    File('${dir.path}/$filename').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

final _practiceLaunch = FocusedPracticeLaunch(
  lessonLaunch: LessonLaunch(
    childId: 'learner-1',
    studyPlanItemId: 'plan-1',
    takhtiNumber: 1,
    lessonDate: DateTime(2026, 8, 28),
    status: StudyPlanItemStatus.scheduled,
  ),
  practiceItems: const [_practiceItem],
  selectedIndex: 0,
  currentIndex: 0,
  childName: 'Mona',
  learningPace: LearningPace.standard,
  qariGuide: QariGuide.tumazir,
  masteryThreshold: 80,
  maxAttempts: 3,
);

Widget _shellHarness(
  FamilyDashboardState dashboard, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    overrides: [
      familyDashboardProvider.overrideWith(
        () => _FakeDashboardViewModel(dashboard),
      ),
      studyPlannerProvider.overrideWith2(
        (childId) => _FakeStudyPlannerViewModel(
          childId,
          dashboard.children.firstWhere((candidate) => candidate.id == childId),
        ),
      ),
      currentUserEmailProvider.overrideWithValue('parent@example.com'),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      routes: {AppRoutes.familySettings: (_) => const FamilySettingsScreen()},
      home: const MainShellScreen(),
    ),
  );
}

Finder _navigationLabel(String label) {
  return find.descendant(
    of: find.byType(AppMainNavigationBar),
    matching: find.text(label),
  );
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void _noop() {}

class _FakeDashboardViewModel extends FamilyDashboardViewModel {
  _FakeDashboardViewModel(this.initialState);

  final FamilyDashboardState initialState;

  @override
  Future<FamilyDashboardState> build() async => initialState;
}

class _FakeStudyPlannerViewModel extends StudyPlannerViewModel {
  _FakeStudyPlannerViewModel(super.childId, this.child);

  final ChildProfile child;

  @override
  Future<StudyPlannerState> build() async {
    return StudyPlannerState(child: child, routine: null, planItems: const []);
  }

  @override
  Future<StudyRoutineInput> defaultRoutineInput() async {
    return StudyRoutineInput(
      childId: childId,
      studyDays: const [1, 2, 3, 4, 5],
      sessionTime: '17:00:00',
      sessionMinutes: 30,
      reminderMinutesBefore: 60,
    );
  }
}

class _SkipSessionFixture extends LessonSessionService {
  _SkipSessionFixture()
    : super(client: _FakeLessonAssessmentService._testClient());
  bool fail = false;
  int skips = 0, completions = 0;
  String? lastItem, lastSession;
  LessonSession state(String itemId, {required bool skipped}) => LessonSession(
    id: 'session-1',
    childId: 'learner-1',
    studyPlanItemId: 'plan-1',
    takhtiNumber: 1,
    scheduledDate: DateTime(2026, 10, 14),
    scheduledItemIds: [itemId, 'next-word'],
    completedItemIds: skipped ? [] : [itemId],
    skippedItemIds: skipped ? [itemId] : [],
    skippedWordIds: skipped ? [itemId] : [],
    currentItemId: 'next-word',
    status: LessonSessionStatus.inProgress,
  );
  @override
  Future<LessonSession> skipItem({
    required String sessionId,
    required String itemId,
  }) async {
    skips++;
    lastItem = itemId;
    lastSession = sessionId;
    if (fail) throw StateError('Offline');
    return state(itemId, skipped: true);
  }

  @override
  Future<LessonSession> completeItem({
    required String sessionId,
    required String itemId,
    required PronunciationResult result,
  }) async {
    completions++;
    if (fail) throw StateError('Offline');
    lastItem = itemId;
    lastSession = sessionId;
    if (itemId == 'next-word') {
      return state(itemId, skipped: false).copyWith(
        completedItemIds: [_practiceItem.id, itemId],
        clearCurrentItemId: true,
        status: LessonSessionStatus.completed,
      );
    }
    return state(itemId, skipped: false);
  }
}

class _FakeAudioService extends AudioRecordingService {
  _FakeAudioService(this.state)
    : super(recorder: _StubRecorder(), player: VoicePlayer());

  final MicrophonePermissionState state;

  @override
  Future<MicrophonePermissionState> get permissionState async => state;

  @override
  Future<MicrophonePermissionState> requestPermission() async => state;

  @override
  Future<bool> openPermissionSettings() async => true;

  @override
  Future<void> start() async {}

  @override
  Future<Uint8List> stop() async => Uint8List(0);

  @override
  Future<void> replay(Uint8List bytes) async {}

  @override
  Future<void> dispose() async {}
}

class _HoldAudioService extends AudioRecordingService {
  _HoldAudioService({bool waitForPermission = false})
    : _permissionRequest = waitForPermission
          ? Completer<MicrophonePermissionState>()
          : null,
      super(recorder: _StubRecorder(), player: VoicePlayer());

  final Completer<MicrophonePermissionState>? _permissionRequest;
  int startCount = 0;
  int stopCount = 0;
  Completer<void>? stopGate;
  int permissionRequests = 0;
  int replayCount = 0;
  Uint8List? lastReplayBytes;

  @override
  Future<MicrophonePermissionState> get permissionState async =>
      MicrophonePermissionState.granted;

  @override
  Future<MicrophonePermissionState> requestPermission() async {
    permissionRequests++;
    return _permissionRequest?.future ?? MicrophonePermissionState.granted;
  }

  void grantPermission() {
    _permissionRequest?.complete(MicrophonePermissionState.granted);
  }

  @override
  Future<void> start() async => startCount += 1;

  @override
  Future<Uint8List> stop() async {
    stopCount += 1;
    if (stopGate != null) await stopGate!.future;
    return Uint8List.fromList([1, 2, 3, 4]);
  }

  @override
  Future<void> replay(Uint8List bytes) async {
    replayCount++;
    lastReplayBytes = bytes;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeLocalModel extends LocalPronunciationService {
  String? lastItemId;
  bool lastComparison = false;
  bool fail = false;
  String verdict = 'match';

  @override
  Future<Map<String, dynamic>> assess({
    required String attemptId,
    required String itemId,
    required Uint8List audio,
    bool compareZipformer = false,
  }) async {
    if (fail) throw StateError('Model offline');
    lastItemId = itemId;
    lastComparison = compareZipformer;
    return {
      'attempt_id': attemptId,
      'item_id': itemId,
      'verdict': verdict,
      'feedback': 'The model heard matching sounds.',
      'observed_phonemes': verdict == 'different' ? 'بَاا' : 'ءَلِف',
      'expected_phonemes': 'ءَلِف',
      if (compareZipformer)
        'zipformer': {
          'status': 'ok',
          'experimental': true,
          'verdict': 'uncertain',
          'observed_phonemes': 'بَاا',
          'expected_phonemes': 'ءَلِف',
          'inference_seconds': .1,
        },
    };
  }

  @override
  void dispose() {}
}

class _FakeLessonAssessmentService extends LessonAssessmentService {
  _FakeLessonAssessmentService() : this._withClient(_testClient());

  _FakeLessonAssessmentService._withClient(this.client) : super(client: client);

  final SupabaseClient client;
  PronunciationResult? recovered;
  LearnerRewardGrant? grant;
  LearnerRewardsSummary? rewards;
  int score = 92;
  bool unusable = false;
  int recoveryCount = 0;
  bool? lastRecoveryRetryIncomplete;
  Object? recoveryError;
  String? modelVerdict;
  Object? submissionError;
  Completer<void>? submissionGate;
  Object? rewardsError;
  String? lastPurpose;
  String? lastPracticeItemId;
  String? lastRecoveryReference;

  @override
  Future<LearnerRewardsSummary?> fetchRewards(String childId) async {
    if (rewardsError != null) throw rewardsError!;
    return rewards;
  }

  @override
  Future<PronunciationResult?> recoverLatest({
    required String childId,
    required String studyPlanItemId,
    required String practiceItemId,
    String? expectedReference,
    bool retryIncomplete = true,
  }) async {
    recoveryCount++;
    lastRecoveryRetryIncomplete = retryIncomplete;
    lastRecoveryReference = expectedReference;
    if (recoveryError != null) throw recoveryError!;
    return recovered;
  }

  int submissionCount = 0;
  Uint8List? lastAudio;

  @override
  Future<PronunciationResult> submitRecording({
    required String childId,
    required String studyPlanItemId,
    required QaidaLessonItem lessonItem,
    required Uint8List audioBytes,
    String? attemptId,
    String? practiceItemId,
    String purpose = 'lesson',
  }) async {
    submissionCount += 1;
    if (submissionGate != null) await submissionGate!.future;
    if (submissionError != null) throw submissionError!;
    if (unusable) {
      throw const AssessmentSubmissionException(
        'No usable speech was assessed.',
        code: 'unusable_speech',
      );
    }
    lastPurpose = purpose;
    lastPracticeItemId = practiceItemId;
    lastAudio = audioBytes;
    return PronunciationResult(
      id: modelVerdict == null ? 'result-1' : 'result-$submissionCount',
      attemptId: 'attempt-1',
      parentId: 'parent-1',
      childId: childId,
      accuracyScore: 92,
      fluencyScore: 90,
      completenessScore: 100,
      pronunciationScore: score.toDouble(),
      newReward: grant,
      passed: score >= 80,
      weakLetters: const [],
      feedback: score >= 80
          ? 'MashaAllah! Clear reading.'
          : 'Let’s listen and try together.',
      provider: 'modal_ensemble',
      modelDetails: {
        'item_id': practiceItemId,
        'status': 'ok',
        'verdict': modelVerdict ?? (score >= 80 ? 'match' : 'different'),
        'combined_verdict':
            modelVerdict ?? (score >= 80 ? 'match' : 'different'),
        'expected_phonemes': lessonItem.arabicText,
        'observed_phonemes': score >= 80 ? lessonItem.arabicText : '',
        'differences': score >= 80
            ? []
            : [
                {
                  'kind': 'omission',
                  'expected': lessonItem.arabicText,
                  'observed': '',
                },
              ],
        'zipformer': {
          'status': 'ok',
          'item_id': practiceItemId,
          'verdict': 'different',
          'expected_phonemes': lessonItem.arabicText,
          'observed_phonemes': 'ب',
          'differences': [
            {'expected': lessonItem.arabicText, 'observed': 'ب'},
          ],
        },
      },
    );
  }

  static SupabaseClient _testClient() {
    return SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  }
}

class _ConfirmationAuthService extends AuthService {
  _ConfirmationAuthService()
    : super(client: SupabaseClient('https://example.supabase.co', 'test-key'));

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required bool termsAccepted,
  }) async {
    return AuthResponse(
      session: null,
      user: User.fromJson({
        'id': 'user-1',
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': email,
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{'full_name': fullName},
        'created_at': '2026-08-28T00:00:00.000Z',
      }),
    );
  }
}

class _FakeStudyPlannerService extends StudyPlannerService {
  _FakeStudyPlannerService(this.state)
    : super(client: SupabaseClient('https://example.supabase.co', 'test-key'));

  StudyPlannerState state;
  bool failSave = false;
  bool failUpdate = false;
  bool failReschedule = false;
  int statusUpdates = 0;
  int reschedules = 0;

  @override
  Future<StudyPlannerState> fetchPlanner(String childId) async => state;

  @override
  Future<StudyPlannerState> saveRoutineAndGeneratePlan({
    required StudyRoutineInput input,
    required int startTakhti,
    required LearningPace learningPace,
    DateTime? startDate,
  }) async {
    if (failSave) throw Exception('save failed');
    return state;
  }

  @override
  Future<void> updatePlanItemStatus({
    required String childId,
    required String itemId,
    required StudyPlanItemStatus status,
  }) async {
    statusUpdates += 1;
    if (failUpdate) throw Exception('status failed');
  }

  @override
  Future<void> reschedulePlanItemDate({
    required String childId,
    required String itemId,
    required DateTime newDate,
  }) async {
    reschedules += 1;
    if (failReschedule) throw Exception('reschedule failed');
  }
}

Future<Offset> _holdCenter(WidgetTester tester) async {
  final hold = find.byKey(const ValueKey('hold-to-speak-action'));
  await tester.ensureVisible(hold);
  await tester.pump(const Duration(milliseconds: 250));
  return tester.getCenter(hold);
}

class _StubRecorder implements AudioRecorder {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
