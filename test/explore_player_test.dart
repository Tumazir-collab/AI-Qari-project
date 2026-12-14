import 'dart:io';
import 'dart:ui' as ui;
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_widgets.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreAudio fixtureAudio;
  setUpAll(() {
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
        return null;
      },
    );
  });
  setUpAll(() async {
    fixtureAudio = ExploreAudio();
    for (final (family, path) in [
      ('Roboto', 'fonts/Roboto-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
  });
  for (final (size, scale, name) in [
    (const Size(390, 844), 1.0, 'phone'),
    (const Size(1024, 900), 1.0, 'tablet'),
    (const Size(320, 640), 2.0, 'large-text'),
    (const Size(740, 360), 2.0, 'landscape'),
  ]) {
    testWidgets(
      'Audio loading, disabled actions and error controls adapt on $name',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final audio = fixtureAudio;
        audio.error = null;
        final item = MediaItem(
          id: 'test',
          title: 'Al-Baqara',
          artist: 'Mishary Rashid Alafasy',
          duration: const Duration(minutes: 2),
        );
        audio.queue.add([item]);
        audio.mediaItem.add(item);
        audio.playbackState.add(
          PlaybackState(processingState: AudioProcessingState.loading),
        );
        ExploreAudio.available.value = audio;
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ProviderScope(
              child: MaterialApp(
                theme: AppTheme.light(),
                debugShowCheckedModeBanner: false,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: const ExplorePage(
                  title: 'Quran',
                  child: Center(child: Text('Audio controls preview')),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        if (name == 'landscape') {
          expect(find.byType(NavigationRail), findsOneWidget);
          expect(
            tester.getSize(find.byType(ExplorePlayerBar)).height,
            lessThanOrEqualTo(72),
          );
          final readingArea = find
              .ancestor(
                of: find.text('Audio controls preview'),
                matching: find.byType(Center),
              )
              .first;
          expect(tester.getSize(readingArea).height, greaterThanOrEqualTo(180));
          final bar = find.byKey(const ValueKey('mini-player-play'));
          expect(tester.getSize(bar).height, greaterThanOrEqualTo(48));
        }
        expect(find.text('Loading audio…'), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(
                find
                    .byWidgetPredicate(
                      (w) => w is IconButton && w.tooltip == 'Play',
                    )
                    .last,
              )
              .onPressed,
          isNull,
        );
        await _capture(tester, key, '$name-player-loading');
        audio.error =
            'Could not play this recording. Check your connection or download it again.';
        audio.playbackState.add(
          PlaybackState(processingState: AudioProcessingState.error),
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Audio controls'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Previous recording',
                ),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Next recording',
                ),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<IconButton>(
                find
                    .byWidgetPredicate(
                      (w) => w is IconButton && w.tooltip == 'Play',
                    )
                    .last,
              )
              .onPressed,
          isNotNull,
        );
        expect(tester.takeException(), isNull);
        await _capture(tester, key, '$name-player-error');
        audio.error = null;
        audio.playbackState.add(
          PlaybackState(
            processingState: AudioProcessingState.ready,
            playing: true,
            updatePosition: const Duration(seconds: 45),
          ),
        );
        await tester.pumpAndSettle();
        await _capture(tester, key, '$name-player-ready');
        ExploreAudio.available.value = null;
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (Platform.environment['QARI_CAPTURE_DESIGN'] != '1') return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.impeccable/review/explore-v10039')
      ..createSync(recursive: true);
    File(
      '${directory.path}/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
