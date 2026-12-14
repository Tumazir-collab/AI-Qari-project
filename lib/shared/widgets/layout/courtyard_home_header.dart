import 'courtyard_mascot_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../theme/index.dart';
import '../buttons/app_button.dart';
import '../navigation/parent_access_button.dart';
import '../misc/qari_mascot.dart';

class CourtyardHomeHeader extends StatelessWidget {
  const CourtyardHomeHeader({
    this.learnerName,
    this.parentName,
    this.guideAsset,
    this.onParent,
    this.onAccount,
    this.showControls = true,
    this.actionLabel,
    this.onAction,
    super.key,
  });
  final String? learnerName, guideAsset, parentName;
  final bool showControls;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onParent, onAccount;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final child = learnerName != null;
      final scaled = MediaQuery.textScalerOf(context).scale(1) > 1.2;
      final safeTop = showControls
          ? MediaQuery.viewPaddingOf(context).top
          : 0.0;
      final controlsHeight = showControls ? safeTop + 56 : 0.0;
      const greeting = 'Assalamu alaikum';
      final controls = child
          ? Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primaryContainer,
                  child: Text(
                    learnerName!.characters.firstOrNull?.toUpperCase() ?? '?',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    learnerName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onParent != null)
                  ParentAccessButton(onAuthorized: onParent!),
              ],
            )
          : Row(children: [const CourtyardBrand(), const Spacer()]);
      if (!child) {
        return _ParentHomeHero(
          parentName: parentName,
          showBrand: showControls,
          actionLabel: actionLabel,
          onAction: onAction,
        );
      }
      if (scaled) {
        return Padding(
          padding: EdgeInsets.only(top: showControls ? safeTop : 0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showControls) controls,
                const SizedBox(height: 16),
                Text(
                  greeting.replaceAll('\n', ' '),
                  style: AppTextStyles.titleLarge(context),
                ),
              ],
            ),
          ),
        );
      }
      return SizedBox(
        height: controlsHeight + 100,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (!child)
              Positioned(
                top: controlsHeight,
                right: 0,
                width: 160,
                height: 100,
                child: ExcludeSemantics(
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerRight,
                      minWidth: 200,
                      maxWidth: 200,
                      child: Image.asset(
                        AppAssets.courtyardMasthead,
                        width: 200,
                        height: 100,
                        fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                        cacheWidth: 700,
                      ),
                    ),
                  ),
                ),
              ),
            if (child)
              Positioned(
                right: 16,
                top: controlsHeight + 4,
                bottom: 0,
                width: 116,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: CourtyardArchPainter(),
                    child: const QariMascot(
                      mood: QariMascotMood.encouraging,
                      width: 116,
                      height: 96,
                    ),
                  ),
                ),
              ),
            if (showControls)
              Positioned(
                left: 16,
                right: 16,
                top: safeTop + 4,
                height: 48,
                child: controls,
              ),
            Positioned(
              left: 16,
              right: child ? 144 : constraints.maxWidth * .4,
              top: controlsHeight + 28,
              child: Text(
                greeting,
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _ParentHomeHero extends StatelessWidget {
  const _ParentHomeHero({
    required this.parentName,
    required this.showBrand,
    required this.actionLabel,
    required this.onAction,
  });

  final String? parentName, actionLabel;
  final bool showBrand;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final name = parentName?.trim().split(RegExp(r'\s+')).firstOrNull;
      final nameStyle = AppTextStyles.displaySmall(
        context,
      ).copyWith(color: Colors.white, fontSize: 42);
      final nameLayout = TextPainter(
        text: TextSpan(text: name ?? '', style: nameStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final nameFits = nameLayout.width <= bounds.maxWidth * .6;
      nameLayout.dispose();
      final showGarden =
          bounds.maxWidth >= 360 &&
          MediaQuery.sizeOf(context).height >= 500 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.2 &&
          nameFits;
      final gardenWidth = (bounds.maxWidth * .54).clamp(180.0, 264.0);
      final copyWidth = showGarden ? bounds.maxWidth * .62 : double.infinity;
      const edge = _HomeHeroEdge();
      return ClipPath(
        key: const ValueKey('parent-home-hero'),
        clipper: edge,
        child: ColoredBox(
          color: AppColors.secondaryLight,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: ClipPath(
              clipper: edge,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primary, AppColors.primaryDark],
                  ),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: showGarden ? gardenWidth * 280 / 240 + 64 : 0,
                  ),
                  child: Stack(
                    children: [
                      if (showGarden) ...[
                        Positioned.fill(
                          child: ExcludeSemantics(
                            child: IgnorePointer(
                              child: SvgPicture.asset(
                                'assets/icons/home-garden-ground.svg',
                                fit: BoxFit.fill,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: -16,
                          bottom: 6,
                          width: 160,
                          child: ExcludeSemantics(
                            child: IgnorePointer(
                              child: SvgPicture.asset(
                                'assets/icons/journey_shrub.svg',
                                colorFilter: const ColorFilter.mode(
                                  AppColors.primaryLight,
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -8,
                          bottom: 16,
                          width: gardenWidth,
                          child: const CourtyardMascotScene(
                            homeHero: true,
                            mascotMood: QariMascotMood.encouraging,
                          ),
                        ),
                      ],
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          (showBrand ? MediaQuery.paddingOf(context).top : 0) +
                              20,
                          24,
                          showGarden ? 64 : 40,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showBrand) ...[
                              const CourtyardBrand(
                                foregroundColor: Colors.white,
                              ),
                              const SizedBox(height: 32),
                            ],
                            SizedBox(
                              width: copyWidth,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      text: 'Assalamu alaikum',
                                      children: [
                                        if (name != null &&
                                            name.isNotEmpty) ...[
                                          const TextSpan(text: ',\n'),
                                          TextSpan(
                                            text: name,
                                            style: nameStyle,
                                          ),
                                        ],
                                      ],
                                    ),
                                    style: AppTextStyles.titleLarge(context)
                                        .copyWith(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: showGarden
                                        ? bounds.maxWidth * .5
                                        : double.infinity,
                                    child: Text(
                                      'A little practice. A brighter learning day.',
                                      style: AppTextStyles.bodyLarge(context)
                                          .copyWith(
                                            color: AppColors.primaryContainer,
                                            fontSize: 15,
                                          ),
                                    ),
                                  ),
                                  if (actionLabel != null &&
                                      onAction != null) ...[
                                    const SizedBox(height: 16),
                                    AppButton(
                                      label: actionLabel!,
                                      onPressed: onAction,
                                      variant: AppButtonVariant.filledTonal,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HomeHeroEdge extends CustomClipper<Path> {
  const _HomeHeroEdge();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height - 26)
    ..quadraticBezierTo(size.width * .58, size.height + 20, 0, size.height - 44)
    ..close();

  @override
  bool shouldReclip(_HomeHeroEdge oldClipper) => false;
}

class CourtyardBrand extends StatelessWidget {
  const CourtyardBrand({
    this.arched = false,
    this.markOnly = false,
    this.foregroundColor = AppColors.textPrimary,
    super.key,
  });
  final bool arched, markOnly;
  final Color foregroundColor;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'AI.QARI',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            AppAssets.brandMark,
            width: 36,
            height: 36,
            filterQuality: FilterQuality.high,
            cacheWidth: 144,
          ),
        ),
        if (!markOnly && MediaQuery.textScalerOf(context).scale(1) <= 1.5) ...[
          const SizedBox(width: 10),
          Text(
            'AI.QARI',
            style: TextStyle(
              fontSize: 20,
              fontFamily: 'Merienda',
              fontWeight: FontWeight.w700,
              color: foregroundColor,
            ),
          ),
        ],
      ],
    ),
  );
}

class CourtyardArchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, s.height)
      ..lineTo(0, s.height * .44)
      ..quadraticBezierTo(0, s.height * .2, s.width / 2, 0)
      ..quadraticBezierTo(s.width, s.height * .2, s.width, s.height * .44)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFEDF7F8));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFCADFE1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(CourtyardArchPainter oldDelegate) => false;
}

class BrandedPageTitle extends StatelessWidget {
  const BrandedPageTitle(this.title, {super.key});
  final String title;

  static double toolbarHeight(BuildContext context) =>
      56 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const CourtyardBrand(markOnly: true),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).appBarTheme.titleTextStyle,
        ),
      ),
    ],
  );
}
