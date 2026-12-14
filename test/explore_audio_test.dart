import 'dart:async';
import 'dart:convert';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every Quran ayah maps to its own public Alafasy recording', () async {
    final catalog = await ExploreCatalog.load();
    final ids = <String>{};
    for (final surah in catalog.surahs) {
      for (final ayah in surah['ayahs'] as List) {
        final track = ExploreTrack.ayah(surah, ayah['id'] as int);
        expect(track.surahId, surah['id']);
        expect(track.ayahId, ayah['id']);
        expect(ids.add(track.id), true);
      }
    }
    expect(ids, hasLength(6236));
    expect(
      ExploreTrack.ayah(catalog.surahs[0], 1).url,
      'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
    );
    final kursi = ExploreTrack.ayah(catalog.surahs[1], 255);
    expect(kursi.url, 'https://everyayah.com/data/Alafasy_128kbps/002255.mp3');
    expect(kursi.id, 'ayah-2-255');
    expect(kursi.title, '${catalog.surahs[1]['name']} · Ayah 2:255');
    expect(
      ExploreTrack.ayah(catalog.surahs[113], 6).url,
      'https://everyayah.com/data/Alafasy_128kbps/114006.mp3',
    );
    expect(() => ExploreTrack.ayah(catalog.surahs[113], 7), throwsRangeError);
    expect(() => ExploreTrack.ayah(catalog.surahs[0], 0), throwsRangeError);
    expect(
      ExploreTrack.surah(catalog.surahs[0]).url,
      'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/001.mp3',
    );
  });

  test(
    'single ayah ends without advancing; manual next and repeat work',
    () async {
      final platform = _AudioPlatform();
      final audio = ExploreAudio();
      final catalog = await ExploreCatalog.load();
      final tracks = [
        for (var id = 1; id <= 7; id++)
          ExploreTrack.ayah(catalog.surahs[0], id),
      ];
      await audio.open(tracks, 1, autoAdvance: false);
      final firstSeeks = platform.seeks;
      platform.complete();
      await _until(() => platform.seeks > firstSeeks);
      expect(platform.sources, [tracks[1].url]);
      expect(audio.mediaItem.value?.id, tracks[1].id);
      expect(audio.playbackState.value.playing, false);
      await audio.play();
      expect(audio.playbackState.value.playing, true);
      await audio.skipToNext();
      expect(audio.mediaItem.value?.id, tracks[2].id);
      final nextSeeks = platform.seeks;
      platform.complete();
      await _until(() => platform.seeks > nextSeeks);
      expect(platform.sources, [tracks[1].url, tracks[2].url]);
      await audio.skipToPrevious();
      expect(audio.mediaItem.value?.id, tracks[1].id);
      await audio.setRepeatMode(AudioServiceRepeatMode.one);
      final resumes = platform.resumes;
      platform.complete();
      await _until(() => platform.resumes > resumes);
      expect(audio.mediaItem.value?.id, tracks[1].id);
      expect(audio.playbackState.value.playing, true);
      expect(platform.sources, [tracks[1].url, tracks[2].url, tracks[1].url]);
      await audio.stop();
    },
  );

  test('single ayah retry keeps its completion mode', () async {
    final platform = _AudioPlatform()..failNextSource = true;
    final audio = ExploreAudio();
    final catalog = await ExploreCatalog.load();
    final tracks = [
      ExploreTrack.ayah(catalog.surahs[0], 1),
      ExploreTrack.ayah(catalog.surahs[0], 2),
    ];
    await expectLater(
      audio.open(tracks, 0, autoAdvance: false),
      throwsA(isA<PlatformException>()),
    );
    await audio.play();
    expect(audio.error, isNull);
    final readySeeks = platform.seeks;
    platform.complete();
    await _until(() => platform.seeks > readySeeks);
    expect(platform.sources, [tracks[0].url, tracks[0].url]);
    expect(audio.mediaItem.value?.id, tracks[0].id);
    expect(audio.playbackState.value.playing, false);
    await audio.stop();
  });

  test('an interruption during preparation waits for explicit play', () async {
    final ready = Completer<void>();
    final platform = _AudioPlatform()..prepare = ready.future;
    final audio = ExploreAudio();
    const track = ExploreTrack('one', 'One', 'https://example.test/1.mp3');
    final opening = audio.open(
      [track],
      0,
      position: const Duration(seconds: 3),
    );
    await _until(() => platform.sources.isNotEmpty);
    await audio.pause();
    ready.complete();
    await opening;
    expect(platform.resumes, 0);
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
    expect(audio.playbackState.value.playing, false);
    expect(audio.mediaItem.value?.id, track.id);

    platform.complete();
    await Future<void>.delayed(Duration.zero);
    expect(audio.mediaItem.value?.id, track.id);
    expect(platform.resumes, 0);

    await audio.play();
    expect(platform.resumes, 1);
    expect(platform.positions.last, 3000);
    expect(platform.sources, [track.url]);
    await audio.stop();
  });

  test(
    'repeat retains the native source through multiple completions',
    () async {
      final platform = _AudioPlatform();
      final audio = ExploreAudio();
      const track = ExploreTrack(
        'dua-1',
        'Waking up',
        'https://example.test/1.mp3',
      );
      await audio.open([track], 0, autoAdvance: false);
      await audio.setRepeatMode(AudioServiceRepeatMode.one);
      for (var cycle = 0; cycle < 3; cycle++) {
        final resumes = platform.resumes;
        platform.complete();
        await _until(() => platform.resumes > resumes);
        expect(audio.error, isNull);
        expect(audio.playbackState.value.playing, true);
        expect(platform.hasSource, true);
      }
      expect(platform.sources, [track.url]);
      await audio.setRepeatMode(AudioServiceRepeatMode.none);
      final seeks = platform.seeks;
      platform.complete();
      await _until(() => platform.seeks > seeks);
      expect(audio.playbackState.value.playing, false);
      await audio.play();
      expect(audio.playbackState.value.playing, true);
      await audio.stop();
      expect(platform.hasSource, false);
    },
  );

  test(
    'completed dua checkpoints and old end positions replay from zero',
    () async {
      final platform = _AudioPlatform()..durationMs = 13000;
      final audio = ExploreAudio();
      final checkpoints = <Duration>[];
      audio.onCheckpoint = (_, position) async => checkpoints.add(position);
      const track = ExploreTrack(
        'dua-1',
        'Waking up',
        'https://example.test/1.mp3',
      );
      await audio.open([track], 0, position: const Duration(seconds: 13));
      expect(platform.positions.last, 0);
      await audio.seek(const Duration(seconds: 12));
      platform.complete();
      await _until(() => audio.mediaItem.value == null);
      expect(checkpoints.last, Duration.zero);
      expect(audio.playbackState.value.updatePosition, Duration.zero);
      await audio.open([track], 0, position: checkpoints.last);
      expect(platform.positions.last, 0);
      expect(audio.playbackState.value.playing, true);
      await audio.stop();
    },
  );

  test(
    'publisher intro offsets use a recitation-relative clock and repeat',
    () async {
      final platform = _AudioPlatform()..durationMs = 13168;
      final audio = ExploreAudio();
      const track = ExploreTrack(
        'dua-1',
        'Waking up',
        'https://www.hisnmuslim.com/audio/ar/1.mp3',
      );
      await audio.open([track], 0, autoAdvance: false);
      expect(platform.positions.last, 6300);
      expect(
        audio.mediaItem.value?.duration,
        const Duration(milliseconds: 6868),
      );
      platform.currentPositionMs = 7300;
      await audio.pause();
      await _until(
        () =>
            audio.playbackState.value.updatePosition ==
            const Duration(seconds: 1),
      );
      await audio.seek(const Duration(seconds: 2));
      expect(platform.positions.last, 8300);
      await audio.setRepeatMode(AudioServiceRepeatMode.one);
      await audio.play();
      final resumes = platform.resumes;
      platform.complete();
      await _until(() => platform.resumes > resumes);
      expect(platform.positions.last, 6300);
      expect(audio.playbackState.value.updatePosition, Duration.zero);
      await audio.open([track], 0, position: const Duration(seconds: 13));
      expect(platform.positions.last, 6300);
      await audio.stop();
    },
  );

  test(
    'all chapter-opening dua offsets have source and recitation evidence',
    () async {
      final metadata =
          jsonDecode(
                await rootBundle.loadString(
                  'assets/explore/audio_segments.json',
                ),
              )
              as Map;
      final recordings = metadata['recordings'] as Map;
      final catalog = await ExploreCatalog.load();
      expect(recordings, hasLength(40));
      for (final chapter in catalog.chapters) {
        final item = (chapter['items'] as List).first as Map;
        final segment = recordings[item['audio']] as Map;
        expect(segment['start_ms'], greaterThan(0));
        expect(segment['source_sha256'], matches(RegExp(r'^[a-f0-9]{64}$')));
        expect(
          (segment['first_recitation_words'] as String).trim(),
          isNotEmpty,
        );
      }
    },
  );

  test('existing queues continue automatically and stop at the end', () async {
    final platform = _AudioPlatform();
    final audio = ExploreAudio();
    const tracks = [
      ExploreTrack('one', 'One', 'https://example.test/1.mp3'),
      ExploreTrack('two', 'Two', 'https://example.test/2.mp3'),
    ];
    await audio.open(tracks, 0);
    platform.complete();
    await _until(() => platform.resumes == 2);
    expect(audio.mediaItem.value?.id, tracks[1].id);
    platform.complete();
    await _until(() => audio.mediaItem.value == null);
    expect(platform.sources, [tracks[0].url, tracks[1].url]);
  });

  test('a pending audio open cannot restore playback after stop', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const global = MethodChannel('xyz.luan/audioplayers.global');
    const globalEvents = MethodChannel('xyz.luan/audioplayers.global/events');
    const player = MethodChannel('xyz.luan/audioplayers');
    messenger.setMockMethodCallHandler(global, (_) async => null);
    messenger.setMockMethodCallHandler(globalEvents, (_) async => null);
    final stops = <Completer<void>>[];
    final sources = <MethodCall>[];
    messenger.setMockMethodCallHandler(player, (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['playerId'];
        messenger.setMockMethodCallHandler(
          MethodChannel('xyz.luan/audioplayers/events/$id'),
          (_) async => null,
        );
      }
      if (call.method == 'getCurrentPosition') return 0;
      if (call.method == 'stop') {
        final completion = Completer<void>();
        stops.add(completion);
        await completion.future;
      }
      if (call.method.startsWith('setSource')) sources.add(call);
      return null;
    });
    final audio = ExploreAudio();
    await expectLater(audio.open([], 0), throwsRangeError);
    final opening = audio.open([
      const ExploreTrack('one', 'One', 'https://example.test/1.mp3'),
    ], 0);
    await _until(() => stops.length == 1);
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.loading,
    );
    await audio.play();
    expect(sources, isEmpty);
    final stopping = audio.stop();
    await _until(() => stops.length == 2);
    stops[1].complete();
    await stopping;
    stops[0].complete();
    await opening;
    expect(audio.mediaItem.value, isNull);
    expect(audio.playbackState.value.playing, false);
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(sources, isEmpty);
  });

  test('audio stays loading until preparation succeeds or fails', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global/events'),
      (_) async => null,
    );
    final preparations = <Completer<bool>>[];
    var resumes = 0;
    void event(String id, String name, [Object? value]) {
      ServicesBinding.instance.channelBuffers.push(
        'xyz.luan/audioplayers/events/$id',
        const StandardMethodCodec().encodeSuccessEnvelope({
          'event': name,
          'value': value,
        }),
        (_) {},
      );
    }

    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (call) async {
        final id = (call.arguments as Map)['playerId'] as String;
        if (call.method == 'create') {
          messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null,
          );
        }
        if (call.method == 'getCurrentPosition') return 0;
        if (call.method == 'setSourceUrl') {
          final ready = Completer<bool>();
          preparations.add(ready);
          final success = await ready.future;
          event(id, 'audio.onPrepared', true);
          if (!success) throw PlatformException(code: 'unavailable');
        }
        if (call.method == 'seek') event(id, 'audio.onSeekComplete');
        if (call.method == 'resume') resumes++;
        return null;
      },
    );
    final audio = ExploreAudio();
    const track = ExploreTrack('one', 'One', 'https://example.test/1.mp3');
    final opening = audio.open([track], 0);
    await _until(() => preparations.length == 1);
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.loading,
    );
    expect(audio.playbackState.value.controls, [MediaControl.stop]);
    await audio.play();
    expect(resumes, 0);
    expect(preparations, hasLength(1));
    preparations[0].complete(true);
    await opening;
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
    expect(audio.playbackState.value.playing, true);
    expect(resumes, 1);
    final failing = audio.open([track], 0);
    final failure = expectLater(failing, throwsA(isA<PlatformException>()));
    await _until(() => preparations.length == 2);
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.loading,
    );
    preparations[1].complete(false);
    await failure;
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.error,
    );
    expect(audio.error, isNotNull);
    await audio.stop();
    expect(
      audio.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(audio.error, isNull);
  });
}

class _AudioPlatform {
  _AudioPlatform() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global/events'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (call) async {
        playerId = (call.arguments as Map)['playerId'] as String;
        if (call.method == 'create') {
          messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$playerId'),
            (_) async => null,
          );
        }
        if (call.method == 'getCurrentPosition') return currentPositionMs;
        if (call.method == 'getDuration') {
          if (durationMs != null) _event('audio.onDuration', durationMs);
          return durationMs;
        }
        if (call.method == 'setReleaseMode') {
          releaseOnComplete =
              (call.arguments as Map)['releaseMode'] == 'release';
        }
        if (call.method == 'setSourceUrl') {
          hasSource = true;
          sources.add((call.arguments as Map)['url'] as String);
          if (prepare != null) await prepare;
          _event('audio.onPrepared', true);
          if (failNextSource) {
            failNextSource = false;
            throw PlatformException(code: 'unavailable');
          }
        }
        if (call.method == 'seek') {
          currentPositionMs = (call.arguments as Map)['position'] as int;
          positions.add(currentPositionMs);
          seeks++;
          _event('audio.onSeekComplete');
        }
        if (call.method == 'resume') {
          if (!hasSource) throw PlatformException(code: 'source_released');
          resumes++;
        }
        if (call.method == 'release') hasSource = false;
        return null;
      },
    );
  }

  late String playerId;
  final sources = <String>[];
  int seeks = 0, resumes = 0;
  int? durationMs;
  int currentPositionMs = 0;
  final positions = <int>[];
  bool releaseOnComplete = true, hasSource = false;
  bool failNextSource = false;
  Future<void>? prepare;

  void complete() {
    if (releaseOnComplete) hasSource = false;
    _event('audio.onComplete');
  }

  void _event(String name, [Object? value]) {
    ServicesBinding.instance.channelBuffers.push(
      'xyz.luan/audioplayers/events/$playerId',
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': name,
        'value': value,
      }),
      (_) {},
    );
  }
}

Future<void> _until(bool Function() ready) async {
  for (var i = 0; i < 100 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(ready(), true);
}
