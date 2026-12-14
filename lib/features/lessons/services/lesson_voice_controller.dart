import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/pronunciation_result.dart';

enum LessonVoiceEvent {
  greeting,
  instruction,
  success,
  retryShort,
  retryKind,
  tricky,
}

class LessonVoiceSession extends ChangeNotifier {
  static final shared = LessonVoiceSession();
  final Set<String> consumed = {};
  bool _muted = false;
  bool get muted => _muted;
  void toggleMute() {
    _muted = !_muted;
    notifyListeners();
  }
}

LessonVoiceEvent? voiceForResult(
  PronunciationResult result, {
  required bool canRetry,
  required int consecutiveMisses,
}) {
  if (result.eligibleForMastery) {
    return LessonVoiceEvent.success;
  }
  if (!canRetry ||
      !result.needsRetry) {
    return null;
  }
  if (consecutiveMisses >= 3) return LessonVoiceEvent.tricky;
  return consecutiveMisses.isOdd
      ? LessonVoiceEvent.retryKind
      : LessonVoiceEvent.retryShort;
}

class LessonVoiceClip {
  const LessonVoiceClip(
    this.asset,
    this.transcript,
    this.envelope,
    this.stepMs,
  );
  final String asset, transcript;
  final List<double> envelope;
  final int stepMs;
  double mouthAt(Duration position) {
    final i = position.inMilliseconds ~/ stepMs;
    return i >= 0 && i < envelope.length ? envelope[i] : 0;
  }
}

typedef VoiceClipLoader =
    Future<LessonVoiceClip> Function(LessonVoiceEvent event);

Future<LessonVoiceClip> loadLessonVoiceClip(LessonVoiceEvent event) async {
  final catalog =
      jsonDecode(
            await rootBundle.loadString(
              'assets/audio/lesson_guide/catalog.json',
            ),
          )
          as Map<String, dynamic>;
  final clip = catalog[event.name] as Map<String, dynamic>;
  return LessonVoiceClip(
    'audio/lesson_guide/${clip['file']}',
    clip['transcript'] as String,
    (clip['envelope'] as List).map((v) => (v as num).toDouble()).toList(),
    clip['step_ms'] as int,
  );
}

class LessonVoiceController extends ChangeNotifier {
  LessonVoiceController({
    AudioPlayer? player,
    LessonVoiceSession? session,
    this.loadClip = loadLessonVoiceClip,
  }) : _player = player,
       session = session ?? LessonVoiceSession.shared {
    this.session.addListener(_preferenceChanged);
  }
  final LessonVoiceSession session;
  final VoiceClipLoader loadClip;
  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void> _tail = Future.value();
  int _generation = 0;
  bool _disposed = false, _active = true, _playing = false;
  LessonVoiceClip? _clip;
  LessonVoiceEvent? _last;
  double _mouth = 0;
  Object? _stopFailure;
  double get mouth => _mouth;
  bool get playing => _playing;
  bool get muted => session.muted;
  bool get canReplay => _last != null && !muted && _active;
  String? get transcript => _clip?.transcript;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _preferenceChanged() {
    if (muted) unawaited(stop());
    _notify();
  }

  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    if (!value) {
      _last = null;
      _clip = null;
      unawaited(stop());
    }
  }

  AudioPlayer _ensurePlayer() {
    final player = _player ??= AudioPlayer();
    if (_subscriptions.isEmpty) {
      _subscriptions.add(
        player.onPositionChanged.listen((position) {
          if (!_playing || _disposed) return;
          _mouth = _clip?.mouthAt(position) ?? 0;
          _notify();
        }, onError: _playbackError),
      );
      _subscriptions.add(
        player.onPlayerComplete.listen((_) {
          _playing = false;
          _mouth = 0;
          _notify();
        }, onError: _playbackError),
      );
      _subscriptions.add(
        player.onPlayerStateChanged.listen((state) {
          if (state != PlayerState.playing) {
            _mouth = 0;
            _notify();
          }
        }, onError: _playbackError),
      );
    }
    return player;
  }

  void _playbackError(Object error, StackTrace stack) {
    if (!_disposed) unawaited(stop());
  }

  Future<void> _enqueue(Future<void> Function() command) {
    _tail = _tail.then((_) async {
      try {
        await command();
      } catch (_) {
        _playing = false;
        _mouth = 0;
        _notify();
      }
    });
    return _tail;
  }

  Future<void> stop() {
    _generation++;
    _playing = false;
    _mouth = 0;
    _notify();
    return _enqueue(() async {
      _stopFailure = null;
      try {
        await _player?.stop();
      } catch (error) {
        _stopFailure = error;
        rethrow;
      }
    });
  }

  /// Propagate stop failures before opening the microphone.
  Future<void> stopBeforeAudio() async {
    await stop();
    if (_stopFailure != null) {
      throw StateError('Could not stop character speech. Please try again.');
    }
  }

  /// Greet each child once per app run.
  Future<void> greetChild(String childId) =>
      playEvent(LessonVoiceEvent.greeting, onceKey: 'greeting/$childId');

  Future<void> playEvent(LessonVoiceEvent? event, {String? onceKey}) async {
    if (_disposed || !_active) return;
    if (onceKey != null && !session.consumed.add(onceKey)) return;
    final stopped = stop();
    final generation = _generation;
    _last = event;
    _clip = null;
    _notify();
    if (event == null || muted) {
      await stopped;
      return;
    }
    try {
      final clip = await loadClip(event);
      await stopped;
      if (_disposed || !_active || muted || generation != _generation) return;
      _clip = clip;
      await _enqueue(() async {
        if (_disposed || !_active || muted || generation != _generation) return;
        _playing = true;
        _notify();
        await _ensurePlayer().play(AssetSource(clip.asset));
      });
    } catch (_) {
      if (generation == _generation) {
        _playing = false;
        _mouth = 0;
        _notify();
      }
    }
  }

  Future<void> replay() => playEvent(_last);
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    session.removeListener(_preferenceChanged);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(
      _enqueue(() async {
        await _player?.dispose();
      }),
    );
    super.dispose();
  }
}
