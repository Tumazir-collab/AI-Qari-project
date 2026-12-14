import 'flowing_scene_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class IllustratedScene extends StatelessWidget {
  const IllustratedScene({
    required this.asset,
    required this.child,
    this.night = false,
    this.minHeight = 210,
    this.padding = const EdgeInsets.all(24),
    super.key,
  });
  final String asset;
  final Widget child;
  final bool night;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const FlowingEdgeClipper(depth: 24),
    child: Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: asset.endsWith('.svg')
                ? SvgPicture.asset(
                    asset,
                    fit: BoxFit.fitHeight,
                    alignment: Alignment.centerRight,
                  )
                : Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    cacheWidth: 1200,
                  ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: night
                    ? [
                        const Color(0xF21B244B),
                        const Color(0x991B244B),
                        const Color(0x001B244B),
                      ]
                    : [
                        const Color(0xF5EDF7F8),
                        const Color(0xCCEDF7F8),
                        const Color(0x00EDF7F8),
                      ],
                stops: const [0, .52, 1],
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: padding.add(const EdgeInsets.only(bottom: 24)),
            child: child,
          ),
        ),
      ],
    ),
  );
}
