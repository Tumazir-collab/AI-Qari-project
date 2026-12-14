import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/devotions_screen.dart';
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

  Future<ExploreStore> createStore() async {
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    return store;
  }

  Finder scrollable() => find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      maxScrolls: 150,
      scrollable: scrollable(),
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> top(WidgetTester tester) async {
    tester.state<ScrollableState>(scrollable()).position.jumpTo(0);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Navigation does not manufacture progress; counting and undo do',
    (tester) async {
      final store = await createStore();
      await tester.pumpWidget(_harness(catalog, store));
      await tester.pumpAndSettle();
      double progress() => tester
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('adhkar-session-progress')),
          )
          .value!;
      expect(progress(), 0);
      await reveal(tester, find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await top(tester);
      expect(progress(), 0);
      await reveal(tester, find.text('Count repetition'));
      await tester.tap(find.text('Count repetition'));
      await tester.pumpAndSettle();
      await top(tester);
      expect(progress(), greaterThan(0));
      await reveal(tester, find.text('Undo'));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      await top(tester);
      expect(progress(), 0);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('English meaning and prayer switching retain authentic targets', (
    tester,
  ) async {
    final store = await createStore();
    await tester.pumpWidget(_harness(catalog, store));
    await tester.pumpAndSettle();
    final first = catalog.items(25).first;
    expect(find.text(first['ar'] as String), findsOneWidget);
    expect(find.text('Repeat ${first['repeat']} time'), findsOneWidget);
    await reveal(tester, find.widgetWithText(ChoiceChip, 'English'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'English'));
    await tester.pumpAndSettle();
    expect(find.text(first['en'] as String), findsOneWidget);
    await top(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('After Fajr').last);
    await tester.pumpAndSettle();
    final expected = catalog.items(25).length;
    expect(find.text('Step 1 of $expected'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final fixture in const [
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(740, 360), 2.0),
  ]) {
    testWidgets('Adhkar reading and controls adapt at ${fixture.$1}', (
      tester,
    ) async {
      tester.view.physicalSize = fixture.$1;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = await createStore();
      for (final collection in const [
        (25, 'after-salah', 'After salah'),
        (27, 'morning', 'Morning adhkar'),
        (27, 'evening', 'Evening adhkar'),
      ]) {
        await tester.pumpWidget(
          _harness(
            catalog,
            store,
            chapter: collection.$1,
            session: collection.$2,
            title: collection.$3,
            scale: fixture.$2,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await reveal(tester, find.text('Count repetition'));
        expect(tester.takeException(), isNull);
        await reveal(tester, find.text('About this dhikr'));
        await tester.tap(find.text('About this dhikr'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}

Widget _harness(
  ExploreCatalog catalog,
  ExploreStore store, {
  int chapter = 25,
  String session = 'after-salah',
  String title = 'After salah',
  double scale = 1,
}) => ProviderScope(
  overrides: [exploreStoreProvider.overrideWithValue(store)],
  child: MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: AdhkarSession(
      catalog: catalog,
      chapter: chapter,
      title: title,
      session: session,
    ),
  ),
);
