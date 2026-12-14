import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_model.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_qari_project/features/explore/games/runner_rewards.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Flutter tests lack the native stream. Exercise silent fallback on init failure.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('xyz.luan/audioplayers.global/events'),
          (_) async => null,
        );
  });
  setUpAll(() async {
    final roboto = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
      roboto.addFont(rootBundle.load('fonts/Roboto-$weight.ttf'));
    }
    await roboto.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  RunnerGameModel playing() => RunnerGameModel(seed: 42)..start();
  RunnerGameModel emptyCourse() => playing()..obstacles.clear();

  test('seeded spatial course gives every jump and duck room to recover', () {
    final game = playing();
    final other = playing();
    expect(game.obstacles.length, greaterThan(14));
    expect(
      game.obstacles.map((e) => (e.x, e.kind)),
      other.obstacles.map((e) => (e.x, e.kind)),
    );
    expect(
      game.obstacles.map((e) => e.kind).toSet(),
      RunnerObstacleKind.values.toSet(),
    );
    for (var i = 1; i < game.obstacles.length; i++) {
      expect(game.obstacles[i].x - game.obstacles[i - 1].x, greaterThan(150));
    }
    expect(game.obstacles.last.x, lessThan(RunnerGameModel.gateX - 420));
  });

  test('the complete seeded course is passable with jump and duck alone', () {
    final game = playing();
    final acted = <RunnerObstacle>{};
    while (game.active) {
      for (final obstacle in game.obstacles) {
        final ahead = obstacle.x - game.worldX;
        if (ahead > 0 && ahead <= 25 && acted.add(obstacle)) {
          if (obstacle.kind == RunnerObstacleKind.banner) {
            game.duck();
          } else {
            game.jump();
          }
        }
      }
      game.advance(1 / 120);
    }
    expect(game.phase, RunnerPhase.won);
    expect(game.chances, 3);
  });
  test(
    'winning requires travelling through the gate, after a visible approach',
    () {
      final game = emptyCourse();
      game.advance(50);
      expect(game.phase, RunnerPhase.running);
      expect(game.worldX, lessThan(RunnerGameModel.gateX - 210));
      while (game.phase == RunnerPhase.running) {
        game.advance(.04);
      }
      expect(game.phase, RunnerPhase.arriving);
      expect(game.worldX, lessThan(RunnerGameModel.gateX));
      while (game.worldX < RunnerGameModel.gateX - 2) {
        game.advance(.02);
      }
      expect(game.phase, RunnerPhase.arriving);
      expect(game.entryProgress, 0);
      while (game.phase == RunnerPhase.arriving) {
        game.advance(.02);
      }
      expect(game.phase, RunnerPhase.won);
      expect(game.worldX, greaterThanOrEqualTo(RunnerGameModel.gateX + 28));
      expect(game.elapsed, inInclusiveRange(50, 65));
      expect(game.progress, 1);
      expect(game.entryProgress, 1);
    },
  );

  test(
    'timely jump clears ground barriers and fictional imp; landing restores height',
    () {
      for (final kind in [RunnerObstacleKind.barrier, RunnerObstacleKind.imp]) {
        // At 60u/s the tested input window exceeds 300 ms.
        for (final ahead in [19.0, 24.0, 29.0, 34.0, 38.0]) {
          final game = emptyCourse()..jump();
          game.obstacles.add(RunnerObstacle(x: ahead, kind: kind));
          game.advance(1.4);
          expect(game.chances, 3, reason: '$kind at $ahead units ahead');
          expect(game.jumping, isFalse);
          expect(game.jumpHeight, 0);
        }
      }
      final late = emptyCourse();
      late.obstacles.add(
        RunnerObstacle(x: 10, kind: RunnerObstacleKind.barrier),
      );
      late.advance(.02);
      expect(
        late.chances,
        2,
        reason: 'Standing does not clear a ground obstacle',
      );
    },
  );

  test('duck fits below banners, jumping and standing do not', () {
    for (final action in ['duck', 'standing', 'jump']) {
      final game = emptyCourse();
      game.obstacles.add(
        RunnerObstacle(x: 25, kind: RunnerObstacleKind.banner),
      );
      if (action == 'duck') game.duck();
      if (action == 'jump') game.jump();
      game.advance(1.5);
      expect(game.chances, action == 'duck' ? 3 : 2);
    }
    final game = emptyCourse()..duck();
    game.advance(1.51);
    expect(game.ducking, isFalse);
    game.setDuckHeld(true);
    game.advance(2);
    expect(game.ducking, isTrue);
    game.setDuckHeld(false);
    expect(game.ducking, isFalse);
  });

  test(
    'pausing held duck preserves clearance on resume without stuck input',
    () {
      final game = emptyCourse();
      game.obstacles.add(
        RunnerObstacle(x: 25, kind: RunnerObstacleKind.banner),
      );
      game.setDuckHeld(true);
      game.advance(.4);
      game.pause();
      final x = game.worldX;
      game.advance(20);
      game.setDuckHeld(false);
      expect(game.phase, RunnerPhase.paused);
      expect(game.worldX, x);
      expect(game.ducking, isTrue);
      game.resume();
      game.advance(1.1);
      expect(game.phase, RunnerPhase.running);
      expect(game.chances, 3);
      expect(game.ducking, isTrue);
      game.advance(.5);
      expect(game.ducking, isFalse);
    },
  );

  test('jump is buffered near landing and cannot double jump', () {
    final game = emptyCourse()..jump();
    game.advance(.6);
    final height = game.jumpHeight;
    game.jump();
    game.advance(.1);
    expect(game.jumpHeight, lessThan(height + 4));
    game.advance(.6);
    game.jump();
    game.advance(.12);
    expect(
      game.jumping,
      isTrue,
      reason: 'A press just before landing starts the next jump',
    );
    game.advance(1.5);
    expect(game.jumping, isFalse);
  });

  test(
    'one obstacle charges once, grace consumes overlapping contacts fairly',
    () {
      final game = emptyCourse();
      final barrier = RunnerObstacle(x: 12, kind: RunnerObstacleKind.barrier);
      final nearby = RunnerObstacle(x: 20, kind: RunnerObstacleKind.imp);
      game.obstacles.addAll([barrier, nearby]);
      game.advance(1.2);
      expect(game.chances, 2);
      expect(barrier.hit, isTrue);
      expect(nearby.hit, isTrue);
      game.advance(1);
      expect(game.chances, 2);
    },
  );

  test('three separate collisions lose; long frames cannot tunnel through', () {
    final game = emptyCourse();
    for (var i = 0; i < 3; i++) {
      game.obstacles.add(
        RunnerObstacle(x: game.worldX + 45, kind: RunnerObstacleKind.barrier),
      );
      game.advance(1.5);
    }
    expect(game.phase, RunnerPhase.lost);
    expect(game.chances, 0);
    final x = game.worldX;
    game.advance(30);
    expect(game.worldX, x);
  });

  test(
    'fixed physics keeps travel, jumps and collision outcomes frame invariant',
    () {
      final fast = playing()..jump();
      final slow = playing()..jump();
      for (var i = 0; i < 180; i++) {
        fast.advance(1 / 60);
      }
      for (var i = 0; i < 30; i++) {
        slow.advance(.1);
      }
      expect(slow.worldX, closeTo(fast.worldX, .000001));
      expect(slow.jumpHeight, closeTo(fast.jumpHeight, .000001));
      expect(slow.chances, fast.chances);
      final stopped = slow.worldX;
      for (final delta in [double.nan, double.infinity, -1.0, 0.0]) {
        slow.advance(delta);
      }
      expect(slow.worldX, stopped);
    },
  );

  test('pausing freezes the entire world and restores the approach phase', () {
    final game = emptyCourse()
      ..jump()
      ..advance(.2)
      ..pause();
    final x = game.worldX, height = game.jumpHeight, elapsed = game.elapsed;
    game.advance(100);
    game.jump();
    game.duck();
    expect(game.worldX, x);
    expect(game.jumpHeight, height);
    expect(game.elapsed, elapsed);
    game.resume();
    game.advance(.1);
    expect(game.worldX, greaterThan(x));
    game.worldX = RunnerGameModel.gateX - 100;
    game.advance(.02);
    game.pause();
    game.resume();
    expect(game.phase, RunnerPhase.arriving);
    game.restart();
    expect(game.phase, RunnerPhase.running);
    expect(game.worldX, 0);
    expect(game.elapsed, 0);
    expect(game.chances, 3);
    expect(game.obstacles.first.x, 230);
  });

  test('both routes are clearable across all five levels and 12 seeds', () {
    for (final stage in DashStage.values) {
      for (var seed = 0; seed < 12; seed++) {
        for (final high in [false, true]) {
          final game = RunnerGameModel(seed: seed, stage: stage)..start();
          final acted = <RunnerObstacle>{};
          final roofs = <double>{};
          var magnets = 0, boosts = 0;
          while (game.active && game.elapsed < 65) {
            for (final obstacle in game.obstacles) {
              final ahead = obstacle.x - game.worldX;
              if (ahead > 0 && ahead <= 28 && acted.add(obstacle)) {
                if (obstacle.kind == RunnerObstacleKind.banner) {
                  game.duck();
                } else {
                  game.jump();
                }
              }
            }
            if (high) {
              for (final x in RunnerCourse.bridges) {
                if (game.worldX >= x - 36 && roofs.add(x)) game.jump();
              }
            }
            final magnet = game.magnet, boost = game.boost;
            game.advance(1 / 60);
            if (game.magnet > magnet) magnets++;
            if (game.boost > boost) boosts++;
          }
          final context = '$stage / $seed / high=$high';
          expect(game.phase, RunnerPhase.won, reason: context);
          expect(game.obstacles.where((o) => o.hit), isEmpty, reason: context);
          expect(
            game.stars,
            greaterThanOrEqualTo(RunnerGameModel.dailyGoal),
            reason: context,
          );
          expect((boosts, magnets), high ? (2, 0) : (0, 2), reason: context);
          expect(game.points, game.score + 150);
        }
      }
    }
  });

  test('a shield absorbs exactly one hit and retry resets the same route', () {
    final game = playing();
    final route = game.obstacles
        .map((obstacle) => (obstacle.x, obstacle.kind))
        .toList();
    game.course.pickups
      ..clear()
      ..add(Pickup(10, 20, PickupKind.shield));
    game.advance(.1);
    expect(game.shield, isTrue);
    game.advance(4);
    expect(game.shield, isFalse);
    expect(game.chances, 3);
    game.advance(3);
    expect(game.chances, 2);
    game.restart();
    expect(game.obstacles.map((o) => (o.x, o.kind)), route);
    expect(game.obstacles.any((o) => o.hit), isFalse);
    expect(
      (game.stars, game.points, game.chances, game.shield),
      (0, 0, 3, false),
    );
  });

  test('magnet pulls high stars, combos expire, timers pause and reset', () {
    final game = emptyCourse();
    game.course.pickups
      ..clear()
      ..add(Pickup(5, 20, PickupKind.magnet))
      ..add(Pickup(7, 20, PickupKind.boost))
      ..addAll([for (var i = 0; i < 6; i++) Pickup(40.0 + i * 2, 126)]);
    game.advance(.1);
    expect((game.stars, game.combo, game.points), (6, 2, 140));
    expect(game.speed, greaterThan(72));
    final timers = (game.magnet, game.boost);
    game
      ..pause()
      ..advance(10);
    expect((game.magnet, game.boost), timers);
    game
      ..resume()
      ..advance(2.7);
    expect(game.combo, 1);
    game.advance(2.5);
    expect((game.magnet, game.boost), (0, 0));
    game.restart();
    expect(game.firstPickup, 0);
    expect(game.course.pickups.every((p) => !p.taken), isTrue);
  });

  test(
    'scores, unlocks, daily wins and preferences are local to a player',
    () async {
      final records = DashRecords('one');
      await records.load();
      final daily = RunnerGameModel.challenge(DateTime(2026, 12, 12))
        ..stars = RunnerGameModel.dailyGoal
        ..phase = RunnerPhase.won;
      records.record(daily);
      expect(records.unlocked, 0);
      daily
        ..phase = RunnerPhase.lost
        ..stars = 0;
      records.record(daily);
      final campaign = playing()
        ..score = 270
        ..phase = RunnerPhase.lost;
      records.record(campaign);
      expect(records.unlocked, 0);
      campaign
        ..phase = RunnerPhase.won
        ..score = 10;
      records
        ..record(campaign)
        ..toggleSound()
        ..toggleHaptics();
      final loaded = DashRecords('one');
      await loaded.load();
      expect(
        (loaded.unlocked, loaded.best(campaign), loaded.sound, loaded.haptics),
        (1, 270, false, false),
      );
      final later = RunnerGameModel.challenge(DateTime(2026, 12, 12, 23));
      expect(later.seed, daily.seed);
      expect(loaded.completed(later.seed), isTrue);
      expect(loaded.best(later), 150);
      final tomorrow = RunnerGameModel.challenge(DateTime(2026, 12, 13));
      expect(loaded.completed(tomorrow.seed), isFalse);
      expect(loaded.best(tomorrow), 0);
      final other = DashRecords('two');
      await other.load();
      expect(
        (other.unlocked, other.best(campaign), other.sound, other.haptics),
        (0, 0, true, true),
      );
    },
  );

  Future<void> mount(
    WidgetTester tester, {
    double scale = 1,
    bool reduced = false,
    GlobalKey? captureKey,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: RepaintBoundary(key: captureKey, child: const RunnerGameScreen()),
      ),
    );
    if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
      await tester.pump();
    }
  }

  for (final stage in DashStage.values) {
    testWidgets('choose ${stage.title}, swipe onto the roof and duck', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'dash/v1/guest/open': 4});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await mount(tester, captureKey: key);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(stage.title));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start run'));
      await tester.pump();
      final game = _model(tester);
      expect(game.stage, stage);
      final course = find.byKey(const ValueKey('runner-course'));
      game.worldX = 774;
      await tester.drag(course, const Offset(0, -90));
      await tester.pump(const Duration(milliseconds: 650));
      expect(game.jumping, isTrue);
      await _capture(tester, key, 'stage-${stage.index}');
      await tester.pump(const Duration(milliseconds: 550));
      expect(game.onRoof, isTrue);
      expect(find.text('Roof ×2'), findsOneWidget);
      await tester.drag(course, const Offset(0, 90));
      await tester.pump();
      expect(game.ducking, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'a win opens the next stage and restores it with saved settings',
    (tester) async {
      await mount(tester, reduced: true);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mute game sounds'));
      await tester.tap(find.byTooltip('Disable vibration'));
      await tester.pump();
      await tester.tap(find.text('Start run'));
      await tester.pump();
      final game = _model(tester);
      game.worldX = RunnerGameModel.gateX - 5;
      await tester.pump(const Duration(seconds: 1));
      expect(game.phase, RunnerPhase.won);
      expect(find.text('Spice Bazaar unlocked'), findsOneWidget);
      await tester.ensureVisible(find.text('Next level'));
      await tester.tap(find.text('Next level'));
      await tester.pumpAndSettle();
      expect(_model(tester).stage, DashStage.bazaar);
      await tester.pumpWidget(const SizedBox());
      await mount(tester);
      await tester.pumpAndSettle();
      expect(_model(tester).stage, DashStage.bazaar);
      expect(find.byTooltip('Enable game sounds'), findsOneWidget);
      expect(find.byTooltip('Enable vibration'), findsOneWidget);
    },
  );

  testWidgets(
    'large-text daily score and powers keep both controls reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, scale: 2, reduced: true);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daily challenge'));
      await tester.tap(find.text('Daily challenge'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start run'));
      await tester.pump();
      _model(tester)
        ..stars = 100
        ..score = 4900
        ..streak = 21
        ..magnet = 5
        ..shield = true;
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('4900 pts'), findsOneWidget);
      for (final label in ['Jump', 'Duck']) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('locked levels stay locked when trying the daily challenge', (
    tester,
  ) async {
    await mount(tester);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(4));
    await tester.ensureVisible(find.text('Daily challenge'));
    await tester.tap(find.text('Daily challenge'));
    await tester.pumpAndSettle();
    expect(_model(tester).daily, isTrue);
    await tester.ensureVisible(find.text('Choose level'));
    await tester.tap(find.text('Choose level'));
    await tester.pumpAndSettle();
    expect(_model(tester).daily, isFalse);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(4));
  });

  testWidgets(
    'losing a heart updates the status without rebuilding the course',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('Start run'));
      await tester.pump();
      final course = find.byKey(const ValueKey('runner-course'));
      final field = tester.widget<CustomPaint>(course);
      expect(find.bySemanticsLabel('3 chances left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(_model(tester).chances, 2);
      expect(find.bySemanticsLabel('2 chances left'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(tester.widget<CustomPaint>(course), same(field));
    },
  );

  for (final layout in <(Size, double)>[
    (const Size(320, 640), 1),
    (const Size(320, 640), 2),
    (const Size(390, 844), 1),
    (const Size(1024, 600), 1),
    (const Size(740, 360), 2),
  ]) {
    testWidgets('side scroller fits ${layout.$1} at ${layout.$2}x text', (
      tester,
    ) async {
      tester.view.physicalSize = layout.$1;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      final name = 'runner-${layout.$1.width.toInt()}-${layout.$2.toInt()}x';
      await mount(tester, scale: layout.$2, captureKey: key);
      expect(find.text('Start run'), findsOneWidget);
      expect(find.text('Jump'), findsOneWidget);
      expect(find.text('Duck'), findsOneWidget);
      expect(find.text('Left'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, key, '$name-ready');
      expect(find.text('Start run').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Start run'));
      await tester.pump();
      final game = _model(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(find.byTooltip('Pause run'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final label in ['Jump', 'Duck']) {
        final rect = tester.getRect(find.text(label));
        expect(rect.bottom, lessThanOrEqualTo(layout.$1.height));
        expect(rect.top, greaterThanOrEqualTo(0));
      }
      expect(
        tester.getSize(find.byKey(const ValueKey('runner-course'))).height,
        greaterThan(200),
      );
      await _capture(tester, key, '$name-running');
      await tester.tap(find.text('Jump'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(game.jumping, isTrue);
      await _capture(tester, key, '$name-jump');
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.tap(find.text('Duck'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.ducking, isTrue);
      await _capture(tester, key, '$name-duck');
      await tester.tap(find.byTooltip('Pause run'));
      await tester.pump();
      await _capture(tester, key, '$name-paused');
      await tester.ensureVisible(find.text('Resume'));
      await tester.tap(find.text('Resume'));
      await tester.pump();
      game.obstacles.clear();
      game.worldX = RunnerGameModel.gateX - 100;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.phase, RunnerPhase.arriving);
      await _capture(tester, key, '$name-arrival');
      game.worldX = RunnerGameModel.gateX + 10;
      await tester.pump(const Duration(milliseconds: 20));
      await _capture(tester, key, '$name-entry');
      await tester.pump(const Duration(seconds: 1));
      expect(game.phase, RunnerPhase.won);
      expect(find.text('You reached the masjid!'), findsOneWidget);
      await _capture(tester, key, '$name-won');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  testWidgets('leaving before Start eagerly disposes the unused ticker', (
    tester,
  ) async {
    await mount(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('keyboard duck release and lifecycle pause do not retain input', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = _model(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    expect(game.ducking, isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    expect(game.ducking, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Take a breather'), findsOneWidget);
    final x = game.worldX;
    await tester.pump(const Duration(seconds: 10));
    expect(game.worldX, x);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(game.ducking, isTrue);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(game.ducking, isFalse);
    expect(game.worldX, greaterThan(x));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(game.phase, RunnerPhase.paused);
    final pausedX = game.worldX;
    await tester.pump(const Duration(seconds: 1));
    expect(game.worldX, pausedX);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('covering the route pauses; Back disposes the active ticker', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: const Scaffold(body: Text('Games')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const RunnerGameScreen()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = _model(tester);
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Another tool')),
      ),
    );
    await tester.pumpAndSettle();
    final x = game.worldX;
    await tester.pump(const Duration(seconds: 10));
    expect(game.worldX, x);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Take a breather'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Games'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}

RunnerGameModel _model(WidgetTester tester) =>
    (tester
                    .widget<CustomPaint>(
                      find.byKey(const ValueKey('runner-course')),
                    )
                    .painter
                as dynamic)
            .game
        as RunnerGameModel;

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory(
      Platform.environment['QARI_CAPTURE_DIR'] ??
          '.impeccable/review/explore-v10045',
    )..createSync(recursive: true);
    File(
      '${directory.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
