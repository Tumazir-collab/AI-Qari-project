import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class ExploreTrack {
  const ExploreTrack(
    this.id,
    this.title,
    this.url, {
    this.author = '',
    this.surahId,
    this.ayahId,
  });
  final String id, title, url, author;
  final int? surahId, ayahId;
  factory ExploreTrack.surah(Map<String, dynamic> s) => ExploreTrack(
    'surah-${s['id']}',
    s['name'] as String,
    'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/${s['id'].toString().padLeft(3, '0')}.mp3',
    author: 'Mishary Rashid Alafasy · Hafs',
    surahId: s['id'] as int,
  );

  factory ExploreTrack.ayah(Map<String, dynamic> surah, int ayahId) {
    final surahId = surah['id'] as int;
    RangeError.checkValueInInterval(surahId, 1, 114, 'surahId');
    RangeError.checkValueInInterval(
      ayahId,
      1,
      (surah['ayahs'] as List).length,
      'ayahId',
    );
    return ExploreTrack(
      'ayah-$surahId-$ayahId',
      '${surah['name']} · Ayah $surahId:$ayahId',
      'https://everyayah.com/data/Alafasy_128kbps/${surahId.toString().padLeft(3, '0')}${ayahId.toString().padLeft(3, '0')}.mp3',
      author: 'Mishary Rashid Alafasy · Hafs',
      surahId: surahId,
      ayahId: ayahId,
    );
  }
}

class ExploreDownloads extends ChangeNotifier {
  ExploreDownloads({
    Directory? directory,
    http.Client Function()? clientFactory,
  }) : _directory = directory,
       _clientFactory = clientFactory ?? http.Client.new;
  static final shared = ExploreDownloads();
  final http.Client Function() _clientFactory;
  final Set<String> _cancelled = {};
  Future<void> _indexWrites = Future.value();
  final Map<String, Map<String, dynamic>> files = {};
  final Map<String, double?> progress = {};
  final Map<String, http.Client> _clients = {};
  final Map<String, String> errors = {};
  Directory? _directory;
  Future<void>? _loading;
  Future<void> load() => _loading ??= _load().catchError((Object e) {
    _loading = null;
    throw e;
  });
  Future<void> _load() async {
    if (kIsWeb) return;
    _directory ??= Directory(
      '${(await getApplicationSupportDirectory()).path}/explore-audio',
    );
    await _directory!.create(recursive: true);
    final index = File('${_directory!.path}/index.json');
    if (await index.exists()) {
      final data = jsonDecode(await index.readAsString()) as Map;
      for (final entry in data.entries) {
        if (RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(entry.key as String)) {
          files[entry.key as String] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
    }
    notifyListeners();
  }

  Future<void> _save() {
    final next = _indexWrites.then((_) async {
      final temporary = File('${_directory!.path}/index.json.tmp');
      await temporary.writeAsString(jsonEncode(files), flush: true);
      await temporary.rename('${_directory!.path}/index.json');
    });
    _indexWrites = next.catchError((Object _) {});
    return next;
  }

  Future<String?> localPath(String id) async {
    await load();
    if (kIsWeb || !files.containsKey(id)) return null;
    final file = File('${_directory!.path}/$id.mp3');
    if (!await file.exists() ||
        await file.length() != files[id]!['bytes'] ||
        (await sha256.bind(file.openRead()).first).toString() !=
            files[id]!['sha256']) {
      files.remove(id);
      await _save();
      notifyListeners();
      return null;
    }
    return file.path;
  }

  Future<int?> sizeOf(ExploreTrack track) async {
    final uri = Uri.parse(track.url);
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Invalid audio file.');
    }
    final client = _clientFactory();
    try {
      final response = await client
          .head(uri)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        return null;
      }
      return int.tryParse(response.headers['content-length'] ?? '');
    } on TimeoutException {
      return null;
    } on http.ClientException {
      return null;
    } finally {
      client.close();
    }
  }

  Future<void> download(ExploreTrack track) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Audio downloads are available in the Android app.',
      );
    }
    await load();
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(track.id) ||
        Uri.parse(track.url).scheme != 'https' ||
        Uri.parse(track.url).host.isEmpty) {
      throw const FormatException('Invalid audio file.');
    }
    if (_clients.containsKey(track.id)) return;
    _cancelled.remove(track.id);
    final client = _clientFactory();
    _clients[track.id] = client;
    progress[track.id] = null;
    errors.remove(track.id);
    notifyListeners();
    final temporary = File('${_directory!.path}/${track.id}.part');
    IOSink? sink;
    try {
      final response = await client
          .send(http.Request('GET', Uri.parse(track.url)))
          .timeout(const Duration(seconds: 30));
      if (_cancelled.contains(track.id)) return;
      if (response.statusCode != 200) {
        throw StateError('The publisher could not provide this audio.');
      }
      final type = response.headers['content-type'] ?? '';
      if (type.contains('text/') || type.contains('json')) {
        throw const FormatException('The response was not an audio file.');
      }
      sink = temporary.openWrite();
      var received = 0;
      final header = <int>[];
      await for (final bytes in response.stream.timeout(
        const Duration(seconds: 40),
      )) {
        if (_cancelled.contains(track.id)) return;
        sink.add(bytes);
        if (header.length < 3) header.addAll(bytes.take(3 - header.length));
        received += bytes.length;
        progress[track.id] =
            response.contentLength == null || response.contentLength! <= 0
            ? null
            : received / response.contentLength!;
        notifyListeners();
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (_cancelled.contains(track.id)) return;
      if (header.length < 3 ||
          !((header[0] == 73 && header[1] == 68 && header[2] == 51) ||
              (header[0] == 255 && (header[1] & 224) == 224))) {
        throw const FormatException('The downloaded file is not MP3 audio.');
      }
      if (received < 128 ||
          (response.contentLength != null &&
              received != response.contentLength)) {
        throw const FormatException('The audio download was incomplete.');
      }
      if (_clients[track.id] != client) return;
      final digest = (await sha256.bind(temporary.openRead()).first).toString();
      if (_cancelled.contains(track.id)) return;
      await temporary.rename('${_directory!.path}/${track.id}.mp3');
      files[track.id] = {
        'id': track.id,
        'title': track.title,
        'url': track.url,
        'author': track.author,
        'bytes': received,
        'sha256': digest,
      };
      await _save();
    } catch (e) {
      if (_clients[track.id] == client && !_cancelled.contains(track.id)) {
        errors[track.id] =
            'Download failed. Check your connection and free space, then retry.';
        rethrow;
      }
    } finally {
      try {
        await sink?.close();
        if (await temporary.exists()) await temporary.delete();
      } finally {
        client.close();
        if (_clients[track.id] == client) _clients.remove(track.id);
        _cancelled.remove(track.id);
        progress.remove(track.id);
        notifyListeners();
      }
    }
  }

  void cancel(String id) {
    if (!_clients.containsKey(id)) return;
    _cancelled.add(id);
    _clients[id]?.close();
  }

  Future<void> remove(String id) async {
    await load();
    if (!files.containsKey(id)) return;
    final file = File('${_directory!.path}/$id.mp3');
    if (await file.exists()) await file.delete();
    files.remove(id);
    await _save();
    notifyListeners();
  }
}

class ExploreAudio extends BaseAudioHandler with QueueHandler, SeekHandler {
  ExploreAudio() {
    _player.onPlayerStateChanged.listen((_) => _broadcast());
    _player.onDurationChanged.listen((duration) {
      final item = mediaItem.value;
      if (item != null) {
        mediaItem.add(item.copyWith(duration: _withoutIntro(duration)));
      }
    });
    _player.onPositionChanged.listen((position) {
      if (_tracks.isEmpty) return;
      _position = _withoutIntro(position);
      _broadcast();
      if (DateTime.now().difference(_lastCheckpoint).inSeconds >= 15) {
        _checkpoint();
      }
    });
    _player.onPlayerComplete.listen((_) async {
      if (_loading || !_playWhenReady || _tracks.isEmpty) return;
      final request = _request;
      try {
        if (_repeat) {
          await seek(Duration.zero);
          if (request != _request || !_playWhenReady) return;
          await play();
        } else if (!_autoAdvance) {
          await pause();
          if (request != _request) return;
          await seek(Duration.zero);
        } else if (_index + 1 < _tracks.length) {
          await skipToNext();
        } else {
          _position = Duration.zero;
          await stop();
        }
      } catch (_) {
        if (request != _request) return;
        error = 'Could not play the next recording. Tap play to retry.';
        _broadcast();
      }
    });
  }
  static ExploreAudio? current;
  static final available = ValueNotifier<ExploreAudio?>(null);
  static Future<ExploreAudio>? _initializing;
  static Future<Map<String, dynamic>>? _segments;
  static Future<ExploreAudio> instance() {
    final active = current;
    if (active != null) return Future.value(active);
    return _initializing ??= _initialize().catchError((Object e) {
      _initializing = null;
      throw e;
    });
  }

  static Future<ExploreAudio> _initialize() async {
    final handler = await AudioService.init<ExploreAudio>(
      builder: ExploreAudio.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'qari_explore_audio',
        androidNotificationChannelName: 'Quran and duas',
        androidNotificationOngoing: true,
      ),
    );
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    session.interruptionEventStream.listen((event) {
      if (event.begin) unawaited(handler.pause().catchError((Object _) {}));
    });
    session.becomingNoisyEventStream.listen(
      (_) => unawaited(handler.pause().catchError((Object _) {})),
    );
    current = handler;
    available.value = handler;
    return handler;
  }

  static Future<void> stopActive() async {
    final handler = current ?? await _initializing;
    await handler?.stop();
  }

  final _player = ap.AudioPlayer();
  List<ExploreTrack> _tracks = [];
  int _index = 0, _request = 0;
  Duration _position = Duration.zero;
  Duration _start = Duration.zero;
  bool _repeat = false, _loading = false, _autoAdvance = true;
  bool _playWhenReady = false;
  bool get autoAdvance => _autoAdvance;
  DateTime _lastCheckpoint = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> Function(ExploreTrack, Duration)? onCheckpoint;
  String? error;
  Duration _withoutIntro(Duration position) =>
      position > _start ? position - _start : Duration.zero;
  void _checkpoint() {
    _lastCheckpoint = DateTime.now();
    if (_tracks.isNotEmpty) {
      unawaited(
        onCheckpoint
                ?.call(_tracks[_index], _position)
                .catchError((Object _) {}) ??
            Future.value(),
      );
    }
  }

  void _broadcast() => playbackState.add(
    PlaybackState(
      controls: _loading
          ? [MediaControl.stop]
          : [
              MediaControl.skipToPrevious,
              _player.state == ap.PlayerState.playing
                  ? MediaControl.pause
                  : MediaControl.play,
              MediaControl.skipToNext,
              MediaControl.stop,
            ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: _loading ? const [0] : const [0, 1, 2],
      processingState: _loading
          ? AudioProcessingState.loading
          : error != null
          ? AudioProcessingState.error
          : (_tracks.isEmpty
                ? AudioProcessingState.idle
                : AudioProcessingState.ready),
      playing: _player.state == ap.PlayerState.playing,
      updatePosition: _position,
      queueIndex: _index,
      repeatMode: _repeat
          ? AudioServiceRepeatMode.one
          : AudioServiceRepeatMode.none,
      errorMessage: error,
    ),
  );
  Future<void> open(
    List<ExploreTrack> tracks,
    int index, {
    Duration position = Duration.zero,
    bool autoAdvance = true,
  }) async {
    tracks = List.of(tracks);
    if (index < 0 || index >= tracks.length) {
      throw RangeError.index(index, tracks, 'index');
    }
    final request = ++_request;
    _checkpoint();
    _loading = true;
    _playWhenReady = true;
    error = null;
    _broadcast();
    try {
      await _player.stop();
      if (request != _request) return;
      _tracks = tracks;
      _index = index;
      _autoAdvance = autoAdvance;
      _position = position;
      final segments = await (_segments ??= rootBundle
          .loadString('assets/explore/audio_segments.json')
          .then((value) => jsonDecode(value) as Map<String, dynamic>));
      if (request != _request) return;
      _start = Duration(
        milliseconds:
            ((segments['recordings'] as Map)[tracks[index].url]
                    as Map?)?['start_ms']
                as int? ??
            0,
      );
      error = null;
      queue.add(
        tracks
            .map((t) => MediaItem(id: t.id, title: t.title, artist: t.author))
            .toList(),
      );
      mediaItem.add(queue.value[index]);
      _broadcast();
      String? local;
      try {
        local = await ExploreDownloads.shared.localPath(tracks[index].id);
      } catch (_) {
        // Fall back to streaming when the local file is unavailable.
      }
      if (request != _request) return;
      // Keep the source prepared for replay.
      await _player.setReleaseMode(ap.ReleaseMode.stop);
      if (request != _request) return;
      await _player.setSource(
        local == null
            ? ap.UrlSource(tracks[index].url)
            : ap.DeviceFileSource(local),
      );
      if (request != _request) return;
      final duration = await _player.getDuration();
      if (request != _request) return;
      // Older checkpoints can point to the end of a completed dua.
      if (duration != null && position >= _withoutIntro(duration)) {
        position = Duration.zero;
      }
      await _player.seek(position + _start);
      if (request != _request) return;
      _position = position;
      // Audio focus can change while the track loads.
      if (_playWhenReady) await _player.resume();
      if (request != _request) return;
      _loading = false;
      _broadcast();
    } catch (_) {
      if (request != _request) return;
      _loading = false;
      error =
          'Could not play this recording. Check your connection or download it again.';
      _broadcast();
      rethrow;
    }
  }

  @override
  Future<void> play() async {
    if (!_loading && _tracks.isEmpty) return;
    _playWhenReady = true;
    if (_loading) return;
    if (error != null) {
      await open(
        _tracks,
        _index,
        position: _position,
        autoAdvance: _autoAdvance,
      );
      return;
    }
    error = null;
    await _player.resume();
    _broadcast();
  }

  @override
  Future<void> pause() async {
    _playWhenReady = false;
    await _player.pause();
    _checkpoint();
    _broadcast();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position + _start);
    _position = position;
    _checkpoint();
    _broadcast();
  }

  @override
  Future<void> stop() async {
    final request = ++_request;
    _checkpoint();
    _loading = false;
    _playWhenReady = false;
    error = null;
    _tracks = [];
    _index = 0;
    _position = Duration.zero;
    _start = Duration.zero;
    mediaItem.add(null);
    _broadcast();
    await _player.release();
    if (request != _request) return;
    _broadcast();
  }

  @override
  Future<void> skipToNext() async {
    if (_index + 1 < _tracks.length) {
      await open(_tracks, _index + 1, autoAdvance: _autoAdvance);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_index > 0) {
      await open(_tracks, _index - 1, autoAdvance: _autoAdvance);
    } else {
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    _repeat = repeatMode == AudioServiceRepeatMode.one;
    _broadcast();
  }
}
