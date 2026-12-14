// flutter run -d emulator-5554 -t tool/explore_runtime_smoke.dart --no-pub
import 'dart:async';
import 'dart:convert';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/explore/screens/explore_screen.dart';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:ai_qari_project/features/explore/services/explore_haptics.dart';
import 'package:ai_qari_project/features/explore/services/prayer_service.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          appBar: null,
          body: SafeArea(child: ExploreScreen()),
        ),
      ),
    ),
  );
  unawaited(_checkNative());
}

Future<void> _checkNative() async {
  final passed = <String>[];
  void check(bool condition, String name) {
    if (!condition) throw StateError(name);
    passed.add(name);
  }

  ExploreAudio? audio;
  try {
    final catalog = await ExploreCatalog.load();
    final vibrator = await ExploreHaptics.available();
    check(vibrator, 'native vibrator capability');
    check(
      await ExploreHaptics.pulse(),
      'native short vibration pulse accepted',
    );
    check(
      await ExploreHaptics.pulse(complete: true),
      'native completion pulse accepted',
    );
    check(catalog.surahs.length == 114, 'offline catalog');
    final store = ExploreStore(parentId: 'emulator-smoke');
    await store.ready;
    await store.change('preferences', 'smoke', {'value': 1});
    store.dispose();
    final reloaded = ExploreStore(parentId: 'emulator-smoke');
    await reloaded.ready;
    check(
      reloaded.value('preferences', 'smoke')['value'] == 1,
      'native local persistence',
    );
    reloaded.dispose();
    final declination = await const MethodChannel('ai_qari/explore')
        .invokeMethod<double>('declination', {
          'latitude': 24.8607,
          'longitude': 67.0011,
        });
    check(
      declination != null && declination.isFinite,
      'Android true-north bridge',
    );
    check(
      PrayerService.times(PrayerSettings(), DateTime.now()).length == 6,
      'native prayer calculation',
    );
    const track = ExploreTrack(
      'smoke-parents',
      'Runtime check',
      'https://everyayah.com/data/Alafasy_128kbps/017024.mp3',
    );
    await ExploreDownloads.shared.download(track);
    check(
      await ExploreDownloads.shared.localPath(track.id) != null,
      'verified native audio download',
    );
    audio = await ExploreAudio.instance();
    await audio.open([track], 0);
    await Future<void>.delayed(const Duration(seconds: 3));
    check(
      audio.error == null && audio.playbackState.value.playing,
      'native offline playback',
    );
    check(
      audio.playbackState.value.updatePosition > Duration.zero,
      'playback clock advances',
    );
    await audio.pause();
    check(!audio.playbackState.value.playing, 'native pause');
    await audio.seek(const Duration(seconds: 1));
    await audio.play();
    await Future<void>.delayed(const Duration(seconds: 1));
    check(audio.playbackState.value.playing, 'native seek and resume');
    await audio.stop();
    check(audio.mediaItem.value == null, 'native stop');
    final verses = [
      for (var id = 1; id <= 2; id++)
        ExploreTrack.ayah(catalog.surahs.first, id),
    ];
    await ExploreDownloads.shared.download(verses.first);
    check(
      await ExploreDownloads.shared.localPath(verses.first.id) != null,
      'native per-ayah offline download',
    );
    await audio.open(verses, 0, autoAdvance: false);
    await Future<void>.delayed(const Duration(seconds: 12));
    check(
      audio.mediaItem.value?.id == verses.first.id &&
          !audio.playbackState.value.playing,
      'single ayah ends without playing the next verse',
    );
    await audio.skipToNext();
    check(audio.mediaItem.value?.id == verses.last.id, 'manual next ayah');
    await audio.stop();
    await audio.setRepeatMode(AudioServiceRepeatMode.one);
    await audio.open(verses, 0, autoAdvance: false);
    var completedLoops = 0;
    var previousPosition = Duration.zero;
    check(
      await _waitFor(() {
        final state = audio!.playbackState.value;
        final position = state.updatePosition;
        if (previousPosition > const Duration(seconds: 2) &&
            position + const Duration(seconds: 1) < previousPosition) {
          completedLoops++;
        }
        previousPosition = position;
        return completedLoops >= 2 &&
            state.playing &&
            audio.mediaItem.value?.id == verses.first.id &&
            audio.error == null;
      }, timeout: const Duration(seconds: 45)),
      'native same ayah repeats through two natural completions',
    );
    await audio.setRepeatMode(AudioServiceRepeatMode.none);
    check(
      await _waitFor(
            () => !audio!.playbackState.value.playing,
            timeout: const Duration(seconds: 15),
          ) &&
          audio.mediaItem.value?.id == verses.first.id &&
          audio.error == null,
      'repeat off ends selected ayah without advancing',
    );
    await audio.stop();
    await ExploreDownloads.shared.remove(verses.first.id);
    const waking = ExploreTrack(
      'smoke-waking-up',
      'Waking up runtime check',
      'https://www.hisnmuslim.com/audio/ar/1.mp3',
    );
    await ExploreDownloads.shared.remove(waking.id);
    for (final offline in [false, true]) {
      final source = offline ? 'offline' : 'stream';
      if (offline) {
        await ExploreDownloads.shared.download(waking);
        check(
          await ExploreDownloads.shared.localPath(waking.id) != null,
          'verified native waking dua download',
        );
      }
      await audio.open([waking], 0);
      check(
        await _waitFor(() {
          final duration = audio!.mediaItem.value?.duration;
          final state = audio.playbackState.value;
          return duration != null &&
              duration > const Duration(seconds: 6) &&
              duration < const Duration(seconds: 8) &&
              state.playing &&
              state.updatePosition > const Duration(milliseconds: 500) &&
              state.updatePosition < const Duration(seconds: 3);
        }),
        'native dua $source skips intro with relative duration and clock',
      );
      check(
        await _waitFor(
              () => audio!.mediaItem.value == null,
              timeout: const Duration(seconds: 12),
            ) &&
            audio.error == null,
        'native dua $source reaches natural completion',
      );
      await audio.open([waking], 0);
      check(
        await _waitFor(
          () =>
              audio!.playbackState.value.playing &&
              audio.playbackState.value.updatePosition >
                  const Duration(seconds: 1) &&
              audio.mediaItem.value?.id == waking.id &&
              audio.error == null,
        ),
        'native dua $source replay advances after natural completion',
      );
      await audio.stop();
    }
    await ExploreDownloads.shared.remove(waking.id);
    try {
      final event = await const EventChannel(
        'ai_qari/qibla_compass',
      ).receiveBroadcastStream().first.timeout(const Duration(seconds: 4));
      final heading = (event as Map)['heading'] as num;
      check(
        heading.isFinite && heading >= 0 && heading < 360,
        'native fused compass stream',
      );
    } on PlatformException catch (error) {
      check(error.code == 'NO_COMPASS', 'native compass unavailable fallback');
    }
    await ExploreDownloads.shared.remove(track.id);
    debugPrint('EXPLORE_SMOKE_PASS ${jsonEncode(passed)}');
  } catch (error, stack) {
    debugPrint(
      'EXPLORE_SMOKE_FAIL ${jsonEncode({'passed': passed, 'error': '$error'})}',
    );
    debugPrintStack(stackTrace: stack);
  } finally {
    await audio?.stop();
    await ExploreDownloads.shared.remove('smoke-waking-up');
  }
}

Future<bool> _waitFor(
  bool Function() ready, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) return false;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return true;
}
