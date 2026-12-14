import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:ai_qari_project/features/lessons/services/playback_audio_format.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('Offline lossless audio verification')),
      ),
    ),
  );
  final player = AudioPlayer();
  final service = AudioRecordingService(player: player);
  final results = <Map<String, Object?>>[];
  Duration? nativeDuration;
  final durations = player.onDurationChanged.listen((value) {
    if (value > Duration.zero) nativeDuration = value;
  });
  try {
    await player.setVolume(
      0,
    );
    for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++) {
      final items = catalogPracticeItems(takhti);
      for (final preview in [false, true]) {
        final item = preview ? items.last : items.first;
        final asset = catalogReferenceAudioAsset(takhti, item.lessonId)!;
        final data = await rootBundle.load(asset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (playbackAudioMimeType(bytes) != 'audio/flac') {
          throw StateError('Not FLAC: $asset');
        }
        final packed = ByteData.sublistView(bytes).getUint64(18, Endian.big);
        final expectedMs = (packed & ((1 << 36) - 1)) * 1000 / (packed >> 44);
        nativeDuration = null;
        final watch = Stopwatch()..start();
        if (preview) {
          await player.stop();
          final completed = player.onPlayerComplete.first.timeout(
            const Duration(seconds: 20),
          );
          await player.play(
            BytesSource(bytes, mimeType: playbackAudioMimeType(bytes)),
          );
          await completed;
        } else {
          await service.replay(bytes).timeout(const Duration(seconds: 20));
        }
        if (nativeDuration == null ||
            (nativeDuration!.inMilliseconds - expectedMs).abs() > 100) {
          throw StateError(
            'Native duration mismatch for $asset: $nativeDuration vs $expectedMs',
          );
        }
        final result = <String, Object?>{
          'asset': asset,
          'path': preview
              ? 'preview BytesSource'
              : 'AudioRecordingService.replay',
          'expected_ms': expectedMs,
          'native_ms': nativeDuration!.inMilliseconds,
          'elapsed_ms': watch.elapsedMilliseconds,
        };
        results.add(result);
        debugPrint('LOSSLESS_AUDIO_PASS:${jsonEncode(result)}');
      }
    }
    final data = await rootBundle.load(
      catalogReferenceAudioAsset(1, catalogPracticeItems(1).first.lessonId)!,
    );
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final pending = service.replay(bytes);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await service.stopPlayback();
    await pending.timeout(const Duration(seconds: 5));
    await service.replay(bytes).timeout(const Duration(seconds: 20));
    debugPrint('LOSSLESS_AUDIO_INTERRUPT_REPLAY_PASS');
    final pcm = Uint8List(16000 ~/ 5 * 2);
    final pcmData = ByteData.sublistView(pcm);
    for (var i = 0; i < pcm.length ~/ 2; i++) {
      pcmData.setInt16(
        i * 2,
        (math.sin(i * 440 * 2 * math.pi / 16000) * 4000).round(),
        Endian.little,
      );
    }
    await service
        .replay(encodePcm16Wav(pcm))
        .timeout(const Duration(seconds: 5));
    debugPrint('LOSSLESS_AUDIO_WAV_REPLAY_PASS');
    final guideCompleted = player.onPlayerComplete.first.timeout(
      const Duration(seconds: 20),
    );
    await player.play(AssetSource('audio/lesson_guide/success.mp3'));
    await guideCompleted;
    debugPrint('LOSSLESS_AUDIO_GUIDE_MP3_PASS');
    debugPrint('LOSSLESS_AUDIO_ALL_PASS:${results.length}');
  } catch (error, stack) {
    debugPrint('LOSSLESS_AUDIO_FAILED:$error\n$stack');
  } finally {
    await durations.cancel();
    await service.dispose();
  }
}
