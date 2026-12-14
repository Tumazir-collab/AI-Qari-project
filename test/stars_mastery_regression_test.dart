import 'helpers/ambient_mascot_motion.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/family/widgets/learner_rewards_card.dart';

class _Dashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: const [],
    learningSummaries: const {
      'learner': ChildLearningSummary(
        childId: 'learner',
        scheduledCount: 0,
        completedCount: 0,
        missedCount: 0,
        rewards: LearnerRewardsSummary(),
      ),
    },
  );
}

class _RefreshingDashboard extends _Dashboard {
  Completer<void>? pending;
  @override
  Future<FamilyDashboardState> build() async {
    if (pending != null) await pending!.future;
    return super.build();
  }
}

void main() {
  useReducedMotionForAmbientMascots();
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets(
    'streak explanation does not read the list scroll offset as bool',
    (tester) async {
      final storage = PageStorageBucket();
      var visible = true;
      late StateSetter update;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [familyDashboardProvider.overrideWith(_Dashboard.new)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return Scaffold(
                  body: PageStorage(
                    bucket: storage,
                    child: visible
                        ? const LearnerStarsScreen(childId: 'learner')
                        : const SizedBox(),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('How your streak works'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final listContext = tester.element(find.byType(ListView));
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      storage.writeState(listContext, position.pixels);
      update(() => visible = false);
      await tester.pumpAndSettle();
      update(() => visible = true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('How your streak works'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('How your streak works'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Practise on each planned study day'),
        findsOneWidget,
      );
    },
  );

  testWidgets('loaded stars stay visible during a progress refresh', (
    tester,
  ) async {
    final dashboard = _RefreshingDashboard();
    final container = ProviderContainer(
      overrides: [
        familyDashboardProvider.overrideWith(() => dashboard),
        learnerRewardWeekProvider('learner').overrideWith((ref) async => []),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: LearnerStarsScreen(childId: 'learner')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LearnerStreakContent), findsOneWidget);
    dashboard.pending = Completer<void>();
    final refresh = dashboard.refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(familyDashboardProvider).isLoading, isTrue);
    expect(find.byType(LearnerStreakContent), findsOneWidget);
    expect(find.text('Preparing your stars...'), findsNothing);
    dashboard.pending!.complete();
    await refresh;
    await tester.pumpAndSettle();
    expect(find.byType(LearnerStreakContent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [360.0, 430.0, 760.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'all ten mastery badges align at $width and text scale $scale',
        (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final capture = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: true,
                  size: Size(width, 1000),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: RepaintBoundary(
                      key: capture,
                      child: const Padding(
                        padding: EdgeInsets.all(24),
                        child: LearnerMilestones(
                          summary: LearnerRewardsSummary(
                            firstStep: true,
                            bestStreak: 5,
                            masteredTakhtis: [1, 2, 3],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final badges = [
            for (var n = 1; n <= 10; n++)
              tester.getRect(find.byKey(ValueKey('takhti-mastery-$n'))),
          ];
          for (final badge in badges) {
            expect(badge.width, closeTo(badges.first.width, .01));
            expect(badge.height, closeTo(badges.first.height, .01));
          }
          expect(tester.takeException(), isNull);
          if (Platform.environment['QARI_CAPTURE_MASTERY'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (capture.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory('build/mastery-qa').createSync(recursive: true);
              File(
                'build/mastery-qa/mastery-$width-$scale.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        },
      );
    }
  }
}
