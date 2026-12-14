import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../shared/theme/index.dart';
import '../shared/widgets/misc/qari_mascot.dart';

class BrandedSplashScreen extends StatefulWidget {
  const BrandedSplashScreen({
    this.onGreetingFinished,
    this.launchFrameReady = true,
    super.key,
  });

  final VoidCallback? onGreetingFinished;
  final bool launchFrameReady;

  @override
  State<BrandedSplashScreen> createState() => _BrandedSplashScreenState();
}

class _BrandedSplashScreenState extends State<BrandedSplashScreen>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncEntrance();
  }

  @override
  void didUpdateWidget(covariant BrandedSplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.launchFrameReady != widget.launchFrameReady) _syncEntrance();
  }

  void _syncEntrance() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else if (widget.launchFrameReady && _entrance.isDismissed) {
      _entrance.forward();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onGreetingFinished?.call();
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.appBackground,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final diameter = math.min(
            258.0,
            math.min(bounds.maxWidth * .67, bounds.maxHeight * .43),
          );
          final centerY = bounds.maxHeight / 2;
          // Match the 143-point native disk, accounting for its 2% clear inset.
          final openingSize = math.min(151.0, diameter);
          return AnimatedBuilder(
            animation: _entrance,
            child: _CourtyardSeal(
              diameter: diameter,
              animate: widget.launchFrameReady,
            ),
            builder: (context, seal) {
              final reveal = const Interval(
                .04,
                .65,
                curve: Curves.easeInOutCubic,
              ).transform(_entrance.value);
              final label = const Interval(
                .27,
                .68,
                curve: Curves.easeOut,
              ).transform(_entrance.value);
              final markSize = lerpDouble(
                openingSize,
                diameter * .245,
                reveal,
              )!;
              final markY = centerY + diameter * .245 * reveal;
              return Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: centerY - diameter * .66,
                    child: Opacity(
                      opacity: reveal,
                      child: Transform.scale(
                        scale: .86 + .14 * reveal,
                        child: seal,
                      ),
                    ),
                  ),
                  Positioned(
                    top: markY - markSize / 2,
                    child: Container(
                      width: markSize,
                      height: markSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(
                          0xFFFFF8E7,
                        ).withValues(alpha: reveal),
                        border: Border.all(
                          color: const Color(
                            0xFFC9AC75,
                          ).withValues(alpha: reveal),
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(2 * reveal),
                        child: Image.asset(
                          AppAssets.splashMark,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: centerY + diameter * .397,
                    bottom: 0,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Semantics(
                            header: true,
                            child: Opacity(
                              opacity: label,
                              alwaysIncludeSemantics: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'AI.QARI',
                                  style: const TextStyle(
                                    fontFamily: 'Merienda',
                                    fontSize: 30,
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_entrance.isCompleted) ...[
                            const SizedBox(height: 12),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                'Opening your learning space…',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: AppColors.textBody),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _CourtyardSeal extends StatelessWidget {
  const _CourtyardSeal({required this.diameter, required this.animate});
  final double diameter;
  final bool animate;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: SvgPicture.asset(
            'assets/icons/splash-courtyard.svg',
            excludeFromSemantics: true,
          ),
        ),
        Positioned(
          top: diameter * .01,
          child: QariMascot(
            mood: QariMascotMood.greeting,
            animate: animate,
            loop: false,
            width: diameter * .92,
            height: diameter * .92,
          ),
        ),
      ],
    ),
  );
}
