import 'dart:async';
import 'dart:ui' show FrameTiming, FramePhase;
import 'package:flutter/material.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_model.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_screen.dart';

/// Offline preview. Pass --dart-define=DASH_BENCH=true for the timed run.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const RunnerGameScreen(
        playerId: bool.fromEnvironment('DASH_BENCH') ? 'benchmark' : 'play',
        initialSeed: bool.fromEnvironment('DASH_BENCH') ? 17 : null,
      ),
    ),
  );
  if (!const bool.fromEnvironment('DASH_BENCH')) return;
  await Future<void>.delayed(const Duration(seconds: 3));
  late RunnerGameModel game;
  VoidCallback? start;
  void visit(Element element) {
    final w = element.widget;
    if (w is CustomPaint && w.key == const ValueKey('runner-course')) {
      game = (w.painter as dynamic).game as RunnerGameModel;
    }
    if (w is FilledButton &&
        w.child is Text &&
        (w.child as Text).data == 'Start run') {
      start = w.onPressed;
    }
    element.visitChildren(visit);
  }

  binding.rootElement!.visitChildren(visit);
  final frames = <FrameTiming>[];
  final acted = <RunnerObstacle>{};
  final clock = Stopwatch()..start();
  start!();
  debugPrint('DASH_START');
  binding.addTimingsCallback(frames.addAll);
  while (game.active && clock.elapsedMilliseconds < 19000) {
    await binding.endOfFrame;
    for (final obstacle in game.obstacles) {
      final ahead = obstacle.x - game.worldX;
      if (ahead > 0 && ahead <= 29 && acted.add(obstacle)) {
        if (obstacle.kind == RunnerObstacleKind.banner) {
          game.duck();
        } else {
          game.jump();
        }
      }
    }
  }
  binding.removeTimingsCallback(frames.addAll);
  clock.stop();
  final sample = frames.skip(60).toList();
  String stats(Duration Function(FrameTiming) field) {
    final us = sample.map((frame) => field(frame).inMicroseconds).toList()
      ..sort();
    return '${us[us.length ~/ 2]}/${us[(us.length * .95).ceil() - 1]}';
  }

  final span =
      sample.last.timestampInMicroseconds(FramePhase.vsyncStart) -
      sample.first.timestampInMicroseconds(FramePhase.vsyncStart);
  final fps = (sample.length - 1) * 1e6 / span;
  debugPrint(
    'DASH_RESULT wall_ms=${clock.elapsedMilliseconds} n=${sample.length} fps=${fps.toStringAsFixed(1)} ui_us=${stats((f) => f.buildDuration)} raster_us=${stats((f) => f.rasterDuration)} hearts=${game.chances} world=${game.worldX.toInt()}',
  );
}
