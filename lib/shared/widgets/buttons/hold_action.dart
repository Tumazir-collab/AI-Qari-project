import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/index.dart';
import '../action_feedback.dart';

/// Pointer activation requires a continuous hold. Keyboard and assistive
/// activations use explicit confirmation instead.
abstract class HoldAction extends StatefulWidget {
  const HoldAction({
    required this.label,
    required this.tooltip,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancel = 'Cancel',
    super.key,
  });

  final String label, tooltip, title, message, confirmLabel, cancel;
  VoidCallback get onActivate;
  bool? get enabled => null;
  Color? get background => null;
  EdgeInsets get padding;
  Widget buildIndicator(BuildContext context, double progress);
}

class HoldActionState<T extends HoldAction> extends State<T>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _duration = Duration(seconds: 2);
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: _duration,
    animationBehavior: AnimationBehavior.preserve,
  );
  Timer? _timer;
  int? _pointer;
  Offset? _start;
  bool _confirming = false, _focus = false;

  bool get _active =>
      mounted &&
      widget.enabled != false &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed) &&
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.isCurrentOf(context) ?? true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled == false) _cancel();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_active) _cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancel();
  }

  void _cancel() {
    _timer?.cancel();
    _pointer = null;
    _start = null;
    if (mounted) _hold.reset();
  }

  void _activate() {
    if (!_active) return;
    Tooltip.dismissAllToolTips();
    _cancel();
    widget.onActivate();
  }

  Future<void> _accessibleConfirm() async {
    if (!_active || _confirming) return;
    _cancel();
    _confirming = true;
    final accepted = await confirmAction(
      context,
      title: widget.title,
      message: widget.message,
      confirm: widget.confirmLabel,
      cancel: widget.cancel,
    );
    if (!mounted) return;
    _confirming = false;
    if (accepted == true) _activate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: widget.tooltip,
    triggerMode: TooltipTriggerMode.manual,
    excludeFromSemantics: true,
    child: Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      hint:
          'Hold for two seconds. Activate to open an accessible confirmation.',
      onTap: widget.enabled != false ? _accessibleConfirm : null,
      child: FocusableActionDetector(
        enabled: widget.enabled ?? true,
        onShowFocusHighlight: (value) => setState(() => _focus = value),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _accessibleConfirm();
              return null;
            },
          ),
        },
        child: Listener(
          onPointerDown: (event) {
            if (!_active || _confirming || _pointer != null) return;
            _pointer = event.pointer;
            _start = event.position;
            _hold.forward(from: 0);
            _timer = Timer(_duration, _activate);
          },
          onPointerMove: (event) {
            if (event.pointer == _pointer &&
                _start != null &&
                (event.position - _start!).distance > 24) {
              _cancel();
            }
          },
          onPointerUp: (event) {
            if (event.pointer == _pointer) _cancel();
          },
          onPointerCancel: (event) {
            if (event.pointer == _pointer) _cancel();
          },
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _hold,
              builder: (context, _) => Container(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                padding: widget.padding,
                decoration: BoxDecoration(
                  color: widget.background,
                  borderRadius: BorderRadius.circular(24),
                  border: _focus
                      ? Border.all(color: AppColors.primary, width: 2)
                      : null,
                ),
                child: widget.buildIndicator(context, _hold.value),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
