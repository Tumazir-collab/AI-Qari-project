import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_library_screen.dart';
import 'package:ai_qari_project/features/explore/screens/prayer_screens.dart';
import 'package:ai_qari_project/features/explore/screens/salah_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreCatalog catalog;
  setUpAll(() async => catalog = await ExploreCatalog.load());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/explore'),
      (call) async => call.method == 'declination' ? 0.0 : true,
    );
  });

  testWidgets(
    'Dua search explains no results and clears back to the collection',
    (tester) async {
      await tester.pumpWidget(_harness(DevotionsScreen(catalog: catalog)));
      await tester.enterText(find.byType(TextField), 'no-such-dua-xyz');
      await tester.pumpAndSettle();
      expect(find.text('No duas found'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Waking up'), findsOneWidget);
      expect(find.text('No duas found'), findsNothing);
    },
  );

  testWidgets(
    'Adhkar ignores overlapping repetition taps and undo restores the count',
    (tester) async {
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await tester.pumpWidget(
        _harness(
          AdhkarSession(
            catalog: catalog,
            chapter: 25,
            title: 'After salah',
            session: 'after-salah',
          ),
          store: store,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Count repetition'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.text('Count repetition'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Count repetition'));
      await tester.tap(find.text('Count repetition'));
      await tester.pumpAndSettle();
      expect(
        store.records.values.singleWhere(
          (row) => row['kind'] == 'adhkar',
        )['value']['count'],
        1,
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        store.records.values.singleWhere(
          (row) => row['kind'] == 'adhkar',
        )['value']['count'],
        0,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Tasbih validates custom targets with an actionable inline error',
    (tester) async {
      await tester.pumpWidget(_harness(const TasbihScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tasbih-goal-custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        '0',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a whole number from 1 to 10,000.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Saved ayahs with invalid identifiers recover without crashing', (
    tester,
  ) async {
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    await store.toggleSaved('quran:bad:999', 'Old bookmark');
    await tester.pumpWidget(
      _harness(ExploreSavedScreen(catalog: catalog), store: store),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Old bookmark'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This saved ayah is unavailable. Remove it and bookmark the ayah again.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Saved salah recitations reopen outside the daily dua subset', (
    tester,
  ) async {
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    await store.toggleSaved('dua:28', 'Opening praise');
    await tester.pumpWidget(
      _harness(ExploreSavedScreen(catalog: catalog), store: store),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opening praise'));
    await tester.pumpAndSettle();
    expect(find.byType(DuaScreen), findsOneWidget);
    expect(find.text('Meaning'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Invalid stored timezone offers location recovery instead of throwing',
    (tester) async {
      await PrayerService.save(
        PrayerSettings(configured: true, zone: 'Invalid/Timezone'),
      );
      await tester.pumpWidget(_harness(const PrayerScreen()));
      await tester.pumpAndSettle();
      expect(
        find.text('Review location and calculation settings'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Salah guide switches learning tasks and opens a recitation', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(SalahScreen(catalog: catalog)));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Wudu'))
          .selected,
      isTrue,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Recitations'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Opening praise'), 200);
    await tester.ensureVisible(find.text('Opening praise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opening praise'));
    await tester.pumpAndSettle();
    expect(find.byType(DuaScreen), findsOneWidget);
    expect(find.text('Sources and guidance'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Prayer editor persists settings before returning to its caller',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<PrayerSettings>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PrayerSettingsScreen(
                      settings: PrayerSettings(city: 'Lahore'),
                    ),
                  ),
                ),
                child: const Text('Edit prayer settings'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit prayer settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Save prayer settings'), 300);
      await tester.ensureVisible(find.text('Save prayer settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save prayer settings'));
      await tester.pumpAndSettle();
      expect(find.byType(PrayerSettingsScreen), findsNothing);
      expect((await PrayerService.load()).city, 'Lahore');
      expect((await PrayerService.load()).configured, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Daily dua topics filter by the selected everyday moment', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(DevotionsScreen(catalog: catalog)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Prayer'));
    await tester.pumpAndSettle();
    expect(find.text('Before wudu'), findsOneWidget);
    expect(find.text('Waking up'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    expect(find.text('Waking up'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Tactile tasbih counts, undoes and preserves the previous session',
    (tester) async {
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'tasbih', {'haptic': false});
      await tester.pumpWidget(_harness(const TasbihScreen(), store: store));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('tasbih-tree')),
        180,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(
        store.records.values.singleWhere(
          (r) => r['kind'] == 'counter',
        )['value']['count'],
        1,
      );
      await tester.scrollUntilVisible(
        find.text('Undo'),
        160,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        store.records.values.singleWhere(
          (r) => r['kind'] == 'counter',
        )['value']['count'],
        0,
      );
      await tester.tap(find.text('New session'));
      await tester.pumpAndSettle();
      expect(
        find.text('Your current session will remain in your history.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'New session'));
      await tester.pumpAndSettle();
      expect(
        store.records.values.where((r) => r['kind'] == 'counter').length,
        1,
      );
      expect(
        store.value('preferences', 'tasbih')['session'],
        isNot(
          store.records.values.singleWhere(
            (r) => r['kind'] == 'counter',
          )['entry_key'],
        ),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final fixture in const [
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(1024, 900), 1.0),
    (Size(740, 360), 2.0),
  ]) {
    testWidgets('Explore devotion and prayer layouts adapt at ${fixture.$1}', (
      tester,
    ) async {
      tester.view.physicalSize = fixture.$1;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await PrayerService.save(PrayerSettings(configured: true));
      for (final page in <Widget>[
        DevotionsScreen(catalog: catalog),
        DevotionsScreen(catalog: catalog, adhkar: true),
        const TasbihScreen(),
        SalahScreen(catalog: catalog),
        const PrayerScreen(),
        ExploreSavedScreen(catalog: catalog),
      ]) {
        await tester.pumpWidget(_harness(page, scale: fixture.$2));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${page.runtimeType} at ${fixture.$1}',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
      'Prayer settings and unconfigured Qibla adapt at ${fixture.$1}',
      (tester) async {
        tester.view.physicalSize = fixture.$1;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _harness(
            PrayerSettingsScreen(
              settings: PrayerSettings(method: 'muslimWorldLeague'),
            ),
            scale: fixture.$2,
          ),
        );
        await tester.pumpAndSettle();
        final settingsScroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Minute adjustments'),
          240,
          scrollable: settingsScroll,
        );
        await tester.ensureVisible(find.text('Minute adjustments'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Minute adjustments'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byTooltip('Later Isha'),
          240,
          scrollable: settingsScroll,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          _harness(const QiblaScreen(), scale: fixture.$2),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Set location'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(find.text('Set location'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}

Widget _harness(Widget page, {ExploreStore? store, double scale = 1}) =>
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
