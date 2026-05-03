import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A consistent loading indicator for the app.
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({
    this.size = AppLoadingSize.standard,
    this.color = AppColors.primary,
    this.strokeWidth = 4.0,
    super.key,
  });

  final AppLoadingSize size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.diameter,
      height: size.diameter,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        color: color,
      ),
    );
  }
}

/// A centered loading indicator for full-screen loading states.
class AppCenteredLoading extends StatelessWidget {
  const AppCenteredLoading({
    this.size = AppLoadingSize.standard,
    this.color = AppColors.primary,
    this.message,
    super.key,
  });

  final AppLoadingSize size;
  final Color color;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLoadingIndicator(size: size, color: color),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              message!,
              style: AppTextStyles.mutedText(context),
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading size options.
enum AppLoadingSize {
  small(16, 2.0),
  compact(18, 2.0),
  standard(24, 2.5),
  large(36, 3.0),
  extraLarge(48, 4.0);

  const AppLoadingSize(this.diameter, this.strokeWidth);

  final double diameter;
  final double strokeWidth;
}

/// A loading overlay for blocking interactions during async operations.
class AppLoadingOverlay extends StatelessWidget {
  const AppLoadingOverlay({
    required this.loading,
    required this.child,
    this.size = AppLoadingSize.large,
    this.color = AppColors.primary,
    super.key,
  });

  final bool loading;
  final Widget child;
  final AppLoadingSize size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (loading)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: AppCenteredLoading(size: size, color: color),
            ),
          ),
      ],
    );
  }
}