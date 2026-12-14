import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:ai_qari_project/features/explore/screens/prayer_screens.dart';
import 'package:ai_qari_project/features/explore/screens/quran_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:audio_service/audio_service.dart';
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (call) async {
        if (call.method == 'create') {
          final id = (call.arguments as Map)['playerId'];
          messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null,
          );
        }
        return call.method == 'getCurrentPosition' ? 0 : null;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/explore'),
      (_) async => 0.0,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('ai_qari/qibla_compass'),
      (_) async => null,
    );
  });
  tearDown(() {
    ExploreAudio.current = null;
    ExploreAudio.available.value = null;
  });

  testWidgets(
    'inline ayah playback keeps the reader still and separates one verse from continuous playback',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await store.change('preferences', 'reader', {'language': 'en'});
      final audio = _ReaderAudio();
      ExploreAudio.current = audio;
      ExploreAudio.available.value = audio;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(QuranReader(catalog: catalog, surahId: 1), store: store),
        ),
      );
      await _settle(tester);
      final scroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byTooltip('Play ayah 1:2').hitTestable(),
        160,
        scrollable: scroll,
      );
      await _settle(tester);
      final position = tester.state<ScrollableState>(scroll).position;
      final offset = position.pixels;
      final card = find
          .ancestor(
            of: find.byKey(const ValueKey('ayah-play-1-2')),
            matching: find.byType(AnimatedContainer),
          )
          .first;
      final top = tester.getTopLeft(card).dy;
      await _capture(tester, key, 'user-360-reader-before-play');
      await tester.tap(find.byTooltip('Play ayah 1:2'));
      await _settle(tester);
      final single = find.byKey(const ValueKey('ayah-play-1-2'));
      final continuous = find.byKey(const ValueKey('ayah-play-from-1-2'));
      expect(tester.widget<IconButton>(single).isSelected, isTrue);
      expect(tester.widget<IconButton>(continuous).isSelected, isFalse);
      expect(audio.openings.last, (
        id: 'ayah-1-2',
        count: 7,
        continuous: false,
      ));
      expect(position.pixels, closeTo(offset, .1));
      expect(tester.getTopLeft(card).dy, closeTo(top, .1));
      expect(find.byTooltip('Ayah actions 1:2'), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      await _capture(tester, key, 'user-360-reader-after-play');
      await tester.tap(find.byTooltip('Play from here 1:2'));
      await _settle(tester);
      expect(tester.widget<IconButton>(single).isSelected, isFalse);
      expect(tester.widget<IconButton>(continuous).isSelected, isTrue);
      audio.playbackState.add(PlaybackState(playing: false));
      await _settle(tester);
      expect(tester.widget<IconButton>(continuous).isSelected, isFalse);
      audio.playbackState.add(PlaybackState(playing: true));
      await _settle(tester);
      expect(tester.widget<IconButton>(continuous).isSelected, isTrue);
      expect(audio.openings.last, (id: 'ayah-1-2', count: 7, continuous: true));
      expect(position.pixels, closeTo(offset, .1));
      audio.mediaItem.add(
        const MediaItem(id: 'ayah-1-3', title: 'Al-Faatiha 1:3'),
      );
      await _settle(tester);
      expect(position.pixels, closeTo(offset, .1));
      expect(tester.widget<IconButton>(continuous).isSelected, isTrue);
      await _capture(tester, key, 'user-360-continuous-selected');
      await tester.tap(continuous);
      await _settle(tester);
      expect(audio.stops, 1);
      expect(tester.widget<IconButton>(continuous).isSelected, isFalse);
      expect(position.pixels, closeTo(offset, .1));
      await tester.tap(single);
      await _settle(tester);
      audio.playbackState.add(PlaybackState(playing: false));
      await _settle(tester);
      expect(tester.widget<IconButton>(single).isSelected, isFalse);
      expect(
        (tester.widget<AnimatedContainer>(card).decoration as BoxDecoration)
            .color,
        Colors.white,
      );
      await tester.tap(single);
      await _settle(tester);
      expect(audio.openings, hasLength(4));
      expect(tester.widget<IconButton>(single).isSelected, isTrue);
      audio.playbackState.add(PlaybackState(playing: false));
      await _settle(tester);
      expect(tester.widget<IconButton>(single).isSelected, isFalse);
      audio.playbackState.add(PlaybackState(playing: true));
      await _settle(tester);
      expect(tester.widget<IconButton>(single).isSelected, isTrue);
      await audio.stop();
      await _settle(tester);
      expect(tester.widget<IconButton>(single).isSelected, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a failed ayah start clears its selected control', (
    tester,
  ) async {
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    final audio = _ReaderAudio()..opening = Completer<void>();
    ExploreAudio.current = audio;
    ExploreAudio.available.value = audio;
    await tester.pumpWidget(
      _app(QuranReader(catalog: catalog, surahId: 1), store: store),
    );
    await _settle(tester);
    final button = find.byKey(const ValueKey('ayah-play-1-1'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<IconButton>(button).isSelected, isFalse);
    expect(audio.openings, hasLength(1));
    audio.opening!.completeError(StateError('Audio unavailable'));
    await _settle(tester);
    expect(tester.widget<IconButton>(button).isSelected, isFalse);
    expect(find.text('Audio unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('second tap cancels a pending ayah start', (tester) async {
    final store = ExploreStore(parentId: null);
    addTearDown(store.dispose);
    await store.ready;
    final audio = _ReaderAudio()..opening = Completer<void>();
    ExploreAudio.current = audio;
    ExploreAudio.available.value = audio;
    await tester.pumpWidget(
      _app(QuranReader(catalog: catalog, surahId: 1), store: store),
    );
    await _settle(tester);
    final button = find.byKey(const ValueKey('ayah-play-1-1'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<IconButton>(button).isSelected, isFalse);
    expect(audio.stops, 1);
    audio.opening!.complete();
    await _settle(tester);
    expect(audio.mediaItem.value, isNull);
    expect(audio.openings, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'reading checkpoint and download sit directly on the card footer',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ExploreStore(parentId: null);
      addTearDown(store.dispose);
      await store.ready;
      await tester.pumpWidget(
        _app(QuranReader(catalog: catalog, surahId: 1), store: store),
      );
      await _settle(tester);
      final scroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      final download = find.byKey(const ValueKey('ayah-download-1-1'));
      await tester.scrollUntilVisible(
        download.hitTestable(),
        140,
        scrollable: scroll,
      );
      final save = find
          .widgetWithText(TextButton, 'Save reading position')
          .first;
      expect(
        tester.getRect(save).left,
        lessThan(tester.getRect(download).left),
      );
      expect(
        tester.getRect(save).center.dy,
        closeTo(tester.getRect(download).center.dy, 1),
      );
      await tester.tap(save);
      await _settle(tester);
      expect(store.value('reading', 'quran'), {'surah': 1, 'ayah': 1});
      expect(
        tester.widget<ExploreAudioDownloadButton>(download).track.id,
        'ayah-1-1',
      );
      await tester.tap(find.byTooltip('Download ayah 1:1'));
      await _settle(tester);
      expect(find.text('Download audio?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await _settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final initialOffset in [-29, 29]) {
    testWidgets(
      'minute offsets $initialOffset enforce their bounds and persist through the settings save',
      (tester) async {
        final toward = initialOffset < 0 ? 'Earlier Fajr' : 'Later Fajr';
        final away = initialOffset < 0 ? 'Later Fajr' : 'Earlier Fajr';
        final settings = PrayerSettings(
          city: 'Lahore',
          offsets: {'Fajr': initialOffset},
        );
        await tester.pumpWidget(_app(PrayerSettingsScreen(settings: settings)));
        await _settle(tester);
        final scroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Minute adjustments'),
          200,
          scrollable: scroll,
        );
        await tester.tap(find.text('Minute adjustments'));
        await _settle(tester);
        await tester.scrollUntilVisible(
          find.byTooltip(toward).hitTestable(),
          140,
          scrollable: scroll,
        );
        await tester.tap(find.byTooltip(toward));
        await _settle(tester);
        expect(settings.offsets['Fajr'], initialOffset < 0 ? -30 : 30);
        expect(
          tester
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (widget) => widget is IconButton && widget.tooltip == toward,
                ),
              )
              .onPressed,
          isNull,
        );
        await tester.tap(find.byTooltip(away));
        await _settle(tester);
        expect(settings.offsets['Fajr'], initialOffset);
        await tester.scrollUntilVisible(
          find.text('Save prayer settings').hitTestable(),
          200,
          scrollable: scroll,
        );
        await tester.tap(find.text('Save prayer settings'));
        await _settle(tester);
        expect((await PrayerService.load()).offsets['Fajr'], initialOffset);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final (size, scale, name) in [
    (const Size(390, 844), 1.0, 'phone'),
    (const Size(1024, 900), 1.0, 'tablet'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets('new reader and prayer controls adapt on $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(QuranReader(catalog: catalog, surahId: 1), scale: scale),
        ),
      );
      await _settle(tester);
      final readerScroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ayah-download-1-1')).hitTestable(),
        tester.getSize(readerScroll).height * .4,
        scrollable: readerScroll,
      );
      expect(find.byTooltip('Ayah actions 1:1'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, key, '$name-reader-footer');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(
            PrayerSettingsScreen(settings: PrayerSettings()),
            scale: scale,
          ),
        ),
      );
      await _settle(tester);
      final settingsScroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Minute adjustments').hitTestable(),
        tester.getSize(settingsScroll).height * .4,
        scrollable: settingsScroll,
      );
      await tester.tap(find.text('Minute adjustments'));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.byTooltip('Later Fajr').hitTestable(),
        tester.getSize(settingsScroll).height * .4,
        scrollable: settingsScroll,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, key, '$name-minute-adjustments');
      await tester.pumpWidget(const SizedBox());
      await PrayerService.save(PrayerSettings(configured: true));
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(const QiblaScreen(), scale: scale),
        ),
      );
      await _settle(tester);
      expect(find.text('A moment of direction.'), findsOneWidget);
      expect(find.text('Make your compass more reliable'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, key, '$name-qibla-simplified');
      await tester.pumpWidget(const SizedBox());
    });
  }
}

Widget _app(Widget page, {ExploreStore? store, double scale = 1}) =>
    ProviderScope(
      overrides: [
        if (store != null) exploreStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: page,
      ),
    );

class _ReaderAudio extends ExploreAudio {
  final openings = <({String id, int count, bool continuous})>[];
  Completer<void>? opening;
  int stops = 0;
  bool _continuous = true;
  @override
  bool get autoAdvance => _continuous;
  @override
  Future<void> stop() async {
    stops++;
    mediaItem.add(null);
    playbackState.add(PlaybackState());
  }

  @override
  Future<void> open(
    List<ExploreTrack> tracks,
    int index, {
    Duration position = Duration.zero,
    bool autoAdvance = true,
  }) async {
    openings.add((
      id: tracks[index].id,
      count: tracks.length,
      continuous: autoAdvance,
    ));
    _continuous = autoAdvance;
    final stopCount = stops;
    await opening?.future;
    if (stopCount != stops) return;
    final items = [
      for (final track in tracks)
        MediaItem(
          id: track.id,
          title: track.title,
          duration: const Duration(seconds: 7),
        ),
    ];
    queue.add(items);
    mediaItem.add(items[index]);
    playbackState.add(
      PlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        queueIndex: index,
      ),
    );
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () async => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final folder = Directory('.impeccable/review/explore-v10040')
      ..createSync(recursive: true);
    File(
      '${folder.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
