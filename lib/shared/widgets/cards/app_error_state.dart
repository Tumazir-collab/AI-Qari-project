import 'package:flutter/material.dart';
import '../buttons/index.dart';
import '../../theme/index.dart';

Widget appSafeErrorState({
  required Object error,
  required String debugContext,
  required String message,
  required VoidCallback onRetry,
}) {
  debugPrint('[$debugContext] $error');
  return AppErrorState(message: message, onRetry: onRetry);
}

class AppErrorState extends StatelessWidget {
  const AppErrorState({
    required this.message,
    required this.onRetry,
    this.icon = Icons.error_outline_rounded,
    this.iconSize = 48,
    this.retryLabel = 'Retry',
    super.key,
  });

  final String message;
  final VoidCallback onRetry;
  final IconData icon;
  final double iconSize;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: iconSize, color: AppColors.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.errorText(context),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: retryLabel,
              onPressed: onRetry,
              iconData: Icons.refresh_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class AppInlineError extends StatelessWidget {
  const AppInlineError({
    required this.message,
    this.onRetry,
    this.retryLabel = 'Retry',
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.std),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(message, style: AppTextStyles.errorText(context)),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(retryLabel)),
        ],
      ),
    );
  }
}
