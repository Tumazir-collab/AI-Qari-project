import 'dart:math' as math;

enum DashStage {
  village('Sunrise Village'),
  bazaar('Spice Bazaar'),
  garden('Jasmine Gardens'),
  moon('Moonlit Courtyard'),
  masjid('The Golden Gate');

  const DashStage(this.title);
  final String title;
}

enum RunnerObstacleKind { barrier, imp, banner }

enum PickupKind { star, shield, magnet, boost }

class RunnerObstacle {
  RunnerObstacle({required this.x, required this.kind, this.bobs = false});

  final double x;
  final RunnerObstacleKind kind;
  final bool bobs;
  bool hit = false;
  double get width => kind == RunnerObstacleKind.banner ? 48 : 26;
  double get bottom => kind == RunnerObstacleKind.banner ? 36 : 0;
  double bottomAt(double time) =>
      bobs ? 4 + 4 * math.sin(time * 4 + x) : bottom;
  double get height => switch (kind) {
    RunnerObstacleKind.barrier => 24,
    RunnerObstacleKind.imp => 29,
    RunnerObstacleKind.banner => 38,
  };
}

class Pickup {
  Pickup(this.x, this.y, [this.kind = PickupKind.star]);
  final double x, y;
  final PickupKind kind;
  bool taken = false;
}

class RunnerCourse {
  RunnerCourse(int seed, DashStage stage) {
    final random = math.Random(seed);
    final difficulty = stage.index;
    void trail(double from, int count, double y, [double step = 24]) {
      for (var i = 0; i < count; i++) {
        pickups.add(Pickup(from + step * i, y));
      }
    }

    trail(80, 4, 27);
    // Each stretch leaves space for the next landing, even at boost speed.
    for (final (start, end) in [
      (230.0, 705.0),
      (1160.0, 1955.0),
      (2420.0, 3070.0),
    ]) {
      for (
        double x = start;
        x <= end;
        x += 151 - difficulty * 5 + random.nextDouble() * 7
      ) {
        final i = obstacles.length;
        final kind = i == 0
            ? RunnerObstacleKind.barrier
            : i == 1
            ? RunnerObstacleKind.imp
            : i == 2
            ? RunnerObstacleKind.banner
            : RunnerObstacleKind.values[random.nextInt(3)];
        obstacles.add(
          RunnerObstacle(
            x: x,
            kind: kind,
            bobs: kind == RunnerObstacleKind.imp,
          ),
        );
        if (kind == RunnerObstacleKind.banner) {
          trail(x - 8, 4, 15, 22);
        } else {
          // A line of stars shows the jump arc and where to land.
          for (var j = -2; j <= 2; j++) {
            pickups.add(
              Pickup(
                x + 15 + j * 22,
                126.0 - j * j * 19,
                i == 0 && j == 0 ? PickupKind.shield : PickupKind.star,
              ),
            );
          }
        }
      }
    }

    for (final x in bridges) {
      trail(x - 46, 2, 25);
      trail(x + 9, 10, bridgeHeight + 28, 20);
      trail(x + 62, 5, 25, 32);
      pickups.add(Pickup(x + 20, 25, PickupKind.magnet));
      pickups.add(Pickup(x + 226, bridgeHeight + 28, PickupKind.boost));
    }
    // Last pickups stay reachable before the automatic gate approach.
    trail(3170, 5, 24);
    pickups.sort((a, b) => a.x.compareTo(b.x));
  }

  static const bridges = [810.0, 2060.0];
  static const bridgeWidth = 245.0, bridgeHeight = 74.0;
  final obstacles = <RunnerObstacle>[];
  final pickups = <Pickup>[];
}
