import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../models/completion_celebration.dart';

class MilestoneConfetti extends StatefulWidget {
  const MilestoneConfetti({
    required this.celebration,
    required this.child,
    super.key,
  });

  final CompletionCelebration? celebration;
  final Widget child;

  @override
  State<MilestoneConfetti> createState() => _MilestoneConfettiState();
}

class _MilestoneConfettiState extends State<MilestoneConfetti>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _started = false;
  bool _pending = false;

  bool get _visible =>
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didUpdateWidget(MilestoneConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.celebration != widget.celebration) {
      _controller.reset();
      _started = false;
    }
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncPlayback();

  void _syncPlayback() {
    if (!_visible || MediaQuery.disableAnimationsOf(context)) {
      if (_started) _controller.value = 1;
    }
    if (_started || _pending || widget.celebration == null || !_visible) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!mounted || _started || !_visible) return;
      _started = true;
      final celebration = widget.celebration;
      if (celebration == null || !celebration.consume()) return;
      // Consume the event even if the burst is suppressed.
      if (MediaQuery.disableAnimationsOf(context)) return;
      _controller.duration = Duration(
        milliseconds: celebration.milestone == CompletionMilestone.takhti
            ? 1800
            : 1400,
      );
      _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (widget.celebration != null)
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: MilestoneConfettiPainter(
                    progress: _controller,
                    milestone: widget.celebration!.milestone,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class MilestoneConfettiPainter extends CustomPainter {
  MilestoneConfettiPainter({required this.progress, required this.milestone})
    : super(repaint: progress);

  final Animation<double> progress;
  final CompletionMilestone milestone;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final strong = milestone == CompletionMilestone.takhti;
    final count = strong ? 44 : 24;
    final width = math.min(size.width, 600.0);
    final height = math.min(size.height * .65, 430.0);
    final origin = Offset(size.width / 2, height * .28);
    final opacity = (1 - ((t - .65) / .35).clamp(0.0, 1.0));
    const colors = [
      AppColors.primary,
      AppColors.secondary,
      AppColors.accent,
      Color(0xFF71B6A0),
    ];
    final paint = Paint();
    final glint = Path()
      ..moveTo(0, -5)
      ..quadraticBezierTo(.8, -1, 4, 0)
      ..quadraticBezierTo(.8, 1, 0, 5)
      ..quadraticBezierTo(-.8, 1, -4, 0)
      ..quadraticBezierTo(-.8, -1, 0, -5)
      ..close();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < count; i++) {
      final variation = ((i * 37) % 101) / 100;
      final angle = math.pi * (1.12 + .76 * i / (count - 1));
      final reach = width * (strong ? .66 : .45) * (.65 + variation * .35);
      final x = origin.dx + math.cos(angle) * reach * t;
      final y = origin.dy + math.sin(angle) * height * .6 * t + height * t * t;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(i * .73 + t * math.pi * (i.isEven ? 2 : -2));
      if (i % 5 == 0) {
        final shimmer = .65 + .35 * math.sin(t * math.pi + i).abs();
        canvas.scale(shimmer);
        paint.color = AppColors.secondary.withValues(alpha: opacity);
        canvas.drawPath(glint, paint);
      } else {
        final turn = math.cos(t * math.pi * 3 + i);
        final tint = colors[i % colors.length];
        paint.color = Color.lerp(
          tint,
          Colors.white,
          .28 * (1 - turn) / 2,
        )!.withValues(alpha: opacity);
        final depth = .72 + .28 * variation;
        canvas.scale((.2 + .8 * turn.abs()) * depth, depth);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 5, height: 8),
            const Radius.circular(1),
          ),
          paint,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MilestoneConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.milestone != milestone;
}
