import 'package:flutter/material.dart';

import '../../theme/index.dart';

class AppButtonGroup extends StatelessWidget {
  const AppButtonGroup({
    required this.children,
    this.axis = Axis.horizontal,
    super.key,
  });

  static Axis forTextScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Axis.vertical
      : Axis.horizontal;

  static Axis forWidth(
    BuildContext context,
    double width, {
    double minimum = 300,
  }) => width < minimum * MediaQuery.textScalerOf(context).scale(1)
      ? Axis.vertical
      : Axis.horizontal;

  final List<Widget> children;
  final Axis axis;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Flex(
      direction: axis,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [for (final child in children) Expanded(child: child)],
    ),
  );
}
