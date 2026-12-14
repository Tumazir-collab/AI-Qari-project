import 'package:flutter/material.dart';
import '../../../shared/theme/app_colors.dart';

class TakhtiJourneyMarker extends StatelessWidget {
  const TakhtiJourneyMarker({
    required this.childId,
    required this.number,
    this.mastered = false,
    this.locked = false,
    super.key,
  });

  final String? childId;
  final int number;
  final bool mastered, locked;

  static String heroTag(String childId, int number) =>
      'takhti-journey/$childId/$number';

  @override
  Widget build(BuildContext context) {
    final sign = ExcludeSemantics(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF377B69),
                AppColors.primaryDark,
                Color(0xFF163F39),
              ],
            ),
            border: Border.all(color: AppColors.secondary, width: 2),
            borderRadius: BorderRadius.circular(6),
            boxShadow: const [
              BoxShadow(color: Color(0xFF987443), offset: Offset(0, 1.5)),
              BoxShadow(
                color: Color(0x37315041),
                blurRadius: 3,
                offset: Offset(1, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  fontFamily: 'Roboto',
                ),
              ),
              const SizedBox(width: 5),
              Icon(
                mastered
                    ? Icons.check_rounded
                    : locked
                    ? Icons.lock_rounded
                    : Icons.menu_book_rounded,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
    if (childId == null) return sign;
    return HeroMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Hero(
        tag: heroTag(childId!, number),
        transitionOnUserGestures: true,
        child: sign,
      ),
    );
  }
}

class LessonJourneyRoute<T> extends MaterialPageRoute<T> {
  LessonJourneyRoute({required super.builder, super.settings});

  bool get _reducedMotion =>
      MediaQuery.maybeDisableAnimationsOf(navigator!.context) ?? false;

  @override
  Duration get transitionDuration =>
      _reducedMotion ? Duration.zero : const Duration(milliseconds: 360);

  @override
  Duration get reverseTransitionDuration =>
      _reducedMotion ? Duration.zero : const Duration(milliseconds: 280);
}
