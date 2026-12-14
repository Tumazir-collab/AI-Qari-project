import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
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
    for (final (name, path) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('NotoNaskhArabic', 'fonts/NotoNaskhArabic-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(name)..addFont(rootBundle.load(path))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final (size, scale, name) in [
    (const Size(390, 844), 1.0, 'phone'),
    (const Size(1024, 900), 1.0, 'tablet'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('inner adhkar collections and growing tree adapt on $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      final key = GlobalKey();
      for (final (title, chapter, session) in [
        ('Morning adhkar', 27, 'morning'),
        ('Evening adhkar', 27, 'evening'),
        ('After salah', 25, 'after-salah'),
      ]) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: _app(
              AdhkarSession(
                catalog: catalog,
                chapter: chapter,
                title: title,
                session: session,
              ),
              store,
              scale,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _capture(tester, key, '$name-$session-reading');
        final view = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        final state = tester.state<ScrollableState>(view);
        await tester.scrollUntilVisible(
          find.text('Count repetition').hitTestable(),
          state.position.viewportDimension * .45,
          scrollable: view,
        );
        await tester.tap(find.text('Count repetition'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _capture(tester, key, '$name-$session-count');
        await tester.pumpWidget(const SizedBox());
      }
      await store.change('preferences', 'tasbih', {
        'haptic': false,
        'session': 'visual-tree',
        'label': 'SubhanAllah',
        'target': 100,
      });
      for (final count in [0, 33, 100, 161, 1001, 10000]) {
        await store.change('preferences', 'tasbih', {
          ...store.value('preferences', 'tasbih'),
          'target': count > 100 ? 10000 : 100,
        });
        await store.change('counter', 'visual-tree', {
          'count': count,
          'target': 100,
          'label': 'SubhanAllah',
        });
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: _app(const TasbihScreen(), store, scale),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (count > 100 && scale > 1.3) {
          await _capture(tester, key, '$name-tree-$count-overview');
          await Scrollable.ensureVisible(
            tester.element(
              find.byKey(
                ValueKey(
                  name == 'landscape' ? 'tasbih-tree-count' : 'tasbih-tree',
                ),
              ),
            ),
            alignment: name == 'landscape' ? .05 : 0,
          );
          await tester.pumpAndSettle();
        }
        await _capture(tester, key, '$name-tree-$count');
        if (count > 100 && name == 'landscape') {
          await tester.ensureVisible(find.text('New session'));
          await tester.pumpAndSettle();
          await _capture(tester, key, '$name-tree-$count-actions');
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}

Widget _app(Widget page, ExploreStore store, double scale) => ProviderScope(
  overrides: [exploreStoreProvider.overrideWithValue(store)],
  child: MaterialApp(
    theme: AppTheme.light(),
    debugShowCheckedModeBanner: false,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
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
    final dir = Directory('.impeccable/review/explore-v10039')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
