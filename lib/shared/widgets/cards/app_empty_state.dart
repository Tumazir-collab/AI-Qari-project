import 'package:flutter/material.dart';
import '../../theme/index.dart';
import 'app_card.dart';

class AppEmptyState extends AppEmptyMessage {
  const AppEmptyState({
    required super.message,
    super.icon,
    super.illustrationAsset,
    super.iconSize,
    this.actionLabel,
    this.onAction,
    this.backgroundColor = AppColors.surfaceLight,
    this.borderColor = AppColors.borderLight,
    super.key,
  });
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => AppCard(
    backgroundColor: backgroundColor,
    borderColor: borderColor,
    padding: const EdgeInsets.all(AppSpacing.cardPaddingLarge),
    child: _content(context, actionLabel: actionLabel, onAction: onAction),
  );
}

class AppEmptyMessage extends StatelessWidget {
  const AppEmptyMessage({
    required this.message,
    this.icon,
    this.illustrationAsset,
    this.iconSize = 48,
    super.key,
  });

  final String message;
  final IconData? icon;
  final String? illustrationAsset;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.sectionSpacingLarge),
    child: _content(context),
  );

  Widget _content(
    BuildContext context, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (illustrationAsset != null) ...[
        Image.asset(
          illustrationAsset!,
          height: 132,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
        const SizedBox(height: AppSpacing.md),
      ] else if (icon != null) ...[
        Icon(icon, size: iconSize, color: AppColors.textMuted),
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
          child: Text(actionLabel, style: AppTextStyles.linkText(context)),
        ),
      ],
    ],
  );
}
