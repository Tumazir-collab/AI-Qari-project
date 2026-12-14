import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_navigation.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_screen.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/explore'),
      (call) async => call.method == 'declination' ? 0.0 : true,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/qibla_compass'),
      (_) async => null,
    );
  });
  setUpAll(() async {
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
    await ExploreCatalog.load();
  });
  testWidgets(
    'all seven Explore cards open working pages and return to the hub',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      for (final id in [
        'quran',
        'duas',
        'adhkar',
        'salah',
        'prayerTimes',
        'qibla',
        'games',
      ]) {
        final card = find.byKey(ValueKey('explore-$id'));
        await tester.ensureVisible(card);
        await tester.tap(card);
        await _settle(tester);
        expect(find.byType(ExplorePage), findsOneWidget);
        expect(find.text('Coming soon'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await _settle(tester);
        expect(find.byType(ExploreScreen), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets(
    'Quran bookmarks and reading positions appear in Saved and Continue reading',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('explore-quran')));
      await _settle(tester);
      await tester.tap(find.text('Al-Faatiha'));
      await _settle(tester);
      expect(find.byType(QuranReader), findsOneWidget);
      await tester.tap(find.byTooltip('Bookmark ayah').first);
      await _settle(tester);
      final store = ProviderScope.containerOf(
        tester.element(find.byType(QuranReader)),
      ).read(exploreStoreProvider);
      expect(store.value('reading', 'quran'), {'surah': 1, 'ayah': 1});
      await tester.pageBack();
      await _settle(tester);
      await tester.pageBack();
      await _settle(tester);
      await tester.ensureVisible(find.text('Saved'));
      await tester.tap(find.text('Saved'));
      await _settle(tester);
      expect(find.text('Al-Faatiha · 1:1'), findsOneWidget);
      await tester.pageBack();
      await _settle(tester);
      expect(find.text('Continue reading'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets(
    'Sources stays hidden and translation notes contain no source credits',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      expect(find.text('Sources and credits'), findsNothing);
      expect(find.byType(ExploreSourcesScreen), findsNothing);
      await tester.tap(find.byKey(const ValueKey('explore-quran')));
      await _settle(tester);
      await tester.tap(find.text('Al-Faatiha'));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Translation notes').first.hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Translation notes').first);
      await _settle(tester);
      for (final credit in [
        'Tanzil',
        'Junagarhi',
        'QuranEnc',
        'Noor International',
      ]) {
        expect(find.textContaining(credit), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets('Quran full-text search keeps the latest query and verse order', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('explore-quran')));
    await _settle(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, 'mercy');
    await tester.enterText(field, 'الرَّحْمَٰن');
    tester.testTextInput.hide();
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);
    expect(find.text('48 results'), findsOneWidget);
    expect(find.text('Al-Faatiha · 1:1'), findsOneWidget);
    await tester.enterText(field, 'mercy');
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);
    expect(find.text('144 results'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  testWidgets(
    'localized references bypass stale text searches and open a lazy ayah picker',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('explore-quran')));
      await _settle(tester);
      final field = find.byType(TextField);
      await tester.enterText(field, 'mercy');
      for (final input in ['٢ : ٢٥٥', '۲:۲۵۵']) {
        await tester.enterText(field, input);
        await tester.pump();
        expect(find.text('Al-Baqara · 2:255'), findsOneWidget);
      }
      tester.testTextInput.hide();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Al-Baqara · 2:255'));
      await _settle(tester);
      expect(find.text('Ayah 1', skipOffstage: false), findsNothing);
      await tester.tap(find.text('Ayah 255'));
      await _settle(tester);
      expect(find.text('Ayah 1', skipOffstage: false), findsNothing);
      await tester.tap(find.text('Ayah 256').hitTestable());
      await _settle(tester);
      expect(find.text('Ayah 2:256'), findsOneWidget);
      await tester.tap(find.text('Show earlier ayahs'));
      await _settle(tester);
      expect(find.text('Ayah 2:1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets('Quran search supports references and recovers from no results', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('explore-quran')));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), '2:255');
    tester.testTextInput.hide();
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);
    expect(
      find.text('Al-Baqara · 2:255'),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .join(' | '),
    );
    await tester.tap(find.text('Al-Baqara · 2:255'));
    await _settle(tester);
    expect(find.byType(QuranReader), findsOneWidget);
    expect(
      tester.widget<QuranReader>(find.byType(QuranReader)).initialAyah,
      255,
    );
    await tester.pageBack();
    await _settle(tester);
    await tester.enterText(find.byType(TextField), '2:999');
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);
    expect(find.textContaining('No matches.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);
    expect(find.text('Al-Faatiha'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search Quran'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('Reader settings apply together and preserve the current ayah', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await _settle(tester);
    final context = tester.element(find.byType(ExploreScreen));
    final catalog = (await tester.runAsync(ExploreCatalog.load))!;
    openExplore(
      context,
      QuranReader(catalog: catalog, surahId: 2, initialAyah: 100),
    );
    await _settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await _settle(tester);
    final store = ProviderScope.containerOf(
      tester.element(find.byType(QuranReader)),
    ).read(exploreStoreProvider);
    final reading = store.value('reading', 'quran');
    await tester.tap(find.byTooltip('Reading settings'));
    await _settle(tester);
    await tester.tap(find.text('Both'));
    await _settle(tester);
    expect(store.value('preferences', 'reader')['language'], isNull);
    await tester.tap(find.text('Apply settings'));
    await _settle(tester);
    expect(store.value('preferences', 'reader')['language'], 'both');
    expect(store.value('reading', 'quran'), reading);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('Every feature keeps Home and tool switching within reach', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('explore-duas')));
    await tester.tap(find.byKey(const ValueKey('explore-duas')));
    await _settle(tester);
    final nav = find.byKey(const ValueKey('explore-quick-navigation'));
    expect(nav, findsOneWidget);
    expect(
      find.descendant(of: nav, matching: find.text('Plan')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Explore tools'));
    await _settle(tester);
    await tester.tap(find.text('Quran'));
    await _settle(tester);
    expect(find.byType(QuranScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Explore tools'));
    await _settle(tester);
    expect(find.text('Your Explore tools'), findsOneWidget);
    expect(find.text('Sources and credits'), findsNothing);
    await tester.tap(find.text('Prayer Times'));
    await _settle(tester);
    expect(find.text('Choose your location'), findsOneWidget);
    await tester.tap(find.descendant(of: nav, matching: find.text('Home')));
    await _settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainShellScreen)),
    );
    expect(container.read(appDestinationProvider), AppMainDestination.home);
    expect(
      Navigator.of(tester.element(find.byType(MainShellScreen))).canPop(),
      false,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets(
    'Ayah cards expose playback, bookmark and download without an action menu',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('explore-quran')));
      await _settle(tester);
      await _reveal(tester, find.text('Al-Faatiha'));
      await tester.tap(find.text('Al-Faatiha'));
      await _settle(tester);
      await _reveal(tester, find.byTooltip('Play ayah 1:1'));
      expect(find.byTooltip('Play from here 1:1'), findsOneWidget);
      expect(find.byTooltip('Bookmark ayah').first, findsOneWidget);
      expect(find.byTooltip('Ayah actions 1:1'), findsNothing);
      expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
      final download = find.byKey(const ValueKey('ayah-download-1-1'));
      await tester.ensureVisible(download);
      await _settle(tester);
      expect(download.hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<ExploreAudioDownloadButton>(
              find.byKey(const ValueKey('ayah-download-1-1')),
            )
            .track
            .id,
        'ayah-1-1',
      );
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Explore stays parent-only and retains scroll across tabs', (
    tester,
  ) async {
    expect(
      AppMainDestination.learn.peers,
      isNot(contains(AppMainDestination.explore)),
    );
    await tester.pumpWidget(_harness());
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('explore-qibla')));
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ExploreScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final offset = scroll.position.pixels;
    await tester.tap(find.byKey(const ValueKey('nav-studyPlan')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('nav-explore')));
    await _settle(tester);
    expect(scroll.position.pixels, offset);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainShellScreen)),
    );
    expect(container.read(appDestinationProvider), AppMainDestination.home);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  for (final (size, scale, name) in const [
    (Size(390, 844), 1.0, 'phone'),
    (Size(1024, 900), 1.0, 'tablet'),
    (Size(320, 640), 2.0, 'large-text'),
    (Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('Explore feature pages adapt on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await PrayerService.save(PrayerSettings(configured: true));
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _harness(textScale: scale),
        ),
      );
      await _settle(tester);
      await _capture(tester, key, '$name-hub');
      for (final id in [
        'quran',
        'duas',
        'adhkar',
        'salah',
        'prayerTimes',
        'qibla',
        'games',
      ]) {
        final card = find.byKey(ValueKey('explore-$id'));
        await tester.ensureVisible(card);
        if (id == 'duas' || id == 'qibla' || id == 'salah') {
          await _settle(tester);
          await _capture(tester, key, '$name-hub-$id-card');
        }
        await tester.tap(card);
        await _settle(tester);
        if (id == 'quran') {
          await _capture(tester, key, '$name-quran-index');
          await _reveal(tester, find.text('Al-Faatiha'));
          await tester.tap(find.text('Al-Faatiha'));
          await _settle(tester);
        }
        if (id == 'duas') {
          await _capture(tester, key, '$name-duas-index');
          await _reveal(tester, find.text('Waking up'));
          await tester.tap(find.text('Waking up'));
          await _settle(tester);
        }
        if (id == 'adhkar') {
          await _capture(tester, key, '$name-adhkar-index');
          await _reveal(tester, find.text('Open tasbih counter'));
          await tester.tap(find.text('Open tasbih counter'));
          await _settle(tester);
          await _reveal(tester, find.byKey(const ValueKey('tasbih-tree')));
          await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
          await _settle(tester);
        }
        expect(tester.takeException(), isNull, reason: '$name $id');
        await _capture(tester, key, '$name-$id');
        if (id == 'salah') {
          for (final section in ['Salah', 'Recitations']) {
            await _reveal(tester, find.text(section));
            await tester.tap(find.text(section));
            await _settle(tester);
            await _capture(tester, key, '$name-salah-${section.toLowerCase()}');
          }
        }
        await tester.pageBack();
        await _settle(tester);
        if (['quran', 'duas', 'adhkar'].contains(id)) {
          await tester.pageBack();
          await _settle(tester);
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }
  testWidgets(
    'first-use prayer setup remains reachable in large-text landscape',
    (tester) async {
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _harness(textScale: 2)),
      );
      await _settle(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('explore-prayerTimes')),
      );
      await tester.tap(find.byKey(const ValueKey('explore-prayerTimes')));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Set location'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, key, 'landscape-prayer-first-use');
      await tester.tap(find.text('Set location'));
      await _settle(tester);
      expect(find.text('Prayer settings'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets(
    'Count saves the displayed edited dhikr label without keyboard submission',
    (tester) async {
      await tester.pumpWidget(_harness());
      await _settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('explore-adhkar')));
      await tester.tap(find.byKey(const ValueKey('explore-adhkar')));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Open tasbih counter').hitTestable(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Open tasbih counter'));
      await _settle(tester);
      await tester.enterText(find.byType(TextFormField), 'Alhamdulillah');
      tester.testTextInput.hide();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('tasbih-tree')).hitTestable(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('tasbih-tree')));
      await _settle(tester);
      final store = ProviderScope.containerOf(
        tester.element(find.byType(ExplorePage).last),
      ).read(exploreStoreProvider);
      final settings = store.value('preferences', 'tasbih');
      expect(settings['label'], 'Alhamdulillah');
      expect(
        store.value('counter', settings['session'] as String)['label'],
        'Alhamdulillah',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}

Widget _harness({double textScale = 1}) => ProviderScope(
  overrides: [
    familyDashboardProvider.overrideWith(_EmptyDashboard.new),
    appDestinationProvider.overrideWith(_ExploreDestination.new),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: true,
      ),
      child: child!,
    ),
    home: const MainShellScreen(),
  ),
);

class _EmptyDashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => FamilyDashboardState(
    settings: FamilySettings.defaults('parent'),
    children: const [],
  );
}

class _ExploreDestination extends AppDestinationState {
  @override
  AppMainDestination build() => AppMainDestination.explore;
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  // Wait for actual image codecs before capturing.
  await tester.runAsync(() async {
    final elements = find
        .descendant(of: find.byKey(key), matching: find.byType(Image))
        .evaluate()
        .toList();
    Object? imageError;
    await Future.wait(
      elements.map((element) {
        final widget = element.widget as Image;
        return precacheImage(
          widget.image,
          element,
          size: widget.width != null && widget.height != null
              ? Size(widget.width!, widget.height!)
              : null,
          onError: (error, stack) => imageError ??= error,
        );
      }),
    );
    if (imageError != null) {
      throw StateError('Capture image decode failed: $imageError');
    }
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.impeccable/review/explore-v10042')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  final scrollable = find
      .byElementPredicate(
        (element) =>
            element.widget is Scrollable &&
            element.findAncestorWidgetOfExactType<NavigationRail>() == null,
      )
      .first;
  await tester.scrollUntilVisible(
    target.hitTestable(),
    tester.getSize(scrollable).height / 2,
    scrollable: scrollable,
  );
}
