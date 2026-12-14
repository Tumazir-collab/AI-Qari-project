import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/shared/widgets/layout/courtyard_home_header.dart';
import 'package:ai_qari_project/shared/widgets/layout/courtyard_mascot_scene.dart';
import 'package:ai_qari_project/shared/widgets/misc/qari_mascot.dart';
import 'package:ai_qari_project/shared/widgets/navigation/app_main_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    for (final (family, file) in [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('Merienda', 'Merienda.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('fonts/$file'))).load();
    }
  });

  for (final (name, size, scale) in [
    ('phone', const Size(390, 844), 1.0),
    ('narrow', const Size(320, 700), 1.0),
    ('tablet', const Size(1024, 1366), 1.0),
    ('large-text', const Size(320, 700), 2.0),
    ('landscape', const Size(740, 360), 1.0),
  ]) {
    testWidgets('$name Home keeps the greeting readable and deck reachable', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: ProviderScope(
            overrides: [
              familyDashboardProvider.overrideWith(_HomeDashboard.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              debugShowCheckedModeBanner: false,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: const MainShellScreen(),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      final hero = find.byKey(const ValueKey('parent-home-hero'));
      final greeting = find.text('Assalamu alaikum,\nFatima');
      final subtitle = find.text('A little practice. A brighter learning day.');
      expect(greeting, findsOneWidget);
      for (final text in [greeting, subtitle]) {
        final bounds = tester.getRect(text);
        final heroBounds = tester.getRect(hero);
        expect(bounds.left, greaterThanOrEqualTo(heroBounds.left));
        expect(bounds.right, lessThanOrEqualTo(heroBounds.right));
        expect(bounds.bottom, lessThanOrEqualTo(heroBounds.bottom - 32));
      }
      expect(
        find.byType(QariMascot),
        scale > 1.2 || size.width < 360 || size.height < 500
            ? findsNothing
            : findsOneWidget,
      );
      expect(
        find.descendant(of: hero, matching: find.byType(CourtyardBrand)),
        findsOneWidget,
      );
      if (name == 'phone') {
        final sceneBounds = tester.getRect(find.byType(CourtyardMascotScene));
        final brandBounds = tester.getRect(
          find.descendant(of: hero, matching: find.byType(CourtyardBrand)),
        );
        expect(sceneBounds.width, greaterThanOrEqualTo(size.width * .5));
        expect(sceneBounds.top, lessThanOrEqualTo(brandBounds.bottom + 12));
        expect(
          tester.getRect(hero).bottom - sceneBounds.bottom,
          lessThanOrEqualTo(24),
        );
      }
      expect(
        find.byType(FloatingNotchedNavigationBar),
        size.width >= 600 ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, boundary, name);

      final next = find.byTooltip('Next learner');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Amina · 2 / 2'), findsOneWidget);
      final progress = find.descendant(
        of: find.byKey(const ValueKey('learner-fixture-amina')),
        matching: find.text('View progress'),
      );
      await tester.ensureVisible(progress);
      await tester.pumpAndSettle();
      expect(progress.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('missing and long names keep the hero readable', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final name in [null, 'AbdurrahmanAbdurrahmanAbdurrahman']) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: CourtyardHomeHeader(parentName: name),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Assalamu alaikum'), findsOneWidget);
      expect(
        find.byType(QariMascot),
        name == null ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('blank name and large-text setup keep the action usable', (
    tester,
  ) async {
    var added = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 320,
                child: CourtyardHomeHeader(
                  parentName: '   ',
                  actionLabel: 'Set up a learner',
                  onAction: () => added = true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Assalamu alaikum'), findsOneWidget);
    expect(find.byType(QariMascot), findsNothing);
    final action = find.text('Set up a learner');
    await tester.ensureVisible(action);
    await tester.tap(action);
    expect(added, isTrue);
    expect(tester.takeException(), isNull);
  });
}

class _HomeDashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('fixture-parent'),
    parentName: 'Fatima',
    children: [
      for (final (id, name) in [
        ('fixture-sara', 'Sara Mehmood'),
        ('fixture-amina', 'Amina'),
      ])
        ChildProfile(
          id: id,
          parentId: 'fixture-parent',
          displayName: name,
          learningPace: LearningPace.standard,
          currentTakhti: 10,
          masteryThreshold: 80,
          isActive: true,
        ),
    ],
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_HOME_HERO'] != '1') return;
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/images/qari-mint-mark.webp'),
      key.currentContext!,
    ),
  );
  await tester.pump();
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.impeccable/review/parent-home-hero')
      ..createSync(recursive: true);
    File(
      '${directory.path}/widget-$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
