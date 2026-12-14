import 'package:flutter/material.dart';
import '../../theme/index.dart';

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
      child: CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
    );
  }
}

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
            Text(message!, style: AppTextStyles.mutedText(context)),
          ],
        ],
      ),
    );
  }
}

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

class AppPageLoading extends StatelessWidget {
  const AppPageLoading({this.message = 'Loading', super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    label: message,
    liveRegion: true,
    child: ExcludeSemantics(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _placeholder(48, width: 48, radius: 24),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _placeholder(16, width: 150),
                          const SizedBox(height: 8),
                          _placeholder(12, width: 100),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                _placeholder(126),
                const SizedBox(height: 24),
                for (var row = 0; row < 3; row++) ...[
                  Row(
                    children: [
                      _placeholder(48, width: 48),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _placeholder(14),
                            const SizedBox(height: 8),
                            FractionallySizedBox(
                              widthFactor: .62,
                              child: _placeholder(12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _placeholder(double height, {double? width, double radius = 12}) =>
      Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: AppColors.borderDefault,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
