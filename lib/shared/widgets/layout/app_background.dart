import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../theme/index.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({
    required this.child,
    this.showPattern = true,
    this.padding = EdgeInsets.zero,
    super.key,
  });
  final Widget child;
  final bool showPattern;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.appBackground,
    child: LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          if (showPattern)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: .14,
                    child: Image.asset(
                      AppAssets.courtyardFrame,
                      width: constraints.maxWidth,
                      height: (constraints.maxWidth * .88).clamp(260.0, 540.0),
                      fit: BoxFit.fill,
                      cacheWidth: 1300,
                    ),
                  ),
                ),
              ),
            ),
          if (showPattern && constraints.maxHeight >= 500) ...[
            Positioned(
              left: -36,
              bottom: 24,
              width: 160,
              height: 240,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: .12,
                    child: SvgPicture.asset(
                      'assets/icons/courtyard_leaf_branch.svg',
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -42,
              top: 280,
              width: 140,
              height: 168,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: .1,
                    child: SvgPicture.asset(
                      'assets/icons/courtyard_leaf_sprig.svg',
                    ),
                  ),
                ),
              ),
            ),
          ],
          Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}
