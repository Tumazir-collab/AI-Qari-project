import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import '../tool/courtyard_preview.dart' as preview;

class _Dashboard extends FamilyDashboardViewModel {
  @override
  build() async => preview.previewFamily;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await AssetLottie(QariMascot.assetFor(QariMascotMood.happy)).load();
  });

  Widget page({bool active = true}) => ProviderScope(
    overrides: [
      familyDashboardProvider.overrideWith(_Dashboard.new),
      learnerRewardWeekProvider.overrideWith(
        (ref, childId) async => preview.previewWeek,
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: TickerMode(
          enabled: active,
          child: LearnerStarsScreen(childId: preview.previewChild.id),
        ),
      ),
    ),
  );

  testWidgets(
    'tapping the streak page replays the doll without changing rewards',
    (tester) async {
      await tester.pumpWidget(page());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(QariMascot), findsOneWidget);
      final controller =
          tester.widget<LottieBuilder>(find.byType(LottieBuilder)).controller!
              as AnimationController;
      expect(controller.isAnimating, isTrue);
      expect(controller.value, greaterThan(0));
      await tester.tap(find.text('My streak'));
      await tester.pump();
      expect(controller.value, 0);
      expect(controller.isAnimating, isTrue);
      expect(find.text('12 stars'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      final held = controller.value;
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      scroll.jumpTo(700);
      await tester.pump();
      expect(controller.isAnimating, isFalse);
      scroll.jumpTo(0);
      await tester.pump();
      expect(
        tester.widget<LottieBuilder>(find.byType(LottieBuilder)).controller,
        same(controller),
      );
      expect(controller.value, closeTo(held, .001));
      expect(controller.isAnimating, isTrue);
      await tester.pumpWidget(page(active: false));
      expect(controller.isAnimating, isFalse);
      await tester.pumpWidget(page());
      expect(controller.value, 0);
      expect(controller.isAnimating, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
