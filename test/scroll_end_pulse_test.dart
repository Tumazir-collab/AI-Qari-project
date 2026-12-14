import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/shared/widgets/layout/app_scroll_behavior.dart';

void main() {
  testWidgets('top pull-to-refresh still works without a bottom pulse', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {
              refreshes++;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: List.generate(
                30,
                (i) => SizedBox(height: 60, child: Text('Row $i')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(
      tester
          .widget<Opacity>(find.byKey(const ValueKey('scroll-end-pulse')))
          .opacity,
      0,
    );
  });
  for (final physics in [
    const ClampingScrollPhysics(),
    const BouncingScrollPhysics(),
  ]) {
    testWidgets('bottom attempts pulse and fade with ${physics.runtimeType}', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          home: Scaffold(
            body: ListView(
              controller: controller,
              physics: physics,
              children: List.generate(
                30,
                (i) => SizedBox(height: 60, child: Text('Row $i')),
              ),
            ),
          ),
        ),
      );
      double intensity() => tester
          .widget<Opacity>(find.byKey(const ValueKey('scroll-end-pulse')))
          .opacity;
      await tester.drag(find.byType(ListView), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(intensity(), 0);
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ListView)),
      );
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(intensity(), greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(intensity(), 0);
      controller.jumpTo(0);
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, 80));
      await tester.pump(const Duration(milliseconds: 80));
      expect(intensity(), 0);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('reduced motion and fitting content do not pulse', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      final controller = ScrollController();
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              controller: controller,
              physics: const AlwaysScrollableScrollPhysics(),
              children: List.generate(
                reduced ? 30 : 1,
                (i) => SizedBox(height: 60, child: Text('Row $i')),
              ),
            ),
          ),
        ),
      );
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester
            .widget<Opacity>(find.byKey(const ValueKey('scroll-end-pulse')))
            .opacity,
        0,
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    }
  });
}
