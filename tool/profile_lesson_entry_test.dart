import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/features/lessons/services/published_catalog_service.dart';

const parent = 'parent';

class _RealHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'signed-in home to prepared lesson',
    () => HttpOverrides.runWithHttpOverrides(() async {
      // This benchmark runs under flutter test with in-memory preferences.
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      const plan = {
        'id': 'resolved',
        'child_id': 'a',
        'parent_id': parent,
        'routine_id': 'r',
        'lesson_date': '2027-01-01',
        'session_minutes': 45,
      };
      const child = {'id': 'a', 'parent_id': parent, 'display_name': 'Learner'};
      const settings = {'parent_id': parent, 'repetitions_per_letter': 7};
      const takhti = {'takhti_number': 1, 'title': 'Letters'};
      const checks = [
        {
          'id': 'custom',
          'child_id': 'a',
          'parent_id': parent,
          'label': 'Custom',
        },
      ];
      const snapshot = {
        'plan': plan,
        'child': child,
        'settings': settings,
        'takhti': takhti,
        'checklist_items': bool.fromEnvironment('UNSEEDED')
            ? null
            : checks,
        'session_checklist': null,
      };
      final manifest = jsonEncode({
        'schema_version': 1,
        'items': [
          for (var i = 0; i < 1100; i++)
            {'id': 'item-$i', 'reference_text': 'أَلِف', 'takhti_number': 1},
        ],
      });
      final envelope = {
        'id': 'release',
        'manifest_text': manifest,
        'sha256': sha256.convert(utf8.encode(manifest)).toString(),
        'target_versions': {for (var i = 0; i < 1100; i++) 'item-$i': 'f' * 64},
      };
      var calls = 0;
      final server = await _server((request, body) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final path = request.uri.pathSegments.last;
        final data = switch (path) {
          'family_settings' => settings,
          'profiles' => {'full_name': 'Parent'},
          'children' =>
            request.uri.queryParameters.containsKey('id') ? child : [child],
          'learner_dashboard_summary' => {
            'scheduled_count': 1,
            'completed_count': 0,
            'missed_count': 0,
            'progress': {'assessed_attempts': 0, 'passed_attempts': 0},
          },
          'learner_rewards_summary' => {},
          'lesson_launch_context' => {
            'active': true,
            'routine': true,
            'next_plan_item': {...plan, 'id': 'requested'},
          },
          'start_lesson_session' => {
            'id': 's',
            'child_id': 'a',
            'study_plan_item_id': 'resolved',
            'scheduled_date': '2027-01-01',
            'catalog_release_id': 'release',
            'status': 'in_progress',
            if (const bool.fromEnvironment('SNAPSHOT', defaultValue: true))
              'preparation': snapshot,
          },
          'study_plan_items' => plan,
          'qaida_takhtis' => takhti,
          'lesson_checklist_items' => checks,
          'study_session_checklists' => <Object>[],
          'published_catalog' => envelope,
          _ => throw StateError(path),
        };
        _json(request, data);
      });
      final client = await _client(server);
      try {
        final family = FamilyService(client: client);
        final curriculum = LearnerCurriculumService(client: client);
        final lessons = LessonService(client: client);
        for (final cold in [true, false]) {
          final times = <int>[];
          for (var i = 0; i < 21; i++) {
            if (cold) PublishedCatalogService.clearSession();
            calls = 0;
            final clock = Stopwatch()..start();
            final (_, children) = await (
              family.fetchOrCreateSettings(),
              family.fetchChildren(),
            ).wait;
            final summary = await family.fetchLearningSummaries(children);
            expect(summary['a']!.scheduledCount, 1);
            final launch = await curriculum.launchLesson(children.single.id);
            final ready = await lessons.fetchPreparation(launch!);
            times.add(clock.elapsedMilliseconds);
            expect(ready.launch.studyPlanItemId, 'resolved');
            expect(ready.launch.sessionMinutes, 45);
            expect(ready.maxAttempts, 7);
            expect(ready.checklistItems.single.label, 'Custom');
            expect(ready.lessonItems, isNotEmpty);
            expect(
              PublishedCatalogService.forPlan('resolved')!.items.length,
              1100,
            );
          }
          final warm = times.skip(1).toList()..sort();
          // ignore: avoid_print
          print(
            'coldCatalog=$cold firstMs=${times.first} medianMs=${(warm[9] + warm[10]) / 2} p95Ms=${warm[18]} requests=$calls',
          );
        }
      } finally {
        await client.dispose();
        await server.close(force: true);
        PublishedCatalogService.clearSession();
      }
    }, _RealHttp()),
  );
}

void _json(HttpRequest request, Object? body, {int status = 200}) {
  request.response.statusCode = status;
  request.response.headers.contentType = ContentType.json;
  request.response.write(jsonEncode(body));
}

Future<HttpServer> _server(
  Future<void> Function(HttpRequest, dynamic) handler,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final bytes = await request.fold<List<int>>(
      [],
      (all, next) => all..addAll(next),
    );
    if (request.uri.path.contains('/auth/v1/token')) {
      final payload = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': parent,
                'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
              }),
            ),
          )
          .replaceAll('=', '');
      _json(request, {
        'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'test-refresh',
        'user': {
          'id': parent,
          'aud': 'authenticated',
          'email': 'test@local.test',
          'app_metadata': {},
          'user_metadata': {},
          'created_at': '2026-01-01T00:00:00Z',
        },
      });
    } else {
      final body = bytes.isEmpty || request.uri.path.contains('/storage/')
          ? {}
          : jsonDecode(utf8.decode(bytes));
      await handler(request, body);
    }
    await request.response.close();
  });
  return server;
}

Future<SupabaseClient> _client(HttpServer server) async {
  final client = SupabaseClient(
    'http://127.0.0.1:${server.port}',
    'test-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  await client.auth.signInWithPassword(
    email: 'test@local.test',
    password: 'test-password',
  );
  return client;
}
