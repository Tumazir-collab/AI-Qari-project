import 'package:flutter/material.dart';

/// Announce the target step while the bar animates.
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({
    required this.value,
    required this.semanticsLabel,
    this.minHeight = 4,
    this.color,
    this.backgroundColor,
    this.borderRadius,
    super.key,
  });

  final double value, minHeight;
  final String semanticsLabel;
  final Color? color, backgroundColor;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    Widget indicator(double displayed) => LinearProgressIndicator(
      value: displayed,
      semanticsLabel: semanticsLabel,
      semanticsValue: '${(value * 100).round()}',
      color: color,
      backgroundColor: backgroundColor,
      minHeight: minHeight,
      borderRadius: borderRadius,
    );

    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled ||
        !(ModalRoute.isCurrentOf(context) ?? true)) {
      return indicator(value);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (_, displayed, _) => indicator(displayed),
    );
  }
}
