import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class TakhtiJourneyScenery extends StatelessWidget {
  const TakhtiJourneyScenery({
    required this.index,
    required this.compact,
    required this.hasGuide,
    super.key,
  });

  final int index;
  final bool compact, hasGuide;

  static const _plants = [
    'assets/icons/journey_palm.svg',
    'assets/icons/journey_cypress.svg',
    'assets/icons/journey_fountain.svg',
  ];

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final treeWidth = (bounds.maxWidth * .22).clamp(52.0, 92.0);
            final grassWidth = (bounds.maxWidth * .17).clamp(42.0, 76.0);
            return Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(index.isEven ? -.15 : .15, .1),
                        radius: .5,
                        colors: const [Color(0xB7D6EDD1), Color(0x00D6EDD1)],
                      ),
                    ),
                  ),
                ),
                if (index == 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.white,
                          Colors.white,
                          Colors.transparent,
                        ],
                        stops: [0, .10, .70, 1],
                      ).createShader,
                      child: SvgPicture.asset(
                        'assets/icons/journey_courtyard.svg',
                        height: compact ? 82 : 142,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                if (!hasGuide)
                  Positioned(
                    top: compact ? 0 : 4,
                    left: index.isOdd ? 0 : null,
                    right: index.isEven ? 0 : null,
                    child: SizedBox(
                      width: compact ? treeWidth * .7 : treeWidth,
                      height: index % _plants.length == 2
                          ? compact
                                ? 42
                                : 64
                          : compact
                          ? 60
                          : 104,
                      child: SvgPicture.asset(
                        _plants[index % _plants.length],
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                Positioned(
                  bottom: compact ? 6 : 8,
                  left: index.isEven ? 0 : null,
                  right: index.isOdd ? 0 : null,
                  child: SizedBox(
                    width: grassWidth,
                    height: compact ? 22 : 30,
                    child: SvgPicture.asset(
                      'assets/icons/journey_grass.svg',
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
