import 'playback_audio_format.dart';
import 'dart:async';
import '../../explore/services/explore_audio.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

const _sampleRate = 16000;
const _channelCount = 1;

Uint8List encodePcm16Wav(Uint8List pcmBytes) {
  if (pcmBytes.isEmpty) {
    return Uint8List(0);
  }

  final header = ByteData(44);
  final headerBytes = header.buffer.asUint8List();
  headerBytes.setAll(0, 'RIFF'.codeUnits);
  header.setUint32(4, 36 + pcmBytes.length, Endian.little);
  headerBytes.setAll(8, 'WAVE'.codeUnits);
  headerBytes.setAll(12, 'fmt '.codeUnits);
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, _channelCount, Endian.little);
  header.setUint32(24, _sampleRate, Endian.little);
  header.setUint32(
    28,
    _sampleRate * _channelCount * Uint16List.bytesPerElement,
    Endian.little,
  );
  header.setUint16(
    32,
    _channelCount * Uint16List.bytesPerElement,
    Endian.little,
  );
  header.setUint16(34, 16, Endian.little);
  headerBytes.setAll(36, 'data'.codeUnits);
  header.setUint32(40, pcmBytes.length, Endian.little);

  final wavBytes = Uint8List(headerBytes.length + pcmBytes.length)
    ..setAll(0, headerBytes)
    ..setAll(headerBytes.length, pcmBytes);
  return wavBytes;
}

enum MicrophonePermissionState { granted, denied, permanentlyDenied }

class AudioRecordingService {
  // Reserve stop latency below the server's 20-second limit.
  static const recordingLimit = Duration(seconds: 18);
  static const maxPcmBytes = 20 * _sampleRate * 2;
  AudioRecordingService({
    AudioRecorder? recorder,
    AudioPlayer? player,
    this.enhanceSpeech = true,
  }) : _recorder = recorder ?? AudioRecorder(),
       _player = player ?? AudioPlayer();

  final AudioRecorder _recorder;
  final AudioPlayer _player;
  final bool enhanceSpeech;
  final BytesBuilder _buffer = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _subscription;
  Completer<void>? _playbackDone;
  int _playbackRequest = 0;
  bool _recording = false;
  final ValueNotifier<double> _inputLevel = ValueNotifier(0);
  ValueListenable<double> get inputLevel => _inputLevel;
  Timer? _levelTimer;
  int? _lowByte;
  double _levelSquares = 0;
  int _levelSamples = 0;
  bool _metering = false, _disposed = false;

  void _resetInputLevel() {
    _levelTimer?.cancel();
    _levelTimer = null;
    _lowByte = null;
    _levelSquares = 0;
    _levelSamples = 0;
    if (!_disposed) _inputLevel.value = 0;
  }

  void _observeInput(Uint8List bytes) {
    if (!_metering || _disposed) return;
    for (final byte in bytes) {
      if (_lowByte == null) {
        _lowByte = byte;
      } else {
        final unsigned = _lowByte! | (byte << 8);
        final sample = unsigned >= 32768 ? unsigned - 65536 : unsigned;
        _levelSquares += sample * sample;
        _levelSamples++;
        _lowByte = null;
      }
    }
    if (_levelSamples == 0) return;
    _levelTimer ??= Timer(const Duration(milliseconds: 50), () {
      _levelTimer = null;
      if (!_metering || _disposed) return;
      final rms = math.sqrt(_levelSquares / _levelSamples) / 32768;
      _inputLevel.value = rms == 0
          ? 0
          : ((20 * math.log(rms) / math.ln10 + 60) / 48).clamp(0.0, 1.0);
      _levelSquares = 0;
      _levelSamples = 0;
    });
  }

  Future<MicrophonePermissionState> get permissionState async {
    return _mapPermissionStatus(await Permission.microphone.status);
  }

  Future<MicrophonePermissionState> requestPermission() async {
    final current = await Permission.microphone.status;
    if (current.isGranted) {
      return MicrophonePermissionState.granted;
    }
    if (current.isPermanentlyDenied || current.isRestricted) {
      return MicrophonePermissionState.permanentlyDenied;
    }
    return _mapPermissionStatus(await Permission.microphone.request());
  }

  Future<bool> openPermissionSettings() => openAppSettings();

  Future<void> start() async {
    if (_disposed) throw StateError('Recording service has been disposed.');
    await ExploreAudio.stopActive();
    await stopPlayback();
    if (_disposed) throw StateError('Recording service has been disposed.');
    if (_recording) {
      if (_subscription != null) throw StateError('Already recording.');
      // Recover the recorder if the prior stop and cancel both failed.
      await _recorder.cancel();
      _recording = false;
    }
    _buffer.clear();
    _resetInputLevel();
    final stream = await _recorder.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _sampleRate,
        numChannels: _channelCount,
        echoCancel: enhanceSpeech,
        noiseSuppress: enhanceSpeech,
      ),
    );
    if (_disposed) {
      await _recorder.stop();
      throw StateError('Recording service has been disposed.');
    }
    _recording = true;
    _metering = true;
    _subscription = stream.listen((chunk) {
      final remaining = maxPcmBytes - _buffer.length;
      if (remaining <= 0) return;
      final accepted = chunk.length <= remaining
          ? chunk
          : Uint8List.sublistView(chunk, 0, remaining);
      _buffer.add(accepted);
      _observeInput(accepted);
    });
  }

  Future<Uint8List> stop() async {
    _metering = false;
    _resetInputLevel();
    final Uint8List pcm;
    try {
      await _recorder.stop();
      _recording = false;
      pcm = _buffer.takeBytes();
    } catch (_) {
      await _recorder.cancel();
      _recording = false;
      rethrow;
    } finally {
      final subscription = _subscription;
      _subscription = null;
      _buffer.clear();
      await subscription?.cancel();
    }
    return encodePcm16Wav(pcm);
  }

  Future<void> replay(Uint8List bytes) async {
    if (_disposed) throw StateError('Recording service has been disposed.');
    final request = ++_playbackRequest;
    await ExploreAudio.stopActive();
    if (_disposed || request != _playbackRequest) return;
    await _stopPlayer();
    if (_disposed || request != _playbackRequest) return;
    final done = Completer<void>();
    _playbackDone = done;
    // Subscribe first because a short clip can finish during play().
    final subscription = _player.onPlayerComplete.listen(
      (_) {
        if (!done.isCompleted) done.complete();
      },
      onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.completeError(error, stack);
      },
    );
    try {
      // The completion stream can fail while the play call is pending.
      await Future.wait<void>([
        _player.play(
          BytesSource(bytes, mimeType: playbackAudioMimeType(bytes)),
        ),
        done.future,
      ], eagerError: true);
    } finally {
      await subscription.cancel();
      if (identical(_playbackDone, done)) _playbackDone = null;
    }
  }

  Future<void> stopPlayback() {
    _playbackRequest++;
    return _stopPlayer();
  }

  Future<void> _stopPlayer() async {
    final done = _playbackDone;
    _playbackDone = null;
    try {
      await _player.stop();
    } finally {
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _metering = false;
    _resetInputLevel();
    _disposed = true;
    _inputLevel.dispose();
    try {
      if (_recording) await _recorder.stop();
    } finally {
      _recording = false;
      try {
        await _subscription?.cancel();
      } finally {
        _subscription = null;
        _buffer.clear();
        try {
          await stopPlayback();
        } finally {
          try {
            await _player.dispose();
          } finally {
            await _recorder.dispose();
          }
        }
      }
    }
  }

  static MicrophonePermissionState _mapPermissionStatus(
    PermissionStatus status,
  ) {
    if (status.isGranted) {
      return MicrophonePermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicrophonePermissionState.permanentlyDenied;
    }
    return MicrophonePermissionState.denied;
  }
}
