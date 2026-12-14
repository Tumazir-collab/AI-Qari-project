import 'package:flutter/material.dart';
import '../../theme/index.dart';

class AppChildAvatar extends StatelessWidget {
  const AppChildAvatar({
    required this.name,
    this.imageUrl,
    this.size = AppAvatarSize.standard,
    this.backgroundColor = AppColors.primaryContainer,
    this.textColor = AppColors.primaryDark,
    super.key,
  });

  final String name;
  final String? imageUrl;
  final AppAvatarSize size;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final initials = _getInitials(name);

    return Container(
      width: size.radius * 2,
      height: size.radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: imageUrl == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [backgroundColor, AppColors.skyLight],
              )
            : null,
      ),
      child: CircleAvatar(
        radius: size.radius,
        backgroundColor: Colors.transparent,
        backgroundImage: imageUrl != null ? null : null,
        child: imageUrl != null
            ? ClipOval(
                child: Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildInitials(initials),
                ),
              )
            : _buildInitials(initials),
      ),
    );
  }

  Widget _buildInitials(String initials) {
    return Text(
      initials,
      style: TextStyle(
        color: textColor,
        fontSize: size.fontSize,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }
}

enum AppAvatarSize {
  small(16, 12),
  standard(24, 16),
  medium(32, 20),
  large(40, 24),
  extraLarge(48, 28);

  const AppAvatarSize(this.radius, this.fontSize);

  final double radius;
  final double fontSize;
}

class AppSelectableChildAvatar extends StatelessWidget {
  const AppSelectableChildAvatar({
    required this.name,
    required this.selected,
    this.imageUrl,
    this.size = AppAvatarSize.standard,
    this.onTap,
    super.key,
  });

  final String name;
  final bool selected;
  final String? imageUrl;
  final AppAvatarSize size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? AppColors.primaryContainer : AppColors.surfaceLight,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: AppChildAvatar(
          name: name,
          imageUrl: imageUrl,
          size: size,
          backgroundColor: selected ? AppColors.primary : AppColors.neutral100,
          textColor: selected ? Colors.white : AppColors.textBody,
        ),
      ),
    );
  }
}
