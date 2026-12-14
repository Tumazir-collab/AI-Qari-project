import 'dart:math' as math;
import 'dart:ui';
import 'runner_course.dart';

/// One repeated, recorded middle distance. No full-screen intermediate bitmaps.
class RunnerScenery {
  DashStage? _stage;
  Image? _strip;
  static const _heights = [36.0, 90.0, 126.0, 96.0, 148.0];
  static const _density = 2;
  static const _repeat = 460.0;
  final _brush = Paint();
  static const _wash = [
    Color(0x13FFB04E),
    Color(0x45DA713B),
    Color(0x2413A38F),
    Color(0xBC142855),
    Color(0x56AB4973),
  ];

  final _skies = [
    for (final color in _wash)
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(color, BlendMode.srcATop),
  ];
  Paint backdrop(DashStage stage) => _skies[stage.index];

  void paint(
    Canvas c,
    Size size,
    DashStage stage,
    double ground,
    double unit,
    double world,
    double time,
  ) {
    final height = _heights[stage.index];
    if (_stage != stage) {
      _strip?.dispose();
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)
        ..scale(_density.toDouble())
        ..translate(0, height);
      _landmarks(canvas, stage);
      // Only the current level's strip stays resident, at most 920 × 296.
      final picture = recorder.endRecording();
      _strip = picture.toImageSync(
        (_repeat * _density).toInt(),
        (height * _density).toInt(),
      );
      picture.dispose();
      _stage = stage;
    }
    final night = stage == DashStage.moon;
    final skyUnit = math.min(size.width / 300, size.height / 320);
    final w = size.width / skyUnit;
    c.save();
    c.scale(skyUnit);
    if (night) {
      final moon = Offset(w * .76, 59);
      c.drawCircle(moon, 30, _brush..color = const Color(0x32FFE99A));
      c.drawCircle(moon, 21, _brush..color = const Color(0xFFFFEEAB));
      c.drawCircle(
        moon + const Offset(7, -5),
        18,
        _brush..color = const Color(0xFF354E7B),
      );
      for (var i = 0; i < 25; i++) {
        c.drawCircle(
          Offset((i * 89.0) % w, 6 + (i * 47.0) % 116),
          i.isOdd ? 1 : .55,
          _brush..color = const Color(0xFFF8F3CE),
        );
      }
    }
    for (var i = 0; i < 3; i++) {
      final x = ((i + .3) * w / 3 + time * (3 + i)) % (w + 100) - 50;
      final y = 48 + i * 20.0;
      _brush.color = night ? const Color(0x22588EBA) : const Color(0x54FFF7DE);
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(3, -7, 15, -6)
          ..relativeCubicTo(6, -17, 23, -13, 28, 0)
          ..relativeQuadraticBezierTo(10, -4, 18, 6)
          ..close(),
        _brush,
      );
    }
    _brush
      ..color = night ? const Color(0xFFFFE9BA) : const Color(0xFF425765)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    for (var i = 0; i < 3; i++) {
      final x = (w * .37 + time * 13) % (w + 60) - 26 + i * 16;
      final y = 82 + (i == 1 ? -10 : i * 2) + 5 * math.sin(time * 1.5 + i);
      final lift = -3 + 2.6 * math.sin(time * 5 + i);
      c.drawPath(
        Path()
          ..moveTo(x - 6, y + lift)
          ..quadraticBezierTo(x - 2, y - 3, x, y)
          ..quadraticBezierTo(x + 2, y - 3, x + 6, y + lift),
        _brush,
      );
    }
    _brush.style = PaintingStyle.fill;
    c.restore();
    c.save();
    c.translate(0, ground * .80);
    final scale = unit * .82;
    c.scale(scale);
    c.translate(-(world * .39 % _repeat), 0);
    final source = Rect.fromLTWH(0, 0, _repeat * _density, height * _density);
    _brush
      ..color = const Color(0xFFFFFFFF)
      ..filterQuality = FilterQuality.low;
    for (
      double x = 0;
      x < size.width / scale + world * .39 % _repeat;
      x += _repeat
    ) {
      c.drawImageRect(
        _strip!,
        source,
        Rect.fromLTWH(x, -height, _repeat, height),
        _brush,
      );
    }
    c.restore();
    if (stage != DashStage.village && stage != DashStage.garden) {
      c.save();
      c.scale(skyUnit);
      c.translate(-(world * .13 % 164), -10);
      for (double x = 0; x < w + 164; x += 164) {
        c.drawPath(
          Path()
            ..moveTo(x, 0)
            ..relativeQuadraticBezierTo(82, 49, 164, 0),
          _brush
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xCC383132),
        );
        _brush.style = PaintingStyle.fill;
        for (var j = 1; j < 8; j++) {
          final t = j / 8;
          final at = Offset(x + t * 164, 98 * t * (1 - t));
          c.drawCircle(at, 2.5, _brush..color = const Color(0xFFFFDF85));
          if (j == 4) {
            c.save();
            c.translate(at.dx, at.dy);
            c.rotate(.055 * math.sin(time * 2 + x));
            _lantern(c);
            c.restore();
          }
        }
      }
      c.restore();
    }
  }

  void _lantern(Canvas c) {
    c.drawCircle(
      const Offset(0, 15),
      14,
      _brush..color = const Color(0x42FFCC58),
    );
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(7, 8)
        ..lineTo(5, 22)
        ..lineTo(0, 28)
        ..lineTo(-5, 22)
        ..lineTo(-7, 8)
        ..close(),
      _brush..color = const Color(0xFF724329),
    );
    c.drawRRect(
      RRect.fromLTRBR(-4, 9, 4, 21, const Radius.circular(2)),
      _brush..color = const Color(0xFFFFDD61),
    );
    c.drawOval(
      const Rect.fromLTRB(-2, 10, 2, 20),
      _brush..color = const Color(0xFFFFF4CE),
    );
  }

  void _landmarks(Canvas c, DashStage stage) {
    void box(double x, double y, double w, double h, int rgb) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), _brush..color = Color(rgb));
    void oval(double x, double y, double w, double h, int rgb) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      _brush..color = Color(rgb),
    );
    void shrub(double x, double y) {
      oval(x, y, 56, 12, 0xFF235445);
      for (var i = 0; i < 7; i++) {
        final dx = x + i * 6 - 18;
        final dy = y - 7 - (i * 19 % 11);
        oval(dx, dy, 16, 14, i.isEven ? 0xFF518351 : 0xFF7C9D4F);
        oval(dx - 2, dy - 1, 5, 5, i.isEven ? 0xFFFFCE8F : 0xFFDA686B);
        oval(dx + 3, dy + 3, 3, 3, 0xFFFFF3BA);
      }
    }

    void cypress(double x, double h) {
      box(x - 3, -h, 6, h, 0xFF684326);
      oval(x, -h * .68, 24, h, 0xFF175749);
      oval(x - 4, -h * .78, 16, h * .78, 0xFF3F8160);
      oval(x - 6, -h * .83, 8, h * .54, 0xFF639A5D);
    }

    switch (stage) {
      case DashStage.village:
        for (final x in [32.0, 306.0]) {
          box(x, -22, 112, 5, 0xFF976939);
          box(x, -22, 112, 1, 0xFFFFD39A);
          for (var i = 0; i < 4; i++) {
            box(x + i * 35, -29, 7, 29, 0xFF855636);
            box(x + i * 35, -29, 7, 3, 0xFFF3BA73);
          }
          shrub(x + 14, -6);
          shrub(x + 98, -6);
        }
      case DashStage.bazaar:
        for (var i = 0; i < 3; i++) {
          final x = 18.0 + i * 151;
          box(x + 5, -74, 107, 72, 0xFF713E32);
          box(x + 10, -72, 97, 70, 0xFF432E30);
          for (var j = 0; j < 9; j++) {
            final color = j.isOdd
                ? 0xFFFFDE9E
                : [0xFFAE4341, 0xFF16756B, 0xFFD78832][i];
            box(x + j * 13, -83, 13, 20, color);
            oval(x + j * 13 + 6.5, -63, 13, 15, color);
          }
          box(x - 2, -86, 121, 4, 0xFFFFC265);
          for (var j = 0; j < 3; j++) {
            for (var k = 0; k < 10; k++) {
              oval(
                x + 20 + j * 31 + k * 5 % 22,
                -26 - (k * 9 % 13),
                9,
                9,
                [0xFFD36F41, 0xFF95B452, 0xFFFFBC42][j],
              );
            }
          }
          box(x, -25, 117, 24, 0xFFA86540);
          box(x - 2, -28, 121, 5, 0xFFE7A964);
          box(x + 10, -19, 97, 13, 0xFF733E31);
        }
      case DashStage.garden:
        for (final x in [34.0, 86.0, 335.0, 416.0]) {
          cypress(x, x == 86 ? 102 : 72);
          shrub(x, -6);
        }
        box(206, -48, 14, 43, 0xFFD8A675);
        for (final y in [-19.0, -50.0]) {
          final radius = y == -19 ? 64.0 : 34.0;
          oval(213, y + 4, radius * 2, 24, 0xFFC5895D);
          oval(213, y, radius * 2, 16, 0xFFFFDEA2);
          oval(213, y, radius * 1.83, 12, 0xFF45BFC3);
          for (final side in [-1, 1]) {
            c.drawPath(
              Path()
                ..moveTo(213, y)
                ..relativeQuadraticBezierTo(
                  9 * side.toDouble(),
                  -54,
                  radius * .8 * side,
                  0,
                ),
              _brush
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3
                ..color = const Color(0xFFAAEFED),
            );
            _brush.style = PaintingStyle.fill;
          }
        }
      case DashStage.moon:
      case DashStage.masjid:
        final night = stage == DashStage.moon;
        final stone = night ? 0xFF4F688B : 0xFFE9AF76;
        final trim = night ? 0xFF99AECB : 0xFFFFE4A7;
        for (var i = 0; i < 5; i++) {
          final x = i * 92.0;
          if (!night && i.isEven) {
            oval(x + 46, -87, 80, 79, 0xFF12645F);
            oval(x + 37, -96, 51, 53, 0xFF218979);
            box(x + 45, -142, 2, 18, 0xFFE6AD47);
            oval(x + 46, -138, 6, 6, 0xFFFFD578);
          }
          box(x, -92, 92, 15, stone);
          box(x, -92, 92, 3, trim);
          box(x, -80, 12, 80, stone);
          box(x, -79, 3, 79, trim);
          c.drawPath(
            Path()
              ..moveTo(x + 12, -37)
              ..quadraticBezierTo(x + 12, -63, x + 52, -76)
              ..quadraticBezierTo(x + 92, -63, x + 92, -37)
              ..lineTo(x + 92, -79)
              ..lineTo(x + 12, -79)
              ..close(),
            _brush..color = Color(stone),
          );
          c.save();
          c.translate(x + 52, -75);
          _lantern(c);
          c.restore();
        }
        box(0, -16, 460, 16, stone);
        box(0, -16, 460, 3, trim);
    }
  }

  void dispose() => _strip?.dispose();
}
