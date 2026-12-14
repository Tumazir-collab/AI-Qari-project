import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:lottie/lottie.dart';
import '../../../features/lessons/widgets/lesson_voice_scope.dart';

enum QariMascotMood {
  idle,
  happy,
  excited,
  celebration,
  sad,
  encouraging,
  butterfly,
  peek,
  listening,
  thinking,
  greeting,
}

class QariMascot extends StatefulWidget {
  const QariMascot({
    this.mood = QariMascotMood.idle,
    this.replayKey,
    this.replayOnReturn = false,
    this.width = 112,
    this.height = 112,
    this.portrait = false,
    this.animate = true,
    this.loop = true,
    this.sceneBuilder,
    super.key,
  });

  final QariMascotMood mood;
  final Object? replayKey;
  final bool replayOnReturn;
  final double width, height;
  final bool portrait, animate, loop;

  /// Uses the character's playback clock.
  final Widget Function(Widget artwork, Animation<double> progress)?
  sceneBuilder;

  static const assetDirectory = 'assets/animations/tumazir_mini';
  static String assetFor(QariMascotMood mood) =>
      '$assetDirectory/${mood.name}.json';
  static String posterFor(QariMascotMood mood) =>
      '$assetDirectory/posters/${mood.name}.png';

  @override
  State<QariMascot> createState() => _QariMascotState();
}

class _QariMascotState extends State<QariMascot>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin<QariMascot> {
  late final AnimationController _controller = AnimationController(vsync: this);
  bool _active = true;
  bool _loaded = false;
  bool _canAnimate = false;
  bool _pageActive = false;
  bool _visible = true;
  bool _visibilityPending = false;
  ScrollPosition? _scrollPosition;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _active =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _scrollPosition) {
      _scrollPosition?.removeListener(_scheduleVisibility);
      _scrollPosition = position;
      _scrollPosition?.addListener(_scheduleVisibility);
    }
    _scheduleVisibility();
    _syncPlayback();
  }

  void _scheduleVisibility() {
    if (_visibilityPending) return;
    _visibilityPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityPending = false;
      if (!mounted) return;
      final drawing = context.findRenderObject();
      if (drawing is! RenderBox || !drawing.hasSize) return;
      final viewport = RenderAbstractViewport.maybeOf(drawing);
      final viewportBox = viewport is RenderBox ? viewport as RenderBox : null;
      if (viewportBox != null && viewportBox.hasSize) {
        final drawingBounds = drawing.paintBounds.shift(
          drawing.localToGlobal(Offset.zero),
        );
        final viewportBounds = viewportBox.paintBounds.shift(
          viewportBox.localToGlobal(Offset.zero),
        );
        final visible = drawingBounds.overlaps(viewportBounds);
        if (visible != _visible) {
          _visible = visible;
          _syncPlayback();
        }
      }
    });
  }

  @override
  void didUpdateWidget(QariMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mood != oldWidget.mood) {
      _controller.stop();
      _loaded = false;
      _controller.value = 0;
    } else if (widget.replayKey != oldWidget.replayKey) {
      _controller.stop();
      _controller.value = 0;
    } else if (widget.loop != oldWidget.loop) {
      _controller.stop();
    }
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _syncPlayback() {
    if (!mounted) return;
    final pageActive =
        widget.animate &&
        _active &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (widget.replayOnReturn && !_pageActive && pageActive && _loaded) {
      _controller.stop();
      _controller.value = 0;
    }
    _pageActive = pageActive;
    final reduced = MediaQuery.disableAnimationsOf(context);
    _canAnimate = pageActive && _visible && !reduced;
    if (reduced) {
      // Static posters use the pose at 40% of each clip.
      _loaded = false;
      _controller.stop();
      if (_controller.value != .4) _controller.value = .4;
      return;
    }
    if (!_loaded) return;
    if (!widget.animate) {
      _controller.stop();
      _controller.value = .4;
    } else if (!_canAnimate) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      if (widget.loop) {
        _controller.repeat();
      } else if (!_controller.isCompleted) {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollPosition?.removeListener(_scheduleVisibility);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final asset = QariMascot.assetFor(widget.mood);
    final voice = LessonVoiceScope.maybeOf(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final mouth = voice?.mouth ?? 0.0;
    final drawingWidth = widget.width * (widget.portrait ? 1.65 : 1);
    final drawingHeight = widget.height * (widget.portrait ? 1.9 : 1);
    Widget poster() => Image.asset(
      QariMascot.posterFor(widget.mood),
      width: drawingWidth,
      height: drawingHeight,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      gaplessPlayback: true,
    );
    final drawing = reduced
        ? poster()
        : Lottie.asset(
            asset,
            // Reuse the builder to keep the guide visible while the next mood loads.
            controller: _controller,
            animate: false,
            repeat: false,
            delegates: LottieDelegates(
              values: [
                ValueDelegate.transformOpacity([
                  'Mouth / ${widget.mood.name}',
                ], value: mouth > 0 ? 0 : 100),
                ValueDelegate.transformOpacity([
                  'Speech mouth',
                ], value: mouth > 0 ? 100 : 0),
                ValueDelegate.transformScale([
                  'Speech mouth',
                ], value: Offset(1, mouth.clamp(.12, 1))),
              ],
            ),
            width: drawingWidth,
            height: drawingHeight,
            fit: BoxFit.contain,
            frameRate: FrameRate.composition,
            onLoaded: (composition) {
              if (!mounted || asset != QariMascot.assetFor(widget.mood)) return;
              _controller.duration = composition.duration;
              _loaded = true;
              _syncPlayback();
            },
            frameBuilder: (context, child, composition) =>
                composition == null ? poster() : child,
            errorBuilder: (context, error, stackTrace) => poster(),
          );
    final artwork = ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: RepaintBoundary(
            child: widget.portrait
                ? ClipRect(
                    child: OverflowBox(
                      alignment: const Alignment(0, -.74),
                      minWidth: drawingWidth,
                      maxWidth: drawingWidth,
                      minHeight: drawingHeight,
                      maxHeight: drawingHeight,
                      child: drawing,
                    ),
                  )
                : drawing,
          ),
        ),
      ),
    );
    final scene =
        widget.sceneBuilder?.call(artwork, _controller.view) ?? artwork;
    if (voice == null ||
        !voice.canReplay ||
        !LessonVoiceScope.replayAllowed(context)) {
      return scene;
    }
    return Semantics(
      button: true,
      label: 'Replay character voice',
      child: InkWell(
        onTap: voice.replay,
        borderRadius: BorderRadius.circular(16),
        child: scene,
      ),
    );
  }
}
