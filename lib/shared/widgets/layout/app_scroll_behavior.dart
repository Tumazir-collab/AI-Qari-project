import 'package:flutter/material.dart';
import '../../theme/index.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => _EndOfScrollPulse(axisDirection: details.direction, child: child);
}

class _EndOfScrollPulse extends StatefulWidget {
  const _EndOfScrollPulse({required this.axisDirection, required this.child});
  final AxisDirection axisDirection;
  final Widget child;
  @override
  State<_EndOfScrollPulse> createState() => _EndOfScrollPulseState();
}

class _EndOfScrollPulseState extends State<_EndOfScrollPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _intensity = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 20,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 80,
    ),
  ]).animate(_controller);

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        widget.axisDirection != AxisDirection.down ||
        notification.metrics.maxScrollExtent <=
            notification.metrics.minScrollExtent ||
        MediaQuery.disableAnimationsOf(context)) {
      return false;
    }
    final clamped =
        notification is OverscrollNotification &&
        notification.overscroll > 0 &&
        (notification.dragDetails != null || notification.velocity == 0);
    final bouncing =
        notification is ScrollUpdateNotification &&
        notification.dragDetails != null &&
        notification.metrics.pixels > notification.metrics.maxScrollExtent;
    if ((clamped || bouncing) && !_controller.isAnimating) {
      _controller.forward(from: 0);
    }
    return false; // Allow pull-to-refresh to receive this notification.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Stack(
          children: [
            widget.child,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 28,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: AnimatedBuilder(
                    animation: _intensity,
                    builder: (context, _) => Opacity(
                      key: const ValueKey('scroll-end-pulse'),
                      opacity: _intensity.value,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.primary.withValues(alpha: 0),
                              AppColors.primary.withValues(alpha: .31),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
