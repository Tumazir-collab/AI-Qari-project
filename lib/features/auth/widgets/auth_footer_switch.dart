import 'package:flutter/material.dart';
import '../../../shared/index.dart';

class AuthFooterSwitch extends StatelessWidget {
  const AuthFooterSwitch({
    required this.prompt,
    required this.actionLabel,
    required this.onTap,
    required this.primaryAction,
    super.key,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback onTap;
  final Widget primaryAction;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: primaryAction),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            prompt,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium(
              context,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: AppButton(
              label: actionLabel,
              onPressed: onTap,
              variant: AppButtonVariant.outlined,
              fullWidth: true,
            ),
          ),
        ],
      ),
    );
  }
}
