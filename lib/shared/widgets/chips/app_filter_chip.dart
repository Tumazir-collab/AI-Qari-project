import 'package:flutter/material.dart';
import '../../theme/index.dart';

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
      selectedColor: color.withValues(alpha: 0.14),
      checkmarkColor: color,
      backgroundColor: AppColors.surfaceLight,
      side: BorderSide(color: selected ? color : AppColors.borderDefault),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      labelStyle: TextStyle(
        color: selected ? color : AppColors.textBody,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
    );
  }
}
