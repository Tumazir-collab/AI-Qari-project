import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/games/picture_puzzle_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (font, path) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('Merienda', 'fonts/Merienda.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font)..addFont(rootBundle.load(path))).load();
    }
  });

  test('only orthogonal neighbors move, without row wrapping or mutation', () {
    final solved = PicturePuzzleRound.solved(picturePuzzleImages.first);
    expect(solved.pieces, List.generate(16, (index) => index));
    expect(solved.legalSlots, [11, 14]);
    for (final invalid in [-1, 0, 10, 12, 15, 16]) {
      expect(solved.canMove(invalid), isFalse);
      expect(identical(solved.move(invalid), solved), isTrue);
    }
    final moved = solved.move(14);
    expect(moved.gap, 14);
    expect(moved.pieces[15], 14);
    expect(moved.moves, 1);
    expect(moved.placedCount, 14);
    expect(solved.moves, 0);
    expect(solved.gap, 15);
    expect(() => moved.pieces[0] = 9, throwsUnsupportedError);
    var leftEdge = solved.move(14).move(13).move(12);
    expect(leftEdge.gap, 12);
    expect(leftEdge.canMove(11), isFalse);
    expect(identical(leftEdge.move(11), leftEdge), isTrue);
    leftEdge = leftEdge.move(8);
    expect(leftEdge.legalSlots, [4, 9, 12]);
    final complete = moved.move(15);
    expect(complete.isSolved, isTrue);
    expect(complete.moves, 2);
    expect(complete.placedCount, 15);
  });

  test(
    'all five substantial shuffles are solvable, reversible and restart differently',
    () {
      final seen = <PicturePuzzleImage>{};
      PicturePuzzleImage? previous;
      for (var seed = 0; seed < 100; seed++) {
        final round = PicturePuzzleRound.start(Random(seed), avoid: previous);
        expect(
          round.pieces.toSet(),
          Set.of(List.generate(16, (index) => index)),
        );
        expect(round.pieces.length, 16);
        expect(round.image, isNot(previous));
        expect(round.moves, 0);
        expect(round.isSolved, isFalse);
        expect(round.manhattanDistance, greaterThanOrEqualTo(28));
        expect(round.placedCount, lessThanOrEqualTo(4));
        expect(round.shuffleSolution.length, greaterThanOrEqualTo(160));
        final numbered = round.pieces.where((piece) => piece != 15).toList();
        var inversions = 0;
        for (var i = 0; i < numbered.length; i++) {
          for (var j = i + 1; j < numbered.length; j++) {
            if (numbered[i] > numbered[j]) inversions++;
          }
        }
        expect((inversions + 4 - round.gap ~/ 4).isOdd, isTrue);
        var restored = round;
        int? previousGap;
        for (final slot in round.shuffleSolution) {
          expect(restored.canMove(slot), isTrue);
          expect(slot, isNot(previousGap));
          previousGap = restored.gap;
          restored = restored.move(slot);
        }
        expect(restored.isSolved, isTrue);
        expect(restored.moves, round.shuffleSolution.length);
        expect(restored.placedCount, 15);
        final restarted = round.restart(Random(seed));
        expect(restarted.image, round.image);
        expect(restarted.pieces, isNot(round.pieces));
        expect(restarted.moves, 0);
        expect(restarted.isSolved, isFalse);
        previous = round.image;
        seen.add(round.image);
      }
      expect(seen, picturePuzzleImages.toSet());
    },
  );

  testWidgets('replacing an unfinished puzzle requires confirmation', (
    tester,
  ) async {
    _viewport(tester, const Size(390, 844));
    final round = PicturePuzzleRound.solved(picturePuzzleImages.first).move(14);
    await _pump(tester, round);
    await tester.ensureVisible(find.text('Reshuffle'));
    await tester.tap(find.text('Reshuffle'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your moves in this puzzle will be lost.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Keep playing'));
    await tester.pumpAndSettle();
    expect(find.text('1 move'), findsOneWidget);
    await tester.tap(find.text('Reshuffle'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Reshuffle'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 moves'), findsOneWidget);
  });

  testWidgets(
    'one tile physically slides into the gap; rapid input is blocked',
    (tester) async {
      _viewport(tester, const Size(390, 844));
      final round = PicturePuzzleRound.start(Random(24));
      await _pump(tester, round);
      final legal = round.legalSlots.first;
      final movingPiece = round.pieces[legal];
      for (final (slot, piece) in round.pieces.indexed) {
        expect(
          find.byKey(ValueKey('puzzle-arrow-$piece')),
          round.canMove(slot) ? findsOneWidget : findsNothing,
        );
      }
      final before = _positions(tester);
      final oldGap = tester.getTopLeft(
        find.byKey(const ValueKey('puzzle-gap')),
      );
      final next = round.move(legal);
      final invalid = List.generate(16, (slot) => slot).firstWhere(
        (slot) =>
            slot != round.gap && !round.canMove(slot) && !next.canMove(slot),
      );
      final stationary = tester.widget(_piece(round.pieces[invalid]));
      await tester.tap(_piece(round.pieces[invalid]));
      await tester.pump();
      expect(find.text('0 moves'), findsOneWidget);
      await tester.tap(_piece(movingPiece));
      await tester.pump();
      expect(find.text('1 move'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('puzzle-gap'))),
        before[movingPiece],
      );
      expect(tester.getTopLeft(_piece(movingPiece)), before[movingPiece]);
      expect(tester.widget(_piece(round.pieces[invalid])), same(stationary));
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.widget(_piece(round.pieces[invalid])), same(stationary));
      final during = _positions(tester);
      expect(during[movingPiece], isNot(before[movingPiece]));
      expect(during[movingPiece], isNot(oldGap));
      for (var piece = 0; piece < 15; piece++) {
        if (piece != movingPiece) expect(during[piece], before[piece]);
      }
      final secondPiece = next.pieces[next.legalSlots.first];
      await tester.tap(_piece(secondPiece));
      await tester.pump();
      expect(find.text('1 move'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_piece(movingPiece)), oldGap);
      expect(tester.widget(_piece(round.pieces[invalid])), same(stationary));
      for (final (slot, piece) in next.pieces.indexed) {
        expect(
          find.byKey(ValueKey('puzzle-arrow-$piece')),
          next.canMove(slot) ? findsOneWidget : findsNothing,
        );
      }
      expect(tester.takeException(), isNull);

      await tester.tap(_piece(secondPiece));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('idle puzzle tiles follow board size and picture changes', (
    tester,
  ) async {
    _viewport(tester, const Size(390, 844));
    final round = PicturePuzzleRound.start(Random(24));
    await _pump(tester, round);
    ImageProvider artwork(int piece) => tester
        .widget<Image>(
          find.descendant(of: _piece(piece), matching: find.byType(Image)),
        )
        .image;
    final originalArt = artwork(0);
    final original = tester.getSize(_piece(0));
    tester.view.physicalSize = const Size(450, 900);
    await tester.pumpAndSettle();
    final width = tester.getSize(_piece(0)).width;
    expect(width, greaterThan(original.width));
    await tester.tap(find.text('New picture'));
    await tester.pumpAndSettle();
    final images = <ImageProvider>{};
    for (var piece = 0; piece < 15; piece++) {
      expect(tester.getSize(_piece(piece)).width, width);
      images.add(artwork(piece));
    }
    expect(images, hasLength(1));
    expect(images.single, isNot(originalArt));
  });

  testWidgets(
    'swipes must point into the gap; keyboard and semantic actions work',
    (tester) async {
      _viewport(tester, const Size(390, 844));
      final semantics = tester.ensureSemantics();
      try {
        final round = PicturePuzzleRound.solved(
          picturePuzzleImages.first,
        ).move(14).move(10);
        await _pump(tester, round, reducedMotion: true);
        await tester.drag(_piece(10), const Offset(0, 35));
        await tester.pumpAndSettle();
        expect(find.text('2 moves'), findsOneWidget);
        await tester.drag(_piece(10), const Offset(0, -35));
        await tester.pump();
        expect(find.text('3 moves'), findsOneWidget);
        expect(_boardAnimating(tester), isFalse);
        final movable = _piece(14);
        final ink = find.descendant(
          of: movable,
          matching: find.byType(InkWell),
        );
        final focusChild = find
            .descendant(of: ink, matching: find.byType(MouseRegion))
            .first;
        Focus.of(tester.element(focusChild)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('4 moves'), findsOneWidget);
        expect(
          find.text('Picture complete! Beautifully done.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('puzzle-gap')), findsNothing);
        expect(
          find.byKey(const ValueKey('puzzle-art-piece-15')),
          findsOneWidget,
        );
        expect(
          tester.getSemantics(movable).flagsCollection.isEnabled,
          ui.Tristate.isFalse,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'semantic activation solves with reduced motion and preview shows the whole image',
    (tester) async {
      _viewport(tester, const Size(390, 844));
      final semantics = tester.ensureSemantics();
      try {
        final round = PicturePuzzleRound.solved(
          picturePuzzleImages.first,
        ).move(14);
        await _pump(tester, round, reducedMotion: true);
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel('Complete Mosque picture'),
          findsOneWidget,
        );
        await tester.tap(find.text('Back to puzzle'));
        await tester.pumpAndSettle();
        tester
            .renderObject<RenderObject>(_piece(14))
            .owner!
            .semanticsOwner!
            .performAction(
              tester.getSemantics(_piece(14)).id,
              ui.SemanticsAction.tap,
            );
        await tester.pump();
        expect(
          find.text('Picture complete! Beautifully done.'),
          findsOneWidget,
        );
        expect(_boardAnimating(tester), isFalse);
        expect(find.byKey(const ValueKey('puzzle-gap')), findsNothing);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('default screen starts a substantial 15-tile challenge', (
    tester,
  ) async {
    for (final (size, scale, name) in [
      (const Size(320, 640), 2.0, 'phone-320-text-scale-2'),
      (const Size(390, 844), 1.0, 'phone-390'),
      (const Size(1024, 900), 1.0, 'tablet-1024'),
      (const Size(740, 360), 2.0, 'landscape-740-text-scale-2'),
    ]) {
      _viewport(tester, size);
      final captureKey = GlobalKey();
      await _pump(tester, null, scale: scale, captureKey: captureKey);
      await _precachePuzzleImages(tester);
      await tester.pumpAndSettle();
      final bodyScroll = find
          .ancestor(
            of: find.byKey(const ValueKey('sliding-puzzle-board')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('0 moves'),
        140,
        scrollable: bodyScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('0 moves'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^[0-4] / 15 in place$')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('puzzle-gap')), findsOneWidget);
      for (var piece = 0; piece < 15; piece++) {
        expect(_piece(piece), findsOneWidget);
        expect(tester.getSize(_piece(piece)).width, greaterThanOrEqualTo(48));
      }
      expect(find.byKey(const ValueKey('puzzle-art-piece-15')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('sliding-puzzle-board')),
      );
      await tester.pumpAndSettle();
      await _capture(tester, captureKey, '$name-scrambled');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets(
    'near-solved fixture remains readable at phone, tablet, landscape and 2× text',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        for (final (size, scale, name) in [
          (const Size(320, 640), 2.0, 'phone-320-text-scale-2'),
          (const Size(390, 844), 1.0, 'phone-390'),
          (const Size(1024, 900), 1.0, 'tablet-1024'),
          (const Size(740, 360), 2.0, 'landscape-740-text-scale-2'),
        ]) {
          _viewport(tester, size);
          final round = PicturePuzzleRound.solved(
            picturePuzzleImages.first,
          ).move(14);
          final captureKey = GlobalKey();
          await _pump(tester, round, scale: scale, captureKey: captureKey);
          await _precachePuzzleImages(tester);
          await tester.pumpAndSettle();
          await _capture(tester, captureKey, '$name-normal');
          expect(find.text('Sliding Puzzle'), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(r'Tile \d+, row \d, column \d')),
            findsNWidgets(15),
          );
          for (var piece = 0; piece < 15; piece++) {
            final tile = tester.getSize(_piece(piece));
            expect(tile.width, greaterThanOrEqualTo(48));
            expect(tile.height, greaterThanOrEqualTo(48));
            final crop = tester.widget<Positioned>(
              find.byKey(ValueKey('puzzle-art-piece-$piece')),
            );
            expect(crop.left, closeTo(-(piece % 4) * tile.width, .01));
            expect(crop.top, closeTo(-(piece ~/ 4) * tile.height, .01));
            expect(crop.width, closeTo(tile.width * 4, .01));
          }
          final scrollable = find
              .ancestor(
                of: find.byKey(const ValueKey('sliding-puzzle-board')),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.ensureVisible(_piece(14));
          await tester.pumpAndSettle();
          await tester.tap(_piece(14));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          await _capture(tester, captureKey, '$name-sliding');
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('puzzle-art-piece-15')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.text('Next puzzle'),
            140,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await _capture(tester, captureKey, '$name-solved');
          expect(
            find.text('Picture complete! Beautifully done.'),
            findsOneWidget,
          );
          expect(find.text('15 / 15 in place'), findsOneWidget);
          await tester.tap(find.text('Reshuffle'));
          await tester.pumpAndSettle();
          expect(find.text('0 moves'), findsOneWidget);
          expect(find.text('New picture'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Preview'),
            -180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(find.text('Mosque'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('New picture'),
            140,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('New picture'));
          await tester.pumpAndSettle();
          await _precachePuzzleImages(tester);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('Preview'),
            -180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(find.text('Mosque'), findsNothing);
          expect(
            picturePuzzleImages
                .skip(1)
                .where((image) => find.text(image.title).evaluate().isNotEmpty),
            hasLength(1),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      } finally {
        semantics.dispose();
      }
    },
  );
}

Finder _piece(int piece) => find.byKey(ValueKey('puzzle-piece-$piece'));

bool _boardAnimating(WidgetTester tester) => tester
    .widgetList<SlideTransition>(
      find.descendant(
        of: find.byKey(const ValueKey('sliding-puzzle-board')),
        matching: find.byType(SlideTransition),
      ),
    )
    .any(
      (slide) =>
          slide.position is! AlwaysStoppedAnimation<Offset> &&
          slide.position.isAnimating,
    );

Map<int, Offset> _positions(WidgetTester tester) => {
  for (var piece = 0; piece < 15; piece++)
    piece: tester.getTopLeft(_piece(piece)),
};

void _viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  PicturePuzzleRound? round, {
  double scale = 1,
  bool reducedMotion = false,
  GlobalKey? captureKey,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reducedMotion,
            ),
            child: RepaintBoundary(
              key: captureKey,
              child: round == null
                  ? const PicturePuzzleScreen()
                  : PicturePuzzleScreen(initialRound: round),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _precachePuzzleImages(WidgetTester tester) async {
  final context = tester.element(find.byType(PicturePuzzleScreen));
  final providers = tester
      .widgetList<Image>(find.byType(Image))
      .map((image) => image.image)
      .toSet();
  await tester.runAsync(() async {
    await Future.wait(
      providers.map((provider) => precacheImage(provider, context)),
    );
  });
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage(pixelRatio: tester.view.devicePixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.impeccable/review/explore-v10045')
      ..createSync(recursive: true);
    File(
      '${directory.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
