import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_visuals.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/screens/salah_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreCatalog catalog;
  setUpAll(() async => catalog = await ExploreCatalog.load());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Wudu guided steps keep their order and stop at the last step', (
    tester,
  ) async {
    await tester.pumpWidget(_app(SalahScreen(catalog: catalog)));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 7'), findsOneWidget);
    expect(find.text('Intention and Bismillah'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('guide-back-step')))
          .onPressed,
      isNull,
    );

    for (final (index, title) in const [
      'Hands, mouth and nose',
      'Face',
      'Arms',
      'Head and ears',
      'Feet',
      'Complete your wudu',
    ].indexed) {
      await _tap(tester, find.byKey(const ValueKey('guide-next-step')));
      expect(find.text(title), findsOneWidget);
      expect(find.text('Step ${index + 2} of 7'), findsOneWidget);
    }
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('guide-next-step')))
          .onPressed,
      isNull,
    );
    await _tap(tester, find.byKey(const ValueKey('guide-back-step')));
    expect(find.text('Feet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Salah guided mode preserves steps and the full guide remains available',
    (tester) async {
      await tester.pumpWidget(_app(SalahScreen(catalog: catalog)));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Salah'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 10'), findsOneWidget);
      expect(find.text('Prepare'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('guide-next-step')));
      expect(find.text('Opening takbir · Farḍ'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('guide-next-step')));
      expect(find.text('Standing and recitation'), findsOneWidget);
      expect(find.text('Al-Fatihah'), findsOneWidget);
      expect(find.text('Opening praise'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('guide-view-all')));
      expect(find.text('Guided mode'), findsOneWidget);
      expect(find.text('Step-by-step salah'), findsOneWidget);
      await _reveal(tester, find.text('10. Salam · Wājib'));
      expect(find.text('10. Salam · Wājib'), findsOneWidget);
      await _reveal(tester, find.text('Hanafi Witr · 3 rakahs'));
      expect(find.text('Hanafi Witr · 3 rakahs'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact Quran reader preserves Arabic, preferences and saved actions',
    (tester) async {
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'reader', {
        'language': 'en',
        'size': 34,
      });
      final surah = catalog.surahs.first;
      final ayah = (surah['ayahs'] as List).first as Map;
      await tester.pumpWidget(
        _app(QuranReader(catalog: catalog, surahId: 1), store: store),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExploreHero), findsNothing);
      expect(find.text(surah['name'] as String), findsOneWidget);
      final arabic = find.byWidgetPredicate(
        (widget) => widget is SelectableText && widget.data == ayah['ar'],
      );
      expect(arabic, findsOneWidget);
      expect(tester.widget<SelectableText>(arabic).style?.fontSize, 34);
      expect(find.text(ayah['en'] as String), findsOneWidget);

      await _tap(tester, find.byTooltip('Bookmark ayah').first);
      expect(store.saved('quran:1:1'), isTrue);
      await _tap(
        tester,
        find.widgetWithText(TextButton, 'Save reading position').first,
      );
      expect(store.value('reading', 'quran')['surah'], 1);
      expect(store.value('reading', 'quran')['ayah'], 1);
      expect(find.byTooltip('Reading settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets('adjacent ayahs have separate cards with their own controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(QuranReader(catalog: catalog, surahId: 1)));
    await tester.pumpAndSettle();

    Finder card(int id) => find
        .ancestor(
          of: find.text('Ayah 1:$id'),
          matching: find.byType(AnimatedContainer),
        )
        .first;

    expect(
      tester.getRect(card(2)).top - tester.getRect(card(1)).bottom,
      greaterThanOrEqualTo(12),
    );
    for (final id in [1, 2]) {
      final verse = catalog.surahs.first['ayahs'][id - 1] as Map;
      for (final content in [
        find.text(verse['ar'] as String),
        find.text(verse['ur'] as String),
        find.byTooltip('Bookmark ayah'),
        find.byTooltip('Play ayah 1:$id'),
      ]) {
        expect(
          find.descendant(of: card(id), matching: content),
          findsOneWidget,
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  for (final fixture in [
    (size: const Size(390, 844), scale: 1.0),
    (size: const Size(320, 740), scale: 2.0),
  ]) {
    testWidgets('Salah controls stay visible beside long content at $fixture', (
      tester,
    ) async {
      tester.view.physicalSize = fixture.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(SalahScreen(catalog: catalog), scale: fixture.scale),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Salah'));
      await tester.pumpAndSettle();
      final next = find.byKey(const ValueKey('guide-next-step'));
      for (var step = 0; step < 2; step++) {
        expect(next.hitTestable(), findsOneWidget);
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(find.text('Standing and recitation'), findsOneWidget);
      expect(next.hitTestable(), findsOneWidget);
      expect(
        find.byKey(const ValueKey('guide-back-step')).hitTestable(),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('guide-step-description')))
            .data,
        'Read the opening praise, seek Allah’s protection and say Bismillah. Recite Al-Fatihah and an additional surah in the first two rakahs of an obligatory prayer. In its later rakahs read Al-Fatihah. When following an imam, Hanafi followers listen and do not recite Quran behind him.',
      );
      expect(find.text('Al-Fatihah'), findsOneWidget);
      expect(find.text('Opening praise'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Widget _app(Widget page, {ExploreStore? store, double scale = 1}) =>
    ProviderScope(
      overrides: [
        if (store != null) exploreStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: page,
      ),
    );

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    160,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
