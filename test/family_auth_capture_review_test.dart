import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/shared/widgets/layout/flowing_scene_header.dart';
import 'package:ai_qari_project/shared/widgets/layout/app_scaffold.dart';

void main() {
  testWidgets('phone intro gives space back to the form when keyboard opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AppAuthScaffold(
          title: 'Welcome back',
          subtitle: 'Sign in to your parent account.',
          child: Text('Form'),
        ),
      ),
    );
    final fullHeight = tester.getSize(find.byType(FlowingSceneHeader)).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(
      tester.getSize(find.byType(FlowingSceneHeader)).height,
      lessThan(fullHeight),
    );
    expect(find.text('Sign in to your parent account.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
