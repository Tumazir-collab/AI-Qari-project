import 'dart:convert';
import 'package:ai_qari_project/features/lessons/services/lesson_assessment_detail_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Reports extends LessonAssessmentDetailService {
  _Reports(SupabaseClient client) : super(client: client);
  @override
  String get currentParentId => 'parent';
}

void main() {
  for (final entry in [
    'latest',
    'result ID',
    'attempt ID without model result',
  ]) {
    test(
      '$entry fetches just the lookup ID and the effective report',
      () async {
        final latest = entry == 'latest';
        final requests = <String>[];
        final client = SupabaseClient(
          'https://report.invalid',
          'test',
          httpClient: MockClient((request) async {
            final resource = request.url.pathSegments.last;
            requests.add(resource);
            final query = request.url.queryParameters;
            final Object body;
            if (resource == 'assessment_effective_result') {
              expect(jsonDecode(request.body), {'p_attempt_id': 'attempt'});
              body = {
                'id': 'outcome',
                'attempt_id': 'attempt',
                'parent_id': 'parent',
                'child_id': 'child',
                'effective_verdict': 'correct',
                'effective_source': 'admin_review',
              };
            } else {
              expect(query['parent_id'], 'eq.parent');
              if (latest) {
                expect(query['select'], 'id');
                expect(query['child_id'], 'eq.child');
                expect(query['effective_verdict'], 'neq.unavailable');
                expect(query['order'], contains('created_at.desc'));
                expect(query['order'], contains('id.desc'));
                expect(query['limit'], '1');
                body = [
                  {'id': 'attempt'},
                ];
              } else {
                expect(query['select'], 'attempt_id');
                body = [
                  if (entry == 'result ID') {'attempt_id': 'attempt'},
                ];
              }
            }
            return http.Response(
              jsonEncode(body),
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(client.dispose);
        final reports = _Reports(client);
        final detail = latest
            ? await reports.fetchLatestForChild('child')
            : await reports.fetchByResultId(
                entry == 'result ID' ? 'outcome' : 'attempt',
              );
        expect(detail.result.primaryScoreLabel, 'Reviewed and accepted');
        expect(requests, [
          latest ? 'learner_attempt_history' : 'pronunciation_results',
          'assessment_effective_result',
        ]);
      },
    );
  }
}
