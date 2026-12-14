import 'dart:convert';
import 'dart:io';

import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  for (final empty in [false, true]) {
    test(
      'checklist uses one atomic server operation and preserves ${empty ? 'inactive' : 'saved'} choices',
      () => HttpOverrides.runWithHttpOverrides(() async {
        var requests = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((request) async {
          requests++;
          expect(request.uri.path, '/rest/v1/rpc/lesson_checklist_items');
          expect(request.method, 'POST');
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'p_child_id': 'child',
          });
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode([
              if (!empty)
                {
                  'id': 'saved-choice',
                  'parent_id': 'parent',
                  'child_id': 'child',
                  'label': 'Parent custom choice',
                  'sort_order': 9,
                  'is_active': true,
                },
            ]),
          );
          await request.response.close();
        });
        final client = SupabaseClient(
          'http://127.0.0.1:${server.port}',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        try {
          final items = await LessonService(
            client: client,
          ).fetchOrSeedChecklistItems('child');
          expect(requests, 1);
          expect(
            items.map((item) => item.id),
            empty ? isEmpty : ['saved-choice'],
          );
          if (!empty) expect(items.single.label, 'Parent custom choice');
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
}
