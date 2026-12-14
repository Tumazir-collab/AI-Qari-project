import 'package:ai_qari_project/shared/widgets/navigation/parent_access_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final paused in [false, true]) {
    testWidgets('parent hold cancels when ${paused ? 'paused' : 'inactive'}', (
      tester,
    ) async {
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ParentAccessButton(onAuthorized: () => opened++),
          ),
        ),
      );
      final button = find.byType(ParentAccessButton);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(seconds: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      if (paused) {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      }
      await tester.pump(const Duration(seconds: 2));
      expect(opened, 0);
      await gesture.up();
      if (paused) {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await _freshHold(tester, () => opened);
    });
  }

  testWidgets('hidden cached tab cancels a parent hold', (tester) async {
    var opened = 0, visible = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Scaffold(
              body: Offstage(
                offstage: !visible,
                child: TickerMode(
                  enabled: visible,
                  child: ParentAccessButton(onAuthorized: () => opened++),
                ),
              ),
            );
          },
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ParentAccessButton)),
    );
    await tester.pump(const Duration(seconds: 1));
    rebuild(() => visible = false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(opened, 0);
    await gesture.up();
    rebuild(() => visible = true);
    await tester.pump();
    await _freshHold(tester, () => opened);
  });

  testWidgets('a covering route cancels a parent hold', (tester) async {
    var opened = 0;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(body: ParentAccessButton(onAuthorized: () => opened++)),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ParentAccessButton)),
    );
    await tester.pump(const Duration(seconds: 1));
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Another page')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(opened, 0);
    await gesture.up();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await _freshHold(tester, () => opened);
  });

  testWidgets('retained parent button accepts keyboard after a touch hold', (
    tester,
  ) async {
    var opened = 0, visible = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Scaffold(
              body: Offstage(
                offstage: !visible,
                child: TickerMode(
                  enabled: visible,
                  child: ParentAccessButton(
                    onAuthorized: () {
                      opened++;
                      rebuild(() => visible = false);
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final button = find.byType(ParentAccessButton);
    final retained = tester.state(button);
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(seconds: 2));
    await gesture.up();
    await tester.pump();
    expect(opened, 1);
    rebuild(() => visible = true);
    await tester.pump();
    expect(identical(tester.state(button), retained), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Open the parent area?'), findsOneWidget);
    expect(opened, 1);
    await tester.tap(find.text('Continue as parent'));
    await tester.pumpAndSettle();
    expect(opened, 2);
  });

  testWidgets('confirmation still works after its dialog covers the button', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ParentAccessButton(onAuthorized: () => opened++)),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(opened, 0);
    await tester.tap(find.text('Continue as parent'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('reduced motion keeps the full deliberate hold duration', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(body: ParentAccessButton(onAuthorized: () => opened++)),
      ),
    );
    await _freshHold(tester, () => opened);
  });
}

Future<void> _freshHold(WidgetTester tester, int Function() opened) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(ParentAccessButton)),
  );
  await tester.pump(const Duration(milliseconds: 1999));
  expect(opened(), 0);
  await tester.pump(const Duration(milliseconds: 1));
  expect(opened(), 1);
  await gesture.up();
  expect(tester.takeException(), isNull);
}
