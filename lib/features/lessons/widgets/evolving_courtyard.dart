import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../models/learner_curriculum.dart';
import '../models/qaida_curriculum.dart';

class CourtyardGrowth {
  const CourtyardGrowth({required this.words, required this.takhtis});

  factory CourtyardGrowth.fromCurriculum(LearnerCurriculum curriculum) {
    final stages = curriculum.takhtis.where(
      (stage) => stage.number >= 1 && stage.number <= maxCatalogTakhti,
    );
    return CourtyardGrowth(
      words: stages.fold(
        0,
        (count, stage) =>
            count + stage.masteredItems.clamp(0, math.max(0, stage.totalItems)),
      ),
      takhtis: stages
          .where((stage) => stage.mastered)
          .length
          .clamp(0, maxCatalogTakhti),
    );
  }

  final int words, takhtis;
  int get plants =>
      words == 0 && takhtis == 0 ? 0 : (1 + words ~/ 12).clamp(1, 6);
  int get level => plants + takhtis * 8;
  String get summary => words == 0 && takhtis == 0
      ? 'Your first mastered word plants a seed.'
      : takhtis == 0
      ? '$words ${words == 1 ? 'word' : 'words'} mastered · Seedlings growing'
      : '$words ${words == 1 ? 'word' : 'words'} · $takhtis Takhti mastered';
}

class EvolvingCourtyard extends StatefulWidget {
  const EvolvingCourtyard({
    required this.curriculum,
    this.expanded = false,
    super.key,
  });
  final LearnerCurriculum curriculum;
  final bool expanded;

  @override
  State<EvolvingCourtyard> createState() => _EvolvingCourtyardState();
}

class _EvolvingCourtyardState extends State<EvolvingCourtyard>
    with SingleTickerProviderStateMixin {
  late CourtyardGrowth _from = CourtyardGrowth.fromCurriculum(
    widget.curriculum,
  );
  late final AnimationController _bloom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
    value: 1,
  );

  bool get _motion =>
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.isCurrentOf(context) ?? true);

  @override
  void didUpdateWidget(EvolvingCourtyard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = CourtyardGrowth.fromCurriculum(oldWidget.curriculum);
    final next = CourtyardGrowth.fromCurriculum(widget.curriculum);
    if (next.level == previous.level) return;
    _from = previous;
    if (next.level > previous.level && _motion) {
      _bloom.forward(from: 0);
    } else {
      _bloom.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_motion) _bloom.value = 1;
  }

  @override
  void dispose() {
    _bloom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final growth = CourtyardGrowth.fromCurriculum(widget.curriculum);
    final compact = !widget.expanded && MediaQuery.sizeOf(context).height < 500;
    return RepaintBoundary(
      key: const ValueKey('evolving-courtyard'),
      child: AnimatedBuilder(
        animation: _bloom,
        builder: (context, _) {
          final artwork = FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 600,
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SvgPicture.asset(
                    'assets/icons/achievement_terrace.svg',
                    excludeFromSemantics: true,
                  ),
                  CustomPaint(
                    painter: _CourtyardPainter(
                      growth: growth,
                      from: _from,
                      reveal: _motion
                          ? Curves.easeOutCubic.transform(_bloom.value)
                          : 1,
                    ),
                  ),
                ],
              ),
            ),
          );
          final scene = ExcludeSemantics(
            child: widget.expanded
                ? AspectRatio(aspectRatio: 600 / 170, child: artwork)
                : SizedBox(
                    height: compact ? 42 : 84,
                    width: compact ? 142 : double.infinity,
                    child: artwork,
                  ),
          );
          final summary = Text(
            growth.summary,
            key: const ValueKey('courtyard-growth-summary'),
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(context).copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w600,
            ),
          );
          return compact
              ? Row(
                  children: [
                    scene,
                    const SizedBox(width: 8),
                    Expanded(child: summary),
                  ],
                )
              : Column(children: [scene, const SizedBox(height: 2), summary]);
        },
      ),
    );
  }
}

class _CourtyardPainter extends CustomPainter {
  const _CourtyardPainter({
    required this.growth,
    required this.from,
    required this.reveal,
  });
  final CourtyardGrowth growth, from;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 600, size.height / 170);
    final paint = Paint()..isAntiAlias = true;
    void fill(Path path, Color color) => canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.fill
        ..color = color,
    );
    void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
      a,
      b,
      paint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color,
    );
    if (growth.takhtis == maxCatalogTakhti) {
      final t = from.takhtis == maxCatalogTakhti ? 1.0 : reveal;
      final door = Path()
        ..moveTo(275, 108)
        ..lineTo(275, 51)
        ..quadraticBezierTo(277, 35, 300, 22)
        ..quadraticBezierTo(323, 35, 325, 51)
        ..lineTo(325, 108)
        ..close();
      fill(door, AppColors.primary.withValues(alpha: t));
      final brass = AppColors.secondaryLight.withValues(alpha: t);
      line(const Offset(300, 26), const Offset(300, 107), brass, 1.5);
      for (final x in [295.0, 305.0]) {
        canvas.drawCircle(
          Offset(x, 78),
          2.2,
          paint
            ..style = PaintingStyle.fill
            ..color = brass,
        );
      }
    }

    for (var side = 0; side < 2; side++) {
      final x = side == 0 ? 110.0 : 490.0;
      line(Offset(x, 13), Offset(x, 48), AppColors.primaryDark, 3);
      final earned = growth.takhtis >= (side == 0 ? 1 : 3);
      final wasEarned = from.takhtis >= (side == 0 ? 1 : 3);
      final t = !earned
          ? 0.0
          : wasEarned
          ? 1.0
          : reveal;
      fill(
        Path()
          ..moveTo(x - 14, 52)
          ..lineTo(x, 40)
          ..lineTo(x + 14, 52)
          ..lineTo(x + 10, 82)
          ..lineTo(x - 10, 82)
          ..close(),
        AppColors.primaryDark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 7, 55, 14, 20),
          const Radius.circular(3),
        ),
        paint
          ..style = PaintingStyle.fill
          ..color = Color.lerp(
            const Color(0xFFC4DFDB),
            AppColors.secondaryLight,
            t,
          )!,
      );
      fill(
        Path()
          ..moveTo(x - 7, 55)
          ..lineTo(x - 2, 55)
          ..lineTo(x - 3, 75)
          ..lineTo(x - 7, 73)
          ..close(),
        Colors.white.withValues(alpha: .52),
      );
      line(Offset(x - 12, 52), Offset(x + 12, 52), AppColors.secondary, 2);
      line(Offset(x - 7, 85), Offset(x + 7, 85), AppColors.secondary, 3);
    }

    for (var i = 0; i < 6; i++) {
      final left = i < 3;
      final x = left ? 41.0 + i * 48 : 463.0 + (i - 3) * 48;
      canvas.drawOval(
        Rect.fromLTWH(x - 16, 151, 44, 6),
        paint
          ..style = PaintingStyle.fill
          ..color = const Color(0x38617B6D),
      );
      fill(
        Path()
          ..moveTo(x - 18, 135)
          ..lineTo(x + 18, 135)
          ..lineTo(x + 14, 155)
          ..quadraticBezierTo(x, 159, x - 14, 155)
          ..close(),
        const Color(0xFFC4815D),
      );
      fill(
        Path()
          ..moveTo(x + 8, 135)
          ..lineTo(x + 18, 135)
          ..lineTo(x + 14, 155)
          ..lineTo(x + 4, 157)
          ..close(),
        const Color(0xFFAA6A4E),
      );
      canvas.drawOval(
        Rect.fromLTWH(x - 20, 131, 40, 9),
        paint..color = const Color(0xFFE1AB7A),
      );
      canvas.drawOval(
        Rect.fromLTWH(x - 16, 133, 32, 5),
        paint..color = const Color(0xFF75634A),
      );
      if (i < growth.plants) {
        final t = i < from.plants ? 1.0 : reveal;
        line(Offset(x, 137), Offset(x, 137 - 36 * t), AppColors.primary, 4);
        for (final direction in [-1.0, 1.0]) {
          final y = 136 - (direction < 0 ? 17 : 26) * t;
          fill(
            Path()
              ..moveTo(x, y + 5 * t)
              ..quadraticBezierTo(
                x + direction * 27 * t,
                y - 20 * t,
                x + direction * 22 * t,
                y + 3 * t,
              )
              ..quadraticBezierTo(
                x + direction * 10 * t,
                y + 14 * t,
                x,
                y + 5 * t,
              ),
            direction < 0 ? AppColors.primary : AppColors.primaryLight,
          );
        }
      }
    }
    for (var i = 0; i < growth.takhtis; i++) {
      final x = i < 5 ? 24.0 + i * 40 : 416.0 + (i - 5) * 40;
      final y = i.isEven ? 143.0 : 151.0;
      final t = i < from.takhtis ? 1.0 : reveal;
      final bloomY = 164 - (164 - y) * t;
      line(Offset(x, 164), Offset(x, bloomY), AppColors.primary, 2);
      for (var petal = 0; petal < 5; petal++) {
        final angle = petal * math.pi * 2 / 5 - math.pi / 2;
        canvas.drawCircle(
          Offset(x + math.cos(angle) * 6 * t, bloomY + math.sin(angle) * 6 * t),
          4.5 * t,
          paint
            ..style = PaintingStyle.fill
            ..color = AppColors.secondaryLight,
        );
      }
      canvas.drawCircle(
        Offset(x, bloomY),
        3 * t,
        paint..color = AppColors.secondaryDark,
      );
    }
    if (growth.takhtis >= 5) {
      final t = from.takhtis >= 5 ? 1.0 : reveal;
      canvas.drawOval(
        const Rect.fromLTWH(268, 139, 64, 15),
        paint
          ..style = PaintingStyle.fill
          ..color = AppColors.primaryDark,
      );
      canvas.drawOval(
        const Rect.fromLTWH(274, 140, 52, 8),
        paint..color = const Color(0xFF8CCFCB),
      );
      line(
        const Offset(300, 140),
        Offset(300, 113 - 12 * t),
        AppColors.primaryLight,
        4,
      );
      for (final direction in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(300, 114)
            ..quadraticBezierTo(
              300 + direction * 21 * t,
              91,
              300 + direction * 25 * t,
              136,
            ),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFF61ADA8),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CourtyardPainter oldDelegate) =>
      oldDelegate.growth.words != growth.words ||
      oldDelegate.growth.takhtis != growth.takhtis ||
      oldDelegate.reveal != reveal;
}
