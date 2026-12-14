import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../misc/qari_mascot.dart';

class CourtyardMascotScene extends StatelessWidget {
  const CourtyardMascotScene({
    this.showMascot = true,
    this.mascotMood = QariMascotMood.idle,
    this.homeHero = false,
    super.key,
  });

  final bool showMascot;
  final bool homeHero;
  final QariMascotMood mascotMood;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 240 / 280,
          child: LayoutBuilder(
            builder: (context, bounds) => Stack(
              children: [
                Positioned.fill(
                  child: SvgPicture.asset(
                    homeHero
                        ? 'assets/icons/home-courtyard.svg'
                        : 'assets/icons/mascot-courtyard.svg',
                  ),
                ),
                if (showMascot)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: bounds.maxHeight * .1,
                    bottom: 0,
                    child: QariMascot(
                      mood: mascotMood,
                      width: bounds.maxWidth,
                      height: bounds.maxHeight * .9,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
