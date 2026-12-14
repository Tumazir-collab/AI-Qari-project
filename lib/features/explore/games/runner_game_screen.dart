import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../shared/index.dart';
import '../../../shared/widgets/layout/courtyard_home_header.dart';
import 'runner_courtyard_track.dart';
import 'runner_game_model.dart';
import 'runner_rewards.dart';
import 'runner_scenery.dart';
import 'runner_effects.dart';

class RunnerGameScreen extends StatefulWidget {
  const RunnerGameScreen({super.key, this.playerId, this.initialSeed});
  final String? playerId;
  final int? initialSeed;

  @override
  State<RunnerGameScreen> createState() => _RunnerGameScreenState();
}

class _RunnerGameScreenState extends State<RunnerGameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _random = math.Random();
  late RunnerGameModel _game = RunnerGameModel(
    seed: widget.initialSeed ?? _seed(),
  );
  late final _records = DashRecords(widget.playerId);
  final _sounds = DashSounds();
  final _scenery = RunnerScenery();
  final _effects = RunnerEffects();
  bool _personalBest = false;
  bool _unlockedNext = false;
  int _seed() => _random.nextInt(1 << 30);
  final _field = ValueNotifier(0);
  final _phase = ValueNotifier(RunnerPhase.ready);
  late final _hud = ValueNotifier(_snapshot);
  bool get _nearFork => RunnerCourse.bridges.any(
    (x) => _game.worldX >= x - 116 && _game.worldX < x + 8,
  );

  Record get _snapshot => (
    (_game.progress * 100).floor(),
    _game.chances,
    _game.points,
    _game.stars,
    _game.combo,
    _game.magnet.ceil(),
    _game.boost.ceil(),
    _game.shield,
    _nearFork,
    _game.onRoof,
  );
  final _track = CourtyardTrack();
  final _keyboardFocus = FocusNode(debugLabel: 'Masjid Dash');
  final _art = <String, ui.Image>{};
  late final Ticker _ticker;
  Duration? _lastTick;
  ModalRoute<dynamic>? _route;
  double? _swipe;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addObserver(this);
    _records.load().then((_) {
      if (!mounted || _game.phase != RunnerPhase.ready || _game.daily) return;
      if (_records.unlocked > 0 && widget.initialSeed == null) {
        _select(DashStage.values[_records.unlocked]);
      } else {
        setState(() {});
      }
    });
    for (final name in ['run', 'duck', 'imp', 'backdrop', 'gate']) {
      _loadArt(name);
    }
  }

  Future<void> _loadArt(String name) async {
    try {
      final data = await rootBundle.load(
        'assets/explore/games/runner-$name.webp',
      );
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final ui.FrameInfo frame;
      try {
        frame = await codec.getNextFrame();
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      _art[name] = frame.image;
      _field.value++;
    } catch (_) {
      // Fall back to the geometric course.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.secondaryAnimation?.removeListener(_routeChanged);
      _route = route;
      _route?.secondaryAnimation?.addListener(_routeChanged);
    }
    if (!TickerMode.valuesOf(context).enabled) _pause();
  }

  void _routeChanged() {
    if (_route?.isCurrent == false) _pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _tick(Duration elapsed) {
    if (_route?.isCurrent == false) {
      _pause();
      return;
    }
    final previous = _lastTick;
    _lastTick = elapsed;
    if (previous != null && _game.active) {
      final collected = _game.collectedAt, hurt = _game.hurtAt;
      _game.advance((elapsed - previous).inMicroseconds / 1000000);
      if (!_game.active) {
        _personalBest = _game.points > _records.best(_game);
        final previousLevel = _records.unlocked;
        _records.record(_game);
        _unlockedNext = previousLevel != _records.unlocked;
        if (_game.phase == RunnerPhase.won) _cue(DashCue.gate);
      } else if (collected != _game.collectedAt) {
        _cue(
          _game.lastPickup?.kind == PickupKind.star
              ? DashCue.star
              : DashCue.power,
        );
      }
      if (hurt != _game.hurtAt && _records.haptics) {
        unawaited(HapticFeedback.lightImpact());
      }
    }
    _refresh();
    if (!_game.active) _ticker.stop();
  }

  void _cue(DashCue cue) {
    if (_records.sound) unawaited(_sounds.play(cue));
    if (_records.haptics && cue != DashCue.star) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _select(DashStage stage, {bool daily = false}) {
    if (!daily && stage.index > _records.unlocked) return;
    setState(() {
      _game = daily
          ? RunnerGameModel.challenge(DateTime.now())
          : RunnerGameModel(seed: _seed(), stage: stage);
      _personalBest = false;
      _refresh();
    });
  }

  void _refresh() {
    _field.value++;
    _phase.value = _game.phase;
    _hud.value = _snapshot;
  }

  void _run({bool restart = false}) {
    if (_game.daily &&
        _game.phase != RunnerPhase.paused &&
        _game.seed != RunnerGameModel.dayKey(DateTime.now())) {
      _select(_game.stage, daily: true);
      return;
    }
    if (restart) {
      _game.restart();
    } else if (_game.phase == RunnerPhase.ready) {
      _game.start();
    } else {
      _game.resume();
    }
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
    _keyboardFocus.requestFocus();
    _refresh();
  }

  void _pause() {
    _game.pause();
    _sounds.stop();
    _ticker.stop();
    _lastTick = null;
    _refresh();
  }

  void _jump() {
    _game.jump();
    _keyboardFocus.requestFocus();
    _field.value++;
  }

  void _duck() {
    _game.duck();
    _keyboardFocus.requestFocus();
    _field.value++;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _game.setDuckHeld(event is! KeyUpEvent);
      _field.value++;
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.space) {
      _jump();
    } else if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.keyP) {
      if (_game.active) {
        _pause();
      } else if (_game.phase == RunnerPhase.paused) {
        _run();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _route?.secondaryAnimation?.removeListener(_routeChanged);
    _ticker.dispose();
    _keyboardFocus.dispose();
    _phase.dispose();
    _track.dispose();
    _scenery.dispose();
    _effects.dispose();
    _sounds.dispose();
    _hud.dispose();
    _field.dispose();
    for (final image in _art.values) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    focusNode: _keyboardFocus,
    onKeyEvent: _key,
    onFocusChange: (focused) {
      if (!focused && mounted && _game.active) _pause();
    },
    child: ValueListenableBuilder(
      valueListenable: _phase,
      builder: (context, phase, _) => Scaffold(
        appBar: AppBar(
          toolbarHeight: BrandedPageTitle.toolbarHeight(context),
          title: const BrandedPageTitle('Masjid Dash'),
          actions: [
            if (!_game.active)
              IconButton(
                tooltip: 'How to play',
                onPressed: _help,
                icon: const Icon(Icons.help_outline_rounded),
              ),
            if (_game.active)
              IconButton(
                tooltip: 'Pause run',
                onPressed: _pause,
                icon: const Icon(Icons.pause_rounded),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final landscape =
                  constraints.maxWidth >= 600 && constraints.maxHeight < 500;
              final controls = phase == RunnerPhase.ready
                  ? _launchControls()
                  : _controls(phase == RunnerPhase.running);
              final status = phase == RunnerPhase.ready
                  ? Row(
                      children: [
                        Expanded(
                          child: Text(
                            _game.daily
                                ? 'Daily challenge'
                                : 'Level ${_game.stage.index + 1} of ${DashStage.values.length}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        _preferences(),
                      ],
                    )
                  : ValueListenableBuilder(
                      valueListenable: _hud,
                      builder: (context, _, _) => _status(),
                    );
              if (landscape) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _course(phase)),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 210,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              status,
                              const SizedBox(height: 12),
                              controls,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    status,
                    const SizedBox(height: 12),
                    Expanded(child: _course(phase)),
                    if (phase == RunnerPhase.ready || _game.active) ...[
                      const SizedBox(height: 10),
                      controls,
                    ],
                    if (phase == RunnerPhase.running) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Swipe up to jump · swipe down to duck',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _status() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 3,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_game.phase == RunnerPhase.arriving)
            const Text('Through the gate…')
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFBF7711),
                  size: 22,
                ),
                Flexible(
                  child: Text(
                    _game.daily
                        ? '${_game.stars}/${RunnerGameModel.dailyGoal}'
                        : '${_game.stars}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    '${_game.points} pts',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (_game.combo > 1)
                  Text(
                    ' ×${_game.combo}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
          Semantics(
            container: true,
            liveRegion: true,
            label:
                '${_game.chances} ${_game.chances == 1 ? "chance" : "chances"} left',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < _game.chances
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: i < _game.chances
                        ? const Color(0xFFC34852)
                        : AppColors.textBody,
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: _game.progress,
        backgroundColor: AppColors.borderLight,
        minHeight: 6,
        borderRadius: BorderRadius.circular(8),
        semanticsLabel: 'Journey to the masjid',
      ),
    ],
  );

  Widget _launchControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 54),
          backgroundColor: AppColors.primaryDark,
        ),
        onPressed: _run,
        child: const Text(
          'Start run',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceEvenly,
        spacing: 4,
        children: [
          for (final (icon, label) in [
            (Icons.arrow_upward_rounded, 'Jump'),
            (Icons.keyboard_double_arrow_down_rounded, 'Duck'),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19, color: AppColors.primary),
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );

  Widget _controls(bool enabled) => AppButtonGroup(
    children: [
      for (final control in <(String, IconData, VoidCallback)>[
        ('Jump', Icons.arrow_upward_rounded, _jump),
        ('Duck', Icons.keyboard_double_arrow_down_rounded, _duck),
      ])
        FilledButton.tonal(
          onPressed: enabled ? control.$3 : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 64),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(control.$2),
              const SizedBox(height: 2),
              Text(control.$1),
            ],
          ),
        ),
    ],
  );

  Widget _course(RunnerPhase phase) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          label:
              'Jump over boxes and bouncing imps or onto rooftops. Duck under banners. Swipe up or down. Use Space to jump, hold Down to duck and P to pause.',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _game.phase == RunnerPhase.running ? _jump : null,
            onVerticalDragStart: (_) => _swipe = 0,
            onVerticalDragUpdate: (event) {
              if (_swipe == null) return;
              final distance = _swipe! + event.delta.dy;
              _swipe = distance;
              if (distance.abs() < 14) return;
              _swipe = null;
              if (distance < 0) {
                _jump();
              } else {
                _duck();
              }
            },
            child: RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey('runner-course'),
                painter: _RunnerPainter(
                  _game,
                  _field,
                  _art,
                  track: _track,
                  scenery: _scenery,
                  effects: _effects,
                  reducedMotion: MediaQuery.disableAnimationsOf(context),
                ),
              ),
            ),
          ),
        ),
        if (_game.active)
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: IgnorePointer(
              child: ValueListenableBuilder(
                valueListenable: _hud,
                builder: (context, _, _) => _badges(),
              ),
            ),
          ),
        if (phase == RunnerPhase.ready ||
            phase == RunnerPhase.paused ||
            phase == RunnerPhase.lost ||
            phase == RunnerPhase.won)
          ColoredBox(
            color: phase == RunnerPhase.ready
                ? Colors.transparent
                : const Color(0x460E342C),
            child: Align(
              alignment: phase == RunnerPhase.ready
                  ? const Alignment(0, -.72)
                  : Alignment.center,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 352),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF0),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFD8C697)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x330E342C),
                        blurRadius: 14,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: phase == RunnerPhase.ready ? _menu() : _message(phase),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _badges() {
    Widget badge(IconData icon, String label, Color color) => DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE20E3936),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Wrap(
      spacing: 5,
      runSpacing: 4,
      children: [
        if (_game.shield)
          badge(Icons.shield_rounded, 'Shield', const Color(0xFF76EBDD)),
        if (_game.boost > 0)
          badge(
            Icons.bolt_rounded,
            '${_game.boost.ceil()}s',
            const Color(0xFFFFD569),
          ),
        if (_game.magnet > 0)
          badge(
            Icons.attractions_rounded,
            '${_game.magnet.ceil()}s',
            const Color(0xFFFFAAAA),
          ),
        if (_game.onRoof)
          badge(Icons.star_rounded, 'Roof ×2', const Color(0xFFFFD569))
        else if (_nearFork)
          badge(
            Icons.north_east_rounded,
            'Jump for ×2',
            const Color(0xFFFFD569),
          )
        else if (!_game.shield && _game.boost == 0 && _game.magnet == 0)
          badge(
            _game.daily ? Icons.calendar_today_rounded : Icons.place_rounded,
            _game.stage.title,
            const Color(0xFFFFDC84),
          ),
      ],
    );
  }

  void _help() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How to play',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final hint in const [
                (
                  Icons.arrow_upward_rounded,
                  'Jump over crates and bouncing imps. Duck under banners. Swipe up or down, or use the buttons.',
                ),
                (
                  Icons.star_rounded,
                  'Follow the stars. Every five in a row boosts your next star, up to ×4. Keep collecting to keep your streak.',
                ),
                (
                  Icons.shield_rounded,
                  'A turquoise shield protects you from one hit.',
                ),
                (
                  Icons.bolt_rounded,
                  'Jump onto a rooftop for double points. The gold bolt adds speed and doubles street points for four seconds.',
                ),
                (
                  Icons.attractions_rounded,
                  'Stay below for a red magnet. It pulls in nearby stars for five seconds.',
                ),
                (
                  Icons.mosque_rounded,
                  'Finish to open the next level. Each heart left adds 50 points. Daily challenges have a separate best score.',
                ),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(hint.$1, color: AppColors.primary),
                  title: Text(hint.$2),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preferences() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: _records.sound ? 'Mute game sounds' : 'Enable game sounds',
        onPressed: () {
          setState(_records.toggleSound);
          if (!_records.sound) {
            _sounds.stop();
          } else {
            unawaited(_sounds.play(DashCue.star));
          }
        },
        icon: Icon(
          _records.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
        ),
      ),
      IconButton(
        tooltip: _records.haptics ? 'Disable vibration' : 'Enable vibration',
        onPressed: () {
          setState(_records.toggleHaptics);
          if (_records.haptics) unawaited(HapticFeedback.selectionClick());
        },
        icon: Icon(
          _records.haptics ? Icons.vibration_rounded : Icons.mobile_off_rounded,
        ),
      ),
    ],
  );

  Widget _menu() {
    final daily = _game.daily;
    final day = RunnerGameModel.dayKey(DateTime.now());
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _game.stage.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        if (!daily)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final stage in DashStage.values)
                Builder(
                  builder: (context) {
                    final locked = stage.index > _records.unlocked;
                    final current = stage == _game.stage;
                    return Flexible(
                      child: IconButton(
                        tooltip: locked
                            ? '${stage.title} · Finish level ${stage.index} to unlock'
                            : stage.title,
                        onPressed: locked ? null : () => _select(stage),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(42, 48),
                          padding: EdgeInsets.zero,
                          backgroundColor: current
                              ? AppColors.primaryDark
                              : AppColors.primaryContainer,
                          foregroundColor: current
                              ? const Color(0xFFFFD576)
                              : AppColors.primaryDark,
                          disabledBackgroundColor: const Color(0xFFF0EADA),
                          disabledForegroundColor: const Color(0xFF887F69),
                          side: current
                              ? const BorderSide(
                                  color: AppColors.secondary,
                                  width: 2,
                                )
                              : null,
                        ),
                        icon: Icon(
                          locked
                              ? Icons.lock_outline_rounded
                              : const [
                                  Icons.home_rounded,
                                  Icons.storefront_rounded,
                                  Icons.park_rounded,
                                  Icons.nightlight_round,
                                  Icons.mosque_rounded,
                                ][stage.index],
                          size: locked ? 19 : 24,
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        const SizedBox(height: 8),
        Text(
          daily
              ? (_records.completed(day)
                    ? 'Challenge complete! Try to beat your score.'
                    : 'Collect ${RunnerGameModel.dailyGoal} stars and reach the gate today.')
              : 'Jump over crates and imps. Duck under banners. Follow the stars!',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.3),
        ),
        if (_records.best(_game) > 0)
          Text(
            'Best  ${_records.best(_game)} pts',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.primaryDark,
            ),
          ),

        TextButton.icon(
          onPressed: () =>
              _select(DashStage.values[_records.unlocked], daily: !daily),
          icon: Icon(
            daily
                ? Icons.map_outlined
                : _records.completed(day)
                ? Icons.check_circle_rounded
                : Icons.calendar_today_rounded,
            size: 18,
          ),
          label: Text(
            daily ? 'Choose level' : 'Daily challenge',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _message(RunnerPhase phase) {
    final paused = phase == RunnerPhase.paused;
    final won = phase == RunnerPhase.won;
    final next =
        won && !_game.daily && _game.stage.index < DashStage.values.length - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (paused)
          _preferences()
        else
          Icon(
            won ? Icons.emoji_events_rounded : Icons.replay_rounded,
            size: 40,
            color: won ? const Color(0xFFCB8721) : AppColors.primary,
          ),
        Text(
          paused
              ? 'Take a breather'
              : won
              ? 'You reached the masjid!'
              : 'Let’s try that path again',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          '${_game.stars} stars   ·   ${_game.points} pts',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark,
          ),
        ),
        if (!paused)
          Text(
            _personalBest
                ? 'New personal best!'
                : 'Best  ${_records.best(_game)} pts',
            textAlign: TextAlign.center,
          ),
        if (_unlockedNext && next)
          Text(
            '${DashStage.values[_game.stage.index + 1].title} unlocked',
            textAlign: TextAlign.center,
          ),
        if (won && !_game.daily && !next)
          const Text(
            'All five journeys complete!',
            textAlign: TextAlign.center,
          ),
        if (_game.daily)
          Text(
            _game.dailyComplete
                ? 'Daily challenge complete!'
                : 'Today’s goal · ${RunnerGameModel.dailyGoal} stars and the gate',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 12),
        if (next)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _select(DashStage.values[_game.stage.index + 1]),
              child: const Text('Next level'),
            ),
          ),
        if (next) const SizedBox(height: 10),
        AppButtonGroup(
          axis: AppButtonGroup.forTextScale(context),
          children: [
            FilledButton(
              onPressed: () => _run(restart: !paused),
              child: Text(paused ? 'Resume' : 'Retry'),
            ),
            FilledButton.tonal(
              onPressed: paused
                  ? () => _run(restart: true)
                  : () => _select(DashStage.values[_records.unlocked]),
              child: Text(paused ? 'Restart' : 'Levels'),
            ),
          ],
        ),
        if (paused)
          TextButton(
            onPressed: () => _select(DashStage.values[_records.unlocked]),
            child: const Text('Choose level'),
          ),
        if (!paused && Navigator.canPop(context))
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Games'),
          ),
      ],
    );
  }
}

class _RunnerPainter extends CustomPainter {
  _RunnerPainter(
    this.game,
    Listenable repaint,
    this.art, {
    required this.track,
    required this.scenery,
    required this.effects,
    required this.reducedMotion,
  }) : super(repaint: repaint);
  final RunnerGameModel game;
  final Map<String, ui.Image> art;
  final CourtyardTrack track;
  final RunnerScenery scenery;
  final RunnerEffects effects;
  final bool reducedMotion;
  final _paint = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final unit = math.min(h / 232, w / 270);
    final view = w / unit;
    final camera = math.min(
      game.worldX - view * .24,
      RunnerGameModel.gateX - view * .73,
    );
    double x(double world) => (world - camera) * unit;
    final ground = h * .81;
    final backdrop = art['backdrop'];
    if (backdrop == null) {
      canvas.drawColor(const Color(0xFFCFEAED), BlendMode.srcOver);
    } else {
      final imageSize = Size(
        backdrop.width.toDouble(),
        backdrop.height.toDouble(),
      );
      final sky = Rect.fromLTWH(0, 0, w, ground + 1);
      final crop = applyBoxFit(BoxFit.cover, imageSize, sky.size).source;
      final travel = switch (game.stage) {
        DashStage.village => .08 + .82 * game.progress,
        DashStage.bazaar => .55 + .44 * game.progress,
        DashStage.garden => .76 * game.progress,
        DashStage.moon => .3 + .7 * game.progress,
        DashStage.masjid => .63 + .37 * game.progress,
      };
      canvas.drawImageRect(
        backdrop,
        Rect.fromLTWH(
          (imageSize.width - crop.width) * (reducedMotion ? .5 : travel),
          (imageSize.height - crop.height) * .5,
          crop.width,
          crop.height,
        ),
        sky,
        scenery.backdrop(game.stage),
      );
    }
    scenery.paint(
      canvas,
      size,
      game.stage,
      ground,
      unit,
      reducedMotion ? 0 : game.worldX,
      reducedMotion ? 0 : game.elapsed,
    );
    track.paint(canvas, size, ground: ground, unit: unit, camera: camera);
    canvas.save();
    canvas.translate(0, ground);
    canvas.scale(unit);
    effects.path(canvas, game, camera, view, reducedMotion);
    canvas.restore();
    final gate = art['gate'];
    final gateRect = Rect.fromLTWH(
      x(RunnerGameModel.gateX) - 92 * unit,
      ground - .98 * 164 * unit,
      184 * unit,
      164 * unit,
    );
    if (gateRect.left < w && gateRect.right > 0) {
      if (gate != null) {
        _image(canvas, gate, gateRect);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(gateRect, Radius.circular(45 * unit)),
          Paint()..color = const Color(0xFFE6D7B9),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              x(RunnerGameModel.gateX) - 24 * unit,
              ground - 80 * unit,
              48 * unit,
              84 * unit,
            ),
            Radius.circular(24 * unit),
          ),
          Paint()..color = AppColors.primaryDark,
        );
      }
    }
    final playerX = x(game.worldX);
    canvas.save();
    canvas.translate(0, ground);
    canvas.scale(unit);
    effects.arrival(canvas, gateRect.center.dx / unit, game, reducedMotion);
    effects.aroundPlayer(canvas, game, playerX / unit, reducedMotion);
    canvas.restore();
    for (final obstacle in game.obstacles) {
      final left = x(obstacle.x);
      if (left > w + 20 || left + obstacle.width * unit < -20) continue;
      final rect = Rect.fromLTWH(
        left,
        ground - (obstacle.bottomAt(game.elapsed) + obstacle.height) * unit,
        obstacle.width * unit,
        obstacle.height * unit,
      );
      switch (obstacle.kind) {
        case RunnerObstacleKind.imp:
          final imp = art['imp'];
          if (imp != null) {
            _image(canvas, imp, rect.inflate(4 * unit));
          } else {
            canvas.drawOval(rect, Paint()..color = const Color(0xFFAE5E77));
          }
        case RunnerObstacleKind.barrier:
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(3 * unit)),
            Paint()..color = const Color(0xFFA96E45),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              rect.deflate(3 * unit),
              Radius.circular(unit),
            ),
            Paint()..color = const Color(0xFFC7945F),
          );
          canvas.drawLine(
            rect.topLeft + Offset(3 * unit, 3 * unit),
            rect.topRight + Offset(-3 * unit, 3 * unit),
            Paint()
              ..color = const Color(0xFFFFD38B)
              ..strokeWidth = 1.7 * unit,
          );
          _chevron(canvas, rect.center, unit, -1);
        case RunnerObstacleKind.banner:
          final postX = rect.right - 3 * unit;
          canvas.drawLine(
            Offset(postX, ground),
            Offset(postX, rect.top - 17 * unit),
            Paint()
              ..color = const Color(0xFF876447)
              ..strokeWidth = 4 * unit,
          );
          canvas.drawLine(
            Offset(rect.left - 4 * unit, rect.top),
            Offset(postX, rect.top),
            Paint()
              ..color = const Color(0xFF876447)
              ..strokeWidth = 3 * unit,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(3 * unit)),
            Paint()..color = const Color(0xFF315E65),
          );
          canvas.drawLine(
            Offset(rect.left + 4 * unit, rect.bottom - 5 * unit),
            Offset(rect.right - 4 * unit, rect.bottom - 5 * unit),
            Paint()
              ..color = const Color(0xFFE8BD67)
              ..strokeWidth = 3 * unit,
          );
          for (final offset in [-9.0, 0.0]) {
            _chevron(canvas, rect.center + Offset(0, offset * unit), unit, 1);
          }
      }
    }
    final floor =
        RunnerCourse.bridges.any(
          (start) =>
              game.worldX >= start &&
              game.worldX <= start + RunnerCourse.bridgeWidth &&
              game.jumpHeight >= RunnerCourse.bridgeHeight,
        )
        ? RunnerCourse.bridgeHeight
        : 0.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(playerX, ground + (2 - floor) * unit),
        width: (32 - (game.jumpHeight - floor) * .12) * unit,
        height: 5 * unit,
      ),
      Paint()
        ..color = AppColors.primaryDark.withValues(
          alpha: .19 * (1 - game.entryProgress),
        ),
    );
    final sprite = art[game.ducking ? 'duck' : 'run'];
    final stride = game.worldX * 9 / 65;
    final landing = (game.elapsed - game.landedAt) / .15;
    final squash = reducedMotion || landing >= 1 || game.jumping
        ? 0.0
        : math.sin(landing * math.pi) * 5;
    final bounce =
        game.active && !game.jumping && !reducedMotion && !game.ducking
        ? math.sin(stride * math.pi).abs() * 2
        : 0.0;
    final playerHeight = ((game.ducking ? 33.0 : 61.0) - squash) * unit;
    final playerWidth = (game.ducking ? 51.0 : 44.0) * unit;
    final destination = Rect.fromLTWH(
      playerX - playerWidth / 2,
      ground - (game.jumpHeight + bounce) * unit - playerHeight,
      playerWidth,
      playerHeight,
    );
    if (sprite != null) {
      final frameWidth = sprite.width / (game.ducking ? 1 : 4);
      final frame = game.ducking || reducedMotion || !game.active
          ? 0
          : game.jumping
          ? game.descending
                ? 3
                : 1
          : stride.floor() % 4;
      final source = Rect.fromLTWH(
        frame * frameWidth,
        0,
        frameWidth,
        sprite.height.toDouble(),
      );
      _paint.color = Colors.white.withValues(
        alpha: (1 - game.entryProgress) * (game.recovering ? .68 : 1),
      );
      final recovery = (game.elapsed - game.hurtAt) / .3;
      final lean = reducedMotion
          ? 0.0
          : recovery < 1
          ? -.23 * math.sin(math.pi * recovery)
          : game.jumping
          ? (game.descending ? -.075 : .08)
          : game.boost > 0
          ? .08
          : 0.0;
      canvas.save();
      canvas.translate(destination.center.dx, destination.bottom);
      canvas.rotate(lean);
      _image(
        canvas,
        sprite,
        Rect.fromLTWH(
          -playerWidth / 2,
          -playerHeight,
          playerWidth,
          playerHeight,
        ),
        source: source,
      );
      canvas.restore();
      _paint.color = Colors.white;
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          destination.deflate(7 * unit),
          Radius.circular(8 * unit),
        ),
        Paint()..color = AppColors.primary,
      );
    }
    if (game.worldX > RunnerGameModel.gateX && gate != null) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(
          x(RunnerGameModel.gateX) + 20 * unit,
          gateRect.top,
          gateRect.width,
          gateRect.height,
        ),
      );
      _image(canvas, gate, gateRect);
      canvas.restore();
    }
  }

  void _chevron(Canvas c, Offset at, double unit, int direction) {
    final dy = 3 * unit * direction;
    c.drawPath(
      Path()
        ..moveTo(at.dx - unit * 6, at.dy - dy)
        ..lineTo(at.dx, at.dy + dy)
        ..lineTo(at.dx + unit * 6, at.dy - dy),
      Paint()
        ..color = const Color(0xFFFFE5A9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7 * unit
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  void _image(Canvas canvas, ui.Image image, Rect destination, {Rect? source}) {
    source ??= Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final fitted = applyBoxFit(BoxFit.contain, source.size, destination.size);
    canvas.drawImageRect(
      image,
      source,
      Alignment.bottomCenter.inscribe(fitted.destination, destination),
      _paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RunnerPainter oldDelegate) =>
      oldDelegate.reducedMotion != reducedMotion || oldDelegate.game != game;
}
