import 'package:flutter/material.dart';
import '../../theme/index.dart';
import 'app_card.dart';

/// A stat/info display card for showing metrics and values.
/// Replaces FamilyStatTile, _InfoBox, and _SummaryBox patterns.
class AppStatCard extends StatelessWidget {
  const AppStatCard({
    required this.label,
    required this.value,
    this.icon,
    this.backgroundColor = AppColors.surfaceLight,
    this.borderColor = AppColors.borderLight,
    this.valueColor,
    this.labelColor,
    this.iconColor,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    super.key,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color? valueColor;
  final Color? labelColor;
  final Color? iconColor;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      padding: padding,
      onTap: onTap,
      child: icon != null
          ? Row(
              children: [
                Icon(
                  icon,
                  color: iconColor ?? AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.buttonIconSpacing),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.statLabel(context).copyWith(
                          color: labelColor ?? AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        value,
                        style: AppTextStyles.statValue(context).copyWith(
                          color: valueColor ?? AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppTextStyles.statValue(context).copyWith(
                    color: valueColor ?? AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  style: TextStyle(
                    color: labelColor ?? AppColors.textBody,
                  ),
                ),
              ],
            ),
    );
  }
}

/// A compact stat card for grid layouts (e.g., plan summaries).
class AppCompactStatCard extends StatelessWidget {
  const AppCompactStatCard({
    required this.label,
    required this.value,
    this.backgroundColor = AppColors.surfaceLight,
    this.borderColor = AppColors.borderLight,
    super.key,
  });

  final String label;
  final String value;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTextStyles.statValue(context),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(label),
        ],
      ),
    );
  }
}

/// A horizontal stat tile for list items.
class AppStatTile extends StatelessWidget {
  const AppStatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: AppSpacing.buttonIconSpacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.statLabel(context),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  value,
                  style: AppTextStyles.statValue(context),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}