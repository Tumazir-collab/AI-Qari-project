import 'package:ai_qari_project/features/lessons/widgets/model_comparison_cards.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final heard in ['', '   ', 'ءَلِف']) {
    testWidgets(
      'empty English fallback and actual phonemes use their own typography: $heard',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: ModelComparisonCards(
                  showComparison: true,
                  result: {
                    'status': 'ok',
                    'verdict': 'uncertain',
                    'observed_phonemes': heard,
                  },
                ),
              ),
            ),
          ),
        );
        final text = tester.widget<SelectableText>(
          find.byType(SelectableText).first,
        );
        if (heard.trim().isEmpty) {
          expect(text.data, 'No clear sounds recognized');
          expect(text.textDirection, TextDirection.ltr);
          expect(text.style?.fontFamily, isNot('NotoNaskhArabic'));
          expect(text.style!.fontSize!, lessThanOrEqualTo(18));
        } else {
          expect(text.data, heard);
          expect(text.textDirection, TextDirection.rtl);
          expect(text.style?.fontFamily, 'NotoNaskhArabic');
          expect(text.style?.fontSize, 26);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
