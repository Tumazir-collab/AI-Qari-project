import 'package:flutter/material.dart';
import '../../theme/index.dart';
import 'app_card.dart';

/// An empty state placeholder for when there's no data to display.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.message,
    this.icon,
    this.iconSize = 48,
    this.actionLabel,
    this.onAction,
    this.backgroundColor = AppColors.surfaceLight,
    this.borderColor = AppColors.borderLight,
    super.key,
  });

  final String message;
  final IconData? icon;
  final double iconSize;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      padding: const EdgeInsets.all(AppSpacing.cardPaddingLarge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: iconSize,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.mutedText(context),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: AppTextStyles.linkText(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A simple empty state message without a card wrapper.
class AppEmptyMessage extends StatelessWidget {
  const AppEmptyMessage({
    required this.message,
    this.icon,
    this.iconSize = 48,
    super.key,
  });

  final String message;
  final IconData? icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sectionSpacingLarge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: iconSize,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.mutedText(context),
          ),
        ],
      ),
    );
  }
}