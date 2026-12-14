import 'package:ai_qari_project/features/lessons/models/completion_celebration.dart';
import 'package:ai_qari_project/features/lessons/widgets/milestone_confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MilestoneConfettiPainter painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((widget) => widget.painter)
    .whereType<MilestoneConfettiPainter>()
    .single;

Widget completion({
  CompletionCelebration? celebration,
  bool reducedMotion = false,
  bool visible = true,
  VoidCallback? onContinue,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reducedMotion),
    child: TickerMode(
      enabled: visible,
      child: MilestoneConfetti(
        celebration: celebration,
        child: Scaffold(
          body: const Center(child: Text('MashaAllah!')),
          bottomNavigationBar: TextButton(
            onPressed: onContinue ?? () {},
            child: const Text('Continue'),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final milestone in CompletionMilestone.values) {
    testWidgets('$milestone plays briefly and keeps Continue usable', (
      tester,
    ) async {
      var continued = false;
      final event = CompletionCelebration(milestone);
      await tester.pumpWidget(
        completion(celebration: event, onContinue: () => continued = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter(tester).progress.value, inExclusiveRange(0, 1));
      await tester.tap(find.text('Continue'));
      expect(continued, isTrue);

      final phase = painter(tester).progress.value;
      await tester.pumpWidget(completion(celebration: event));
      expect(painter(tester).progress.value, phase);
      await tester.pump(const Duration(milliseconds: 1450));
      expect(painter(tester).progress.value, 1);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(completion(celebration: event));
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter(tester).progress.value, 0);
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('historical completion has no confetti or scheduled animation', (
    tester,
  ) async {
    await tester.pumpWidget(completion());
    expect(
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .where((widget) => widget.painter is MilestoneConfettiPainter),
      isEmpty,
    );
    expect(find.text('MashaAllah!'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion consumes the event without playing it later', (
    tester,
  ) async {
    final event = CompletionCelebration(CompletionMilestone.takhti);
    await tester.pumpWidget(
      completion(celebration: event, reducedMotion: true),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(painter(tester).progress.value, 0);
    expect(find.text('MashaAllah!'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(completion(celebration: event));
    await tester.pump(const Duration(milliseconds: 400));
    expect(painter(tester).progress.value, 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('hidden pages defer the event and never replay after returning', (
    tester,
  ) async {
    final event = CompletionCelebration(CompletionMilestone.dailyLesson);
    await tester.pumpWidget(completion(celebration: event, visible: false));
    await tester.pump(const Duration(milliseconds: 400));
    expect(painter(tester).progress.value, 0);
    await tester.pumpWidget(completion(celebration: event));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(painter(tester).progress.value, inExclusiveRange(0, 1));
    await tester.pumpWidget(completion(celebration: event, visible: false));
    expect(painter(tester).progress.value, 1);
    await tester.pumpWidget(completion(celebration: event));
    await tester.pump(const Duration(milliseconds: 400));
    expect(painter(tester).progress.value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('enabling reduced motion ends a running burst', (tester) async {
    final event = CompletionCelebration(CompletionMilestone.takhti);
    await tester.pumpWidget(completion(celebration: event));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(
      completion(celebration: event, reducedMotion: true),
    );
    expect(painter(tester).progress.value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
