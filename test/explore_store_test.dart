import 'dart:async';
import 'dart:convert';
import 'package:ai_qari_project/features/explore/services/explore_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'rapid replacements coalesce, toggles serialize, accepted edits survive dispose',
    () async {
      final store = ExploreStore(parentId: 'parent');
      final writes = [
        store.change('reading', 'quran', {'ayah': 1}),
        store.change('reading', 'quran', {'ayah': 2}),
        store.toggleSaved('quran:1:1', 'Verse'),
        store.toggleSaved('quran:1:1', 'Verse'),
      ];
      store.dispose();
      await Future.wait(writes);
      final restored = ExploreStore(parentId: 'parent');
      addTearDown(restored.dispose);
      await restored.ready;
      expect(restored.value('reading', 'quran')['ayah'], 2);
      expect(restored.saved('quran:1:1'), false);
      expect(restored.pending, hasLength(2));
      expect(restored.pending.map((op) => op['base']), everyElement(0));
      final id = restored.pending.first['id'];
      await restored.change('reading', 'quran', {'ayah': 2});
      expect(restored.pending.first['id'], id);
    },
  );

  test('counter reset and increments retain their order', () async {
    final store = ExploreStore(parentId: 'parent');
    addTearDown(store.dispose);
    await store.change('counter', 'session', {'count': 0});
    await store.change('counter', 'session', {}, delta: 1);
    await store.change('counter', 'session', {'count': 7});
    expect(store.pending, hasLength(3));
    expect(store.value('counter', 'session')['count'], 7);
  });

  test(
    '1000 offline counts survive restart and reconnect in one mutation',
    () async {
      final offline = ExploreStore(parentId: 'parent');
      for (var i = 0; i < 1000; i++) {
        await offline.change('counter', 'session', {'target': 1000}, delta: 1);
      }
      expect(offline.value('counter', 'session')['count'], 1000);
      expect(offline.pending, hasLength(1));
      expect(offline.pending.single['delta'], 1000);
      expect(offline.pending.single['base'], 0);
      final mutation = Map<String, dynamic>.from(offline.pending.single);
      offline.dispose();

      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final restored = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(restored.dispose);
      await _settle(restored);
      expect(cloud.calls, hasLength(1));
      expect(cloud.calls.single['p_mutation_id'], mutation['id']);
      expect(cloud.calls.single['p_delta'], 1000);
      expect(restored.value('counter', 'session')['count'], 1000);
      expect(restored.records['counter:session']!['revision'], 1);
      expect(cloud.rows['counter:session']!['value'], {
        'target': 1000,
        'count': 1000,
      });
      expect(restored.pending, isEmpty);
    },
  );

  test(
    'batches preserve undo clamps, reset boundaries and other counter order',
    () async {
      final offline = ExploreStore(parentId: 'parent');
      await offline.change('counter', 'session', {'target': 33}, delta: 3);
      await offline.change('counter', 'session', {'label': 'Dhikr'}, delta: 2);
      expect(offline.pending.single['value'], {'target': 33, 'label': 'Dhikr'});
      await offline.change('counter', 'session', {}, delta: -3);
      await offline.change('counter', 'session', {}, delta: -4);
      await offline.change('counter', 'session', {}, delta: 1);
      await offline.change('counter', 'session', {}, delta: 1);
      await offline.change('counter', 'session', {'count': 7});
      await offline.change('counter', 'session', {}, delta: -1);
      await offline.change('counter', 'session', {}, delta: -1);
      await offline.change('counter', 'other', {}, delta: 1);
      await offline.change('counter', 'session', {}, delta: -1);
      expect(offline.pending.map((op) => op['delta']), [
        5,
        -7,
        2,
        null,
        -2,
        1,
        -1,
      ]);
      expect(offline.value('counter', 'session')['count'], 4);
      offline.dispose();

      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final restored = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(restored.dispose);
      await _settle(restored);
      expect(restored.value('counter', 'session')['count'], 4);
      expect(cloud.rows['counter:session']!['value'], {'count': 4});
      expect(cloud.rows['counter:other']!['value'], {'count': 1});
      expect(restored.pending, isEmpty);
    },
  );

  test('aggregate caps and parent caches remain independent', () async {
    final parent = ExploreStore(parentId: 'parent');
    final other = ExploreStore(parentId: 'other');
    addTearDown(parent.dispose);
    addTearDown(other.dispose);
    await parent.change(
      'counter',
      'session',
      {},
      delta: ExploreStore.maxCounterDelta,
    );
    await parent.change('counter', 'session', {}, delta: 1);
    await other.change('counter', 'session', {}, delta: 1);
    expect(parent.pending.map((op) => op['delta']), [10000, 1]);
    expect(parent.pending.map((op) => op['base']), [0, 1]);
    expect(other.pending.single['delta'], 1);
    expect(other.value('counter', 'session')['count'], 1);
    expect(
      () => parent.change('counter', 'session', {}, delta: 10001),
      throwsArgumentError,
    );
    expect(
      () => parent.change('counter', 'session', {}, delta: 0),
      throwsArgumentError,
    );
    expect(
      () => parent.change('saved', 'session', {}, delta: 1),
      throwsArgumentError,
    );
    expect(parent.value('counter', 'session')['count'], 10001);
  });

  test(
    'an in-flight batch stays frozen while later counts rebase once',
    () async {
      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final store = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(store.dispose);
      await _settle(store);
      await store.change('counter', 'session', {}, delta: 1000);
      final gate = Completer<void>();
      cloud.replyGate = gate.future;
      final sync = store.sync(refresh: false);
      for (var i = 0; i < 100 && cloud.calls.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(cloud.calls, hasLength(1));
      final first = Map<String, dynamic>.from(store.pending.first);
      await store.change('counter', 'session', {}, delta: 200);
      await store.change('counter', 'session', {}, delta: 300);
      expect(store.pending, hasLength(2));
      expect(store.pending.first, first);
      expect(store.pending.last['delta'], 500);
      gate.complete();
      await sync;
      expect(cloud.calls.map((op) => op['p_delta']), [1000, 500]);
      expect(cloud.calls.map((op) => op['p_base_revision']), [0, 1]);
      expect(store.value('counter', 'session')['count'], 1500);
      expect(store.records['counter:session']!['revision'], 2);
      expect(store.pending, isEmpty);
    },
  );

  test('ambiguous batch retries keep UUID and payload after restart', () async {
    final cloud = await _Cloud.create();
    addTearDown(cloud.client.dispose);
    final store = ExploreStore(parentId: 'parent', client: cloud.client);
    await _settle(store);
    await store.change('counter', 'session', {'target': 1000}, delta: 1000);
    cloud.failAfterApply = true;
    await store.sync(refresh: false);
    final first = Map<String, dynamic>.from(cloud.calls.single);
    expect(store.pending.single['sent'], true);
    store.dispose();

    final offline = ExploreStore(parentId: 'parent');
    await offline.change('counter', 'session', {'target': 1000}, delta: 1);
    expect(offline.pending, hasLength(2));
    expect(offline.pending.first['delta'], 1000);
    offline.dispose();
    final restored = ExploreStore(parentId: 'parent', client: cloud.client);
    addTearDown(restored.dispose);
    await _settle(restored);
    expect(cloud.calls[1], first);
    expect(cloud.calls.map((op) => op['p_delta']), [1000, 1000, 1]);
    expect(restored.value('counter', 'session')['count'], 1001);
    expect(cloud.rows['counter:session']!['value'], {
      'target': 1000,
      'count': 1001,
    });
    expect(restored.pending, isEmpty);
  });

  test(
    'restored unsent batches can grow but legacy send state stays frozen',
    () async {
      final first = ExploreStore(parentId: 'parent');
      await first.change('counter', 'session', {}, delta: 2);
      first.dispose();
      final unsent = ExploreStore(parentId: 'parent');
      await unsent.change('counter', 'session', {}, delta: 1);
      expect(unsent.pending, hasLength(1));
      expect(unsent.pending.single['delta'], 3);
      unsent.dispose();

      final preferences = await SharedPreferences.getInstance();
      final old =
          jsonDecode(preferences.getString('explore/v1/parent')!) as Map;
      (old['pending'] as List).single.remove('sent');
      await preferences.setString('explore/v1/parent', jsonEncode(old));
      final legacy = ExploreStore(parentId: 'parent');
      addTearDown(legacy.dispose);
      await legacy.change('counter', 'session', {}, delta: 1);
      expect(legacy.pending, hasLength(2));
      expect(legacy.pending.first['sent'], true);
      expect(legacy.pending.map((op) => op['delta']), [3, 1]);
    },
  );

  test(
    'debounce saves latest replacement once without another full-state fetch',
    () async {
      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final store = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(store.dispose);
      await _settle(store);
      expect(cloud.reads, 1);
      await store.change('reading', 'quran', {'ayah': 1});
      await store.change('reading', 'quran', {'ayah': 2});
      expect(cloud.calls, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      await _settle(store);
      expect(cloud.calls, hasLength(1));
      expect(cloud.calls.single['p_value'], {'ayah': 2});
      expect(cloud.reads, 1);
      expect(store.pending, isEmpty);
    },
  );

  test(
    'ambiguous counter retry preserves UUID and never double-counts',
    () async {
      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final store = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(store.dispose);
      await _settle(store);
      await store.change('counter', 'session', {}, delta: 1);
      cloud.failAfterApply = true;
      await store.sync(refresh: false);
      expect(store.pending, hasLength(1));
      final original = store.pending.single['id'];
      await store.change('counter', 'session', {}, delta: 1);
      await store.sync(refresh: false);
      expect(
        cloud.calls.take(2).map((op) => op['p_mutation_id']),
        everyElement(original),
      );
      expect(store.value('counter', 'session')['count'], 2);
      expect(cloud.rows['counter:session']!['value'], {'count': 2});
      expect(store.pending, isEmpty);
    },
  );

  test(
    'attempted replacement remains immutable when a later edit is queued',
    () async {
      final cloud = await _Cloud.create();
      addTearDown(cloud.client.dispose);
      final store = ExploreStore(parentId: 'parent', client: cloud.client);
      addTearDown(store.dispose);
      await _settle(store);
      await store.change('reading', 'quran', {'ayah': 1});
      cloud.failAfterApply = true;
      await store.sync(refresh: false);
      await store.change('reading', 'quran', {'ayah': 2});
      expect(store.pending, hasLength(2));
      await store.sync(refresh: false);
      expect(cloud.calls[0], cloud.calls[1]);
      expect(store.value('reading', 'quran')['ayah'], 2);
      expect(store.pending, isEmpty);
    },
  );

  test('invalid payloads never enter records or pending operations', () async {
    final store = ExploreStore(parentId: 'parent');
    addTearDown(store.dispose);
    await store.ready;
    expect(
      () => store.change('reading', 'quran', {'bad': Object()}),
      throwsA(isA<JsonUnsupportedObjectError>()),
    );
    expect(store.pending, isEmpty);
    expect(store.records, isEmpty);
  });

  testWidgets('idle minute timer performs no reads or writes', (tester) async {
    final cloud = (await tester.runAsync(_Cloud.create))!;
    final store = ExploreStore(parentId: 'parent', client: cloud.client);
    await store.ready;
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(store.syncing, false);
    expect(cloud.reads, 1);
    await tester.pump(const Duration(minutes: 2));
    expect(cloud.reads, 1);
    expect(cloud.calls, isEmpty);
    store.dispose();
    await tester.runAsync(cloud.client.dispose);
  });

  test('conflicts can keep latest local value or use cloud value', () async {
    final cloud = await _Cloud.create();
    addTearDown(cloud.client.dispose);
    final store = ExploreStore(parentId: 'parent', client: cloud.client);
    addTearDown(store.dispose);
    await _settle(store);
    cloud.rows['reading:quran'] = {
      'kind': 'reading',
      'entry_key': 'quran',
      'value': {'ayah': 10},
      'revision': 2,
    };
    await store.change('reading', 'quran', {'ayah': 2});
    await store.sync(refresh: false);
    expect(store.conflict, isNotNull);
    await store.resolveConflict(keepLocal: true);
    await _settle(store);
    expect(store.value('reading', 'quran')['ayah'], 2);
    expect(store.pending, isEmpty);
    cloud.rows['reading:quran'] = {
      ...cloud.rows['reading:quran']!,
      'value': {'ayah': 20},
      'revision': 4,
    };
    await store.change('reading', 'quran', {'ayah': 3});
    await store.sync(refresh: false);
    expect(store.conflict, isNotNull);
    await store.resolveConflict(keepLocal: false);
    await _settle(store);
    expect(store.value('reading', 'quran')['ayah'], 20);
    expect(store.pending, isEmpty);
  });
}

Future<void> _settle(ExploreStore store) async {
  await store.ready;
  for (var i = 0; i < 100 && store.syncing; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(store.syncing, false);
}

class _Cloud {
  late SupabaseClient client;
  int reads = 0;
  bool failAfterApply = false;
  Future<void>? replyGate;
  final calls = <Map<String, dynamic>>[];
  final rows = <String, Map<String, dynamic>>{};
  final receipts = <String, Map<String, dynamic>>{};

  static Future<_Cloud> create() async {
    final fixture = _Cloud();
    fixture.client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(fixture._request),
    );
    await fixture.client.auth.signInWithPassword(
      email: 'parent@example.test',
      password: 'test',
    );
    return fixture;
  }

  Future<http.Response> _request(http.Request request) async {
    Object response;
    if (request.url.path == '/auth/v1/token') {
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
      response = {
        'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'test-refresh',
        'user': {
          'id': 'parent',
          'aud': 'authenticated',
          'email': 'parent@example.test',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': {},
          'user_metadata': {},
        },
      };
    } else if (request.url.path.endsWith('/explore_state')) {
      reads++;
      response = rows.values.toList();
    } else {
      expect(request.url.path, '/rest/v1/rpc/explore_apply_change');
      final op = jsonDecode(request.body) as Map<String, dynamic>;
      calls.add(op);
      final id = op['p_mutation_id'] as String;
      final key = '${op['p_kind']}:${op['p_key']}';
      if (!receipts.containsKey(id)) {
        final old = rows[key];
        final delta = op['p_delta'] as int?;
        if (delta == null && op['p_base_revision'] != (old?['revision'] ?? 0)) {
          return http.Response(
            jsonEncode({'conflict': true, 'row': old}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        final value = Map<String, dynamic>.from(op['p_value'] as Map);
        if (delta != null) {
          value['count'] =
              (((old?['value'] as Map?)?['count'] as int? ?? 0) + delta).clamp(
                0,
                2147483647,
              );
        }
        final row = <String, dynamic>{
          'kind': op['p_kind'],
          'entry_key': op['p_key'],
          'value': value,
          'revision': (old?['revision'] as int? ?? 0) + 1,
          'updated_at': '2026-10-22T00:00:00Z',
        };
        rows[key] = row;
        receipts[id] = {'conflict': false, 'row': row};
      }
      if (failAfterApply) {
        failAfterApply = false;
        throw http.ClientException('Connection lost after commit');
      }
      if (replyGate != null) await replyGate;
      response = receipts[id]!;
    }
    return http.Response(
      jsonEncode(response),
      200,
      request: request,
      headers: {'content-type': 'application/json'},
    );
  }
}
