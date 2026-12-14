import 'dart:math' as math;
import 'dart:ui';
import 'runner_game_model.dart';

/// Positions are in world units. Decorations never participate in collisions.
class RunnerEffects {
  final _icons = <PickupKind, Image>{};
  final _sprite = Paint()..filterQuality = FilterQuality.low;
  static const _source = Rect.fromLTWH(0, 0, 128, 128);
  final _brush = Paint();

  void dispose() {
    for (final image in _icons.values) {
      image.dispose();
    }
  }

  Image _icon(PickupKind kind) {
    final recorder = PictureRecorder();
    final c = Canvas(recorder)
      ..translate(64, 64)
      ..scale(4);
    final p = Paint();
    if (kind == PickupKind.star) {
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final angle = (i * .2 - .5) * math.pi;
        final radius = i.isEven ? 9.0 : 4.95;
        final x = math.cos(angle) * radius, y = math.sin(angle) * radius;
        if (i == 0) {
          star.moveTo(x, y);
        } else {
          star.lineTo(x, y);
        }
      }
      star.close();
      p
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3.6
        ..color = const Color(0xFF8B4C1D);
      c.drawPath(star, p);
      c.drawPath(
        star,
        p
          ..strokeWidth = 1.7
          ..color = const Color(0xFFFFF4AF),
      );
      c.drawPath(
        star,
        p
          ..style = PaintingStyle.fill
          ..shader = Gradient.linear(
            const Offset(0, -6),
            const Offset(0, 7),
            const [Color(0xFFFFF997), Color(0xFFFFC122), Color(0xFFFF8A00)],
            const [0, .52, 1],
          ),
      );
      p.shader = null;
      c.drawCircle(
        const Offset(-2, -2),
        1.45,
        p..color = const Color(0xFFFFFEDE),
      );
    } else {
      final color = switch (kind) {
        PickupKind.shield => const Color(0xFF007F83),
        PickupKind.magnet => const Color(0xFFB73551),
        _ => const Color(0xFFCE6B0D),
      };
      c.drawCircle(Offset.zero, 15, p..color = const Color(0xFF473542));
      c.drawCircle(Offset.zero, 13.6, p..color = const Color(0xFFFFE7A7));
      c.drawCircle(Offset.zero, 12, p..color = color);
      p.color = const Color(0xFFFFF7CE);
      switch (kind) {
        case PickupKind.shield:
          c.drawPath(
            Path()
              ..moveTo(0, -9)
              ..lineTo(7, -6)
              ..quadraticBezierTo(8, 5, 0, 9)
              ..quadraticBezierTo(-8, 5, -7, -6)
              ..close(),
            p,
          );
          c.drawPath(
            Path()
              ..moveTo(0, -5)
              ..lineTo(4, -3)
              ..quadraticBezierTo(4, 2, 0, 5)
              ..close(),
            p..color = const Color(0xFF5CE3D5),
          );
        case PickupKind.magnet:
          c.drawPath(
            Path()
              ..moveTo(-5, -7)
              ..lineTo(-5, 1)
              ..cubicTo(-5, 9, 5, 9, 5, 1)
              ..lineTo(5, -7),
            p
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4,
          );
          for (final x in [-5.0, 5.0]) {
            c.drawLine(
              Offset(x, -5),
              Offset(x, -3),
              p..color = const Color(0xFFFFAB49),
            );
          }
        case PickupKind.boost:
          c.drawPath(
            Path()
              ..moveTo(4, -10)
              ..lineTo(-7, 2)
              ..lineTo(-1, 2)
              ..lineTo(-4, 10)
              ..lineTo(7, -2)
              ..lineTo(1, -2)
              ..close(),
            p,
          );
        case PickupKind.star:
          break;
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(128, 128);
    picture.dispose();
    return image;
  }

  void path(
    Canvas c,
    RunnerGameModel g,
    double camera,
    double view,
    bool reduced,
  ) {
    for (final start in RunnerCourse.bridges) {
      final left = start - camera;
      if (left > view || left + RunnerCourse.bridgeWidth < 0) continue;
      c.save();
      c.translate(left, -RunnerCourse.bridgeHeight);
      const width = RunnerCourse.bridgeWidth;
      final p = _brush..style = PaintingStyle.fill;
      for (var i = 0; i < 5; i++) {
        final x = i * 49.0;
        c.drawPath(
          Path()
            ..moveTo(x, 8)
            ..relativeLineTo(0, 64)
            ..relativeQuadraticBezierTo(0, -43, 24.5, -55)
            ..relativeQuadraticBezierTo(24.5, 12, 24.5, 55)
            ..lineTo(x + 49, 8)
            ..close(),
          p..color = const Color(0xBC5A4641),
        );
        c.drawRect(
          Rect.fromLTWH(x, 3, 3, 71),
          p..color = const Color(0xAA674632),
        );
      }
      c.drawRRect(
        RRect.fromLTRBR(-2, 0, width + 2, 10, const Radius.circular(3)),
        p..color = const Color(0xFF85472B),
      );
      c.drawRect(
        const Rect.fromLTWH(0, 0, width, 5),
        p..color = const Color(0xFFFAD18B),
      );
      for (var i = 0; i < 14; i++) {
        final x = i * 17.5;
        c.drawRect(
          Rect.fromLTWH(x, 5, 17.5, 5),
          p
            ..color = i.isEven
                ? const Color(0xFF127063)
                : const Color(0xFFEEB050),
        );
      }
      c.restore();
    }
    final items = g.course.pickups;
    for (var i = g.firstPickup; i < items.length; i++) {
      final item = items[i];
      final x = item.x - camera;
      if (x > view + 18) break;
      if (item.taken || x < -18) continue;
      final y =
          -item.y + (reduced ? 0 : math.sin(g.elapsed * 4 + i * .7) * 1.6);
      final sprite = _icons[item.kind] ??= _icon(item.kind);
      c.drawImageRect(
        sprite,
        _source,
        Rect.fromLTWH(x - 16, y - 16, 32, 32),
        _sprite,
      );
    }
  }

  void aroundPlayer(Canvas c, RunnerGameModel g, double x, bool reduced) {
    final center = Offset(x, -g.jumpHeight - (g.ducking ? 16 : 30));
    final p = _brush..style = PaintingStyle.fill;
    if (g.shield) {
      final r = g.ducking ? 29.0 : 35.0;
      c.drawCircle(center, r, p..color = const Color(0x272AF1EC));
      c.drawCircle(
        center,
        r,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF72F5E6),
      );
      c.drawArc(
        Rect.fromCircle(center: center, radius: r - 3),
        3.6,
        .65,
        false,
        p..color = const Color(0xFFFCFFF0),
      );
    }
    if (reduced) return;
    if (g.boost > 0) {
      for (var i = 0; i < 4; i++) {
        final y = center.dy - 13 + i * 8;
        final end = x - 22 - i * 3;
        c.drawLine(
          Offset(end - 20 - 9 * math.sin(g.elapsed * 16 + i), y),
          Offset(end, y),
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFFFE48C),
        );
      }
    }
    if (g.magnet > 0) {
      final t = g.elapsed * 2 % 1;
      c.drawCircle(
        center,
        30 + t * 26,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Color.fromRGBO(255, 157, 154, 1 - t),
      );
    }
    p.style = PaintingStyle.fill;
    final landing = (g.elapsed - g.landedAt) / .24;
    if (landing < 1 || g.ducking) {
      for (var i = 0; i < 4; i++) {
        final t = landing < 1 ? landing : (g.elapsed * 3 + i * .29) % 1;
        c.drawCircle(
          Offset(x - 9 - t * (12 + 4 * i), -g.jumpHeight - 2 - t * (2 + 2 * i)),
          (1 - t) * 4,
          p..color = const Color(0xAEFFF3CF),
        );
      }
    }
    final hit = g.elapsed - g.hurtAt < .32;
    final t = (g.elapsed - (hit ? g.hurtAt : g.collectedAt)) / .32;
    if (t < 1) {
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final point = center + Offset.fromDirection(a, 12 + t * 24);
        c.drawCircle(
          point,
          (1 - t) * 3,
          p
            ..color = hit
                ? const Color(0xFFFF665C)
                : i.isEven
                ? const Color(0xFFFFF6BF)
                : const Color(0xFFFFBC36),
        );
      }
    }
  }

  void arrival(Canvas c, double x, RunnerGameModel game, bool reduced) {
    if (game.phase != RunnerPhase.arriving && game.phase != RunnerPhase.won) {
      return;
    }
    final p = _brush..style = PaintingStyle.fill;
    c.drawOval(
      Rect.fromCenter(center: Offset(x, -39), width: 46, height: 86),
      p..color = Color.fromRGBO(255, 224, 118, .16 + .5 * game.entryProgress),
    );
    if (reduced) return;
    for (var i = 0; i < 22; i++) {
      final t = (game.elapsed * .6 + i * .137) % 1;
      final dx = math.sin(i * 11.3) * (30 + t * 65);
      c.drawCircle(
        Offset(x + dx, -18 - t * 146),
        1.3 + math.sin(t * math.pi),
        p..color = i.isEven ? const Color(0xFFFFF5CD) : const Color(0xFFFFCB53),
      );
    }
  }
}
