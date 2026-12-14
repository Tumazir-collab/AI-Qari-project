import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'dart:typed_data';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/screens/pronunciation_check_screen.dart';
import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:ai_qari_project/features/lessons/services/local_pronunciation_service.dart';
import 'package:ai_qari_project/features/lessons/widgets/model_comparison_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

class CheckService extends LocalPronunciationService {
  final attempts = <String>[];
  final reviews = <String>[];
  bool failFirst = false;
  bool lastComparison = false;
  Map<String, dynamic> zipformer = {
    'status': 'ok',
    'verdict': 'match',
    'experimental': true,
    'feedback': 'Experimental matching sounds.',
    'expected_phonemes': 'ءَلِف',
    'observed_phonemes': 'ءَلِف',
    'inference_seconds': .1,
  };
  @override
  Future<Map<String, dynamic>> health() async => {
    'ready': true,
    'item_count': 10,
  };
  @override
  Future<Map<String, dynamic>> assess({
    required String attemptId,
    required String itemId,
    required Uint8List audio,
    bool compareZipformer = false,
  }) async {
    lastComparison = compareZipformer;
    attempts.add(attemptId);
    if (failFirst && attempts.length == 1) {
      throw StateError('Interrupted. Retry this recording.');
    }
    return {
      'attempt_id': attemptId,
      'item_id': itemId,
      'verdict': 'different',
      'feedback': 'Repeat the full letter name.',
      'expected_phonemes': 'ءَلِف',
      'observed_phonemes': 'بَاا',
      'model': 'test model',
      'inference_seconds': 1,
      'timing_status': 'Emission evidence only',
      if (compareZipformer) 'zipformer': zipformer,
    };
  }

  @override
  Future<void> review(String attemptId, String verdict) async {
    reviews.add('$attemptId/$verdict');
  }

  @override
  void dispose() {}
}

class CheckAudio extends AudioRecordingService {
  int permissions = 0, starts = 0, replays = 0;
  bool denied = false;
  @override
  Future<MicrophonePermissionState> requestPermission() async {
    permissions++;
    return denied
        ? MicrophonePermissionState.denied
        : MicrophonePermissionState.granted;
  }

  @override
  Future<void> start() async {
    starts++;
  }

  @override
  Future<Uint8List> stop() async => encodePcm16Wav(Uint8List(16000));
  @override
  Future<void> replay(Uint8List bytes) async {
    replays++;
  }

  @override
  Future<void> dispose() async {}
}

Future<void> open(
  WidgetTester tester,
  CheckService service,
  CheckAudio audio, {
  double scale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [isDeveloperAccountProvider.overrideWithValue(true)],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: PronunciationCheckScreen(service: service, audioService: audio),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(
    finder,
    140,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> record(WidgetTester tester) async {
  final button = find.byKey(const ValueKey('check-record'));
  await reveal(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(find.text('Stop and check'), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  test('backend scope matches canonical first ten item IDs', () {
    final source = File(
      'services/pronunciation/evaluator.py',
    ).readAsStringSync();
    final ids = RegExp(
      "dict\\(id='([^']+)'",
    ).allMatches(source).map((m) => m[1]);
    expect(ids, catalogPracticeItems(1).take(10).map((item) => item.id));
  });

  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 1.4]) {
      testWidgets('first ten recording and review at $width/$scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final service = CheckService();
        final audio = CheckAudio();
        await open(tester, service, audio, scale: scale);
        expect(audio.permissions, 0);
        expect(find.text('10. raa'), findsOneWidget);
        await record(tester);
        expect(service.attempts.length, 1);
        expect(
          service.lastComparison,
          LocalPronunciationService.comparisonEnabled,
        );
        if (LocalPronunciationService.comparisonEnabled) {
          await reveal(tester, find.text('Zipformer'));
          expect(find.text('Zipformer'), findsOneWidget);
          expect(find.text('Muaalem'), findsOneWidget);
        }
        await reveal(tester, find.text('Different sounds heard'));
        expect(find.text('Different sounds heard'), findsOneWidget);
        await reveal(tester, find.text('Incorrect'));
        await tester.tap(find.text('Incorrect'));
        await tester.pumpAndSettle();
        expect(service.reviews.single, endsWith('/incorrect'));
        await reveal(tester, find.text('Next letter'));
        await tester.tap(find.text('Next letter'));
        await tester.pumpAndSettle();
        expect(find.text('Different sounds heard'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'transport retry keeps recording UUID and new recording replaces it',
    (tester) async {
      final service = CheckService()..failFirst = true;
      final audio = CheckAudio();
      await open(tester, service, audio);
      await record(tester);
      await reveal(tester, find.text('Retry this recording'));
      await tester.tap(find.text('Retry this recording'));
      await tester.pumpAndSettle();
      expect(service.attempts[0], service.attempts[1]);
      await record(tester);
      expect(service.attempts[2], isNot(service.attempts[0]));
    },
  );

  testWidgets('permission denial does not start or assess recording', (
    tester,
  ) async {
    final service = CheckService();
    final audio = CheckAudio()..denied = true;
    await open(tester, service, audio);
    await reveal(tester, find.byKey(const ValueKey('check-record')));
    await tester.tap(find.byKey(const ValueKey('check-record')));
    await tester.pumpAndSettle();
    expect(audio.starts, 0);
    expect(service.attempts, isEmpty);
    expect(
      find.text('Allow microphone access to record your reading.'),
      findsOneWidget,
    );
  });

  for (final verdict in ['match', 'different', 'uncertain', 'error']) {
    testWidgets(
      'comparison cards show $verdict at narrow width and large text',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ModelComparisonCards(
                    showComparison: true,
                    result: {
                      'verdict': 'match',
                      'observed_phonemes': 'ءَلِف',
                      'expected_phonemes': 'ءَلِف',
                      'inference_seconds': 1,
                      'zipformer': verdict == 'error'
                          ? {
                              'status': 'error',
                              'error': 'Zipformer could not finish.',
                            }
                          : {
                              'status': 'ok',
                              'experimental': true,
                              'verdict': verdict,
                              'observed_phonemes': 'بَاا',
                              'expected_phonemes': 'ءَلِف',
                              'inference_seconds': .1,
                            },
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Muaalem'), findsOneWidget);
        expect(find.text('Zipformer'), findsOneWidget);
        expect(find.text('Processing time: 1 seconds'), findsNothing);
        if (verdict == 'error') {
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is SelectableText && widget.data == 'Not available',
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
