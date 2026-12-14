import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF126B5B);
  static const primaryLight = Color(0xFF328F7B);
  static const primaryDark = Color(0xFF0B4E42);
  static const primaryContainer = Color(0xFFEDF7F8);

  static const secondary = Color(0xFFD9A441);
  static const secondaryLight = Color(0xFFFFD875);
  static const secondaryDark = Color(0xFF825B11);
  static const secondaryContainer = Color(0xFFEDF7F8);

  static const accent = Color(0xFFFF7A6B);
  static const accentLight = Color(0xFFFFB0A6);
  static const accentContainer = Color(0xFFFFE8E4);

  static const sky = Color(0xFF5AA9E6);
  static const skyLight = Color(0xFFEDF2EB);
  static const lavender = Color(0xFFE9E5FF);

  static const appBackground = Color(0xFFEDF7F8);
  static const surface = Color(0xFFEDF7F8);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFFDDEBEC);

  static const error = Color(0xFFD64545);
  static const errorLight = Color(0xFFFF7777);
  static const errorContainer = Color(0xFFFFE6E6);

  static const success = Color(0xFF1B9A72);
  static const successLight = Color(0xFF55D3A9);
  static const successContainer = Color(0xFFE4FAF1);

  static const warning = Color(0xFFE99B22);
  static const warningLight = Color(0xFFFFC46C);
  static const warningContainer = Color(0xFFEDF7F8);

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

  static const textPrimary = Color(0xFF203B35);
  static const textSecondary = Color(0xFF3E5850);
  static const textBody = Color(0xFF53645D);
  static const textMuted = Color(0xFF5F6F66);
  static const textHint = Color(0xFF69776E);

  static const borderLight = Color(0xFFCADFE1);
  static const borderDefault = Color(0xFFADC7CA);
  static const borderDark = Color(0xFF8F9D91);

  static const shadowLight = Color(0xFF2C506B);
  static const shadowDefault = Color(0xFF126B5B);

  static const authBackground = appBackground;
  static const authCardShadow = Color(0xFF2C506B);

  static ColorScheme colorScheme() {
    return ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryContainer,
      onPrimaryContainer: primaryDark,
      secondary: secondary,
      onSecondary: textPrimary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: secondaryDark,
      tertiary: accent,
      onTertiary: Colors.white,
      tertiaryContainer: accentContainer,
      onTertiaryContainer: Color(0xFF78271F),
      error: error,
      onError: Colors.white,
      errorContainer: errorContainer,
      onErrorContainer: error,
      surface: surfaceLight,
      onSurface: textPrimary,
      surfaceContainerHighest: surface,
      outline: borderDefault,
      outlineVariant: borderLight,
    );
  }
}
