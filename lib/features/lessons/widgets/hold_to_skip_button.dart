import 'package:flutter/material.dart';
import '../../../shared/widgets/buttons/hold_action.dart';
import '../../../shared/index.dart';

class HoldToSkipButton extends HoldAction {
  const HoldToSkipButton({required this.onSkip, this.enabled = true, super.key})
    : super(
        label: 'Skip word',
        tooltip: 'Skip word · hold for 2 seconds',
        title: 'Skip this word?',
        message:
            'It will stay red until you clear it with a passing recording. You can retry it later.',
        cancel: 'Keep practising',
        confirmLabel: 'Skip word',
      );

  final VoidCallback onSkip;
  @override
  final bool enabled;
  @override
  State<HoldToSkipButton> createState() => HoldActionState<HoldToSkipButton>();
  @override
  VoidCallback get onActivate => onSkip;
  @override
  EdgeInsets get padding => const EdgeInsets.symmetric(horizontal: 8);
  @override
  Widget buildIndicator(BuildContext context, double progress) {
    final color = enabled ? AppColors.primary : AppColors.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.skip_next_rounded, color: color),
              if (progress > 0)
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 2,
                    semanticsLabel: 'Skipping word',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          'Skip',
          style: AppTextStyles.labelMedium(context).copyWith(color: color),
        ),
      ],
    );
  }
}
