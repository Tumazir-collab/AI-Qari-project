import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Centralized typography styles for consistent text styling.
abstract final class AppTextStyles {
  // Display styles - for large headlines
  static TextStyle displaySmall(BuildContext context) =>
      Theme.of(context).textTheme.displaySmall?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w900,
        height: 1.0,
      ) ?? const TextStyle();

  // Headline styles - for screen titles
  static TextStyle headlineSmall(BuildContext context) =>
      Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w800,
      ) ?? const TextStyle();

  static TextStyle headlineMedium(BuildContext context) =>
      Theme.of(context).textTheme.headlineMedium?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w800,
      ) ?? const TextStyle();

  // Title styles - for section headers
  static TextStyle titleLarge(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w800,
      ) ?? const TextStyle();

  static TextStyle titleMedium(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
      ) ?? const TextStyle();

  static TextStyle titleSmall(BuildContext context) =>
      Theme.of(context).textTheme.titleSmall?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
      ) ?? const TextStyle();

  // Body styles - for content text
  static TextStyle bodyLarge(BuildContext context) =>
      Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: AppColors.textBody,
      ) ?? const TextStyle();

  static TextStyle bodyMedium(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: AppColors.textBody,
      ) ?? const TextStyle();

  static TextStyle bodySmall(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
        color: AppColors.textMuted,
      ) ?? const TextStyle();

  // Label styles - for form labels and captions
  static TextStyle labelLarge(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge?.copyWith(
        color: AppColors.textBody,
        fontWeight: FontWeight.w600,
      ) ?? const TextStyle();

  static TextStyle labelMedium(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium?.copyWith(
        color: AppColors.textMuted,
        fontWeight: FontWeight.w600,
      ) ?? const TextStyle();

  static TextStyle labelSmall(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.textHint,
      ) ?? const TextStyle();

  // Specialized styles
  static TextStyle authTitle(BuildContext context) =>
      displaySmall(context);

  static TextStyle authSubtitle(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ) ?? const TextStyle();

  static TextStyle buttonLabel(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w900,
      ) ?? const TextStyle();

  static TextStyle statValue(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w800,
      ) ?? const TextStyle();

  static TextStyle statLabel(BuildContext context) =>
      bodySmall(context).copyWith(
        fontWeight: FontWeight.w600,
      );

  static TextStyle errorText(BuildContext context) =>
      bodySmall(context).copyWith(
        color: AppColors.error,
      );

  static TextStyle successText(BuildContext context) =>
      bodyMedium(context).copyWith(
        color: AppColors.success,
      );

  static TextStyle mutedText(BuildContext context) =>
      bodyMedium(context).copyWith(
        color: AppColors.textMuted,
      );

  static TextStyle linkText(BuildContext context) =>
      titleMedium(context).copyWith(
        color: AppColors.primary,
      );
}