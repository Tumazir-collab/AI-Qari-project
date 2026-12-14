import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/index.dart';

class TasbihTree extends StatefulWidget {
  const TasbihTree({
    required this.count,
    required this.target,
    required this.onTap,
    this.debugUseBitmapCache,
    super.key,
  });
  final int count, target;
  final VoidCallback? onTap;
  @visibleForTesting
  final bool? debugUseBitmapCache;
  @override
  State<TasbihTree> createState() => _TasbihTreeState();
}

class _TasbihTreeState extends State<TasbihTree>
    with SingleTickerProviderStateMixin {
  late final AnimationController _growth = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late double _from = widget.count.toDouble(), _to = widget.count.toDouble();
  bool get _useBitmapCache => widget.debugUseBitmapCache ?? widget.count > 256;
  bool _focused = false, _caching = false, _cacheScheduled = false;
  ui.Image? _image;
  final _leaves = <int, _LeafLayout>{};
  (int, Size, double)? _imageKey, _wantedCache, _failedCache;

  void _scheduleCache((int, Size, double) key) {
    _wantedCache = key;
    if (_caching ||
        _cacheScheduled ||
        _imageKey == key ||
        _failedCache == key) {
      return;
    }
    _cacheScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cacheScheduled = false;
      if (mounted) _cacheTree();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _cacheTree() async {
    final key = _wantedCache;
    if (key == null || key == _imageKey || _caching) return;
    _caching = true;
    final (count, size, ratio) = key;
    final sameSize = _imageKey?.$2 == size && _imageKey?.$3 == ratio;
    final previous = sameSize ? _image?.clone() : null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    _TreePainter(
      leaves: _leaves,
      growth: count.toDouble(),
      pulse: 0,
      cachedImage: previous,
      cachedCount: _imageKey?.$1,
      cachedPixelRatio: ratio,
    ).paint(canvas, size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (size.width * ratio).ceil(),
        (size.height * ratio).ceil(),
      );
      if (!mounted || _wantedCache != key) {
        image.dispose();
      } else {
        final oldImage = _image;
        setState(() {
          _image = image;
          _imageKey = key;
        });
        oldImage?.dispose();
      }
    } catch (error) {
      _failedCache = key;
      debugPrint('Tasbih image cache unavailable: $error');
    } finally {
      picture.dispose();
      previous?.dispose();
      _caching = false;
      if (mounted && _wantedCache != null && _wantedCache != _imageKey) {
        _scheduleCache(_wantedCache!);
      }
    }
  }

  double get _value =>
      _from + (_to - _from) * Curves.easeOutCubic.transform(_growth.value);
  @override
  void didUpdateWidget(TasbihTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_useBitmapCache) {
      _wantedCache = null;
      _image?.dispose();
      _image = null;
      _imageKey = null;
    }
    if (widget.count != oldWidget.count) {
      _from = _growth.isAnimating ? _value : oldWidget.count.toDouble();
      _to = widget.count.toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        _growth.value = 1;
      } else {
        _growth.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _wantedCache = null;
    _image?.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onTap != null,
    label: 'Count',
    value: '${widget.count} of ${widget.target}',
    liveRegion: true,
    onTap: widget.onTap,
    child: FocusableActionDetector(
      enabled: widget.onTap != null,
      onShowFocusHighlight: (focused) => setState(() => _focused = focused),
      mouseCursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: _focused
                ? Border.all(color: AppColors.primary, width: 2)
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final ratio = MediaQuery.devicePixelRatioOf(context);
              if (_useBitmapCache && !size.isEmpty && size.isFinite) {
                _scheduleCache((widget.count, size, ratio));
              }
              final cached =
                  _useBitmapCache &&
                  _imageKey?.$2 == size &&
                  _imageKey?.$3 == ratio;
              return Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _growth,
                      builder: (context, _) => CustomPaint(
                        painter: _TreePainter(
                          leaves: _leaves,
                          cachedImage: cached ? _image : null,
                          cachedCount: _imageKey?.$1,
                          cachedPixelRatio: ratio,
                          growth: _growth.isAnimating
                              ? _value
                              : widget.count.toDouble(),
                          pulse: _growth.isAnimating
                              ? math.sin(_growth.value * math.pi)
                              : 0,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Align(
                      alignment: const Alignment(0, .8),
                      child: FractionallySizedBox(
                        widthFactor: .19,
                        heightFactor: .16,
                        child: ExcludeSemantics(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${widget.count}',
                                key: const ValueKey('tasbih-tree-count'),
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  color: Color(0xFFFFF4D8),
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Branch {
  const _Branch(this.start, this.bend, this.end, this.width);
  final Offset start, bend, end;
  final double width;
  Offset point(double t) =>
      start * ((1 - t) * (1 - t)) + bend * (2 * (1 - t) * t) + end * (t * t);
  Offset tangent(double t) =>
      (bend - start) * (2 * (1 - t)) + (end - bend) * (2 * t);
}

typedef _LeafLayout = ({
  Size size,
  double extra,
  Offset anchor,
  double angle,
  double length,
  Rect bounds,
});

class _TreePainter extends CustomPainter {
  const _TreePainter({
    required this.leaves,
    required this.growth,
    required this.pulse,
    this.cachedImage,
    this.cachedCount,
    this.cachedPixelRatio = 1,
  });
  final Map<int, _LeafLayout> leaves;
  final double growth, pulse;
  final ui.Image? cachedImage;
  final int? cachedCount;
  final double cachedPixelRatio;
  static const _budget = 1000;
  static const _branches = [
    _Branch(Offset(.49, .72), Offset(.33, .60), Offset(.18, .35), .024),
    _Branch(Offset(.50, .66), Offset(.69, .54), Offset(.84, .34), .023),
    _Branch(Offset(.49, .60), Offset(.37, .40), Offset(.31, .17), .019),
    _Branch(Offset(.51, .55), Offset(.63, .38), Offset(.69, .16), .019),
    _Branch(Offset(.50, .49), Offset(.56, .28), Offset(.50, .08), .017),
    _Branch(Offset(.3325, .5675), Offset(.21, .52), Offset(.09, .43), .012),
    _Branch(Offset(.68, .52), Offset(.80, .51), Offset(.91, .42), .012),
    _Branch(Offset(.2648, .4798), Offset(.23, .32), Offset(.12, .24), .011),
    _Branch(Offset(.7399, .4598), Offset(.78, .31), Offset(.88, .23), .011),
    _Branch(Offset(.41335, .456325), Offset(.36, .30), Offset(.41, .12), .010),
    _Branch(Offset(.58665, .424875), Offset(.64, .31), Offset(.59, .10), .010),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final image = cachedImage, count = cachedCount;
    if (image == null || count == null) {
      _paintTree(canvas, size);
      return;
    }
    final source = Rect.fromLTWH(
      0,
      0,
      // Scaling the rounded bitmap bounds would shrink each copy.
      size.width * cachedPixelRatio,
      size.height * cachedPixelRatio,
    );
    final destination = Offset.zero & size;
    if (growth == count && pulse == 0) {
      canvas.drawImageRect(image, source, destination, Paint());
      return;
    }
    if ((growth - count).abs() > 32) {
      _paintTree(canvas, size);
      return;
    }
    final dirty = <Rect>[];
    // A leaf changes only when its slot is crossed or it becomes the top leaf.
    final first = math.max(0, math.min(count, growth.ceil()) - 1);
    final last = math.max(count, growth.ceil());
    for (var slot = first; slot < last; slot++) {
      final bounds = _leaf(
        size,
        slot % _budget,
        math.max(growth, count.toDouble()),
      ).bounds;
      final ratio = cachedPixelRatio;
      dirty.add(
        Rect.fromLTRB(
          (bounds.left * ratio).floor() / ratio,
          (bounds.top * ratio).floor() / ratio,
          (bounds.right * ratio).ceil() / ratio,
          (bounds.bottom * ratio).ceil() / ratio,
        ),
      );
    }
    canvas.saveLayer(destination, Paint());
    canvas.drawImageRect(image, source, destination, Paint());
    for (final rect in dirty) {
      canvas.save();
      canvas.clipRect(rect, doAntiAlias: false);
      canvas.drawColor(Colors.transparent, BlendMode.clear);
      _paintTree(canvas, size, dirty: rect);
      canvas.restore();
    }
    canvas.restore();
  }

  static double _extraGrowth(double value, int i) {
    final continued = math.max(0.0, value - _budget);
    return continued ~/ _budget + (continued % _budget - i).clamp(0.0, 1.0);
  }

  _LeafLayout _leaf(Size size, int i, double value) {
    final extra = _extraGrowth(value, i);
    final previous = leaves[i];
    if (previous != null && previous.size == size && previous.extra == extra) {
      return previous;
    }
    final branchIndex = (i * 7) % _branches.length;
    final branch = _branches[branchIndex];
    final cycle = i ~/ _branches.length;
    final t = .28 + .7 * ((cycle * .61803398875 + branchIndex * .137) % 1);
    final point = branch.point(t), tangent = branch.tangent(t);
    final anchor = Offset(point.dx * size.width, point.dy * size.height);
    final angle =
        math.atan2(tangent.dy * size.height, tangent.dx * size.width) +
        (i.isEven ? -.75 : .75);
    final length =
        size.width * (.052 + (i % 4) * .005) * (1 + math.log(1 + extra) * .12);
    return leaves[i] = (
      size: size,
      extra: extra,
      anchor: anchor,
      angle: angle,
      length: length,
      bounds: _bounds(anchor, angle, length),
    );
  }

  static Rect _bounds(Offset anchor, double angle, double length) {
    final direction = Offset(math.cos(angle), math.sin(angle));
    final normal = Offset(-direction.dy, direction.dx);
    final stemEnd = anchor + direction * length * .3;
    var bounds = Rect.fromPoints(anchor, stemEnd);
    for (final x in [0.0, length * 1.33]) {
      for (final y in [-length * .42 * 1.33, length * .32 * 1.33]) {
        final point = stemEnd + direction * x + normal * y;
        bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
      }
    }
    return bounds.inflate(2);
  }

  void _paintTree(Canvas canvas, Size size, {Rect? dirty}) {
    final w = size.width, h = size.height;
    Offset scale(Offset p) => Offset(p.dx * w, p.dy * h);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * .5, h * .95),
        width: w * .55,
        height: h * .045,
      ),
      Paint()..color = AppColors.primary.withValues(alpha: .075),
    );
    final trunk = Path()
      ..moveTo(w * .42, h * .94)
      ..cubicTo(w * .49, h * .84, w * .49, h * .68, w * .475, h * .58)
      ..quadraticBezierTo(w * .49, h * .47, w * .515, h * .35)
      ..cubicTo(w * .515, h * .56, w * .54, h * .78, w * .55, h * .86)
      ..quadraticBezierTo(w * .56, h * .91, w * .59, h * .94)
      ..close();
    final wood = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFB68A56), Color(0xFF77512F), Color(0xFF9B6C3F)],
      ).createShader(Rect.fromLTWH(w * .42, 0, w * .17, h));
    canvas.drawPath(trunk, wood);
    for (final branch in _branches) {
      final start = scale(branch.start),
          bend = scale(branch.bend),
          end = scale(branch.end);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, end.dx, end.dy);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF8E673E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * branch.width
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFC19A64).withValues(alpha: .6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * branch.width * .23
          ..strokeCap = StrokeCap.round,
      );
    }
    final visible = math.min(_budget, growth.ceil());
    final newest = math.max(0, (growth.ceil() - 1) % _budget);
    for (var order = 0; order < visible; order++) {
      final i = order == visible - 1
          ? newest
          : order < newest
          ? order
          : order + 1;
      final leafGrowth = (growth - i).clamp(0.0, 1.0);
      if (leafGrowth <= 0) break;
      final geometry = _leaf(size, i, growth);
      if (dirty != null && !dirty.overlaps(geometry.bounds)) continue;
      final anchor = geometry.anchor,
          angle = geometry.angle,
          length = geometry.length;
      final stemEnd =
          anchor + Offset(math.cos(angle), math.sin(angle)) * length * .3;
      canvas.drawLine(
        anchor,
        stemEnd,
        Paint()
          ..color = const Color(0xFF6B854A)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
      final emphasis = growth > _budget && i == (growth.ceil() - 1) % _budget
          ? pulse * .18
          : 0.0;
      canvas.save();
      canvas.translate(stemEnd.dx, stemEnd.dy);
      canvas.rotate(angle);
      canvas.scale(
        Curves.easeOutBack.transform(leafGrowth).clamp(0.0, 1.15) + emphasis,
      );
      final leaf = Path()
        ..moveTo(0, 0)
        ..cubicTo(
          length * .2,
          -length * .40,
          length * .72,
          -length * .42,
          length,
          0,
        )
        ..cubicTo(length * .68, length * .32, length * .22, length * .32, 0, 0)
        ..close();
      final fill = Paint()
        ..shader = LinearGradient(
          colors: i % 3 == 0
              ? const [Color(0xFF8BC788), Color(0xFF32865A)]
              : const [Color(0xFF5BB379), Color(0xFF176248)],
        ).createShader(Rect.fromLTWH(0, -length * .4, length, length * .8));
      canvas.drawPath(leaf, fill);
      canvas.drawLine(
        Offset.zero,
        Offset(length * .86, 0),
        Paint()
          ..color = const Color(0xFFD0E9AD).withValues(alpha: .45)
          ..strokeWidth = .7,
      );
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(w * .47, h * .92)
        ..quadraticBezierTo(w * .485, h * .80, w * .49, h * .74),
      Paint()
        ..color = const Color(0xFFD9B97B).withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final plaque = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * .5, h * .835),
        width: w * .20,
        height: h * .145,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(plaque, Paint()..color = const Color(0xFF79512E));
    canvas.drawRRect(
      plaque,
      Paint()
        ..color = const Color(0xFFC59B5D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_TreePainter oldDelegate) =>
      oldDelegate.growth != growth ||
      oldDelegate.pulse != pulse ||
      oldDelegate.cachedImage != cachedImage;
}
