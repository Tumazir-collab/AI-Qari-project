import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _RealHttp extends HttpOverrides {}

class _Family extends FamilyService {
  _Family(SupabaseClient client) : super(client: client);
  @override
  String get currentParentId => 'parent';
}

void main() {
  test(
    'reward calendar starts both independent reads together',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final paths = <String>[];
      final bothStarted = Completer<void>();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        paths.add(request.uri.path);
        if (paths.length == 2) bothStarted.complete();
        await bothStarted.future.timeout(const Duration(seconds: 2));
        request.response.headers.contentType = ContentType.json;
        request.response.write('[]');
        await request.response.close();
      });
      final client = SupabaseClient(
        'http://127.0.0.1:${server.port}',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      try {
        final week = await _Family(client).fetchRewardWeek('child');
        expect(week, hasLength(7));
        expect(
          paths,
          unorderedEquals([
            '/rest/v1/learner_reward_events',
            '/rest/v1/learner_reward_routines',
          ]),
        );
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );
  for (final scenario in ['existing', 'new', 'concurrent creation']) {
    test(
      'family settings: $scenario preserves saved preferences',
      () => HttpOverrides.runWithHttpOverrides(() async {
        final custom = <String, dynamic>{
          'parent_id': 'parent',
          'study_days_per_week': 7,
          'session_minutes': 45,
          'repetitions_per_letter': 3,
        };
        Map<String, dynamic>? stored = scenario == 'existing' ? custom : null;
        var reads = 0;
        var writes = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((request) async {
          request.response.headers.contentType = ContentType.json;
          if (request.uri.path.endsWith('/app_defaults')) {
            request.response.write(jsonEncode({'study_days_per_week':5,'session_minutes':30,'repetitions_per_letter':5}));
          } else if (request.method == 'GET') {
            reads++;
            final wantsSingle =
                request.headers.value('accept')?.contains('vnd.pgrst.object') ==
                true;
            request.response.write(
              jsonEncode(wantsSingle ? stored : [if (stored != null) stored]),
            );
            // Simulate a concurrent insert from another device.
            if (scenario == 'concurrent creation' && reads == 1) {
              stored = custom;
            }
          } else {
            writes++;
            final incoming =
                jsonDecode(await utf8.decoder.bind(request).join())
                    as Map<String, dynamic>;
            if (stored != null) {
              if (request.headers
                      .value('prefer')
                      ?.contains('resolution=ignore-duplicates') ==
                  true) {
                request.response.write('[]');
              } else {
                request.response.statusCode = 409;
                request.response.write(
                  jsonEncode({'code': '23505', 'message': 'duplicate parent'}),
                );
              }
            } else {
              stored = incoming;
              final wantsSingle =
                  request.headers
                      .value('accept')
                      ?.contains('vnd.pgrst.object') ==
                  true;
              request.response.write(
                jsonEncode(wantsSingle ? stored : [stored]),
              );
            }
          }
          await request.response.close();
        });
        final client = SupabaseClient(
          'http://127.0.0.1:${server.port}',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        try {
          final settings = await _Family(client).fetchOrCreateSettings();
          expect(settings.studyDaysPerWeek, scenario == 'new' ? 5 : 7);
          expect(settings.sessionMinutes, scenario == 'new' ? 30 : 45);
          expect(writes, scenario == 'existing' ? 0 : 1);
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
}
