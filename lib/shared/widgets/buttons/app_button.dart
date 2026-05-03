import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// Button variants for consistent styling throughout the app.
enum AppButtonVariant {
  filled,
  filledTonal,
  outlined,
  text,
}

/// A reusable button component with consistent styling and variants.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.filled,
    this.loading = false,
    this.icon,
    this.trailingIcon,
    this.leadingIcon,
    this.iconData,
    this.fullWidth = false,
    this.size = AppButtonSize.standard,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool loading;
  final Widget? icon;
  final Widget? trailingIcon;
  final Widget? leadingIcon;
  final IconData? iconData;
  final bool fullWidth;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final buttonChild = _buildButtonChild(context);
    final buttonStyle = _buildButtonStyle();

    switch (variant) {
      case AppButtonVariant.filled:
        return SizedBox(
          width: fullWidth ? double.infinity : null,
          height: size.height,
          child: FilledButton(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.filledTonal:
        return SizedBox(
          width: fullWidth ? double.infinity : null,
          height: size.height,
          child: FilledButton.tonal(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.outlined:
        return SizedBox(
          width: fullWidth ? double.infinity : null,
          height: size.height,
          child: OutlinedButton(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.text:
        return SizedBox(
          width: fullWidth ? double.infinity : null,
          height: size.height,
          child: TextButton(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
    }
  }

  Widget _buildButtonChild(BuildContext context) {
    if (loading) {
      return SizedBox(
        width: size.iconSize,
        height: size.iconSize,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: variant == AppButtonVariant.filled ? Colors.white : AppColors.primary,
        ),
      );
    }

    if (trailingIcon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: variant == AppButtonVariant.filled ? Colors.white : AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.buttonIconSpacing),
          trailingIcon!,
        ],
      );
    }

    if (leadingIcon != null || iconData != null || icon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          leadingIcon ?? Icon(iconData ?? icon as IconData?, size: size.iconSize),
          if (leadingIcon != null || iconData != null || icon != null)
            const SizedBox(width: AppSpacing.buttonSpacing),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: variant == AppButtonVariant.filled ? Colors.white : AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      label,
      maxLines: 1,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: variant == AppButtonVariant.filled ? Colors.white : AppColors.primary,
      ),
    );
  }

  ButtonStyle _buildButtonStyle() {
    switch (variant) {
      case AppButtonVariant.filled:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 8,
          shadowColor: AppColors.shadowDefault.withValues(alpha: 0.32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.authButton),
          ),
        );
      case AppButtonVariant.filledTonal:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.primaryContainer,
          foregroundColor: AppColors.primaryDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        );
      case AppButtonVariant.outlined:
        return OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: BorderSide(color: AppColors.borderDefault),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        );
      case AppButtonVariant.text:
        return TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        );
    }
  }
}

/// Button size options.
enum AppButtonSize {
  small(40, 16),
  standard(62, 24),
  large(70, 28);

  const AppButtonSize(this.height, this.iconSize);

  final double height;
  final double iconSize;
}

/// A specialized primary button with trailing arrow icon for auth screens.
class AppPrimaryAuthButton extends StatelessWidget {
  const AppPrimaryAuthButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppButtonSize.standard.height,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 8,
          shadowColor: AppColors.shadowDefault.withValues(alpha: 0.32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.authButton),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.buttonIconSpacing),
                  const CircleAvatar(
                    radius: AppRadius.avatarSmall,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}