import 'dart:math' as math;
import 'dart:ui';

/// Keep one vector recording per course size. Two arches make a full repeat.
class CourtyardTrack {
  static const _repeat = 140.0;
  Size? _size;
  Picture? _picture;

  void paint(
    Canvas canvas,
    Size size, {
    required double ground,
    required double unit,
    required double camera,
  }) {
    final surface = Size(size.width / unit, (size.height - ground) / unit);
    if (_size != surface) {
      _picture?.dispose();
      final recorder = PictureRecorder();
      _drawTrack(Canvas(recorder), surface.width + _repeat, surface.height);
      _picture = recorder.endRecording();
      _size = surface;
    }
    canvas.save();
    canvas.translate(0, ground);
    canvas.scale(unit);
    canvas.translate(-(camera % _repeat), 0);
    canvas.drawPicture(_picture!);
    canvas.restore();
  }

  void dispose() => _picture?.dispose();
}

void _drawTrack(Canvas canvas, double width, double depth) {
  final brush = Paint();
  void band(double top, double bottom, Color color) {
    canvas.drawRect(Rect.fromLTRB(0, top, width, bottom), brush..color = color);
  }

  band(-2.5, 0, const Color(0xFFB78E65));
  band(0, 6.5, const Color(0xFFF4D9A6));
  final seams = Path();
  for (var x = 0.0; x < width; x += 28) {
    seams.moveTo(x + 4, 0);
    seams.lineTo(x, 6.5);
  }
  canvas.drawPath(
    seams,
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75
      ..color = const Color(0xFFB9956D),
  );
  brush.style = PaintingStyle.fill;
  band(6.5, 8, const Color(0xFFFFE8B6));
  band(8, 9.5, const Color(0xFFA87649));

  band(9.5, 18, const Color(0xFF246B68));
  final diamonds = Path();
  final links = Path();
  for (var x = 0.0; x < width + 20; x += 20) {
    diamonds.moveTo(x, 10.2);
    diamonds.lineTo(x + 4.1, 13.7);
    diamonds.lineTo(x, 17.2);
    diamonds.lineTo(x - 4.1, 13.7);
    diamonds.close();
    links.moveTo(x + 5.5, 13.7);
    links.lineTo(x + 10, 12.4);
    links.lineTo(x + 14.5, 13.7);
    links.lineTo(x + 10, 15);
    links.close();
  }
  canvas.drawPath(diamonds, brush..color = const Color(0xFFEFCC85));
  canvas.drawPath(links, brush..color = const Color(0xFF7EB4A1));
  band(18, 20, const Color(0xFFFFDF9F));

  final masonry = Rect.fromLTRB(0, 20, width, depth);
  brush.shader = Gradient.linear(
    masonry.topLeft,
    masonry.bottomLeft,
    const [Color(0xFFD1A77C), Color(0xFFE6C499), Color(0xFFC3946F)],
    const [0, .35, 1],
  );
  canvas.drawRect(masonry, brush);
  brush.shader = null;
  final archHeight = math.min(35.0, (depth - 22) * .68);
  final waterline = 24 + archHeight;
  final bayWidth = 70.0;
  final recesses = Path();
  final reveals = Path();
  final windows = Path();
  for (var center = 0.0; center < width + bayWidth; center += bayWidth) {
    _addArch(recesses, center, 22, 30, archHeight, depth + 1);
    _addArch(reveals, center, 24.5, 27.5, archHeight, depth + 1);
    _addArch(windows, center, 26, 25.5, archHeight, depth + 1);
  }
  canvas.drawPath(recesses, brush..color = const Color(0xFFF7DAB0));
  canvas.drawPath(reveals, brush..color = const Color(0xFFA07355));
  brush.shader = Gradient.linear(Offset(0, 26), Offset(0, waterline), const [
    Color(0xFF3A645A),
    Color(0xFF8AAE98),
  ]);
  canvas.drawPath(windows, brush);
  brush.shader = null;
  canvas.clipPath(windows);
  band(waterline, depth, const Color(0xFF78AEAD));
  if (depth > waterline + 2) {
    final glints = Path();
    for (var x = 0.0; x < width; x += 140 / 3) {
      glints.moveTo(x, waterline + 2);
      glints.lineTo(x + 11, waterline + 2);
      glints.moveTo(x + 16, waterline + 6);
      glints.lineTo(x + 34, waterline + 6);
    }
    canvas.drawPath(
      glints,
      brush
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFB6D5BD),
    );
  }
}

void _addArch(
  Path path,
  double x,
  double top,
  double radius,
  double rise,
  double bottom,
) {
  final spring = top + rise;
  path.moveTo(x - radius, bottom);
  path.lineTo(x - radius, spring);
  path.cubicTo(
    x - radius,
    top + rise * .48,
    x - radius * .47,
    top + rise * .33,
    x,
    top,
  );
  path.cubicTo(
    x + radius * .47,
    top + rise * .33,
    x + radius,
    top + rise * .48,
    x + radius,
    spring,
  );
  path.lineTo(x + radius, bottom);
  path.close();
}
