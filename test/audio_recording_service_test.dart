import 'dart:async';
import 'dart:typed_data';

import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';

void main() {
  for (final cancelFails in [false, true]) {
    test('a failed native stop discards the take before the next recording '
        '(cancel fails: $cancelFails)', () async {
      final recorder = _Recorder();
      final player = _Player();
      final service = AudioRecordingService(recorder: recorder, player: player);
      await service.start();
      final interrupted = recorder.chunks;
      interrupted.add(Uint8List.fromList([1, 2]));
      recorder.stopError = StateError('Microphone interrupted');
      recorder.cancelFails = cancelFails;
      await expectLater(service.stop(), throwsStateError);
      expect(interrupted.hasListener, isFalse);
      expect(recorder.cancelCount, 1);
      recorder.stopError = null;
      recorder.cancelFails = false;
      await service.start();
      expect(recorder.cancelCount, cancelFails ? 2 : 1);
      recorder.chunks.add(Uint8List.fromList([3, 4]));
      expect((await service.stop()).sublist(44), [3, 4]);
      await service.dispose();
      await player.completions.close();
    });
  }

  test('stopping before replay starts cancels pending playback', () async {
    final player = _Player()..completeDuringPlay = true;
    final service = AudioRecordingService(
      recorder: _Recorder(),
      player: player,
    );
    final replay = service.replay(Uint8List(46));
    await service.stopPlayback();
    await replay;
    expect(player.started.isCompleted, isFalse);
    await service.replay(Uint8List(46));
    expect(player.started.isCompleted, isTrue);
    await service.dispose();
    await player.completions.close();
  });

  for (final recorderFails in [true, false]) {
    test(
      'dispose still releases every resource when ${recorderFails ? 'recording' : 'playback'} stop fails',
      () async {
        final recorder = _Recorder();
        final player = _Player();
        final service = AudioRecordingService(
          recorder: recorder,
          player: player,
        );
        final failure = StateError('Native stop failed');
        await service.start();
        recorder.chunks.add(_pcm(32767));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(service.inputLevel.value, 1);
        if (recorderFails) {
          recorder.stopError = failure;
        } else {
          player.stopError = failure;
        }
        await expectLater(service.dispose(), throwsA(same(failure)));
        expect(recorder.chunks.hasListener, isFalse);
        expect(service.inputLevel.value, 0);
        expect(player.disposeCount, 1);
        expect(recorder.disposeCount, 1);
        await service.dispose();
        expect(player.disposeCount, 1);
        expect(recorder.disposeCount, 1);
        if (!recorder.chunks.isClosed) await recorder.chunks.close();
        await player.completions.close();
      },
    );
  }

  test(
    'input light uses real PCM energy with bounded updates and unchanged audio',
    () async {
      final recorder = _Recorder();
      final player = _Player();
      final service = AudioRecordingService(recorder: recorder, player: player);
      var updates = 0;
      service.inputLevel.addListener(() => updates++);
      await service.start();
      recorder.chunks.add(_pcm(0));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(service.inputLevel.value, 0);
      final loud = _pcm(-32768);
      for (var i = 0; i < 8; i++) {
        recorder.chunks.add(loud);
      }
      expect(updates, 0);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(service.inputLevel.value, 1);
      expect(updates, 1);
      recorder.chunks.add(_pcm(0));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(service.inputLevel.value, 0);
      final wav = await service.stop();
      expect(wav.sublist(44), [
        ..._pcm(0),
        for (var i = 0; i < 8; i++) ...loud,
        ..._pcm(0),
      ]);
      await service.dispose();
      await player.completions.close();
    },
  );

  test(
    'split PCM samples keep their level and reset between attempts',
    () async {
      final recorder = _Recorder();
      final player = _Player();
      final service = AudioRecordingService(recorder: recorder, player: player);
      final samples = _pcm(1600);
      await service.start();
      recorder.chunks.add(samples);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final wholeLevel = service.inputLevel.value;
      expect(wholeLevel, inExclusiveRange(0, 1));
      await service.stop();
      expect(service.inputLevel.value, 0);
      await service.start();
      recorder.chunks.add(Uint8List.sublistView(samples, 0, 1));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(service.inputLevel.value, 0);
      recorder.chunks.add(Uint8List.sublistView(samples, 1, 4));
      recorder.chunks.add(Uint8List.sublistView(samples, 4));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(service.inputLevel.value, closeTo(wholeLevel, 0.000001));
      expect((await service.stop()).sublist(44), samples);
      expect(service.inputLevel.value, 0);
      await service.start();
      recorder.chunks.add(_pcm(32767));
      await service.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(service.inputLevel.value, 0);
      await expectLater(service.start(), throwsStateError);
      await player.completions.close();
    },
  );

  test('asynchronous player failure releases replay with an error', () async {
    final player = _Player();
    final service = AudioRecordingService(
      recorder: _Recorder(),
      player: player,
    );
    final replay = service.replay(Uint8List(46));
    final expectation = expectLater(
      replay.timeout(const Duration(seconds: 1)),
      throwsA(isA<StateError>()),
    );
    await player.started.future;
    player.completions.addError(StateError('Playback failed'));
    await expectation;
    await service.dispose();
    await player.completions.close();
  });
  test(
    'recording buffer remains bounded when native stop is delayed',
    () async {
      final recorder = _Recorder();
      final player = _Player();
      final service = AudioRecordingService(recorder: recorder, player: player);
      await service.start();
      recorder.chunks.add(Uint8List(AudioRecordingService.maxPcmBytes - 2));
      recorder.chunks.add(Uint8List.fromList([1, 2, 3, 4]));
      recorder.chunks.add(Uint8List(32000));
      final wav = await service.stop();
      expect(wav.length, AudioRecordingService.maxPcmBytes + 44);
      expect(wav.sublist(wav.length - 2), [1, 2]);
      expect(
        ByteData.sublistView(wav).getUint32(40, Endian.little),
        AudioRecordingService.maxPcmBytes,
      );
      await service.dispose();
      await player.completions.close();
    },
  );
  test('PCM16 recording is wrapped in a valid 16 kHz mono WAV', () {
    final pcm = Uint8List.fromList([1, 2, 3, 4]);
    final wav = encodePcm16Wav(pcm);
    final header = ByteData.sublistView(wav);

    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(header.getUint32(4, Endian.little), 40);
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(header.getUint16(20, Endian.little), 1);
    expect(header.getUint16(22, Endian.little), 1);
    expect(header.getUint32(24, Endian.little), 16000);
    expect(header.getUint16(34, Endian.little), 16);
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
    expect(header.getUint32(40, Endian.little), pcm.length);
    expect(wav.sublist(44), pcm);
  });

  test('empty PCM remains unusable instead of becoming a header-only WAV', () {
    expect(encodePcm16Wav(Uint8List(0)), isEmpty);
  });

  test(
    'chunked recordings preserve bytes and release the previous attempt',
    () async {
      final recorder = _Recorder();
      final player = _Player();
      final service = AudioRecordingService(recorder: recorder, player: player);
      await service.start();
      recorder.chunks.add(Uint8List.fromList([1, 2]));
      recorder.chunks.add(Uint8List.fromList([3, 4]));
      expect((await service.stop()).sublist(44), [1, 2, 3, 4]);
      await service.start();
      recorder.chunks.add(Uint8List.fromList([5, 6]));
      expect((await service.stop()).sublist(44), [5, 6]);
      await service.dispose();
      await player.completions.close();
    },
  );

  for (final format in ['fLaC', 'RIFF']) {
    test('replay preserves bytes and supplies the $format MIME type', () async {
      final player = _Player()..completeDuringPlay = true;
      final service = AudioRecordingService(
        recorder: _Recorder(),
        player: player,
      );
      final bytes = Uint8List.fromList([...format.codeUnits, 1, 2, 3, 4]);
      await service.replay(bytes);
      final source = player.lastSource! as BytesSource;
      expect(source.bytes, same(bytes));
      expect(source.mimeType, format == 'fLaC' ? 'audio/flac' : 'audio/wav');
      await service.dispose();
      await player.completions.close();
    });
  }

  test('completion during play cannot leave replay waiting forever', () async {
    final player = _Player()..completeDuringPlay = true;
    final service = AudioRecordingService(
      recorder: _Recorder(),
      player: player,
    );
    await service.replay(Uint8List(46)).timeout(const Duration(seconds: 1));
    await service.dispose();
    await player.completions.close();
  });

  for (final dispose in [false, true]) {
    test(
      '${dispose ? 'disposing' : 'stopping'} releases pending replay',
      () async {
        final player = _Player();
        final service = AudioRecordingService(
          recorder: _Recorder(),
          player: player,
        );
        final replay = service.replay(Uint8List(46));
        await player.started.future;
        if (dispose) {
          await service.dispose();
        } else {
          await service.stopPlayback();
        }
        await replay.timeout(const Duration(seconds: 1));
        if (!dispose) await service.dispose();
        await player.completions.close();
      },
    );
  }
}

Uint8List _pcm(int sample) {
  final bytes = Uint8List(32);
  final data = ByteData.sublistView(bytes);
  for (var offset = 0; offset < bytes.length; offset += 2) {
    data.setInt16(offset, sample, Endian.little);
  }
  return bytes;
}

class _Player implements AudioPlayer {
  Source? lastSource;
  final completions = StreamController<void>.broadcast(sync: true);
  final started = Completer<void>();
  bool completeDuringPlay = false;
  Object? stopError;
  int disposeCount = 0;
  @override
  Stream<void> get onPlayerComplete => completions.stream;
  @override
  Future<void> stop() async {
    if (stopError != null) throw stopError!;
  }

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    lastSource = source;
    if (completeDuringPlay) completions.add(null);
    if (!started.isCompleted) started.complete();
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Recorder implements AudioRecorder {
  late StreamController<Uint8List> chunks;
  Object? stopError;
  int cancelCount = 0;
  bool cancelFails = false;
  int disposeCount = 0;
  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    chunks = StreamController<Uint8List>(sync: true);
    return chunks.stream;
  }

  @override
  Future<String?> stop() async {
    if (stopError != null) throw stopError!;
    await chunks.close();
    return null;
  }

  @override
  Future<void> cancel() async {
    cancelCount++;
    if (cancelFails) throw StateError('Microphone still active');
    await chunks.close();
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
