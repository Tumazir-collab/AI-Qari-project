import 'dart:math' as math;

import 'runner_course.dart';
export 'runner_course.dart';

enum RunnerPhase { ready, running, arriving, paused, won, lost }

/// Heights are in world units above the street.
class RunnerGameModel {
  RunnerGameModel({
    this.seed = 17,
    this.stage = DashStage.village,
    this.daily = false,
  }) : course = RunnerCourse(seed, stage);

  static int dayKey(DateTime local) =>
      local.year * 10000 + local.month * 100 + local.day;
  static RunnerGameModel challenge(DateTime local) {
    final day = dayKey(local);
    return RunnerGameModel(
      seed: day,
      daily: true,
      stage: DashStage.values[day % DashStage.values.length],
    );
  }

  static const dailyGoal = 32;
  static const gateX = 3500.0;
  static const playerWidth = 24.0;
  static const standingHeight = 57.0;
  static const duckHeight = 28.0;
  static const _stepTime = 1 / 120;
  final int seed;
  final DashStage stage;
  final bool daily;
  RunnerCourse course;
  List<RunnerObstacle> get obstacles => course.obstacles;
  int stars = 0, score = 0, streak = 0;
  int _first = 0;
  int get firstPickup => _first;
  bool shield = false;
  double magnet = 0, boost = 0;
  double? _bridgeEnd;
  bool get onRoof => _bridgeEnd != null;
  double landedAt = -1, collectedAt = -1, hurtAt = -1;
  Pickup? lastPickup;
  int get combo => math.min(4, 1 + math.max(0, streak - 1) ~/ 5);
  bool get dailyComplete =>
      daily && phase == RunnerPhase.won && stars >= dailyGoal;
  int get points => score + (phase == RunnerPhase.won ? chances * 50 : 0);
  RunnerPhase phase = RunnerPhase.ready;
  RunnerPhase _beforePause = RunnerPhase.running;
  int chances = 3;
  double elapsed = 0;
  double worldX = 0;
  double jumpHeight = 0;
  double _velocityY = 0;
  double _duckTime = 0;
  bool _duckHeld = false;
  double _jumpBuffer = 0;
  double _grace = 0;
  double _remaining = 0;

  bool get active =>
      phase == RunnerPhase.running || phase == RunnerPhase.arriving;
  bool get jumping => !onRoof && (jumpHeight > .001 || _velocityY > 0);
  bool get descending => _velocityY < 0;
  bool get ducking => !jumping && (_duckHeld || _duckTime > 0);
  bool get recovering => _grace > 0;
  double get progress => (worldX / gateX).clamp(0, 1);
  double get speed => phase == RunnerPhase.arriving
      ? 46
      : 60 + 10 * progress + stage.index * 2.5 + (boost > 0 ? 12 : 0);
  double get entryProgress => ((worldX - gateX) / 28).clamp(0, 1);

  void _collect() {
    final items = course.pickups;
    while (_first < items.length &&
        (items[_first].taken || items[_first].x < worldX - 17)) {
      _first++;
    }
    for (var i = _first; i < items.length; i++) {
      final item = items[i];
      final dx = item.x - worldX;
      if (dx > 58) break;
      if (item.taken) continue;
      final pull = magnet > 0 && item.kind == PickupKind.star;
      final height = ducking ? duckHeight : standingHeight;
      if (!pull &&
          (dx > 17 ||
              item.y < jumpHeight - 11 ||
              item.y > jumpHeight + height + 11)) {
        continue;
      }
      item.taken = true;
      lastPickup = item;
      collectedAt = elapsed;
      switch (item.kind) {
        case PickupKind.star:
          stars++;
          streak++;
          score += (onRoof || boost > 0 ? 20 : 10) * combo;
        case PickupKind.shield:
          shield = true;
        case PickupKind.magnet:
          magnet = 5;
        case PickupKind.boost:
          boost = 4;
      }
    }
  }

  void start() {
    if (phase == RunnerPhase.ready) phase = RunnerPhase.running;
  }

  void pause() {
    if (!active) return;
    _beforePause = phase;
    phase = RunnerPhase.paused;
    if (_duckHeld) _duckTime = 1.5;
    _duckHeld = false;
  }

  void resume() {
    if (phase == RunnerPhase.paused) phase = _beforePause;
  }

  void restart() {
    course = RunnerCourse(seed, stage);
    stars = score = streak = _first = 0;
    shield = false;
    magnet = boost = 0;
    landedAt = collectedAt = hurtAt = -1;
    _bridgeEnd = null;
    lastPickup = null;
    chances = 3;
    elapsed = worldX = jumpHeight = _velocityY = _duckTime = _jumpBuffer =
        _grace = _remaining = 0;
    _duckHeld = false;
    phase = RunnerPhase.running;
  }

  void jump() {
    if (phase != RunnerPhase.running) return;
    _duckTime = 0;
    _duckHeld = false;
    _jumpBuffer = .12;
    if (!jumping) _takeOff();
  }

  void _takeOff() {
    _velocityY = onRoof ? 185 : 310;
    _bridgeEnd = null;
    _jumpBuffer = 0;
  }

  void duck() {
    if (phase == RunnerPhase.running) _duckTime = 1.5;
  }

  void setDuckHeld(bool held) {
    _duckHeld = held && phase == RunnerPhase.running;
  }

  void advance(double seconds) {
    if (!active || !seconds.isFinite || seconds <= 0) return;
    _remaining += seconds;
    // Fixed steps make seeded collisions independent of frame rate.
    while (_remaining + .000000001 >= _stepTime && active) {
      _remaining -= _stepTime;
      _step();
    }
  }

  void _step() {
    elapsed += _stepTime;
    worldX += speed * _stepTime;
    _duckTime = math.max(0, _duckTime - _stepTime);
    _jumpBuffer = math.max(0, _jumpBuffer - _stepTime);
    _grace = math.max(0, _grace - _stepTime);
    magnet = math.max(0, magnet - _stepTime);
    boost = math.max(0, boost - _stepTime);
    if (elapsed - collectedAt > 2.6) streak = 0;
    if (onRoof && worldX > _bridgeEnd!) _bridgeEnd = null;
    if (jumping) {
      final previous = jumpHeight;
      jumpHeight += _velocityY * _stepTime - 225 * _stepTime * _stepTime;
      _velocityY -= 450 * _stepTime;
      // One-way platforms catch a descending jump, never a runner below.
      if (previous >= RunnerCourse.bridgeHeight &&
          jumpHeight <= RunnerCourse.bridgeHeight) {
        for (final start in RunnerCourse.bridges) {
          if (worldX >= start && worldX < start + RunnerCourse.bridgeWidth) {
            _bridgeEnd = start + RunnerCourse.bridgeWidth;
            break;
          }
        }
      }
      if (jumpHeight <= 0 || onRoof) {
        landedAt = elapsed;
        jumpHeight = onRoof ? RunnerCourse.bridgeHeight : 0;
        _velocityY = 0;
        if (_jumpBuffer > 0) _takeOff();
      }
    }
    _collect();
    for (final obstacle in obstacles) {
      if (obstacle.hit ||
          worldX + playerWidth / 2 <= obstacle.x ||
          worldX - playerWidth / 2 >= obstacle.x + obstacle.width) {
        continue;
      }
      final top = jumpHeight + (ducking ? duckHeight : standingHeight);
      final bottom = obstacle.bottomAt(elapsed);
      if (jumpHeight < bottom + obstacle.height && top > bottom) {
        // Count each contact once, including contacts during grace.
        obstacle.hit = true;
        if (_grace == 0) {
          if (shield) {
            shield = false;
          } else {
            chances--;
            streak = 0;
          }
          hurtAt = elapsed;
          _grace = 1.1;
          if (chances == 0) {
            phase = RunnerPhase.lost;
            return;
          }
        }
      }
    }
    if (worldX >= gateX - 210 && phase == RunnerPhase.running) {
      phase = RunnerPhase.arriving;
      _duckHeld = false;
      _duckTime = 0;
    }
    if (worldX >= gateX + 28) phase = RunnerPhase.won;
  }
}
