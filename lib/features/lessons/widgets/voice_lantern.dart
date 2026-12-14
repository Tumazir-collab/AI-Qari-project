import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';

class VoiceLantern extends StatefulWidget {
  const VoiceLantern({
    required this.recording,
    required this.assessing,
    required this.level,
    this.held = false,
    this.enabled = true,
    super.key,
  });

  final bool recording, assessing, held, enabled;
  final double level;

  @override
  State<VoiceLantern> createState() => _VoiceLanternState();
}

class _VoiceLanternState extends State<VoiceLantern>
    with SingleTickerProviderStateMixin {
  late final _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _animate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    _syncShimmer();
  }

  @override
  void didUpdateWidget(VoiceLantern oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.assessing != oldWidget.assessing) _syncShimmer();
  }

  void _syncShimmer() {
    if (widget.assessing && _animate) {
      if (!_shimmer.isAnimating) _shimmer.repeat();
    } else if (_shimmer.isAnimating || _shimmer.value != 0) {
      _shimmer.reset();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lit = widget.recording || widget.held;
    final energy = _animate && widget.recording && widget.level.isFinite
        ? widget.level.clamp(0.0, 1.0)
        : 0.0;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: 112,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: energy),
            duration: _animate
                ? const Duration(milliseconds: 100)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            builder: (context, level, child) => CustomPaint(
              painter: _LanternPainter(
                level: level,
                lit: lit,
                checking: widget.assessing,
                active: widget.enabled || lit || widget.assessing,
                shimmer: _shimmer,
              ),
              child: child,
            ),
            child: widget.assessing
                ? null
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Icon(
                        Icons.mic_rounded,
                        size: 23,
                        color: lit
                            ? const Color(0xFF61400D)
                            : widget.enabled
                            ? AppColors.primaryDark
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LanternPainter extends CustomPainter {
  _LanternPainter({
    required this.level,
    required this.lit,
    required this.checking,
    required this.active,
    required this.shimmer,
  }) : super(repaint: shimmer);

  final double level;
  final bool lit, checking, active;
  final Animation<double> shimmer;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 112, size.height / 112);
    final phase = 2 * math.pi * shimmer.value;
    final light = checking
        ? 0.72 + 0.10 * math.sin(phase)
        : lit
        ? 0.65 + 0.35 * level
        : 0.0;
    final frame = active ? const Color(0xFF104B43) : AppColors.borderDark;
    final brass = active ? const Color(0xFFAA7830) : AppColors.borderDark;
    final gilt = active ? const Color(0xFFFFDA83) : AppColors.borderLight;
    final warm = lit || checking;

    canvas.drawOval(
      const Rect.fromLTWH(34, 100, 44, 5),
      Paint()
        ..color = AppColors.primaryDark.withValues(alpha: .14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );

    if (warm) {
      final halo = Rect.fromCircle(
        center: const Offset(56, 59),
        radius: 44 + 9 * light,
      );
      canvas.drawOval(
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD267),
              const Color(0xFFFFDC81).withValues(alpha: .6 + .3 * light),
              const Color(0xFFFFD267).withValues(alpha: 0),
            ],
            stops: const [0, .49, 1],
          ).createShader(halo),
      );
    }

    final loop = const Rect.fromLTWH(51, 5, 10, 13);
    canvas.drawOval(loop, _stroke(brass, 2.6));
    canvas.drawArc(loop, 3.5, 2, false, _stroke(gilt, 1));
    final canopy = Path()
      ..moveTo(56, 17)
      ..cubicTo(53, 24, 38, 24, 34, 34)
      ..lineTo(29, 37)
      ..lineTo(83, 37)
      ..lineTo(78, 34)
      ..cubicTo(74, 24, 59, 24, 56, 17)
      ..close();
    canvas.drawPath(
      canopy,
      Paint()
        ..shader = LinearGradient(
          colors: active
              ? const [
                  Color(0xFF12584E),
                  Color(0xFF3F9781),
                  Color(0xFF165E50),
                  Color(0xFF0C443E),
                ]
              : const [AppColors.borderDark, AppColors.borderDefault],
        ).createShader(const Rect.fromLTWH(29, 17, 54, 20)),
    );
    final flutes = Path()
      ..moveTo(55, 21)
      ..quadraticBezierTo(47, 29, 43, 35)
      ..moveTo(57, 21)
      ..quadraticBezierTo(65, 29, 69, 35);
    canvas.drawPath(flutes, _stroke(gilt.withValues(alpha: .7), 1));
    canvas.drawCircle(const Offset(56, 19), 2.7, Paint()..color = brass);

    final glass = Path()
      ..moveTo(31, 42)
      ..lineTo(81, 42)
      ..lineTo(85, 54)
      ..lineTo(76, 84)
      ..lineTo(66, 92)
      ..lineTo(46, 92)
      ..lineTo(36, 84)
      ..lineTo(27, 54)
      ..close();
    final glassBounds = const Rect.fromLTWH(27, 40, 58, 51);
    final glassColors = warm
        ? [
            const Color(0xFFFEF4BB),
            Color.lerp(const Color(0xFFFFDF73), Colors.white, level * .65)!,
            const Color(0xFFFFB63E),
            const Color(0xFFDF8625),
          ]
        : active
        ? const [
            Color(0xFFF1FAE8),
            Color(0xFFC7E9D4),
            Color(0xFF8CBFAE),
            Color(0xFF619D8D),
          ]
        : const [
            AppColors.surface,
            AppColors.surfaceDark,
            AppColors.borderLight,
            AppColors.borderDefault,
          ];
    canvas.drawPath(
      glass,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.topCenter,
          radius: 1.25,
          colors: glassColors,
          stops: const [0, .45, .8, 1],
        ).createShader(glassBounds),
    );
    final panels = Path()
      ..moveTo(31, 42)
      ..lineTo(42, 42)
      ..lineTo(39, 54)
      ..lineTo(44, 87)
      ..lineTo(36, 84)
      ..lineTo(27, 54)
      ..close()
      ..moveTo(70, 42)
      ..lineTo(81, 42)
      ..lineTo(85, 54)
      ..lineTo(76, 84)
      ..lineTo(68, 87)
      ..lineTo(73, 54)
      ..close();
    canvas.drawPath(
      panels,
      Paint()
        ..color = (warm ? const Color(0xFFBC722A) : frame).withValues(
          alpha: .22,
        ),
    );
    canvas.drawPath(glass, _stroke(frame, 2.5));
    final rails = Path()
      ..moveTo(42, 42)
      ..lineTo(39, 54)
      ..lineTo(44, 86)
      ..moveTo(70, 42)
      ..lineTo(73, 54)
      ..lineTo(68, 86);
    canvas.drawPath(rails, _stroke(brass, 1.5));
    canvas.drawLine(
      const Offset(34, 47),
      const Offset(32, 53),
      _stroke(Colors.white.withValues(alpha: .85), 1.6),
    );

    _band(canvas, const Rect.fromLTWH(28, 36, 56, 7), frame, gilt);
    for (final x in const [38.0, 47.0, 56.0, 65.0, 74.0]) {
      _star(canvas, Offset(x, 39.6), 1.45, gilt);
    }
    final foot = Path()
      ..moveTo(36, 83)
      ..quadraticBezierTo(56, 88, 76, 83)
      ..lineTo(70, 93)
      ..lineTo(64, 95)
      ..lineTo(67, 97)
      ..lineTo(45, 97)
      ..lineTo(48, 95)
      ..lineTo(42, 93)
      ..close();
    canvas.drawPath(foot, Paint()..color = frame);
    _band(canvas, const Rect.fromLTWH(41, 96, 30, 4), frame, gilt);
    canvas.drawLine(
      const Offset(43, 91),
      const Offset(69, 91),
      _stroke(brass, 1.6),
    );

    if (checking) {
      final ink = const Color(0xFF885310);
      _star(
        canvas,
        Offset(54, 63 - 2 * math.sin(phase)),
        6.6 + math.sin(phase),
        ink,
      );
      _star(
        canvas,
        Offset(63, 53 - math.sin(phase + 2)),
        3.3 + .75 * math.sin(phase + 2),
        ink,
      );
      _star(canvas, const Offset(62, 72), 2.6 + .65 * math.sin(phase + 4), ink);
      _star(
        canvas,
        Offset(89, 38 - 2 * math.sin(phase)),
        3.6 + math.sin(phase),
        brass,
      );
      _star(
        canvas,
        Offset(21, 63 - 1.5 * math.sin(phase + 2)),
        2.5 + math.sin(phase + 2),
        brass,
      );
    } else if (lit) {
      final ray = _stroke(const Color(0xFFBF8730), 1.8);
      for (final angle in const [-2.8, -2.4, -.75, -.34]) {
        final dir = Offset(math.cos(angle), math.sin(angle));
        const center = Offset(56, 60);
        canvas.drawLine(
          center + dir * 37,
          center + dir * (40 + 3 * level),
          ray,
        );
      }
    }
    canvas.restore();
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _band(Canvas canvas, Rect rect, Color frame, Color gilt) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1.8)),
      Paint()..color = frame,
    );
    canvas.drawLine(
      rect.bottomLeft + const Offset(1, -1),
      rect.bottomRight + const Offset(-1, -1),
      _stroke(gilt, 1.4),
    );
  }

  void _star(Canvas canvas, Offset p, double r, Color color) {
    final star = Path()
      ..moveTo(p.dx, p.dy - r)
      ..quadraticBezierTo(p.dx + r * .16, p.dy - r * .18, p.dx + r * .8, p.dy)
      ..quadraticBezierTo(p.dx + r * .16, p.dy + r * .18, p.dx, p.dy + r)
      ..quadraticBezierTo(p.dx - r * .16, p.dy + r * .18, p.dx - r * .8, p.dy)
      ..quadraticBezierTo(p.dx - r * .16, p.dy - r * .18, p.dx, p.dy - r)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LanternPainter old) =>
      level != old.level ||
      lit != old.lit ||
      checking != old.checking ||
      active != old.active ||
      shimmer != old.shimmer;
}
