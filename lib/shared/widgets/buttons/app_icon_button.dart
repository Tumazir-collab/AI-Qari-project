import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A reusable icon button with consistent styling.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.backgroundColor,
    this.size = AppIconButtonSize.standard,
    this.variant = AppIconButtonVariant.standard,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final Color? backgroundColor;
  final AppIconButtonSize size;
  final AppIconButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: size.iconSize, color: _getIconColor(context));

    if (tooltip != null) {
      return Tooltip(
        message: tooltip!,
        child: _buildButton(iconWidget),
      );
    }

    return _buildButton(iconWidget);
  }

  Widget _buildButton(Widget iconWidget) {
    switch (variant) {
      case AppIconButtonVariant.standard:
        return IconButton(
          onPressed: onPressed,
          icon: iconWidget,
          style: IconButton.styleFrom(
            backgroundColor: backgroundColor,
          ),
        );
      case AppIconButtonVariant.filled:
        return IconButton.filled(
          onPressed: onPressed,
          icon: iconWidget,
          style: IconButton.styleFrom(
            backgroundColor: backgroundColor ?? AppColors.primary,
          ),
        );
      case AppIconButtonVariant.filledTonal:
        return IconButton.filledTonal(
          onPressed: onPressed,
          icon: iconWidget,
          style: IconButton.styleFrom(
            backgroundColor: backgroundColor,
          ),
        );
      case AppIconButtonVariant.outlined:
        return IconButton.outlined(
          onPressed: onPressed,
          icon: iconWidget,
          style: IconButton.styleFrom(
            backgroundColor: backgroundColor,
          ),
        );
    }
  }

  Color _getIconColor(BuildContext context) {
    if (color != null) return color!;
    if (variant == AppIconButtonVariant.filled) return Colors.white;
    return AppColors.primary;
  }
}

/// Icon button size options.
enum AppIconButtonSize {
  small(16),
  standard(24),
  large(28);

  const AppIconButtonSize(this.iconSize);

  final double iconSize;
}

/// Icon button variant options.
enum AppIconButtonVariant {
  standard,
  filled,
  filledTonal,
  outlined,
}