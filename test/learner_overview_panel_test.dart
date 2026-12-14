import 'helpers/ambient_mascot_motion.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/screens/family_dashboard_screen.dart';
import 'package:ai_qari_project/shared/widgets/navigation/parent_access_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  useReducedMotionForAmbientMascots();
  const learner = ChildProfile(
    id: 'amina',
    parentId: 'parent',
    displayName: 'Amina',
    learningPace: LearningPace.standard,
    currentTakhti: 2,
    masteryThreshold: 80,
    isActive: true,
  );
  for (final width in [360.0, 430.0, 1000.0]) {
    testWidgets(
      'parent sees every learner and starts the right child at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        String? opened;
        final state = FamilyDashboardState(
          settings: FamilySettings.defaults('parent'),
          children: const [learner],
          learningSummaries: const {
            'amina': ChildLearningSummary(
              childId: 'amina',
              scheduledCount: 1,
              completedCount: 8,
              missedCount: 0,
              rewards: LearnerRewardsSummary(
                hasActiveRoutine: true,
                todayStatus: 'pending',
              ),
            ),
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ParentHomeContent(
                    state: state,
                    onAdd: () {},
                    onStart: (child) => opened = child.id,
                    onPlan: (_) {},
                    onProgress: (_) {},
                    onEdit: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Amina'), findsOneWidget);
        expect(find.text('8'), findsOneWidget);
        expect(find.text('No pronunciation result yet'), findsNothing);
        await tester.ensureVisible(find.byKey(const ValueKey('start-amina')));
        await tester.tap(find.byKey(const ValueKey('start-amina')));
        expect(opened, 'amina');
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('parent hold cancels early and requires two full seconds', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: ParentAccessButton(onAuthorized: () => opened++)),
        ),
      ),
    );
    final button = find.byType(ParentAccessButton);
    var gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pump();
    expect(opened, 0);
    gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(opened, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(opened, 1);
    await gesture.up();
  });
  testWidgets('keyboard parent access requires explicit confirmation', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ParentAccessButton(onAuthorized: () => opened = true),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened, isFalse);
    expect(find.text('Open the parent area?'), findsOneWidget);
    await tester.tap(find.text('Continue as parent'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });
}
