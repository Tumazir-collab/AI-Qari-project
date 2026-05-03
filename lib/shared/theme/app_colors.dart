import 'package:flutter/material.dart';

/// Centralized color tokens for the AI.QARI app.
/// Uses an Islamic/Quran learning themed palette with warm, professional colors.
abstract final class AppColors {
  // Primary - Deep green for growth and learning
  static const primary = Color(0xFF1B5E20);
  static const primaryLight = Color(0xFF4CAF50);
  static const primaryDark = Color(0xFF0D3311);
  static const primaryContainer = Color(0xFFE8F5E9);

  // Secondary - Gold for achievement and excellence
  static const secondary = Color(0xFFD4AF37);
  static const secondaryLight = Color(0xFFE5C76B);
  static const secondaryDark = Color(0xFFA68B2B);
  static const secondaryContainer = Color(0xFFF5E6C8);

  // Surface - Light cream for warm, welcoming feel
  static const surface = Color(0xFFF5F5F0);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFFF0EEE6);

  // Error states
  static const error = Color(0xFFD32F2F);
  static const errorLight = Color(0xFFEF5350);
  static const errorContainer = Color(0xFFFFEBEE);

  // Success states
  static const success = Color(0xFF388E3C);
  static const successLight = Color(0xFF4CAF50);
  static const successContainer = Color(0xFFE8F5E9);

  // Warning states
  static const warning = Color(0xFFF57C00);
  static const warningLight = Color(0xFFFF9800);
  static const warningContainer = Color(0xFFFFF3E0);

  // Neutral - Gray scale for text and borders
  static const neutral50 = Color(0xFFFAFAFA);
  static const neutral100 = Color(0xFFF5F5F5);
  static const neutral200 = Color(0xFFE5E5E5);
  static const neutral300 = Color(0xFFD4D4D4);
  static const neutral400 = Color(0xFFA3A3A3);
  static const neutral500 = Color(0xFF737373);
  static const neutral600 = Color(0xFF525252);
  static const neutral700 = Color(0xFF404040);
  static const neutral800 = Color(0xFF262626);
  static const neutral900 = Color(0xFF171717);

  // Text colors
  static const textPrimary = Color(0xFF102E63);
  static const textSecondary = Color(0xFF24436F);
  static const textBody = Color(0xFF475467);
  static const textMuted = Color(0xFF667085);
  static const textHint = Color(0xFF98A2B3);

  // Border colors
  static const borderLight = Color(0xFFE4E9E6);
  static const borderDefault = Color(0xFFD0D5DD);
  static const borderDark = Color(0xFF98A2B3);

  // Shadow colors
  static const shadowLight = Color(0xFF173B29);
  static const shadowDefault = Color(0xFF1D6E36);

  // Auth screen specific
  static const authBackground = Color(0xFFF6FAF7);
  static const authCardShadow = Color(0xFF173B29);

  // Social divider
  static const socialDivider = Color(0xFFE1D3C5);
  static const socialStar = Color(0xFFF9B51B);

  // Google/Apple button colors
  static const googleBlue = Color(0xFF4285F4);
  static const appleBlack = Color(0xFF000000);

  /// Generates a ColorScheme from AppColors for Material 3 theme.
  static ColorScheme colorScheme() {
    return ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryContainer,
      onPrimaryContainer: primaryDark,
      secondary: secondary,
      onSecondary: Colors.white,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: secondaryDark,
      error: error,
      onError: Colors.white,
      errorContainer: errorContainer,
      onErrorContainer: error,
      surface: surfaceLight,
      onSurface: textPrimary,
      surfaceContainerHighest: surface,
    );
  }
}