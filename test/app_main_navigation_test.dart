import 'dart:io';

import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/screens/study_planner_screen.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/features/explore/screens/explore_navigation.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'rail reserves reading height only for tablets and short wide viewports',
    () {
      for (final (size, expected) in [
        (const Size(390, 844), false),
        (const Size(599, 360), false),
        (const Size(600, 499), true),
        (const Size(600, 500), false),
        (const Size(740, 360), true),
        (const Size(839, 800), false),
        (const Size(840, 800), true),
      ]) {
        expect(AppMainNavigationRail.usesRail(size), expected, reason: '$size');
      }
    },
  );

  testWidgets(
    'Explore adapts to the main rail breakpoint and keeps every destination reachable',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final (size, scale) in [
        (const Size(839, 800), 1.0),
        (const Size(840, 800), 1.0),
        (const Size(1024, 900), 1.0),
        (const Size(1280, 900), 1.0),
        (const Size(1024, 360), 2.0),
        (const Size(740, 360), 2.0),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const ExplorePage(
                title: 'Daily Duas',
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (AppMainNavigationRail.usesRail(size)) {
          final rail = tester.widget<NavigationRail>(
            find.byType(NavigationRail),
          );
          expect(rail.selectedIndex, 3);
          expect(rail.extended, size.width >= 1180);
          expect(rail.destinations.map((d) => (d.label as Text).data), [
            'Home',
            'Plan',
            'Progress',
            'Explore',
            'Settings',
          ]);
          expect(find.byType(FloatingNotchedNavigationBar), findsNothing);
          await tester.ensureVisible(find.text('Settings'));
          await tester.pumpAndSettle();
          expect(find.text('Settings').hitTestable(), findsOneWidget);
          await tester.ensureVisible(find.text('Home'));
          await tester.pumpAndSettle();
        } else {
          expect(find.byType(NavigationRail), findsNothing);
          expect(find.byType(FloatingNotchedNavigationBar), findsOneWidget);
        }
        container
            .read(appDestinationProvider.notifier)
            .select(AppMainDestination.explore);
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(container.read(appDestinationProvider), AppMainDestination.home);
        expect(tester.takeException(), isNull);
      }
    },
  );

  test('authenticated navigation is wired through the main shell', () {
    final source = File('lib/app/auth_gate.dart').readAsStringSync();

    expect(source, contains("import 'main_shell_screen.dart'"));
    expect(source, contains('MainShellScreen(key:'));
    expect(source, isNot(contains('const FamilyDashboardScreen()')));
  });

  test('main shell owns persistent navigation instead of tab screens', () {
    const settings = FamilySettingsScreen(closeAfterSave: false);
    const planner = StudyPlannerScreen(childId: 'mona');
    final source = File('lib/app/main_shell_screen.dart').readAsStringSync();

    expect(settings.closeAfterSave, isFalse);
    expect(planner.childId, 'mona');
    expect(source, contains('AppPageTransition('));
    expect(source, contains('AppMainNavigationBar('));
  });

  test('named Study Plan navigation opens the persistent shell', () {
    final source = File('lib/app/ai_qari_app.dart').readAsStringSync();

    expect(source, contains('ShellDestinationRedirect'));
    expect(
      source,
      matches(
        RegExp(r'AppRoutes.studyPlanner\s*=>\s*AppMainDestination.studyPlan'),
      ),
    );
    expect(source, isNot(contains('builder: (_) => StudyPlannerScreen')));
  });

  testWidgets('parent navigation exposes Explore alongside management', (
    tester,
  ) async {
    AppMainDestination? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: AppMainNavigationBar(
            selectedDestination: AppMainDestination.home,
            onDestinationSelected: (destination) => selected = destination,
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Learn'), findsNothing);
    expect(find.text('Practice'), findsNothing);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(selected, AppMainDestination.settings);

    await tester.tap(find.text('Plan'));
    await tester.pump();

    expect(selected, AppMainDestination.studyPlan);

    await tester.tap(find.text('Explore'));
    await tester.pump();
    expect(selected, AppMainDestination.explore);
  });

  testWidgets('navigation rail reports the selected destination', (
    tester,
  ) async {
    AppMainDestination? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AppMainNavigationRail(
                selectedDestination: AppMainDestination.home,
                onDestinationSelected: (destination) => selected = destination,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.insights_outlined));
    await tester.pump();

    expect(selected, AppMainDestination.progress);

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pump();
    expect(selected, AppMainDestination.explore);
  });
  testWidgets(
    'short large-text parent rail keeps all five destinations reachable',
    (tester) async {
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AppMainDestination? selected;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Row(
              children: [
                AppMainNavigationRail(
                  selectedDestination: AppMainDestination.home,
                  onDestinationSelected: (value) => selected = value,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.scrollable, isTrue);
      expect(rail.leadingAtTop, isFalse);
      for (final destination in AppMainDestination.home.peers.reversed) {
        final label = find.text(destination.label);
        await tester.ensureVisible(label);
        await tester.pumpAndSettle();
        expect(label.hitTestable(), findsOneWidget);
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(selected, destination);
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Explore routes share the emerald dock and retain Home navigation',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final width in [320.0, 390.0, 740.0, 1024.0]) {
        tester.view.physicalSize = Size(width, 300);
        for (final entry in [('Quran', 3), ('Qibla', 3), ('Daily Duas', 3)]) {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                home: Scaffold(
                  bottomNavigationBar: ExploreQuickNavigation(title: entry.$1),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final dock = tester.widget<FloatingNotchedNavigationBar>(
            find.byType(FloatingNotchedNavigationBar),
          );
          expect(dock.selectedIndex, entry.$2);
          final ball = tester.getRect(
            find.byKey(const ValueKey('navigation-active-ball')),
          );
          final surface = tester.getRect(
            find.byKey(const ValueKey('navigation-dock')),
          );
          expect(ball.left, greaterThanOrEqualTo(surface.left));
          expect(ball.right, lessThanOrEqualTo(surface.right));
          expect(dock.destinations.map((item) => item.label), [
            'Home',
            'Plan',
            'Progress',
            'Explore',
            'Settings',
          ]);
          expect(
            tester
                .widget<PhysicalShape>(
                  find.byKey(const ValueKey('navigation-dock')),
                )
                .color,
            AppColors.primaryDark,
          );
          container
              .read(appDestinationProvider.notifier)
              .select(AppMainDestination.explore);
          await tester.tap(find.text('Home'));
          await tester.pumpAndSettle();
          expect(
            container.read(appDestinationProvider),
            AppMainDestination.home,
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
