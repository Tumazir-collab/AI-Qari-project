import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../models/pronunciation_result.dart';

/// Suggestions are based on written rules, not measured articulation.
class MakharijGuidance extends StatelessWidget {
  const MakharijGuidance({required this.result, super.key});
  final PronunciationResult result;

  @override
  Widget build(BuildContext context) {
    if (result.makharijHints.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Suggested Makharij focus',
            style: AppTextStyles.titleMedium(context),
          ),
          for (final hint in result.makharijHints) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              hint,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontFamilyFallback: ['NotoNaskhArabic'],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
