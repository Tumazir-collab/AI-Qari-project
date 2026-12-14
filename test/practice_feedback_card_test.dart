import 'package:ai_qari_project/features/lessons/widgets/milestone_confetti.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_feedback_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget card({String? result, bool passed = false, bool reduced = false}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Scaffold(
            body: PracticeFeedbackCard(
              height: 250,
              resultId: result,
              celebrate: passed,
              word: const SizedBox(
                height: 282,
                child: Center(child: Text('Alif')),
              ),
              result: result == null ? null : Text(result),
            ),
          ),
        ),
      );

  Animation<double> confetti(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<MilestoneConfettiPainter>()
      .single
      .progress;

  testWidgets(
    'new pass flips, celebrates once, and supports tapping both faces',
    (tester) async {
      await tester.pumpWidget(card());
      expect(find.text('Alif'), findsOneWidget);
      await tester.pumpWidget(card(result: 'Passed', passed: true));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Passed'), findsOneWidget);
      expect(find.text('View word'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(confetti(tester).value, greaterThan(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Passed'));
      await tester.pumpAndSettle();
      expect(find.text('Alif'), findsOneWidget);
      await tester.tap(find.text('Alif'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(confetti(tester).value, 1);
      await tester.pumpAndSettle();
      expect(find.text('Passed'), findsOneWidget);
    },
  );

  testWidgets(
    'retry clears feedback and failed or recovered feedback does not celebrate',
    (tester) async {
      await tester.pumpWidget(card(result: 'Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
      expect(confetti(tester).value, 0);
      await tester.pumpWidget(card());
      await tester.pumpAndSettle();
      expect(find.text('Alif'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      await tester.pumpWidget(card(result: 'Saved pass'));
      await tester.pumpAndSettle();
      expect(confetti(tester).value, 0);
    },
  );

  testWidgets(
    'reduced motion shows feedback immediately and rapid taps remain usable',
    (tester) async {
      await tester.pumpWidget(card());
      await tester.pumpWidget(
        card(result: 'Passed', passed: true, reduced: true),
      );
      await tester.pump();
      expect(find.text('Passed'), findsOneWidget);
      await tester.tap(find.text('View word'));
      await tester.pump();
      expect(find.text('Alif'), findsOneWidget);
      await tester.tap(find.text('View result'));
      await tester.pump();
      expect(find.text('Passed'), findsOneWidget);
      expect(confetti(tester).status, isNot(AnimationStatus.forward));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('next word enters from right while current word exits left', (
    tester,
  ) async {
    Widget screen(String id) => MaterialApp(
      home: Scaffold(
        body: PracticeCardSwitcher(
          wordId: id,
          child: SizedBox(width: 300, height: 250, child: Text(id)),
        ),
      ),
    );
    await tester.pumpWidget(screen('Alif'));
    final origin = tester.getTopLeft(find.text('Alif'));
    await tester.pumpWidget(screen('Baa'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(find.text('Alif')).dx, lessThan(origin.dx));
    expect(tester.getTopLeft(find.text('Baa')).dx, greaterThan(origin.dx));
    await tester.pumpAndSettle();
    expect(find.text('Alif'), findsNothing);
    expect(tester.getTopLeft(find.text('Baa')), origin);
    expect(tester.takeException(), isNull);
  });
}
