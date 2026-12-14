import 'package:flutter/material.dart';
import '../../theme/index.dart';
import '../buttons/app_button.dart';
import '../misc/qari_mascot.dart';
import 'courtyard_mascot_scene.dart';

class FlowingSceneHeader extends StatelessWidget {
  const FlowingSceneHeader({
    required this.title,
    this.subtitle,
    this.guideAsset,
    this.mascotMood = QariMascotMood.idle,
    this.actionLabel,
    this.onAction,
    this.minHeight = 210,
    this.compact = false,
    super.key,
  });
  final String title;
  final String? subtitle, guideAsset, actionLabel;
  final QariMascotMood mascotMood;
  final VoidCallback? onAction;
  final double minHeight;
  final bool compact;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final simple =
          MediaQuery.textScalerOf(context).scale(1) > 1.2 ||
          bounds.maxWidth < 300 ||
          compact;
      final effectiveHeight = bounds.maxWidth < 600
          ? minHeight.clamp(0.0, 160.0)
          : minHeight;
      final portraitWidth = (bounds.maxWidth * .38).clamp(
        100.0,
        (effectiveHeight * .78).clamp(100.0, 196.0),
      );
      return ClipPath(
        clipper: const FlowingEdgeClipper(),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(color: AppColors.appBackground),
              ),
            ),
            if (!simple)
              Positioned(
                right: 0,
                bottom: 24,
                width: portraitWidth,
                child: CourtyardMascotScene(
                  showMascot: guideAsset != null,
                  mascotMood: mascotMood,
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: simple ? 0 : effectiveHeight,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  simple
                      ? 8
                      : bounds.maxWidth < 600
                      ? 16
                      : 24,
                  simple ? 20 : portraitWidth + 6,
                  simple
                      ? 12
                      : bounds.maxWidth < 600
                      ? 24
                      : 42,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.headlineSmall(context).copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        subtitle!,
                        style: AppTextStyles.bodyMedium(
                          context,
                        ).copyWith(color: AppColors.textPrimary),
                      ),
                    ],
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: 18),
                      AppButton(label: actionLabel!, onPressed: onAction),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class FlowingEdgeClipper extends CustomClipper<Path> {
  const FlowingEdgeClipper({this.depth = 48});
  final double depth;
  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height - depth * .75)
    ..cubicTo(
      size.width * .78,
      size.height - depth * .25,
      size.width * .67,
      size.height - depth,
      size.width * .48,
      size.height - depth * (20 / 48),
    )
    ..cubicTo(
      size.width * .27,
      size.height + depth * .125,
      size.width * .13,
      size.height - depth * (26 / 48),
      0,
      size.height - depth * (14 / 48),
    )
    ..close();
  @override
  bool shouldReclip(FlowingEdgeClipper oldClipper) => oldClipper.depth != depth;
}
