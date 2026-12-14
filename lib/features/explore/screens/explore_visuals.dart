import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../shared/index.dart';

class ExploreHero extends StatelessWidget {
  const ExploreHero({
    required this.title,
    required this.subtitle,
    this.asset,
    this.icon = Icons.auto_awesome_rounded,
    this.child,
    super.key,
  });
  final String title, subtitle;
  final String? asset;
  final IconData icon;
  final Widget? child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final art =
          asset != null &&
          bounds.maxWidth >= 340 &&
          MediaQuery.textScalerOf(context).scale(1) < 1.4;
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primaryDark, Color(0xFF1A7969)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ExplorePattern()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: AppColors.secondaryLight, size: 28),
                        const SizedBox(height: 8),
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: AppTextStyles.headlineSmall(context)
                                .copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          subtitle,
                          style: AppTextStyles.bodyMedium(context).copyWith(
                            color: const Color(0xFFD8EFE8),
                            height: 1.5,
                          ),
                        ),
                        if (child != null) ...[
                          const SizedBox(height: 18),
                          child!,
                        ],
                      ],
                    ),
                  ),
                  if (art) ...[
                    const SizedBox(width: 8),
                    ExcludeSemantics(
                      child: Image.asset(
                        asset!,
                        width: bounds.maxWidth >= 650 ? 200 : 100,
                        height: bounds.maxWidth >= 650 ? 154 : 112,
                        fit: BoxFit.contain,
                        cacheWidth:
                            ((bounds.maxWidth >= 650 ? 200 : 100) *
                                    math.max(
                                      2.0,
                                      MediaQuery.devicePixelRatioOf(context),
                                    ))
                                .ceil(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _ExplorePattern extends CustomPainter {
  const _ExplorePattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: .035)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (double x = 26; x < size.width + 50; x += 72) {
      for (double y = 20; y < size.height + 50; y += 72) {
        final path = Path();
        for (var i = 0; i < 16; i++) {
          final radius = i.isEven ? 28.0 : 15.0;
          final angle = i * math.pi / 8;
          final dx = x + radius * math.cos(angle),
              dy = y + radius * math.sin(angle);
          if (i == 0) {
            path.moveTo(dx, dy);
          } else {
            path.lineTo(dx, dy);
          }
        }
        canvas.drawPath(path..close(), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ExplorePattern oldDelegate) => false;
}

class ExploreFeatureTile extends StatelessWidget {
  const ExploreFeatureTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.tint,
    this.asset,
    this.compact = false,
    super.key,
  });
  final String title, subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Color? tint;
  final String? asset;
  final bool compact;

  Widget _artwork() {
    final size = compact ? 48.0 : 64.0;
    if (asset != null) {
      return ExcludeSemantics(
        child: Image.asset(
          asset!,
          width: size,
          height: size,
          fit: BoxFit.contain,
          cacheWidth: 256,
        ),
      );
    }
    return Container(
      width: compact ? 48 : 50,
      height: compact ? 48 : 50,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(compact ? 15 : 16),
      ),
      child: Icon(icon, color: AppColors.primary, size: compact ? 25 : 28),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heading = Text(
      title,
      style: AppTextStyles.titleMedium(
        context,
      ).copyWith(fontWeight: compact ? FontWeight.w700 : FontWeight.w800),
    );
    final caption = Text(
      subtitle,
      style: compact
          ? AppTextStyles.bodySmall(context)
          : AppTextStyles.bodyMedium(context),
    );
    return Semantics(
      button: true,
      child: ExploreSurface(
        color: tint ?? Colors.white,
        padding: compact ? 12 : 18,
        onTap: onTap,
        child: compact
            ? Row(
                children: [
                  _artwork(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [heading, caption],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.primary,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _artwork(),
                  const SizedBox(height: 14),
                  heading,
                  const SizedBox(height: 6),
                  caption,
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class ExploreSurface extends StatelessWidget {
  const ExploreSurface({
    required this.child,
    required this.onTap,
    this.color = Colors.white,
    this.radius = 22,
    this.padding = 20,
    this.inkKey,
    super.key,
  });
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final double radius, padding;
  final Key? inkKey;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: inkKey,
      onTap: onTap,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

class ExploreOutlinedAction extends StatelessWidget {
  const ExploreOutlinedAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.primaryDark,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      side: const BorderSide(color: AppColors.borderDefault),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

class ExploreSectionTitle extends StatelessWidget {
  const ExploreSectionTitle({required this.title, this.trailing, super.key});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.titleLarge(
              context,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      if (trailing != null) trailing!,
    ],
  );
}
