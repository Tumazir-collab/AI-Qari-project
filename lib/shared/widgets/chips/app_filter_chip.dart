import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A styled filter chip for selection (e.g., study days).
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.selectedIcon,
    this.color = AppColors.primary,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;
  final IconData? selectedIcon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      selected: selected,
      label: Text(label),
      onSelected: onSelected,
      avatar: icon != null
          ? Icon(
              selected ? (selectedIcon ?? icon) : icon,
              size: 18,
              color: selected ? color : AppColors.textMuted,
            )
          : null,
      selectedColor: color.withValues(alpha: 0.15),
      checkmarkColor: color,
      backgroundColor: AppColors.surfaceLight,
      side: BorderSide(
        color: selected ? color : AppColors.borderDefault,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      labelStyle: TextStyle(
        color: selected ? color : AppColors.textBody,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}

/// A chip group for displaying multiple selectable options.
class AppFilterChipGroup extends StatelessWidget {
  const AppFilterChipGroup({
    required this.chips,
    required this.selectedIndices,
    required this.onChanged,
    this.spacing = AppSpacing.sm,
    this.runSpacing = AppSpacing.sm,
    super.key,
  });

  final List<String> chips;
  final Set<int> selectedIndices;
  final ValueChanged<int> onChanged;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: spacing,
      runSpacing: runSpacing,
      children: [
        for (int i = 0; i < chips.length; i++)
          AppFilterChip(
            label: chips[i],
            selected: selectedIndices.contains(i),
            onSelected: (_) => onChanged(i),
          ),
      ],
    );
  }
}

/// A styled choice chip for single selection.
class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.color = AppColors.primary,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Icon(
                icon,
                size: 18,
                color: selected ? color : AppColors.textMuted,
              ),
            ),
          Text(label),
        ],
      ),
      onSelected: (_) => onSelected(),
      selectedColor: color.withValues(alpha: 0.15),
      backgroundColor: AppColors.surfaceLight,
      side: BorderSide(
        color: selected ? color : AppColors.borderDefault,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      labelStyle: TextStyle(
        color: selected ? color : AppColors.textBody,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}

/// A styled input chip for displaying selected values with removal.
class AppInputChip extends StatelessWidget {
  const AppInputChip({
    required this.label,
    required this.onDeleted,
    this.icon,
    this.color = AppColors.primary,
    this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onDeleted;
  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(label),
      avatar: icon != null
          ? Icon(icon, size: 18, color: color)
          : null,
      onDeleted: onDeleted,
      onPressed: onPressed,
      deleteIconColor: AppColors.textMuted,
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
  }
}