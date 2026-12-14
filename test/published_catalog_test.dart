import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/services/published_catalog_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    PublishedCatalogService.clearSession();
    SharedPreferences.setMockInitialValues({});
  });

  PublishedCatalogService service(MockClientHandler handle) {
    final client = SupabaseClient(
      'https://catalog.invalid',
      'test',
      httpClient: MockClient(handle),
    );
    addTearDown(client.dispose);
    return PublishedCatalogService(client: client);
  }

  http.Response response(
    http.Request request,
    Object value, [
    int status = 200,
  ]) => http.Response(
    jsonEncode(value),
    status,
    request: request,
    headers: {'content-type': 'application/json'},
  );

  Map<String, dynamic> envelope(int schema) {
    final text = jsonEncode({
      'schema_version': schema,
      'items': [
        {'id': 'word', 'reference_text': 'بَ', 'takhti_number': 4},
      ],
    });
    return {
      'id': 'release',
      'manifest_text': text,
      'sha256': sha256.convert(utf8.encode(text)).toString(),
      'target_versions': {'word': 'version'},
    };
  }

  test('validates the exact serialized catalog bytes', () {
    final value = PublishedCatalog.verify(envelope(1));
    expect(value.items['word']!['reference_text'], 'بَ');
    final corrupt = envelope(1)..['manifest_text'] = '{}';
    expect(() => PublishedCatalog.verify(corrupt), throwsFormatException);
  });
  test('unsupported catalog versions require an app update', () {
    expect(() => PublishedCatalog.verify(envelope(2)), throwsFormatException);
  });
  test(
    'concurrent plans share the verified release and preserve independent pins',
    () async {
      final requests = <String>[];
      final gate = Completer<void>();
      final catalogs = service((request) async {
        expect(request.url.path, '/rest/v1/rpc/published_catalog');
        final id = jsonDecode(request.body)['p_release_id'] as String;
        requests.add(id);
        await gate.future;
        return response(request, envelope(1)..['id'] = id);
      });
      final first = catalogs.loadForPlan('a', releaseId: 'release');
      final second = catalogs.loadForPlan('b', releaseId: 'release');
      gate.complete();
      final values = await Future.wait([first, second]);
      expect(values[0], same(values[1]));
      expect(await catalogs.loadForPlan('a'), same(values[0]));
      final other = await catalogs.loadForPlan('b', releaseId: 'other');
      expect(PublishedCatalogService.forPlan('b'), same(other));
      expect(PublishedCatalogService.forPlan('a'), same(values[0]));
      expect(requests, ['release', 'other']);
    },
  );

  test(
    'offline fallback verifies the pinned release and retries on reconnection',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final original = envelope(1);
      const key = 'qari_catalog_v1/release';
      var offline = true;
      var calls = 0;
      final catalogs = service((request) async {
        calls++;
        return offline
            ? response(request, {'message': 'unavailable'}, 400)
            : response(request, original);
      });
      for (final invalid in [
        {...original, 'id': 'other'},
        {...original, 'sha256': 'corrupt'},
      ]) {
        await preferences.setString(key, jsonEncode(invalid));
        await expectLater(
          catalogs.loadForPlan('a', releaseId: 'release'),
          throwsFormatException,
        );
        expect(PublishedCatalogService.forPlan('a'), isNull);
      }
      await preferences.setString(key, jsonEncode(original));
      expect(
        (await catalogs.loadForPlan('a', releaseId: 'release')).cached,
        isTrue,
      );
      offline = false;
      expect((await catalogs.loadForPlan('a')).cached, isFalse);
      expect((await catalogs.loadForPlan('a')).cached, isFalse);
      expect(calls, 4);
    },
  );

  test(
    'sign-out drops plan mappings and rejects earlier in-flight results',
    () async {
      final entered = Completer<void>();
      final reply = Completer<void>();
      final catalogs = service((request) async {
        final id = jsonDecode(request.body)['p_release_id'];
        if (id == 'slow') {
          entered.complete();
          await reply.future;
        }
        return response(request, envelope(1)..['id'] = id);
      });
      await catalogs.loadForPlan('first', releaseId: 'ready');
      final pending = catalogs.loadForPlan('second', releaseId: 'slow');
      await entered.future;
      PublishedCatalogService.clearSession();
      reply.complete();
      await expectLater(pending, throwsA(isA<AuthException>()));
      expect(PublishedCatalogService.forPlan('first'), isNull);
      expect(PublishedCatalogService.forPlan('second'), isNull);
    },
  );
}
