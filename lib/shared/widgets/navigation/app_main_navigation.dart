import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/index.dart';
import '../layout/courtyard_home_header.dart';

enum AppMainDestination {
  home,
  learn,
  practice,
  studyPlan,
  progress,
  explore,
  stars,
  settings,
}

extension AppMainDestinationDetails on AppMainDestination {
  bool get isChild =>
      this == AppMainDestination.learn ||
      this == AppMainDestination.practice ||
      this == AppMainDestination.stars;
  List<AppMainDestination> get peers => isChild
      ? const [
          AppMainDestination.learn,
          AppMainDestination.practice,
          AppMainDestination.stars,
        ]
      : const [
          AppMainDestination.home,
          AppMainDestination.studyPlan,
          AppMainDestination.progress,
          AppMainDestination.explore,
          AppMainDestination.settings,
        ];
  String get label => switch (this) {
    AppMainDestination.home => 'Home',
    AppMainDestination.learn => 'Learn',
    AppMainDestination.practice => 'Practice',
    AppMainDestination.studyPlan => 'Plan',
    AppMainDestination.progress => 'Progress',
    AppMainDestination.explore => 'Explore',
    AppMainDestination.stars => 'Achievements',
    AppMainDestination.settings => 'Settings',
  };
  IconData get icon => switch (this) {
    AppMainDestination.home => Icons.home_outlined,
    AppMainDestination.learn => Icons.menu_book_outlined,
    AppMainDestination.practice => Icons.mic_none_rounded,
    AppMainDestination.studyPlan => Icons.calendar_month_outlined,
    AppMainDestination.progress => Icons.insights_outlined,
    AppMainDestination.explore => Icons.explore_outlined,
    AppMainDestination.stars => Icons.emoji_events_outlined,
    AppMainDestination.settings => Icons.settings_outlined,
  };
  IconData get selectedIcon => switch (this) {
    AppMainDestination.home => Icons.home_rounded,
    AppMainDestination.learn => Icons.menu_book_rounded,
    AppMainDestination.practice => Icons.mic_rounded,
    AppMainDestination.studyPlan => Icons.calendar_month_rounded,
    AppMainDestination.progress => Icons.insights_rounded,
    AppMainDestination.explore => Icons.explore_rounded,
    AppMainDestination.stars => Icons.emoji_events_rounded,
    AppMainDestination.settings => Icons.settings_rounded,
  };
}

class AppMainNavigationBar extends StatelessWidget {
  const AppMainNavigationBar({
    required this.selectedDestination,
    required this.onDestinationSelected,
    super.key,
  });
  final AppMainDestination selectedDestination;
  final ValueChanged<AppMainDestination> onDestinationSelected;
  @override
  Widget build(BuildContext context) => FloatingNotchedNavigationBar(
    selectedIndex: selectedDestination.peers.indexOf(selectedDestination),
    onDestinationSelected: (index) =>
        onDestinationSelected(selectedDestination.peers[index]),
    destinations: [
      for (final destination in selectedDestination.peers)
        NavigationDestination(
          key: ValueKey('nav-${destination.name}'),
          icon: Icon(destination.icon),
          selectedIcon: Icon(destination.selectedIcon),
          label: destination.label,
        ),
    ],
  );
}

class FloatingNotchedNavigationBar extends StatelessWidget {
  const FloatingNotchedNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    super.key,
  }) : assert(destinations.length > 1),
       assert(selectedIndex >= 0 && selectedIndex < destinations.length);

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  static const raisedAreaHeight = 24.0;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    if (textScale > 1.3) {
      return _AccessibleNavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: destinations,
      );
    }
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: SizedBox(
        height: 92 + (textScale - 1) * 40,
        child: LayoutBuilder(
          builder: (context, bounds) {
            const inset = 18.0;
            final cell = (bounds.maxWidth - inset * 2) / destinations.length;
            return TweenAnimationBuilder<double>(
              tween: Tween(end: selectedIndex.toDouble()),
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              curve: Curves.easeInOutCubic,
              builder: (context, position, _) {
                final visualPosition =
                    Directionality.of(context) == TextDirection.rtl
                    ? destinations.length - 1 - position
                    : position;
                final center = inset + cell * (visualPosition + .5);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: raisedAreaHeight,
                      bottom: 0,
                      child: PhysicalShape(
                        key: const ValueKey('navigation-dock'),
                        clipper: _DockClipper(center),
                        color: AppColors.primaryDark,
                        elevation: 6,
                        shadowColor: AppColors.primaryDark.withValues(
                          alpha: .2,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Positioned(
                      left: center - 26,
                      top: 0,
                      child: IgnorePointer(
                        child: Container(
                          key: const ValueKey('navigation-active-ball'),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.secondary,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondaryDark.withValues(
                                  alpha: .2,
                                ),
                                offset: const Offset(0, 4),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            child: IconTheme(
                              key: ValueKey(selectedIndex),
                              data: const IconThemeData(
                                color: AppColors.primaryDark,
                                size: 27,
                              ),
                              child:
                                  destinations[selectedIndex].selectedIcon ??
                                  destinations[selectedIndex].icon,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: inset),
                        child: Row(
                          children: [
                            for (
                              var index = 0;
                              index < destinations.length;
                              index++
                            )
                              Expanded(
                                child: Semantics(
                                  key: destinations[index].key,
                                  button: true,
                                  selected: index == selectedIndex,
                                  label: destinations[index].label,
                                  excludeSemantics: true,
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: Tooltip(
                                      message: destinations[index].label,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () =>
                                            onDestinationSelected(index),
                                        splashColor: Colors.white.withValues(
                                          alpha: .14,
                                        ),
                                        focusColor: Colors.white.withValues(
                                          alpha: .16,
                                        ),
                                        child: Column(
                                          children: [
                                            const SizedBox(height: 25),
                                            SizedBox(
                                              height: 28,
                                              child: index == selectedIndex
                                                  ? const SizedBox()
                                                  : IconTheme(
                                                      data: const IconThemeData(
                                                        size: 25,
                                                        color: Color(
                                                          0xFFD0E3DB,
                                                        ),
                                                      ),
                                                      child: destinations[index]
                                                          .icon,
                                                    ),
                                            ),
                                            const SizedBox(height: 8),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                  ),
                                              child: Text(
                                                destinations[index].label,
                                                textAlign: TextAlign.center,
                                                textScaler: TextScaler.linear(
                                                  textScale,
                                                ),
                                                maxLines: 2,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  height: 1.15,
                                                  fontWeight:
                                                      index == selectedIndex
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _AccessibleNavigationBar extends StatefulWidget {
  const _AccessibleNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;
  @override
  State<_AccessibleNavigationBar> createState() =>
      _AccessibleNavigationBarState();
}

class _AccessibleNavigationBarState extends State<_AccessibleNavigationBar> {
  final _selectedKey = GlobalKey();
  final _scrollController = ScrollController();
  bool get _visible =>
      (ModalRoute.isCurrentOf(context) ?? true) &&
      TickerMode.valuesOf(context).enabled;

  void _revealSelected() {
    // A retained route can return before its dock has been laid out.
    if (!_visible) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_visible) return;
      final selectedContext = _selectedKey.currentContext;
      final target = selectedContext?.findRenderObject();
      if (selectedContext == null || target == null || !target.attached) return;
      RenderObject? ancestor = target;
      while (ancestor != null) {
        if (ancestor is RenderBox && !ancestor.hasSize) return;
        ancestor = ancestor.parent;
      }
      final position = Scrollable.maybeOf(selectedContext)?.position;
      if (position != null && position.hasContentDimensions) {
        position.ensureVisible(target, alignment: 0);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant _AccessibleNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.destinations.length != widget.destinations.length) {
      _revealSelected();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final measure = TextPainter(textDirection: direction, textScaler: scaler);
    var minCellWidth = 48.0;
    for (final destination in widget.destinations) {
      measure.text = TextSpan(text: destination.label, style: style);
      measure.layout();
      minCellWidth = math.max(minCellWidth, measure.width.ceilToDouble() + 38);
    }
    measure.dispose();
    return SafeArea(
      top: false,
      child: Material(
        color: AppColors.primaryDark,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final cells = (bounds.maxWidth / minCellWidth).floor().clamp(
                1,
                widget.destinations.length,
              );
              final cellWidth = bounds.maxWidth / cells;
              return RawScrollbar(
                controller: _scrollController,
                thumbVisibility: cells < widget.destinations.length,
                thumbColor: AppColors.secondaryLight,
                thickness: 3,
                radius: const Radius.circular(3),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: _NavigationTilePhysics(cellWidth),
                  padding: const EdgeInsets.only(bottom: 4),
                  key: const ValueKey('navigation-accessible-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (
                        var index = 0;
                        index < widget.destinations.length;
                        index++
                      )
                        SizedBox(
                          width: cellWidth,
                          child: Semantics(
                            key: widget.destinations[index].key,
                            selected: index == widget.selectedIndex,
                            child: TextButton.icon(
                              key: index == widget.selectedIndex
                                  ? _selectedKey
                                  : null,
                              style: TextButton.styleFrom(
                                foregroundColor: index == widget.selectedIndex
                                    ? AppColors.secondaryLight
                                    : Colors.white,
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                iconSize: 18,
                                textStyle: style,
                              ),
                              onPressed: () =>
                                  widget.onDestinationSelected(index),
                              icon: widget.destinations[index].icon,
                              label: Text(
                                widget.destinations[index].label,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavigationTilePhysics extends PageScrollPhysics {
  const _NavigationTilePhysics(this.cellWidth, {super.parent});
  final double cellWidth;

  @override
  _NavigationTilePhysics applyTo(ScrollPhysics? ancestor) =>
      _NavigationTilePhysics(cellWidth, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => super.createBallisticSimulation(
    position.copyWith(viewportDimension: cellWidth),
    velocity,
  );
}

class _DockClipper extends CustomClipper<Path> {
  const _DockClipper(this.center);
  final double center;

  @override
  Path getClip(Size size) {
    final left = center - (center - 10).clamp(0.0, 42.0);
    final right = center + (size.width - center - 10).clamp(0.0, 42.0);
    return Path()
      ..moveTo(10, 0)
      ..lineTo(left, 0)
      ..cubicTo(center - 28, 0, center - 32, 34, center, 34)
      ..cubicTo(center + 32, 34, center + 28, 0, right, 0)
      ..lineTo(size.width - 10, 0)
      ..quadraticBezierTo(size.width, 0, size.width, 10)
      ..lineTo(size.width, size.height - 22)
      ..quadraticBezierTo(size.width, size.height, size.width - 22, size.height)
      ..lineTo(22, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - 22)
      ..lineTo(0, 10)
      ..quadraticBezierTo(0, 0, 10, 0)
      ..close();
  }

  @override
  bool shouldReclip(_DockClipper oldClipper) => oldClipper.center != center;
}

class AppMainNavigationRail extends StatelessWidget {
  const AppMainNavigationRail({
    required this.selectedDestination,
    required this.onDestinationSelected,
    this.extended = false,
    super.key,
  });
  final AppMainDestination selectedDestination;
  final ValueChanged<AppMainDestination> onDestinationSelected;
  final bool extended;

  static bool usesRail(Size viewport) =>
      viewport.width >= 840 || (viewport.width >= 600 && viewport.height < 500);

  @override
  Widget build(BuildContext context) => NavigationRail(
    extended: extended,
    scrollable: true,
    leadingAtTop: false,
    backgroundColor: AppColors.appBackground,
    indicatorColor: AppColors.primaryContainer,
    selectedIndex: selectedDestination.peers.indexOf(selectedDestination),
    onDestinationSelected: (index) =>
        onDestinationSelected(selectedDestination.peers[index]),
    leading: const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: CourtyardBrand(markOnly: true),
    ),
    labelType: extended
        ? NavigationRailLabelType.none
        : NavigationRailLabelType.all,
    destinations: [
      for (final destination in selectedDestination.peers)
        NavigationRailDestination(
          icon: Icon(destination.icon),
          selectedIcon: Icon(destination.selectedIcon),
          label: Text(destination.label),
        ),
    ],
  );
}
