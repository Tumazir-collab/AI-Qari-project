import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/lessons/models/completion_celebration.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:ai_qari_project/features/lessons/screens/takhti_completion_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/today_lesson_completed_screen.dart';
import 'package:ai_qari_project/features/lessons/widgets/milestone_confetti.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

import '../tool/courtyard_preview.dart' as preview;

void main() {
  setUpAll(() async {
    await AssetLottie(QariMascot.assetFor(QariMascotMood.celebration)).load();
    for (final font in ['Roboto', 'NotoNaskhArabic']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('fonts/$font-Regular.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  for (final width in [390.0, 1000.0]) {
    for (final milestone in CompletionMilestone.values) {
      testWidgets('new $milestone at $width keeps the real footer accessible', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final event = CompletionCelebration(milestone);
        final screen = milestone == CompletionMilestone.takhti
            ? TakhtiCompletionScreen(
                launch: TakhtiCompletionLaunch(
                  lessonLaunch: preview.previewLaunch,
                  childName: 'Amina',
                  qariGuide: QariGuide.byId(null),
                  completedItems: 30,
                  totalItems: 30,
                  totalAttempts: 35,
                  celebration: event,
                ),
              )
            : TodayLessonCompletedScreen(
                launch: TodayLessonCompletedLaunch(
                  lessonLaunch: preview.previewLaunch,
                  childName: 'Amina',
                  qariGuide: QariGuide.byId(null),
                  completedScheduledItems: 2,
                  totalScheduledItems: 2,
                  retryCount: 0,
                  todayItemIds: const ['first', 'second'],
                  celebration: event,
                ),
              );
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              home: screen,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Back to learning').hitTestable(), findsOneWidget);
        expect(find.byType(QariMascot), findsOneWidget);
        final confetti = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((widget) => widget.painter)
            .whereType<MilestoneConfettiPainter>()
            .single;
        expect(confetti.progress.value, inExclusiveRange(0, 1));
        expect(tester.takeException(), isNull);

        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory('.impeccable/review/milestone-courtyard');
            dir.createSync(recursive: true);
            File(
              '${dir.path}/${milestone.name}-burst-${width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pump(const Duration(seconds: 2));
        expect(confetti.progress.value, 1);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
    }
  }
}
