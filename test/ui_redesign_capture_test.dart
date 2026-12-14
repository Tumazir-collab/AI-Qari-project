import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/screens/salah_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreCatalog catalog;
  setUpAll(() async {
    catalog = await ExploreCatalog.load();
    for (final (family, asset) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('NotoNaskhArabic', 'fonts/NotoNaskhArabic-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });
  for (final variant in [
    (name: 'phone', size: const Size(390, 844), scale: 1.0),
    (name: 'tablet', size: const Size(1000, 1000), scale: 1.0),
    (name: 'large-text', size: const Size(320, 740), scale: 2.0),
    (name: 'landscape', size: const Size(740, 360), scale: 1.0),
  ]) {
    for (final screen in ['quran', 'salah', 'wudu']) {
      testWidgets('capture redesigned $screen ${variant.name}', (tester) async {
        tester.view.physicalSize = variant.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final store = ExploreStore(parentId: null);
        addTearDown(store.dispose);
        await store.ready;
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: ProviderScope(
              overrides: [exploreStoreProvider.overrideWithValue(store)],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(variant.scale)),
                  child: child!,
                ),
                home: screen == 'quran'
                    ? QuranReader(catalog: catalog, surahId: 1)
                    : SalahScreen(catalog: catalog),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/images/qari-mint-mark.webp'),
            tester.element(find.byType(Scaffold).first),
          );
        });
        await tester.pumpAndSettle();
        if (screen == 'salah') {
          await tester.tap(find.widgetWithText(ChoiceChip, 'Salah'));
          await tester.pumpAndSettle();
          for (var step = 0; step < 2; step++) {
            final next = find.byKey(const ValueKey('guide-next-step'));
            await tester.ensureVisible(next);
            await tester.pumpAndSettle();
            await tester.tap(next);
            await tester.pumpAndSettle();
          }
          final scroll = find.byType(ListView).first;
          tester
              .state<ScrollableState>(
                find
                    .descendant(of: scroll, matching: find.byType(Scrollable))
                    .first,
              )
              .position
              .jumpTo(0);
          await tester.runAsync(() async {
            await precacheImage(
              const AssetImage('assets/explore/salah-postures.webp'),
              tester.element(scroll),
            );
          });
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory(
            Platform.environment['QARI_CAPTURE_DIR'] ??
                'output/ui-redesign-2026-11-16',
          )..createSync(recursive: true);
          File(
            '${directory.path}/$screen-${variant.name}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 4));
      });
    }
  }
}
