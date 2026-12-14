import 'package:flutter/material.dart';
import 'app_colors.dart';

abstract final class AppTextStyles {
  static const qaidaArabicFontFamily = 'AmiriQuran';
  // Preserve Urdu letter forms in the first two Takhtis.
  static const qaidaArabicFontFallback = ['NotoNaskhArabic'];

  static TextStyle _heading(TextStyle? style, [double? height]) =>
      style?.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        height: height,
      ) ??
      const TextStyle();

  static TextStyle displaySmall(BuildContext context) =>
      _heading(Theme.of(context).textTheme.displaySmall, 1.05);

  static TextStyle headlineSmall(BuildContext context) =>
      _heading(Theme.of(context).textTheme.headlineSmall, 1.15);

  static TextStyle headlineMedium(BuildContext context) =>
      _heading(Theme.of(context).textTheme.headlineMedium, 1.12);

  static TextStyle titleLarge(BuildContext context) =>
      _heading(Theme.of(context).textTheme.titleLarge, 1.18);

  static TextStyle titleMedium(BuildContext context) =>
      _heading(Theme.of(context).textTheme.titleMedium, 1.2);

  static TextStyle titleSmall(BuildContext context) =>
      _heading(Theme.of(context).textTheme.titleSmall);

  static TextStyle bodyLarge(BuildContext context) =>
      Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: AppColors.textBody,
        height: 1.45,
      ) ??
      const TextStyle();

  static TextStyle bodyMedium(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: AppColors.textBody,
        height: 1.4,
      ) ??
      const TextStyle();

  static TextStyle bodySmall(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: AppColors.textMuted) ??
      const TextStyle();

  static TextStyle labelLarge(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge?.copyWith(
        color: AppColors.textBody,
        fontWeight: FontWeight.w600,
      ) ??
      const TextStyle();

  static TextStyle labelMedium(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium?.copyWith(
        color: AppColors.textMuted,
        fontWeight: FontWeight.w600,
      ) ??
      const TextStyle();

  static TextStyle labelSmall(BuildContext context) =>
      Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: AppColors.textHint) ??
      const TextStyle();

  static TextStyle authTitle(BuildContext context) =>
      displaySmall(context).copyWith(fontSize: 28, height: 1.15);

  static TextStyle authSubtitle(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ) ??
      const TextStyle();

  static TextStyle buttonLabel(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w700,
      ) ??
      const TextStyle();

  static TextStyle statValue(BuildContext context) =>
      _heading(Theme.of(context).textTheme.titleLarge);

  static TextStyle statLabel(BuildContext context) =>
      bodySmall(context).copyWith(fontWeight: FontWeight.w600);

  static TextStyle errorText(BuildContext context) =>
      bodySmall(context).copyWith(color: AppColors.error);

  static TextStyle successText(BuildContext context) =>
      bodyMedium(context).copyWith(color: AppColors.success);

  static TextStyle mutedText(BuildContext context) =>
      bodyMedium(context).copyWith(color: AppColors.textMuted);

  static TextStyle linkText(BuildContext context) =>
      titleMedium(context).copyWith(color: AppColors.primary);
}
