import 'package:flutter/material.dart';

class AppPageTransition extends StatefulWidget {
  const AppPageTransition({
    required this.selectedKey,
    required this.position,
    required this.pages,
    super.key,
  });
  final String selectedKey;
  final int position;
  final Map<String, Widget> pages;

  @override
  State<AppPageTransition> createState() => _AppPageTransitionState();
}

class _AppPageTransitionState extends State<AppPageTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1,
    );
  }

  String? _outgoingKey;
  double _direction = 1;
  double _outgoingOffset = 0;
  double get _progress => Curves.easeOutCubic.transform(_controller.value);

  @override
  void didUpdateWidget(covariant AppPageTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedKey == widget.selectedKey) return;
    _outgoingOffset = _direction * (1 - _progress);
    _direction = widget.position < oldWidget.position ? -1 : 1;
    if (Directionality.of(context) == TextDirection.rtl) _direction *= -1;
    _outgoingKey = oldWidget.selectedKey;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, bounds) => ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final entry in widget.pages.entries)
              _page(entry, bounds.maxWidth, reduced),
          ],
        ),
      ),
    );
  }

  Widget _page(MapEntry<String, Widget> page, double width, bool reduced) {
    final selected = page.key == widget.selectedKey;
    final moving = !reduced && (selected || page.key == _outgoingKey);
    return AnimatedBuilder(
      key: ValueKey(page.key),
      animation: moving ? _controller : kAlwaysCompleteAnimation,
      child: TickerMode(
        enabled: selected,
        child: IgnorePointer(
          ignoring: !selected,
          child: ExcludeSemantics(
            excluding: !selected,
            child: RepaintBoundary(child: page.value),
          ),
        ),
      ),
      builder: (_, child) {
        final t = moving ? _progress : 1.0;
        final dx = selected
            ? _direction * (1 - t)
            : _outgoingOffset * (1 - t) - _direction * t;
        return Offstage(
          offstage: !selected && t == 1,
          child: Transform.translate(
            offset: Offset(width * dx, 0),
            child: child,
          ),
        );
      },
    );
  }
}
