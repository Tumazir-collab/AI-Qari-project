import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/shared/theme/app_colors.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  double contrast(Color a, Color b) {
    final values = [a.computeLuminance(), b.computeLuminance()]..sort();
    return (values.last + .05) / (values.first + .05);
  }

  test('lesson captions stay legible across their enabled tile surfaces', () {
    for (final group in QaidaColorGroup.values) {
      for (final surface in [
        AppColors.successContainer,
        AppColors.primaryContainer,
        AppColors.skyLight,
      ]) {
        expect(
          contrast(
            QaidaHurufColorResolver.transliterationColorForGroup(group),
            surface,
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
  test(
    'editable field outlines remain distinguishable against white cards',
    () {
      final border = AppTheme.light().inputDecorationTheme.enabledBorder!;
      expect(
        contrast(border.borderSide.color, Colors.white),
        greaterThanOrEqualTo(3),
      );
    },
  );
}
