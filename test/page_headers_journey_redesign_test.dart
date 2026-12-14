import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:ai_qari_project/features/lessons/widgets/journey_bush_node.dart';
import 'package:ai_qari_project/features/lessons/widgets/takhti_journey_scenery.dart';
import 'package:ai_qari_project/shared/widgets/layout/app_scaffold.dart';
import 'package:ai_qari_project/shared/widgets/layout/courtyard_home_header.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

import 'helpers/ambient_mascot_motion.dart';

void main() {
  useReducedMotionForAmbientMascots();

  for (final variant in [
    (size: const Size(390, 844), scale: 1.0),
    (size: const Size(320, 740), scale: 2.0),
    (size: const Size(740, 360), scale: 2.0),
    (size: const Size(1000, 1000), scale: 1.0),
  ]) {
    testWidgets('shared headers keep reading space at $variant', (
      tester,
    ) async {
      tester.view.physicalSize = variant.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget frame(Widget child) => ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(variant.scale)),
            child: child!,
          ),
          home: child,
        ),
      );
      await tester.pumpWidget(
        frame(
          const AppScreenScaffold(
            title: 'Practice',
            children: [Text('Content')],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final commonHeight = tester.getSize(find.byType(AppBar)).height;
      expect(find.byType(BrandedPageTitle), findsOneWidget);
      expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isFalse);

      await tester.pumpWidget(
        frame(
          const ExplorePage(
            title: 'Al-Faatihah',
            child: Text('Reading content'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AppBar)).height, commonHeight);
      expect(find.byType(BrandedPageTitle), findsOneWidget);
      expect(find.byTooltip('Explore tools').hitTestable(), findsOneWidget);
      expect(tester.widget<AppBar>(find.byType(AppBar)).bottom, isNull);
      expect(find.text('Reading content').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('waving current bush opens through its existing tap target', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            height: 500,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: TakhtiJourneyScenery(
                    index: 0,
                    compact: false,
                    hasGuide: false,
                  ),
                ),
                Center(
                  child: JourneyBushNode(
                    number: 2,
                    current: true,
                    mastered: false,
                    locked: false,
                    compact: false,
                    onTap: () => opened++,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tap me'), findsOneWidget);
    expect(
      tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text('Tap me'),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value,
      1,
    );
    expect(
      tester.widget<QariMascot>(find.byType(QariMascot)).mood,
      QariMascotMood.peek,
    );
    expect(find.text('Continue'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('takhti-node-2')));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tap me follows the waving pose through a full peek loop', (
    tester,
  ) async {
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await AssetLottie(QariMascot.assetFor(QariMascotMood.peek)).load();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: JourneyBushNode(
            number: 1,
            current: true,
            mastered: false,
            locked: false,
            compact: false,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    final hint = tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('Tap me'),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity;
    expect(hint.value, 0);
    await tester.pump(const Duration(seconds: 3));
    expect(hint.value, 1);
    await tester.pump(const Duration(seconds: 4));
    expect(hint.value, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(hint.value, 0);
    await tester.pump(const Duration(seconds: 3));
    expect(hint.value, 1);
  });
}
