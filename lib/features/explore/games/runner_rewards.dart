import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/explore_audio.dart';
import 'runner_game_model.dart';

/// Local game scores never affect lesson mastery or rewards.
class DashRecords {
  DashRecords(String? player) : _key = 'dash/v1/${player ?? "guest"}';
  final String _key;
  SharedPreferences? _store;
  final _scores = List.filled(DashStage.values.length, 0);
  int unlocked = 0, _dailyKey = 0, _dailyScore = 0;
  bool _dailyDone = false;
  bool sound = true, haptics = true;

  int best(RunnerGameModel game) => game.daily
      ? (_dailyKey == game.seed ? _dailyScore : 0)
      : _scores[game.stage.index];

  bool completed(int day) => _dailyKey == day && _dailyDone;

  Future<void> load() async {
    try {
      final store = _store = await SharedPreferences.getInstance();
      unlocked = (store.getInt('$_key/open') ?? 0).clamp(0, _scores.length - 1);
      for (var i = 0; i < _scores.length; i++) {
        _scores[i] = store.getInt('$_key/$i') ?? 0;
      }
      final daily = store.getStringList('$_key/daily');
      if (daily != null && daily.length == 3) {
        _dailyKey = int.tryParse(daily[0]) ?? 0;
        _dailyScore = int.tryParse(daily[1]) ?? 0;
        _dailyDone = daily[2] == 'true';
      }
      sound = store.getBool('$_key/sound') ?? true;
      haptics = store.getBool('$_key/haptics') ?? true;
    } catch (_) {
      // Continue with in-memory records when device storage is unavailable.
    }
  }

  void _save(Future<bool>? write) {
    if (write != null) unawaited(write.catchError((Object _) => false));
  }

  void toggleSound() {
    sound = !sound;
    _save(_store?.setBool('$_key/sound', sound));
  }

  void toggleHaptics() {
    haptics = !haptics;
    _save(_store?.setBool('$_key/haptics', haptics));
  }

  void record(RunnerGameModel run) {
    if (run.phase != RunnerPhase.won && run.phase != RunnerPhase.lost) return;
    if (run.daily) {
      final previous = best(run);
      _dailyDone = completed(run.seed) || run.dailyComplete;
      _dailyKey = run.seed;
      _dailyScore = run.points > previous ? run.points : previous;
      _save(
        _store?.setStringList('$_key/daily', [
          '$_dailyKey',
          '$_dailyScore',
          '$_dailyDone',
        ]),
      );
      return;
    }
    final index = run.stage.index;
    if (run.points > _scores[index]) {
      _scores[index] = run.points;
      _save(_store?.setInt('$_key/$index', run.points));
    }
    if (run.phase == RunnerPhase.won &&
        index == unlocked &&
        unlocked < _scores.length - 1) {
      unlocked++;
      _save(_store?.setInt('$_key/open', unlocked));
    }
  }
}

enum DashCue { star, power, gate }

/// One reusable sound per cue. Short clips need no position updates.
class DashSounds {
  final _players = <DashCue, AudioPlayer>{};
  bool _closed = false, _unavailable = false;
  int _generation = 0;

  Future<void> play(DashCue cue) async {
    if (_closed ||
        _unavailable ||
        ExploreAudio.available.value?.playbackState.value.playing == true) {
      return;
    }
    final generation = _generation;
    try {
      await AudioPlayer.global.ensureInitialized();
      if (_closed || generation != _generation) return;
      final player = _players.putIfAbsent(
        cue,
        () => AudioPlayer()..positionUpdater = null,
      );
      if (player.source == null) {
        if (defaultTargetPlatform == TargetPlatform.android) {
          // Switching modes creates a pool immediately using the current attributes.
          await player.setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                usageType: AndroidUsageType.game,
                audioFocus: AndroidAudioFocus.none,
              ),
            ),
          );
          await player.setPlayerMode(PlayerMode.lowLatency);
        }
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setVolume(.48);
        await player.setSource(
          AssetSource('explore/games/runner-${cue.name}.mp3'),
        );
      } else {
        await player.stop();
      }
      if (!_closed && generation == _generation) await player.resume();
    } catch (_) {
      _unavailable = true;
    }
  }

  void stop() {
    _generation++;
    for (final player in _players.values) {
      unawaited(player.stop().catchError((Object _) {}));
    }
  }

  void dispose() {
    _closed = true;
    for (final player in _players.values) {
      unawaited(player.dispose().catchError((Object _) {}));
    }
  }
}
