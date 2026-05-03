import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A child profile avatar with consistent styling.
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

    return CircleAvatar(
      radius: size.radius,
      backgroundColor: backgroundColor,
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
    return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}'.toUpperCase();
  }
}

/// Avatar size options.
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

/// A selectable child avatar for child selection lists.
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
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderDefault,
            width: selected ? 2 : 1,
          ),
        ),
        child: AppChildAvatar(
          name: name,
          imageUrl: imageUrl,
          size: size,
          backgroundColor: selected
              ? AppColors.primary
              : AppColors.neutral100,
          textColor: selected ? Colors.white : AppColors.textBody,
        ),
      ),
    );
  }
}

/// A badge/avatar for achievements or rewards.
class AppBadgeAvatar extends StatelessWidget {
  const AppBadgeAvatar({
    required this.icon,
    this.color = AppColors.secondary,
    this.size = AppAvatarSize.medium,
    this.iconColor = Colors.white,
    super.key,
  });

  final IconData icon;
  final Color color;
  final AppAvatarSize size;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size.radius,
      backgroundColor: color,
      child: Icon(
        icon,
        color: iconColor,
        size: size.radius * 1.2,
      ),
    );
  }
}

/// A star badge for achievements.
class AppStarBadge extends StatelessWidget {
  const AppStarBadge({
    this.count,
    this.color = AppColors.secondary,
    this.size = AppAvatarSize.medium,
    super.key,
  });

  final int? count;
  final Color color;
  final AppAvatarSize size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.star_rounded,
            color: color,
            size: size.radius * 1.2,
          ),
          if (count != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              count.toString(),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}