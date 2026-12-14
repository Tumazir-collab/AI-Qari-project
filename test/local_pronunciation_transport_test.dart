import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ai_qari_project/features/lessons/services/local_pronunciation_service.dart';
import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:flutter_test/flutter_test.dart';

// The transport test uses a fake acoustic engine to avoid loading model weights.
const _serverScript = '''
import sys
sys.path.insert(0, 'services/pronunciation')
from server import create_server
import server
server.analyze_noise = lambda audio: dict(status='unavailable')
class Zipformer:
    def assess(self, item_id, audio):
        return dict(status='ok', item_id=item_id, audio_bytes=len(audio), verdict='uncertain')
class Engine:
    device = 'transport-test'
    def assess(self, item_id, audio):
        return dict(item_id=item_id, audio_bytes=len(audio), verdict='uncertain')
server = create_server(Engine(), sys.argv[1], 0, Zipformer())
print(server.server_port, flush=True)
server.serve_forever()
''';

class _NativeHttp extends HttpOverrides {}

void main() {
  test(
    'hosted checks use the signed-in Supabase gateway and preserve errors',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final calls = <Map<String, dynamic>>[];
      String? authorization;
      server.listen((request) async {
        final text = await request
            .cast<List<int>>()
            .transform(utf8.decoder)
            .join();
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/auth/v1/token') {
          final payload = base64Url
              .encode(
                utf8.encode(
                  jsonEncode({
                    'sub': 'parent',
                    'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
                  }),
                ),
              )
              .replaceAll('=', '');
          request.response.write(
            jsonEncode({
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
              'token_type': 'bearer',
              'expires_in': 3600,
              'refresh_token': 'test-refresh',
              'user': {
                'id': 'parent',
                'aud': 'authenticated',
                'email': 'test@local.test',
                'app_metadata': {},
                'user_metadata': {},
                'created_at': '2026-01-01T00:00:00Z',
              },
            }),
          );
        } else {
          expect(request.uri.path, '/functions/v1/model-pronunciation');
          authorization = request.headers.value('authorization');
          final body = Map<String, dynamic>.from(jsonDecode(text) as Map);
          calls.add(body);
          if (body['item_id'] == 'invalid') {
            request.response.statusCode = 422;
            request.response.write(jsonEncode({'error': 'Record again.'}));
          } else {
            request.response.write(jsonEncode({'ready': true, 'saved': true}));
          }
        }
        await request.response.close();
      });
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = SupabaseClient(
          'http://127.0.0.1:${server.port}',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        final service = LocalPronunciationService(client: client, hosted: true);
        try {
          await expectLater(service.health(), throwsStateError);
          expect(calls, isEmpty);
          await client.auth.signInWithPassword(
            email: 'test@local.test',
            password: 'fixture',
          );
          expect((await service.health())['ready'], isTrue);
          await service.assess(
            attemptId: 'attempt',
            itemId: 'item',
            audio: Uint8List.fromList([1, 2]),
            compareZipformer: true,
          );
          await service.review('attempt', 'correct');
          expect(calls.map((body) => body['action']), [
            'health',
            'assess',
            'review',
          ]);
          expect(calls[1]['audio_base64'], 'AQI=');
          expect(calls[1]['compare_zipformer'], isTrue);
          expect(authorization, startsWith('Bearer eyJ'));
          await expectLater(
            service.assess(
              attemptId: 'attempt',
              itemId: 'invalid',
              audio: Uint8List.fromList([1]),
            ),
            throwsA(
              isA<StateError>().having(
                (error) => error.message,
                'message',
                'Record again.',
              ),
            ),
          );
        } finally {
          service.dispose();
          await client.dispose();
        }
      }, _NativeHttp());
      await server.close(force: true);
    },
  );
  test('Dart uploads and reviews reach the real Python HTTP handler', () async {
    final folder = await Directory.systemTemp.createTemp('qari-transport-');
    final process = await Process.start(
      Platform.isWindows ? 'python' : 'python3',
      ['-u', '-c', _serverScript, folder.path],
    );
    final errors = process.stderr.transform(utf8.decoder).join();
    final lines = StreamIterator(
      process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
    );
    LocalPronunciationService? service;
    try {
      expect(
        await lines.moveNext().timeout(const Duration(seconds: 10)),
        isTrue,
      );
      final port = int.parse(lines.current);
      await HttpOverrides.runWithHttpOverrides(() async {
        service = LocalPronunciationService(
          endpoint: Uri.parse('http://127.0.0.1:$port'),
        );
        const id = '0d9f51e2-d278-42a3-9ec5-25fbdf9e5f91';
        final pcm = ByteData(32000);
        for (var i = 0; i < 16000; i++) {
          pcm.setInt16(
            i * 2,
            (math.sin(i * 2 * math.pi * 220 / 16000) * 6000).round(),
            Endian.little,
          );
        }
        final audio = encodePcm16Wav(pcm.buffer.asUint8List());
        final result = await service!.assess(
          attemptId: id,
          itemId: 'takhti-1-alif-0',
          audio: audio,
        );
        expect(result['audio_bytes'], audio.length);
        expect(result['recovered'], isFalse);
        final recovered = await service!.assess(
          attemptId: id,
          itemId: 'takhti-1-alif-0',
          audio: audio,
        );
        expect(recovered['recovered'], isTrue);
        final compared = await service!.assess(
          attemptId: id,
          itemId: 'takhti-1-alif-0',
          audio: audio,
          compareZipformer: true,
        );
        expect(compared['recovered'], isTrue);
        expect((compared['zipformer'] as Map)['audio_bytes'], audio.length);
        final lessonResult = await service!.assess(
          attemptId: '46e3b58e-cf0d-463a-90c8-11b42d44e249',
          itemId: 'takhti_2/takhti2_page_1/r01_c01-0',
          audio: audio,
        );
        expect(lessonResult['audio_bytes'], audio.length);
        await service!.review(id, 'correct');
      }, _NativeHttp());
    } finally {
      service?.dispose();
      process.kill();
      await process.exitCode.timeout(const Duration(seconds: 10));
      await lines.cancel();
      final stderr = await errors;
      expect(stderr, isEmpty);
      await folder.delete(recursive: true);
    }
  });
}
