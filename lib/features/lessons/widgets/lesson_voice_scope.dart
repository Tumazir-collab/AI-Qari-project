import 'dart:async';
import 'package:flutter/material.dart';
import '../services/lesson_voice_controller.dart';

class LessonVoiceScope extends InheritedNotifier<LessonVoiceController> {
  const LessonVoiceScope({
    required LessonVoiceController controller,
    required super.child,
    this.replayEnabled = true,
    super.key,
  }) : super(notifier: controller);
  final bool replayEnabled;
  static bool replayAllowed(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<LessonVoiceScope>()
          ?.replayEnabled ??
      false;
  @override
  bool updateShouldNotify(LessonVoiceScope oldWidget) =>
      replayEnabled != oldWidget.replayEnabled ||
      super.updateShouldNotify(oldWidget);
  static LessonVoiceController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LessonVoiceScope>()?.notifier;
}

class LessonVoiceHost extends StatefulWidget {
  const LessonVoiceHost({
    required this.controller,
    required this.child,
    this.onReenter,
    this.replayEnabled = true,
    super.key,
  });
  final LessonVoiceController controller;
  final VoidCallback? onReenter;
  final bool replayEnabled;
  final Widget child;
  @override
  State<LessonVoiceHost> createState() => _LessonVoiceHostState();
}

class _LessonVoiceHostState extends State<LessonVoiceHost>
    with WidgetsBindingObserver {
  bool _foreground = true;
  bool _current = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasCurrent = _current;
    _current = ModalRoute.isCurrentOf(context) ?? true;
    widget.controller.setActive(_current && _foreground);
    if (_current && !wasCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _current && _foreground) widget.onReenter?.call();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    widget.controller.setActive(_current && _foreground);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.controller.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LessonVoiceScope(
    controller: widget.controller,
    replayEnabled: widget.replayEnabled,
    child: widget.child,
  );
}
