import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shared/index.dart';
import '../screens/explore_widgets.dart';

@immutable
class PicturePuzzleImage {
  const PicturePuzzleImage(this.title, this.asset);
  final String title;
  final String asset;
}

const picturePuzzleImages = <PicturePuzzleImage>[
  PicturePuzzleImage(
    'Mosque',
    'assets/explore/games/puzzles/puzzle-mosque.webp',
  ),
  PicturePuzzleImage(
    'Quran corner',
    'assets/explore/games/puzzles/puzzle-quran-corner.webp',
  ),
  PicturePuzzleImage(
    'Prayer room',
    'assets/explore/games/puzzles/puzzle-prayer-room.webp',
  ),
  PicturePuzzleImage(
    'Ramadan courtyard',
    'assets/explore/games/puzzles/puzzle-ramadan-courtyard.webp',
  ),
  PicturePuzzleImage(
    'Garden',
    'assets/explore/games/puzzles/puzzle-garden.webp',
  ),
];

/// Piece 15 denotes the empty cell.
@immutable
class PicturePuzzleRound {
  const PicturePuzzleRound._(
    this.image,
    this.pieces,
    this.moves,
    this.shuffleSolution,
  );

  factory PicturePuzzleRound.solved(PicturePuzzleImage image) =>
      PicturePuzzleRound._(
        image,
        List<int>.unmodifiable(List.generate(16, (index) => index)),
        0,
        const [],
      );

  factory PicturePuzzleRound.start(Random random, {PicturePuzzleImage? avoid}) {
    final choices = picturePuzzleImages
        .where((image) => image != avoid)
        .toList();
    return PicturePuzzleRound._shuffle(
      choices[random.nextInt(choices.length)],
      random,
    );
  }

  PicturePuzzleRound restart(Random random) =>
      PicturePuzzleRound._shuffle(image, random, avoid: pieces);

  final PicturePuzzleImage image;
  final List<int> pieces;
  final int moves;

  final List<int> shuffleSolution;

  int get gap => pieces.indexOf(15);
  int get placedCount => _placed(pieces);
  static int _placed(List<int> pieces) => pieces.indexed
      .where((entry) => entry.$2 != 15 && entry.$1 == entry.$2)
      .length;
  bool get isSolved => placedCount == 15;
  int get manhattanDistance => _distance(pieces);
  static int _distance(List<int> pieces) =>
      pieces.indexed.fold(0, (distance, entry) {
        if (entry.$2 == 15) return distance;
        return distance +
            (entry.$1 ~/ 4 - entry.$2 ~/ 4).abs() +
            (entry.$1 % 4 - entry.$2 % 4).abs();
      });

  static final _neighbors = [
    for (var slot = 0; slot < 16; slot++)
      [
        if (slot >= 4) slot - 4,
        if (slot % 4 > 0) slot - 1,
        if (slot % 4 < 3) slot + 1,
        if (slot < 12) slot + 4,
      ],
  ];

  bool canMove(int slot) => _neighbors[gap].contains(slot);
  List<int> get legalSlots => List.of(_neighbors[gap]);

  PicturePuzzleRound move(int slot) {
    if (!canMove(slot)) return this;
    final next = List<int>.of(pieces);
    next[gap] = next[slot];
    next[slot] = 15;
    return PicturePuzzleRound._(
      image,
      List<int>.unmodifiable(next),
      moves + 1,
      shuffleSolution,
    );
  }

  static PicturePuzzleRound _shuffle(
    PicturePuzzleImage image,
    Random random, {
    List<int>? avoid,
  }) {
    final pieces = List.generate(16, (index) => index);
    var gap = 15;
    final undo = <int>[];
    do {
      // Walk a single board, skipping the reverse move without copying it.
      final choices = _neighbors[gap];
      final skip = undo.isEmpty ? -1 : choices.indexOf(undo.last);
      var pick = random.nextInt(choices.length - (skip < 0 ? 0 : 1));
      if (skip >= 0 && pick >= skip) pick++;
      final slot = choices[pick];
      undo.add(gap);
      pieces[gap] = pieces[slot];
      pieces[slot] = 15;
      gap = slot;
    } while (undo.length < 160 ||
        _distance(pieces) < 28 ||
        _placed(pieces) > 4 ||
        (avoid != null &&
            pieces.indexed.every((entry) => avoid[entry.$1] == entry.$2)));
    return PicturePuzzleRound._(
      image,
      List.unmodifiable(pieces),
      0,
      List<int>.unmodifiable(undo.reversed),
    );
  }
}

class PicturePuzzleScreen extends StatefulWidget {
  const PicturePuzzleScreen({super.key, this.initialRound});

  @visibleForTesting
  final PicturePuzzleRound? initialRound;

  @override
  State<PicturePuzzleScreen> createState() => _PicturePuzzleScreenState();
}

typedef _TileLayout = (PicturePuzzleImage, int, double, double);

class _PicturePuzzleScreenState extends State<PicturePuzzleScreen>
    with SingleTickerProviderStateMixin {
  static const _instructions =
      'Tap or swipe a marked tile into the gap. Put tiles 1–15 in order.';
  final _random = Random();
  late PicturePuzzleRound _round =
      widget.initialRound ?? PicturePuzzleRound.start(_random);
  late final AnimationController _slide;
  final _idleTiles = <int, ({_TileLayout layout, Widget tile})>{};

  @override
  void initState() {
    super.initState();
    _slide =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 160),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            setState(() => _movingPiece = null);
          }
        });
  }

  int? _movingPiece;
  Offset _drag = Offset.zero;
  bool get _busy => _movingPiece != null;

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _move(int slot) {
    if (_busy || _round.isSolved || !_round.canMove(slot)) return;
    final animate = !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _movingPiece = animate ? _round.pieces[slot] : null;
      _round = _round.move(slot);
    });
    if (animate) _slide.forward(from: 0);
  }

  void _swipe(int slot) {
    final gap = _round.gap;
    final horizontal = slot ~/ 4 == gap ~/ 4;
    final distance = horizontal ? _drag.dx : _drag.dy;
    final crossDistance = horizontal ? _drag.dy : _drag.dx;
    final direction = horizontal ? gap % 4 - slot % 4 : gap ~/ 4 - slot ~/ 4;
    if (distance.abs() >= 12 &&
        distance.abs() > crossDistance.abs() &&
        distance.sign == direction.sign) {
      _move(slot);
    }
  }

  Future<void> _replaceRound({required bool newPicture}) async {
    if (_round.moves > 0 && !_round.isSolved) {
      final confirmed = await confirmAction(
        context,
        title: newPicture ? 'Start a new picture?' : 'Reshuffle this puzzle?',
        message: 'Your moves in this puzzle will be lost.',
        confirm: newPicture ? 'New picture' : 'Reshuffle',
        cancel: 'Keep playing',
      );
      if (!mounted || confirmed != true) return;
    }
    setState(
      () => _round = newPicture
          ? PicturePuzzleRound.start(_random, avoid: _round.image)
          : _round.restart(_random),
    );
  }

  void _restart() => _replaceRound(newPicture: false);
  void _next() => _replaceRound(newPicture: true);

  @override
  Widget build(BuildContext context) => ExplorePage(
    title: 'Sliding Puzzle',
    child: LayoutBuilder(
      builder: (context, bounds) {
        final landscape = bounds.maxWidth >= 580 && bounds.maxHeight < 560;
        if (landscape) {
          final boardSize = min(
            bounds.maxWidth - 280,
            max(224.0, bounds.maxHeight - 24),
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _details(context)),
                const SizedBox(width: 20),
                SizedBox(width: boardSize, child: _board()),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 112),
          children: [
            _heading(context),
            const SizedBox(height: 6),
            Text(_instructions, style: AppTextStyles.bodyMedium(context)),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: _board(),
              ),
            ),
            const SizedBox(height: 14),
            _status(context),
            const SizedBox(height: 16),
            _controls(context),
          ],
        );
      },
    ),
  );

  Widget _heading(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    children: [
      Text(_round.image.title, style: AppTextStyles.titleLarge(context)),
      TextButton.icon(
        onPressed: _preview,
        icon: const Icon(Icons.image_outlined, size: 20),
        label: const Text('Preview'),
      ),
    ],
  );

  Widget _details(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(context),
      const SizedBox(height: 8),
      Text(_instructions, style: AppTextStyles.bodyMedium(context)),
      const SizedBox(height: 16),
      _status(context),
      const SizedBox(height: 16),
      _controls(context),
    ],
  );

  Widget _status(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 6,
        children: [
          Text(
            '${_round.moves} ${_round.moves == 1 ? 'move' : 'moves'}',
            style: AppTextStyles.titleSmall(context),
          ),
          Text('${_round.placedCount} / 15 in place'),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: _round.placedCount / 15,
        minHeight: 6,
        borderRadius: BorderRadius.circular(6),
        backgroundColor: AppColors.borderLight,
        semanticsLabel: 'Puzzle progress',
      ),
      if (_round.isSolved && !_busy) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            'Picture complete! Beautifully done.',
            style: AppTextStyles.successText(context),
          ),
        ),
      ],
    ],
  );

  Widget _controls(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => AppButtonGroup(
      axis: AppButtonGroup.forWidth(context, bounds.maxWidth),
      children: [
        OutlinedButton(
          onPressed: _busy ? null : _restart,
          child: const Text('Reshuffle', textAlign: TextAlign.center),
        ),
        FilledButton(
          onPressed: _busy ? null : _next,
          child: Text(
            _round.isSolved ? 'Next puzzle' : 'New picture',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  );

  void _preview() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_round.image.title),
        content: SizedBox(
          width: 400,
          child: AspectRatio(
            aspectRatio: 1,
            child: Image.asset(
              _round.image.asset,
              fit: BoxFit.cover,
              semanticLabel: 'Complete ${_round.image.title} picture',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to puzzle'),
          ),
        ],
      ),
    );
  }

  Widget _board() => LayoutBuilder(
    builder: (context, bounds) {
      const spacing = 3.0;
      final size = bounds.maxWidth;
      final tile = (size - spacing * 3) / 4;
      final step = tile + spacing;
      return SizedBox(
        key: const ValueKey('sliding-puzzle-board'),
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primaryDark,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                if (!_round.isSolved || _busy)
                  Positioned(
                    key: const ValueKey('puzzle-gap'),
                    left: _round.gap % 4 * step,
                    top: _round.gap ~/ 4 * step,
                    width: tile,
                    height: tile,
                    child: Semantics(
                      label: 'Empty space',
                      child: const Center(
                        child: Icon(
                          Icons.open_with_rounded,
                          size: 24,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                for (var piece = 0; piece < 16; piece++)
                  if (piece != 15 || (_round.isSolved && !_busy))
                    _tile(piece, tile, step),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _tile(int piece, double size, double step) {
    final slot = _round.pieces.indexOf(piece);
    final enabled = !_busy && !_round.isSolved && _round.canMove(slot);
    // Idle tiles have no gesture callbacks or hints tied to the current gap.
    final idle = !enabled && piece != _movingPiece && !_round.isSolved;
    final layout = (_round.image, slot, size, step);
    final cached = _idleTiles[piece];
    if (idle && cached != null && cached.layout == layout) return cached.tile;
    final horizontal = slot ~/ 4 == _round.gap ~/ 4;
    final direction = horizontal
        ? (slot < _round.gap ? 'right' : 'left')
        : (slot < _round.gap ? 'down' : 'up');
    final offset = Offset(
      (_round.gap % 4 - slot % 4) * step / size,
      (_round.gap ~/ 4 - slot ~/ 4) * step / size,
    );
    final tile = Positioned(
      key: ValueKey('puzzle-position-$piece'),
      left: slot % 4 * step,
      top: slot ~/ 4 * step,
      width: size,
      height: size,
      child: SlideTransition(
        key: ValueKey('puzzle-slide-$piece'),
        position: piece == _movingPiece
            ? _slide
                  .drive(CurveTween(curve: Curves.easeOutCubic))
                  .drive(Tween(begin: offset, end: Offset.zero))
            : const AlwaysStoppedAnimation(Offset.zero),
        child: Semantics(
          key: ValueKey('puzzle-piece-$piece'),
          label:
              'Tile ${piece + 1}, row ${slot ~/ 4 + 1}, column ${slot % 4 + 1}',
          hint: enabled ? 'Slide $direction into the empty space' : null,
          button: true,
          enabled: enabled,
          onTap: enabled ? () => _move(slot) : null,
          child: ExcludeSemantics(
            child: GestureDetector(
              onHorizontalDragStart: enabled && horizontal
                  ? (_) => _drag = Offset.zero
                  : null,
              onHorizontalDragUpdate: enabled && horizontal
                  ? (event) => _drag += event.delta
                  : null,
              onHorizontalDragEnd: enabled && horizontal
                  ? (_) => _swipe(slot)
                  : null,
              onVerticalDragStart: enabled && !horizontal
                  ? (_) => _drag = Offset.zero
                  : null,
              onVerticalDragUpdate: enabled && !horizontal
                  ? (event) => _drag += event.delta
                  : null,
              onVerticalDragEnd: enabled && !horizontal
                  ? (_) => _swipe(slot)
                  : null,
              child: Material(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(3),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      key: ValueKey('puzzle-art-piece-$piece'),
                      left: -(piece % 4) * size,
                      top: -(piece ~/ 4) * size,
                      width: size * 4,
                      height: size * 4,
                      child: Image.asset(
                        _round.image.asset,
                        fit: BoxFit.cover,
                        cacheWidth: 1024,
                      ),
                    ),
                    if (piece != 15 && (!_round.isSolved || _busy))
                      Positioned(
                        left: 4,
                        top: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .93),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            child: Text(
                              '${piece + 1}',
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (enabled)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: DecoratedBox(
                          key: ValueKey('puzzle-arrow-$piece'),
                          decoration: BoxDecoration(
                            color: AppColors.primaryDark,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              switch (direction) {
                                'right' => Icons.arrow_forward_rounded,
                                'left' => Icons.arrow_back_rounded,
                                'up' => Icons.arrow_upward_rounded,
                                _ => Icons.arrow_downward_rounded,
                              },
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: enabled ? () => _move(slot) : null,
                          canRequestFocus: enabled,
                          focusColor: AppColors.secondary.withValues(
                            alpha: .45,
                          ),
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
    );
    if (idle) _idleTiles[piece] = (layout: layout, tile: tile);
    return tile;
  }
}
