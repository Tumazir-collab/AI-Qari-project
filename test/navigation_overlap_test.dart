import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in ['Roboto', 'Merienda', 'MaterialIcons']) {
      final file = font == 'Merienda'
          ? 'Merienda.ttf'
          : font == 'MaterialIcons'
          ? 'MaterialIcons-Regular.otf'
          : 'Roboto-Regular.ttf';
      await (FontLoader(font)..addFont(rootBundle.load('fonts/$file'))).load();
    }
  });
  tearDown(() => ExploreAudio.available.value = null);

  testWidgets('short landscape shell leaves reading height beside a rail', (
    tester,
  ) async {
    _setView(tester, const Size(740, 360));
    await tester.pumpWidget(_harness(GlobalKey(), const MainShellScreen(), 2));
    await _settle(tester);
    expect(find.byType(FloatingNotchedNavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.scrollable, isTrue);
    expect(rail.extended, isFalse);
    final viewport = tester.getRect(
      find.byKey(const PageStorageKey('parent-home')),
    );
    expect(viewport.height, greaterThan(200));
    expect(viewport.left, greaterThan(0));
    expect(viewport.right, 740);
    for (final label in ['Settings', 'Home']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, size, scale) in [
    ('user-360', const Size(360, 800), 1.0),
    ('phone', const Size(390, 844), 1.0),
    ('narrow-large', const Size(320, 700), 2.0),
  ]) {
    testWidgets('$name shell scrolls to the emerald surface with OS inset', (
      tester,
    ) async {
      _setView(tester, size);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        _harness(boundary, const MainShellScreen(), scale),
      );
      await _settle(tester);
      final scroll = find.byKey(const PageStorageKey('parent-home'));
      _expectViewportAtSurface(tester, scroll);
      await _capture(tester, boundary, '$name-nav-home');
      final progress = find.descendant(
        of: find.byKey(const ValueKey('learner-fixture-sara')),
        matching: find.text('View progress'),
      );
      await tester.ensureVisible(progress);
      await tester.pumpAndSettle();
      expect(progress.hitTestable(), findsOneWidget);
      final viewport = tester.getRect(scroll);
      expect(
        tester.getRect(progress).bottom,
        lessThanOrEqualTo(viewport.bottom),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    for (final playing in [false, true]) {
      testWidgets(
        '$name Explore content reaches the surface and its last action with player=$playing',
        (tester) async {
          _setView(tester, size);
          final boundary = GlobalKey();
          final controller = ScrollController();
          addTearDown(controller.dispose);
          if (playing) {
            ExploreAudio.available.value = _PlayerFixture();
          }
          var lastAction = false;
          await tester.pumpWidget(
            _harness(
              boundary,
              ExplorePage(
                title: 'Daily Duas',
                child: ListView(
                  key: const ValueKey('reading-viewport'),
                  controller: controller,
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (var index = 1; index <= 18; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Reading section $index\nKeep a little space for reflection.',
                          style: const TextStyle(fontSize: 18, height: 1.5),
                        ),
                      ),
                    FilledButton(
                      key: const ValueKey('last-reading-action'),
                      onPressed: () => lastAction = true,
                      child: const Text('Finish reading'),
                    ),
                  ],
                ),
              ),
              scale,
            ),
          );
          await _settle(tester);
          final scroll = find.byKey(const ValueKey('reading-viewport'));
          final viewport = tester.getRect(scroll);
          final navigation = tester.getRect(
            find.byType(FloatingNotchedNavigationBar),
          );
          final hasDock = find
              .byKey(const ValueKey('navigation-dock'))
              .evaluate()
              .isNotEmpty;
          final surface = hasDock
              ? tester.getRect(find.byKey(const ValueKey('navigation-dock')))
              : navigation;
          final ball = hasDock
              ? tester.getRect(
                  find.byKey(const ValueKey('navigation-active-ball')),
                )
              : null;
          if (playing) {
            final player = tester.getRect(find.byType(ExplorePlayerBar));
            expect(player.height, greaterThan(48));
            expect(viewport.bottom, closeTo(player.top, .01));
            expect(viewport.bottom, lessThanOrEqualTo(navigation.top));
          } else {
            _expectViewportAtSurface(tester, scroll);
          }
          if (ball != null) expect(ball.bottom, greaterThan(surface.top));
          controller.jumpTo(controller.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final last = find.byKey(const ValueKey('last-reading-action'));
          final lastBounds = tester.getRect(last);
          expect(lastBounds.top, greaterThanOrEqualTo(viewport.top));
          expect(lastBounds.bottom, lessThanOrEqualTo(viewport.bottom));
          if (playing) {
            final player = tester.getRect(find.byType(ExplorePlayerBar));
            expect(lastBounds.bottom, lessThanOrEqualTo(player.top));
          }
          await tester.tap(last);
          await tester.pump();
          expect(lastAction, isTrue);
          await _capture(
            tester,
            boundary,
            '$name-nav-${playing ? 'player' : 'content'}',
          );
          if (!playing) {
            ExploreAudio.available.value = _PlayerFixture();
            await tester.pumpAndSettle();
            expect(
              tester.getRect(scroll).bottom,
              closeTo(tester.getRect(find.byType(ExplorePlayerBar)).top, .01),
            );
            ExploreAudio.available.value = null;
            await tester.pumpAndSettle();
            _expectViewportAtSurface(tester, scroll);
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 20);
  tester.view.viewPadding = const FakeViewPadding(bottom: 20);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
}

void _expectViewportAtSurface(WidgetTester tester, Finder scroll) {
  final viewport = tester.getRect(scroll);
  final navigation = tester.getRect(find.byType(FloatingNotchedNavigationBar));
  final dockFinder = find.byKey(const ValueKey('navigation-dock'));
  final boundary = dockFinder.evaluate().isEmpty
      ? navigation.top
      : tester.getRect(dockFinder).top;
  expect(viewport.bottom, lessThanOrEqualTo(boundary + .01));
  if (tester.widget(scroll).key == const ValueKey('reading-viewport')) {
    expect(viewport.bottom, closeTo(boundary, .01));
  }
}

Widget _harness(GlobalKey boundary, Widget home, double scale) =>
    RepaintBoundary(
      key: boundary,
      child: ProviderScope(
        overrides: [
          familyDashboardProvider.overrideWith(_DashboardFixture.new),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );

class _DashboardFixture extends FamilyDashboardViewModel {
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

class _PlayerFixture extends BaseAudioHandler implements ExploreAudio {
  _PlayerFixture() {
    mediaItem.add(
      const MediaItem(id: 'fixture', title: 'Al-Faatiha · Ayah 1:1'),
    );
    playbackState.add(
      PlaybackState(processingState: AudioProcessingState.ready, playing: true),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.impeccable/review/explore-v10039')
      ..createSync(recursive: true);
    File(
      '${directory.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
