import 'package:flutter/material.dart';
import '../../../shared/index.dart';

class AuthFooterSwitch extends StatelessWidget {
  const AuthFooterSwitch({
    required this.prompt,
    required this.actionLabel,
    required this.onTap,
    super.key,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        Icon(Icons.favorite_rounded, color: const Color(0xFFFF6F7F), size: 18),
        Text(
          prompt,
          style: AppTextStyles.bodyMedium(context).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            actionLabel,
            style: AppTextStyles.titleMedium(context).copyWith(
              color: const Color(0xFF7A4CE8),
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}