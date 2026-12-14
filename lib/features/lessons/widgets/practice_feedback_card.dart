import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/index.dart';
import '../models/completion_celebration.dart';
import 'milestone_confetti.dart';

class PracticeFeedbackCard extends StatefulWidget {
  const PracticeFeedbackCard({
    required this.word,
    required this.height,
    this.result,
    this.resultId,
    this.celebrate = false,
    this.enabled = true,
    this.recordingHeld = false,
    super.key,
  });

  final Widget word;
  final Widget? result;
  final Object? resultId;
  final double height;
  final bool celebrate;
  final bool enabled;
  final bool recordingHeld;

  @override
  State<PracticeFeedbackCard> createState() => _PracticeFeedbackCardState();
}

class _PracticeFeedbackCardState extends State<PracticeFeedbackCard>
    with TickerProviderStateMixin {
  late final _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  )..addStatusListener(_onFlipFinished);
  late final _confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _showResult = false;
  bool _celebrated = false;
  bool _initialized = false;
  Widget? _resultFace;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _resultFace = widget.result;
      _showResult = widget.result != null;
      _move();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _flip.value = _showResult ? 1 : 0;
      _confetti.stop();
      _confetti.value = 1;
    }
  }

  @override
  void didUpdateWidget(PracticeFeedbackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.result != null) _resultFace = widget.result;
    if (widget.resultId != oldWidget.resultId) {
      _celebrated = false;
      _confetti.reset();
      _showResult = widget.result != null;
      _move();
    }
  }

  void _move() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _flip.value = _showResult ? 1 : 0;
    } else if (_showResult) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  void _onFlipFinished(AnimationStatus status) {
    if (status != AnimationStatus.completed ||
        _celebrated ||
        !widget.celebrate) {
      return;
    }
    _celebrated = true;
    if (!MediaQuery.disableAnimationsOf(context)) _confetti.forward(from: 0);
  }

  void _toggle() {
    if (!widget.enabled || widget.result == null) return;
    setState(() => _showResult = !_showResult);
    _move();
  }

  @override
  void dispose() {
    _flip.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Stack(
        children: [
          GestureDetector(
            onTap: widget.enabled && widget.result != null ? _toggle : null,
            child: AnimatedBuilder(
              animation: _flip,
              builder: (context, _) {
                final t = Curves.easeInOutCubic.transform(_flip.value);
                final back = t >= .5 && _resultFace != null;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0012)
                    ..rotateY(math.pi * (back ? t - 1 : t)),
                  child: back
                      ? AppCard(
                          key: const ValueKey('practice-result-face'),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: SizedBox(
                            height: widget.height,
                            width: double.infinity,
                            child: SingleChildScrollView(child: _resultFace),
                          ),
                        )
                      : widget.word,
                );
              },
            ),
          ),
          if (widget.recordingHeld)
            const Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: _RecordingLight(
                    key: ValueKey('letter-card-hold-light'),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: MilestoneConfettiPainter(
                    progress: _confetti,
                    milestone: CompletionMilestone.dailyLesson,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      if (widget.result != null)
        TextButton.icon(
          onPressed: widget.enabled ? _toggle : null,
          icon: const Icon(Icons.flip_rounded, size: 20),
          label: Text(_showResult ? 'View word' : 'View result'),
        ),
    ],
  );
}

class _RecordingLight extends StatefulWidget {
  const _RecordingLight({super.key});

  @override
  State<_RecordingLight> createState() => _RecordingLightState();
}

class _RecordingLightState extends State<_RecordingLight>
    with SingleTickerProviderStateMixin {
  late final _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!_phase.isAnimating) _phase.repeat();
    } else {
      _phase.stop();
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _RecordingRimPainter(_phase)),
  );
}

class _RecordingRimPainter extends CustomPainter {
  _RecordingRimPainter(this.phase) : super(repaint: phase);

  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final card = RRect.fromRectAndRadius(
      bounds,
      const Radius.circular(AppRadius.card),
    );
    final rim = card.deflate(2);
    final rotation = GradientRotation((phase.value + .46) * math.pi * 2);
    final light = SweepGradient(
      transform: rotation,
      colors: const [
        Color(0xFFC58C36),
        Color(0xFFDCA94A),
        Color(0xFFFFBF48),
        Color(0xFFFFF1B1),
        Color(0xFFFFBE3A),
        Color(0xFFC58C36),
      ],
      stops: const [0, .53, .72, .79, .84, 1],
    ).createShader(bounds);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..shader = light;
    canvas.save();
    canvas.clipRRect(card);
    for (final (width, alpha) in [
      (17.0, .07),
      (10.0, .12),
      (6.0, .22),
      (3.0, 1.0),
    ]) {
      canvas.drawRRect(
        rim,
        stroke
          ..strokeWidth = width
          ..color = Colors.white.withValues(alpha: alpha),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RecordingRimPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class PracticeCardSwitcher extends StatelessWidget {
  const PracticeCardSwitcher({
    required this.wordId,
    required this.child,
    super.key,
  });

  final String wordId;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final incoming = child.key == ValueKey(wordId);
        return IgnorePointer(
          ignoring: !incoming,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(incoming ? 1 : -1, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey(wordId), child: child),
    ),
  );
}
