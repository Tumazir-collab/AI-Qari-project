import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/games/picture_puzzle_screen.dart';
import 'package:ai_qari_project/features/explore/games/runner_game_screen.dart';
import 'package:ai_qari_project/features/explore/screens/games_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (name, path) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('Merienda', 'fonts/Merienda.ttf'),
    ]) {
      await (FontLoader(name)..addFont(rootBundle.load(path))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final (size, scale, name) in [
    (const Size(390, 844), 1.0, 'phone'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(1024, 900), 1.0, 'tablet'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('Games opens both activities and fits $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ProviderScope(
            overrides: [exploreStoreProvider.overrideWithValue(store)],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const GamesScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final context = tester.element(find.byType(GamesScreen));
        final providers = tester
            .widgetList<Image>(find.byType(Image))
            .map((image) => image.image)
            .toSet();
        for (final provider in providers) {
          await precacheImage(provider, context);
        }
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capture(tester, key, 'games-$name');
      await tester.ensureVisible(find.text('Open runner'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open runner'));
      await tester.pumpAndSettle();
      expect(find.byType(RunnerGameScreen), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Open puzzle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open puzzle'));
      await tester.pumpAndSettle();
      expect(find.byType(PicturePuzzleScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('sliding-puzzle-board')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('puzzle-gap')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(GamesScreen), findsOneWidget);
      if (name == 'phone') {
        await tester.tap(find.byTooltip('Explore tools'));
        await tester.pumpAndSettle();
        final gamesEntry = find.text('Games').last;
        await tester.ensureVisible(gamesEntry);
        await tester.pumpAndSettle();
        await tester.tap(gamesEntry);
        await tester.pumpAndSettle();
        expect(find.byType(GamesScreen), findsOneWidget);
        expect(find.text('Open runner'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.impeccable/review/explore-v10045')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
