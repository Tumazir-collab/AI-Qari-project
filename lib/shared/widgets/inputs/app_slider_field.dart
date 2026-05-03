import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A slider field with label and value display.
class AppSliderField extends StatelessWidget {
  const AppSliderField({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
    this.showValue = true,
    super.key,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String suffix;
  final ValueChanged<double> onChanged;
  final bool showValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.titleSmall(context),
                ),
              ),
              if (showValue)
                Text(
                  suffix,
                  style: AppTextStyles.bodyMedium(context),
                ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: suffix,
            onChanged: onChanged,
            activeColor: AppColors.primary,
            inactiveColor: AppColors.neutral200,
          ),
        ],
      ),
    );
  }
}

/// A compact slider field for inline use.
class AppCompactSliderField extends StatelessWidget {
  const AppCompactSliderField({
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
    super.key,
  });

  final double value;
  final double min;
  final double max;
  final int divisions;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: suffix,
            onChanged: onChanged,
            activeColor: AppColors.primary,
            inactiveColor: AppColors.neutral200,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          suffix,
          style: AppTextStyles.bodyMedium(context).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}