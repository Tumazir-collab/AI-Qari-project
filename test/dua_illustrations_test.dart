import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_library_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_visuals.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreCatalog catalog;
  setUpAll(() async {
    catalog = await ExploreCatalog.load();
    for (final font in [
      'Roboto',
      'Merienda',
      'MaterialIcons',
      'NotoNaskhArabic',
    ]) {
      final path = font == 'Merienda'
          ? 'fonts/Merienda.ttf'
          : font == 'MaterialIcons'
          ? 'fonts/MaterialIcons-Regular.otf'
          : 'fonts/$font-Regular.ttf';
      await (FontLoader(font)..addFont(rootBundle.load(path))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('all 30 daily dua illustrations are mapped and decodable', () async {
    const expected = <int, String>{
      1: 'waking-up',
      105: 'bedtime',
      178: 'before-eating',
      180: 'after-eating',
      10: 'entering-toilet',
      11: 'leaving-toilet',
      12: 'before-wudu',
      13: 'after-wudu',
      5: 'getting-dressed',
      6: 'new-clothes',
      16: 'leaving-home',
      18: 'entering-home',
      20: 'entering-mosque',
      21: 'leaving-mosque',
      25: 'after-adhan',
      206: 'boarding-transport',
      207: 'travelling',
      217: 'returning-travel',
      208: 'entering-town',
      209: 'market',
      172: 'rain',
      173: 'after-rain',
      166: 'wind',
      188: 'sneezing',
      -188: 'reply-sneeze',
      147: 'visiting-sick',
      243: 'bodily-pain',
      121: 'worry-sadness',
      250: 'forgiveness',
      -1724: 'parents',
    };
    expect(duaIllustrationSlugs, expected);
    final items = dailyDuas(catalog);
    expect(items.map((item) => item['id']).toSet(), expected.keys.toSet());

    for (final entry in expected.entries) {
      final path = 'assets/explore/duas/${entry.value}.webp';
      expect(duaIllustrationAssetFor(entry.key), path);
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: path);
      expect(frame.image.height, greaterThan(0), reason: path);
      frame.image.dispose();
      codec.dispose();
    }
    expect(duaIllustrationAssetFor('not-a-dua'), isNull);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('dua art and empty search fit at ${width.toInt()}px / 2x', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;

      await tester.pumpWidget(
        _app(DevotionsScreen(catalog: catalog), store, 2),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'no-such-dua-xyz');
      await tester.pumpAndSettle();
      expect(find.text('No duas found'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await _scrollUntilTextVisible(tester, 'Waking up');
      expect(
        _assetImages('assets/explore/duas/waking-up.webp'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('collection and saved dua open with the same illustration', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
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
        child: _app(DevotionsScreen(catalog: catalog), store, 1),
      ),
    );
    await tester.pumpAndSettle();
    final wakingUp = find.text('Waking up').first;
    await tester.ensureVisible(wakingUp);
    await tester.pump();
    await tester.tap(wakingUp);
    await tester.pumpAndSettle();
    expect(_assetImages('assets/explore/duas/waking-up.webp'), findsOneWidget);
    expect(find.text('Meaning'), findsOneWidget);
    expect(find.text(catalog.items(1).first['ar'] as String), findsOneWidget);
    await _capture(tester, key, '390-detail');

    await store.toggleSaved('dua:1', 'Waking up');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(ExploreSavedScreen(catalog: catalog), store, 1),
      ),
    );
    await tester.pumpAndSettle();
    expect(_assetImages('assets/explore/duas/waking-up.webp'), findsOneWidget);
    final savedDua = find.text('Waking up');
    await tester.ensureVisible(savedDua);
    await tester.pump();
    await _capture(tester, key, '390-saved-list');
    await tester.tap(savedDua);
    await tester.pumpAndSettle();
    expect(_assetImages('assets/explore/duas/waking-up.webp'), findsOneWidget);
    await _capture(tester, key, '390-saved-detail');
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale, name) in [
    (const Size(390, 844), 1.0, '390'),
    (const Size(320, 640), 2.0, '320-2x'),
    (const Size(1024, 900), 1.0, '1024'),
  ]) {
    testWidgets('dua illustration captures at $name', (tester) async {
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
          child: _app(DevotionsScreen(catalog: catalog), store, scale),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capture(tester, key, '$name-list-top');

      final search = find.byType(TextField);
      await tester.ensureVisible(search);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'no-such-dua-xyz');
      await tester.pumpAndSettle();
      expect(find.text('No duas found'), findsOneWidget);
      await _capture(tester, key, '$name-search-empty');
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      final prayer = find.ancestor(
        of: find.text('Prayer').first,
        matching: find.byType(ChoiceChip),
      );
      await tester.ensureVisible(prayer);
      await tester.pump();
      await tester.tap(prayer);
      await tester.pumpAndSettle();
      await _capture(tester, key, '$name-topic');

      final all = find.ancestor(
        of: find.text('All').first,
        matching: find.byType(ChoiceChip),
      );
      await tester.ensureVisible(all);
      await tester.pump();
      await tester.tap(all);
      await tester.pumpAndSettle();

      await _scrollUntilTextVisible(tester, 'Waking up');
      final wakingUp = find.text('Waking up').first;
      await _capture(tester, key, '$name-list');
      await tester.tap(wakingUp);
      await tester.pumpAndSettle();
      expect(
        _assetImages('assets/explore/duas/waking-up.webp'),
        findsOneWidget,
      );
      await _capture(tester, key, '$name-detail');

      await store.toggleSaved('dua:1', 'Waking up');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(ExploreSavedScreen(catalog: catalog), store, scale),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _assetImages('assets/explore/duas/waking-up.webp'),
        findsOneWidget,
      );
      final savedDua = find.text('Waking up');
      await tester.ensureVisible(savedDua);
      await tester.pump();
      await _capture(tester, key, '$name-saved');
      await tester.tap(savedDua);
      await tester.pumpAndSettle();
      expect(
        _assetImages('assets/explore/duas/waking-up.webp'),
        findsOneWidget,
      );
      await _capture(tester, key, '$name-saved-detail');
      expect(tester.takeException(), isNull);
    });
  }
}

Finder _assetImages(String asset) => find.byWidgetPredicate((widget) {
  if (widget is! Image) return false;
  final provider = widget.image is ResizeImage
      ? (widget.image as ResizeImage).imageProvider
      : widget.image;
  return provider is AssetImage && provider.assetName == asset;
});

Future<void> _scrollUntilTextVisible(WidgetTester tester, String text) async {
  final target = find.text(text);
  final list = find.byType(ListView).first;
  for (var attempt = 0; attempt < 8 && target.evaluate().isEmpty; attempt++) {
    await tester.drag(list, const Offset(0, -320));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(target.first);
  await tester.ensureVisible(
    find.ancestor(of: target.first, matching: find.byType(ExploreFeatureTile)),
  );
  await tester.pump();
}

Widget _app(Widget page, ExploreStore store, double scale) => ProviderScope(
  overrides: [exploreStoreProvider.overrideWithValue(store)],
  child: MaterialApp(
    theme: AppTheme.light(),
    debugShowCheckedModeBanner: false,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: page,
  ),
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.impeccable/review/explore-v10043')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
