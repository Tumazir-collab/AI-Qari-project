import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../shared/widgets/misc/qari_mascot.dart';
import '../../../shared/theme/app_colors.dart';
import 'takhti_journey_marker.dart';

class JourneyBushNode extends StatelessWidget {
  const JourneyBushNode({
    required this.number,
    required this.current,
    required this.mastered,
    required this.locked,
    required this.compact,
    required this.onTap,
    this.childId,
    super.key,
  });
  final int number;
  final bool current, mastered, locked, compact;
  final VoidCallback? onTap;
  final String? childId;

  // The guide clears the foliage during frames 60–165 of 240.
  static final _hintOpacity = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 8),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 89),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 8),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 75),
  ]);

  @override
  Widget build(BuildContext context) {
    final width = compact ? 100.0 : 156.0;
    final height = compact ? 68.0 : 120.0;
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('takhti-node-$number'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              if (current)
                Positioned.fill(
                  child: QariMascot(
                    key: ValueKey('takhti-guide-$number'),
                    mood: QariMascotMood.peek,
                    width: width,
                    height: height,
                    sceneBuilder: (artwork, progress) => Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        ClipRect(
                          clipper: const _FoliageLineClipper(),
                          child: Transform.translate(
                            offset: Offset(0, compact ? 3 : 7),
                            child: artwork,
                          ),
                        ),
                        if (onTap != null &&
                            MediaQuery.textScalerOf(context).scale(1) <= 1.35)
                          Positioned(
                            top: compact ? -8 : 0,
                            right: compact ? -46 : -30,
                            width: 78,
                            child: FadeTransition(
                              opacity: _hintOpacity.animate(progress),
                              child: const _ThoughtCloud(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SvgPicture.asset(
                  'assets/icons/journey_planter.svg',
                  height: height * .53,
                  fit: BoxFit.fill,
                  colorFilter: locked
                      ? const ColorFilter.mode(
                          Color(0x4477A98B),
                          BlendMode.srcATop,
                        )
                      : null,
                  excludeFromSemantics: true,
                ),
              ),
              Positioned(
                bottom: 2,
                child: TakhtiJourneyMarker(
                  childId: childId,
                  number: number,
                  mastered: mastered,
                  locked: locked,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThoughtCloud extends StatelessWidget {
  const _ThoughtCloud();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: const _ThoughtCloudPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 18),
        child: Text(
          'Tap me',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _ThoughtCloudPainter extends CustomPainter {
  const _ThoughtCloudPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height - 12;
    final cloud = Path()
      ..moveTo(w * .16, h * .8)
      ..cubicTo(-w * .02, h * .82, -w * .04, h * .38, w * .1, h * .3)
      ..cubicTo(w * .06, h * .08, w * .24, -h * .08, w * .38, h * .12)
      ..cubicTo(w * .5, -h * .08, w * .72, 0, w * .75, h * .18)
      ..cubicTo(w * .94, h * .08, w * 1.04, h * .36, w * .92, h * .53)
      ..cubicTo(w * 1.04, h * .8, w * .8, h * 1.04, w * .65, h * .87)
      ..cubicTo(w * .5, h * 1.08, w * .28, h * 1.02, w * .27, h * .83)
      ..close();
    final fill = Paint()..color = Colors.white;
    canvas.drawPath(cloud, fill);
    canvas.drawPath(
      cloud,
      Paint()
        ..color = AppColors.borderDefault
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(Offset(w * .25, h + 5), 3.5, fill);
    canvas.drawCircle(Offset(w * .18, h + 10), 2, fill);
  }

  @override
  bool shouldRepaint(_ThoughtCloudPainter oldDelegate) => false;
}

class _FoliageLineClipper extends CustomClipper<Rect> {
  const _FoliageLineClipper();
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height * .80);
  @override
  bool shouldReclip(_FoliageLineClipper oldClipper) => false;
}
