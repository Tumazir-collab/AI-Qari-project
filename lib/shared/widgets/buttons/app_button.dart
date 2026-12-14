import 'package:flutter/material.dart';
import '../../theme/index.dart';

enum AppButtonVariant { filled, filledTonal, outlined, text }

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
        return Container(
          width: fullWidth ? double.infinity : null,
          constraints: BoxConstraints(minHeight: size.height),
          child: FilledButton(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.filledTonal:
        return Container(
          width: fullWidth ? double.infinity : null,
          constraints: BoxConstraints(minHeight: size.height),
          child: FilledButton.tonal(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.outlined:
        return Container(
          width: fullWidth ? double.infinity : null,
          constraints: BoxConstraints(minHeight: size.height),
          child: OutlinedButton(
            onPressed: loading ? null : onPressed,
            style: buttonStyle,
            child: buttonChild,
          ),
        );
      case AppButtonVariant.text:
        return Container(
          width: fullWidth ? double.infinity : null,
          constraints: BoxConstraints(minHeight: size.height),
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
          color: variant == AppButtonVariant.filled
              ? Colors.white
              : AppColors.primary,
        ),
      );
    }
    final leading =
        leadingIcon ??
        icon ??
        (iconData == null ? null : Icon(iconData, size: size.iconSize));
    final text = Text(
      label,
      textAlign: TextAlign.center,
      softWrap: true,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: leading == null && trailingIcon == null
          ? text
          : Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (leading != null) leading,
                text,
                if (trailingIcon != null) trailingIcon!,
              ],
            ),
    );
  }

  ButtonStyle _buildButtonStyle() {
    switch (variant) {
      case AppButtonVariant.filled:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 2,
          shadowColor: AppColors.primaryDark.withValues(alpha: 0.28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.authButton),
          ),
        ).copyWith(elevation: _raisedElevation);
      case AppButtonVariant.filledTonal:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.appBackground,
          foregroundColor: AppColors.primaryDark,
          elevation: 2,
          shadowColor: AppColors.primaryDark.withValues(alpha: 0.18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ).copyWith(elevation: _raisedElevation);
      case AppButtonVariant.outlined:
        return OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.2),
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

  static final _raisedElevation = WidgetStateProperty.resolveWith<double>((
    states,
  ) {
    if (states.contains(WidgetState.disabled)) {
      return 0;
    }
    if (states.contains(WidgetState.pressed)) {
      return 1;
    }
    if (states.contains(WidgetState.hovered) ||
        states.contains(WidgetState.focused)) {
      return 4;
    }
    return 2;
  });
}

enum AppButtonSize {
  small(48, 20),
  standard(56, 24),
  large(70, 28);

  const AppButtonSize(this.height, this.iconSize);

  final double height;
  final double iconSize;
}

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
  Widget build(BuildContext context) => AppButton(
    label: label,
    onPressed: onPressed,
    loading: loading,
    fullWidth: true,
    trailingIcon: const Icon(Icons.arrow_forward_rounded),
  );
}
