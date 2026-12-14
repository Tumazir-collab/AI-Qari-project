import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:ai_qari_project/features/explore/services/explore_audio.dart';
import 'package:ai_qari_project/features/explore/services/explore_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'verified downloads survive restart; corruption never plays as offline audio',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'qari-explore-download-test-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final bytes = Uint8List.fromList([73, 68, 51, ...List.filled(1024, 0)]);
      final downloads = ExploreDownloads(
        directory: dir,
        clientFactory: () => MockClient(
          (_) async => http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'audio/mpeg'},
          ),
        ),
      );
      const first = ExploreTrack(
        'surah-1',
        'Al-Fatihah',
        'https://example.test/1.mp3',
      );
      const second = ExploreTrack(
        'surah-2',
        'Al-Baqarah',
        'https://example.test/2.mp3',
      );
      final ayah = ExploreTrack.ayah(
        (await ExploreCatalog.load()).surahs[0],
        1,
      );
      await Future.wait([
        downloads.download(first),
        downloads.download(second),
        downloads.download(ayah),
      ]);
      expect(downloads.files.length, 3);
      final restored = ExploreDownloads(directory: dir);
      await restored.load();
      expect(restored.files.length, 3);
      expect(await restored.localPath(first.id), isNotNull);
      expect(await restored.localPath(ayah.id), isNotNull);
      await File('${dir.path}/${first.id}.mp3').writeAsBytes([0, 1, 2]);
      expect(await restored.localPath(first.id), isNull);
      expect(restored.files.containsKey(first.id), false);
      expect(await restored.localPath(ayah.id), isNotNull);
      await restored.remove(second.id);
      expect(await File('${dir.path}/${second.id}.mp3').exists(), false);
    },
  );
  test(
    'HTML responses and invalid IDs cannot become downloaded recordings',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'qari-explore-invalid-test-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final downloads = ExploreDownloads(
        directory: dir,
        clientFactory: () => MockClient(
          (_) async => http.Response(
            '<html>error</html>',
            200,
            headers: {'content-type': 'text/html'},
          ),
        ),
      );
      await expectLater(
        downloads.download(
          const ExploreTrack('bad', 'Bad', 'https://example.test/error'),
        ),
        throwsFormatException,
      );
      expect(downloads.files, isEmpty);
      expect(await File('${dir.path}/bad.part').exists(), false);
      await expectLater(
        downloads.download(
          const ExploreTrack('../escape', 'Invalid', 'https://example.test/'),
        ),
        throwsFormatException,
      );
    },
  );
  test('cancelled requests leave no file and can be retried', () async {
    final dir = await Directory.systemTemp.createTemp('qari-explore-cancel-');
    addTearDown(() => dir.delete(recursive: true));
    final started = Completer<void>();
    final response = Completer<http.Response>();
    var first = true;
    final bytes = Uint8List.fromList([73, 68, 51, ...List.filled(1024, 0)]);
    final downloads = ExploreDownloads(
      directory: dir,
      clientFactory: () => MockClient((_) async {
        if (first) {
          first = false;
          started.complete();
          return response.future;
        }
        return http.Response.bytes(bytes, 200);
      }),
    );
    const track = ExploreTrack(
      'surah-1',
      'Al-Fatihah',
      'https://example.test/1.mp3',
    );
    final cancelled = downloads.download(track);
    await started.future;
    downloads.cancel(track.id);
    response.complete(http.Response.bytes(bytes, 200));
    await cancelled;
    expect(downloads.files, isEmpty);
    expect(downloads.progress, isEmpty);
    expect(downloads.errors, isEmpty);
    expect(await File('${dir.path}/${track.id}.part').exists(), false);
    downloads.cancel(
      track.id,
    );
    await downloads.download(track);
    expect(await downloads.localPath(track.id), isNotNull);
  });

  test(
    'download size lookup uses HTTPS and the same configured client',
    () async {
      final downloads = ExploreDownloads(
        clientFactory: () => MockClient((request) async {
          expect(request.method, 'HEAD');
          return http.Response('', 200, headers: {'content-length': '4096'});
        }),
      );
      expect(
        await downloads.sizeOf(
          const ExploreTrack('one', 'One', 'https://example.test/1.mp3'),
        ),
        4096,
      );
      await expectLater(
        downloads.sizeOf(
          const ExploreTrack('bad', 'Bad', 'http://example.test/1.mp3'),
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'publishers rejecting HEAD do not block a valid audio download',
    () async {
      final dir = await Directory.systemTemp.createTemp('qari-explore-head-');
      addTearDown(() => dir.delete(recursive: true));
      final downloads = ExploreDownloads(
        directory: dir,
        clientFactory: () => MockClient((request) async {
          if (request.method == 'HEAD') return http.Response('', 405);
          return http.Response.bytes([
            73,
            68,
            51,
            ...List.filled(1024, 0),
          ], 200);
        }),
      );
      const track = ExploreTrack('one', 'One', 'https://example.test/1.mp3');
      expect(await downloads.sizeOf(track), isNull);
      await downloads.download(track);
      expect(await downloads.localPath(track.id), isNotNull);
    },
  );
}
