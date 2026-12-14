import 'helpers/ambient_mascot_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';
import 'package:ai_qari_project/features/family/screens/child_profile_form_screen.dart';
import '../tool/courtyard_preview.dart' as preview;

class _Family extends FamilyService {
  _Family() : super(client: preview.previewClient);
  bool fail = false;
  final deleted = <String>[];
  @override
  Future<FamilySettings> fetchOrCreateSettings() async =>
      preview.previewFamily.settings;
  @override
  Future<List<ChildProfile>> fetchChildren() async =>
      preview.previewFamily.children;
  @override
  fetchLearningSummaries(List<ChildProfile> children) async =>
      preview.previewFamily.learningSummaries;
  @override
  Future<void> deleteChild({required String childId}) async {
    if (fail) throw StateError('Storage unavailable');
    deleted.add(childId);
  }
}

void main() {
  useReducedMotionForAmbientMascots();
  testWidgets(
    'profile deletion requires confirmation and keeps failure retryable',
    (tester) async {
      final service = _Family();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [familyServiceProvider.overrideWithValue(service)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ChildProfileFormScreen(
                        childId: preview.previewChild.id,
                      ),
                    ),
                  ),
                  child: const Text('Edit learner'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit learner'));
      await tester.pumpAndSettle();
      Future<void> confirm() async {
        await tester.scrollUntilVisible(
          find.text('Delete learner'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Delete learner'));
        await tester.pumpAndSettle();
        expect(find.text('Delete learner permanently?'), findsOneWidget);
        expect(
          find.textContaining('saved recordings. This cannot be undone.'),
          findsOneWidget,
        );
      }

      await confirm();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.deleted, isEmpty);
      service.fail = true;
      await confirm();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not finish deleting the learner. Please try again.'),
        findsOneWidget,
      );
      expect(find.byType(ChildProfileFormScreen), findsOneWidget);
      expect(service.deleted, isEmpty);
      service.fail = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await confirm();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(service.deleted, [preview.previewChild.id]);
      expect(find.byType(ChildProfileFormScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'deletion clears only the selected learner and chooses the remaining sibling',
    () async {
      final service = _Family();
      final container = ProviderContainer(
        overrides: [familyServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(familyDashboardProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(familyDashboardProvider.future);
      final vm = container.read(familyDashboardProvider.notifier);
      service.fail = true;
      await expectLater(
        vm.deleteChild(childId: preview.previewChild.id),
        throwsStateError,
      );
      expect(
        container.read(familyDashboardProvider).requireValue.children.length,
        2,
      );
      service.fail = false;
      await vm.deleteChild(childId: preview.previewChild.id);
      final state = container.read(familyDashboardProvider).requireValue;
      expect(state.children.single.id, preview.previewSibling.id);
      expect(state.selectedChildId, preview.previewSibling.id);
      expect(
        state.learningSummaries.containsKey(preview.previewChild.id),
        false,
      );
      await vm.deleteChild(childId: preview.previewSibling.id);
      expect(
        container.read(familyDashboardProvider).requireValue.children,
        isEmpty,
      );
      expect(container.read(selectedLearnerProvider), isNull);
    },
  );

  test('weekly activity uses dated effort and historical routine changes', () {
    final week = FamilyService.buildRewardWeek(
      today: DateTime(2026, 10, 7),
      events: [
        {'reward_date': '2026-10-05'},
      ],
      routines: [
        {
          'effective_from': '2026-10-06',
          'study_days': [2, 3, 4],
          'is_active': true,
        },
        {
          'effective_from': '2026-10-01',
          'study_days': [1, 3, 5],
          'is_active': true,
        },
      ],
    );
    expect(week.map((d) => d.status), [
      'practiced',
      'missed',
      'pending',
      'future',
      'future',
      'future',
      'future',
    ]);
    final daysOff = FamilyService.buildRewardWeek(
      today: DateTime(2026, 10, 7),
      events: [],
      routines: [],
    );
    expect(daysOff.first.status, 'day_off');
  });

  for (final size in [const Size(320, 740), const Size(1000, 900)]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('streak fits $size at scale $scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: true,
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: LearnerStreakContent(
                      summary: preview.previewFamily
                          .summaryFor(preview.previewChild.id)
                          .rewards!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('3-day streak'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
