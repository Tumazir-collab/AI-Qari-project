import 'package:ai_qari_project/features/lessons/widgets/makharij_guidance.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:ai_qari_project/shared/theme/app_colors.dart';

PronunciationResult result(String verdict) => PronunciationResult.fromJson({
  'id': verdict,
  'attempt_id': 'attempt',
  'parent_id': 'parent',
  'child_id': 'child',
  'provider': 'modal_ensemble',
  'passed': verdict == 'match',
  'provider_payload': {'combined_verdict': verdict},
  'makharij_hints': ['ب: Close the lips clearly, then release.'],
});

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load();
    await (FontLoader(
      'NotoNaskhArabic',
    )..addFont(rootBundle.load('fonts/NotoNaskhArabic-Regular.ttf'))).load();
  });
  test(
    'uncertain results never consume allowance; different results still do',
    () {
      final visit = PracticeVisitAttempts(maxAttempts: 2);
      for (var i = 0; i < 5; i++) {
        final r = result('uncertain');
        visit.recordAssessment(
          passed: r.eligibleForMastery,
          resultId: 'uncertain-$i',
          countsTowardLimit: r.countsTowardAttemptLimit,
        );
        expect(r.needsRetry, isFalse);
      }
      expect(visit.assessedAttempts, 0);
      for (var i = 0; i < 2; i++) {
        final r = result('different');
        visit.recordAssessment(
          passed: r.eligibleForMastery,
          resultId: 'different-$i',
          countsTowardLimit: r.countsTowardAttemptLimit,
        );
      }
      expect(visit.limitReached, isTrue);
    },
  );

  testWidgets('rule guidance is readable at narrow width with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: RepaintBoundary(
                  key: captureKey,
                  child: ColoredBox(
                    color: AppColors.appBackground,
                    child: MakharijGuidance(result: result('uncertain')),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Suggested Makharij focus'), findsOneWidget);
    expect(find.textContaining('not confirmed mistakes'), findsNothing);
    expect(find.textContaining('Close the lips'), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (Platform.environment['QARI_RELIABILITY_CAPTURE'] == '1') {
      await tester.runAsync(() async {
        final image =
            await (captureKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/reliability-review').createSync(recursive: true);
        File(
          'build/reliability-review/makharij-large-text.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
