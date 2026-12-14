import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/family/screens/learning_history_screen.dart';
import 'package:ai_qari_project/features/family/services/learning_history_service.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_assessment_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';

const parent = '11000000-0000-0000-0000-000000000001';
const child = '22000000-0000-0000-0000-000000000001';
const plan = '33000000-0000-0000-0000-000000000001';
const attempt = '44000000-0000-0000-0000-000000000001';
const routine = StudyRoutine(
  id: 'routine',
  childId: child,
  parentId: parent,
  studyDays: [1, 2, 3, 4, 5, 6, 7],
  sessionTime: '17:00',
  sessionMinutes: 30,
  reminderMinutesBefore: 60,
  isActive: true,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final purpose in ['lesson', 'revision']) {
    test(
      'pass count uses saved judged attempts in the $purpose context',
      () => HttpOverrides.runWithHttpOverrides(() async {
        final date = DateTime.utc(2026, 10, 15, 10);
        final server = await _server((request, body) async {
          expect(request.uri.path, '/rest/v1/rpc/assessment_judged_attempt_count');
          expect(body, {'p_attempt_id': attempt});
          _json(request, 3);
        });
        final client = await _client(server);
        try {
          final result = PronunciationResult.fromJson({
            'id': 'result',
            'attempt_id': attempt,
            'parent_id': parent,
            'child_id': child,
            'provider': 'modal_ensemble',
            'passed': true,
            'created_at': date.toIso8601String(),
          });
          final count = await LessonAssessmentService(client: client)
              .attemptsToPass(
                result: result,
                studyPlanItemId: plan,
                practiceItemId: 'takhti-1-alif-0',
                expectedReference: 'ءَلِف',
                purpose: purpose,
              );
          expect(count, 3);
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
  test(
    'refreshing one learner preserves sibling state and selection',
    () async {
      final client = SupabaseClient(
        'http://localhost',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final service = _SummaryFixture(client);
      final container = ProviderContainer(
        overrides: [familyServiceProvider.overrideWithValue(service)],
      );
      final subscription = container.listen(
        familyDashboardProvider,
        (_, __) {},
      );
      try {
        final initial = await container.read(familyDashboardProvider.future);
        final sibling = initial.learningSummaries['second'];
        final vm = container.read(familyDashboardProvider.notifier);
        vm.selectChild('second');
        await vm.refreshLearnerSummary('first');
        final updated = container.read(familyDashboardProvider).requireValue;
        expect(service.requests, [
          ['first', 'second'],
          ['first'],
        ]);
        expect(identical(updated.learningSummaries['second'], sibling), isTrue);
        expect(
          identical(
            updated.learningSummaries['first'],
            initial.learningSummaries['first'],
          ),
          isFalse,
        );
        expect(updated.selectedChildId, 'second');
      } finally {
        subscription.close();
        container.dispose();
        await client.dispose();
      }
    },
  );

  test(
    'two learners summaries and rewards begin together instead of serially',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final started = <String>[];
      final allStarted = Completer<void>();
      final server = await _server((request, body) async {
        final path = request.uri.path;
        started.add('$path/${body['p_child_id']}');
        if (started.length == 4) allStarted.complete();
        await allStarted.future.timeout(const Duration(seconds: 2));
        if (path.endsWith('/learner_rewards_summary')) {
          _json(request, {});
        } else {
          _json(request, {
            'progress': {
              'assessed_attempts': 3,
              'passed_attempts': 1,
              'retry_attempts': 1,
              'uncertain_attempts': 1,
            },
            'scheduled_count': 1,
            'completed_count': 0,
            'missed_count': 0,
          });
        }
      });
      final client = await _client(server);
      try {
        final children = await _FamilyFixture(client).fetchChildren();
        final summaries = await FamilyService(
          client: client,
        ).fetchLearningSummaries(children);
        expect(started.length, 4);
        expect(summaries.keys, containsAll(['first', 'second']));
        expect(summaries['first']!.pronunciation.retryCount, 1);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );
  test(
    'parent checklist and Takhti load together after resolving the learner',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final started = <String>{};
      final both = Completer<void>();
      final server = await _server((request, body) async {
        final path = request.uri.pathSegments.last;
        if (path == 'children') {
          expect(started, isEmpty);
          _json(request, {
            'id': child,
            'parent_id': parent,
            'display_name': 'Learner',
            'current_takhti': 3,
          });
          return;
        }
        started.add(path);
        if (started.length == 2) both.complete();
        await both.future.timeout(const Duration(seconds: 2));
        if (path == 'qaida_takhtis') {
          expect(request.uri.queryParameters['takhti_number'], 'eq.3');
          _json(request, [
            {'takhti_number': 3, 'title': 'Selected'},
          ]);
        } else {
          expect(path, 'lesson_checklist_items');
          expect(body['p_child_id'], child);
          _json(request, []);
        }
      });
      final client = await _client(server);
      try {
        final launch = LessonLaunch(
          childId: child,
          studyPlanItemId: plan,
          takhtiNumber: 1,
          lessonDate: DateTime(2026, 10, 15),
          status: StudyPlanItemStatus.scheduled,
        );
        final settings = await LessonService(
          client: client,
        ).fetchPreparationSettings(launch);
        expect(settings.takhti.title, 'Selected');
        expect(settings.checklistItems, isEmpty);
        expect(settings.lessonSession, isNull);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );
  for (final stale in [false, true]) {
    test(
      'revision context ${stale ? 'rejects stale links' : 'uses original session instead of current lesson'}',
      () => HttpOverrides.runWithHttpOverrides(() async {
        final paths = <String>[];
        final readsStarted = Completer<void>();
        final item = catalogPracticeItems(1).first;
        final server = await _server((request, body) async {
          final path = request.uri.path;
          paths.add(path);
          const parallelReads = {'children', 'family_settings', 'lesson_sessions'};
          if (parallelReads.contains(request.uri.pathSegments.last)) {
            if (paths.length == 4) readsStarted.complete();
            await readsStarted.future.timeout(const Duration(seconds: 2));
          }
          if (path.endsWith('/learner_review_items')) {
            _json(
              request,
              stale
                  ? []
                  : [
                      {
                        'parent_id': parent,
                        'child_id': child,
                        'item_id': item.id,
                        'lesson_item_id': item.lessonId,
                        'takhti_number': 1,
                        'item_order': 0,
                        'display_text': item.arabicText,
                        'reference_text': item.spokenReference,
                        'study_plan_item_id': plan,
                        'session_id': 'original-session',
                        'routine_id': 'routine',
                        'lesson_date': '2026-08-01',
                        'session_time': '17:00:00',
                        'session_minutes': 30,
                        'reminder_minutes_before': 60,
                        'status': 'completed',
                      },
                    ],
            );
          } else if (path.endsWith('/lesson_sessions')) {
            _json(request, {'catalog_release_id': 'catalog-1'});
          } else if (path.endsWith('/published_catalog')) {
            final text = jsonEncode({'schema_version': 1, 'items': [{'id':item.id,'reference_text':item.spokenReference,'takhti_number':1}]});
            _json(request, {'id':'catalog-1','manifest_text':text,'sha256':sha256.convert(utf8.encode(text)).toString(),'target_versions':{item.id:'target-1'}});
          } else if (path.endsWith('/children')) {
            _json(request, {
              'id': child,
              'parent_id': parent,
              'display_name': 'Learner',
              'current_takhti': 3,
              'learning_pace': 'standard',
              'mastery_threshold': 80,
              'is_active': true,
            });
          } else if (path.endsWith('/family_settings')) {
            _json(request, [
              {
                'parent_id': parent,
                'repetitions_per_letter': 5,
                'study_days_per_week': 5,
                'session_minutes': 30,
              },
            ]);
          } else {
            throw StateError('Unexpected request $path');
          }
        });
        final client = await _client(server);
        try {
          final future = LearnerCurriculumService(
            client: client,
          ).revisionLaunch(child, item.id);
          if (stale) {
            await expectLater(future, throwsStateError);
            expect(paths.length, 1);
          } else {
            final launch = await future;
            expect(launch.lessonLaunch.studyPlanItemId, plan);
            expect(launch.lessonLaunch.takhtiNumber, 1);
            expect(launch.purpose, PracticePurpose.revision);
            expect(launch.selectedItem.id, item.id);
            expect(launch.maxAttempts, 5);
          }
          expect(
            paths.any((p) => p.contains('/rpc/start_lesson_session')),
            isFalse,
          );
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
  for (final scenario in ['no_routine', 'expired', 'active', 'older_backend']) {
    test(
      'explicit lesson launch handles $scenario without browsing side effects',
      () => HttpOverrides.runWithHttpOverrides(() async {
        var refreshes = 0;
        final server = await _server((request, body) async {
          final path = request.uri.path;
          if (scenario == 'older_backend' && path.endsWith('/lesson_launch_context')) {
            _json(request, {'code': 'PGRST202', 'message': 'Function missing'}, status: 404);
          } else if (scenario == 'older_backend' && path.endsWith('/children')) {
            _json(request, {'id': child, 'parent_id': parent, 'display_name': 'Learner'});
          } else if (scenario == 'older_backend' && path.endsWith('/lesson_sessions')) {
            _json(request, [{'study_plan_item_id': plan}]);
          } else if (path.endsWith('/lesson_launch_context') ||
              (scenario == 'older_backend' && path.endsWith('/learner_dashboard_summary'))) {
            expect(body['p_child_id'], child);
            final date = refreshes > 0 ? DateTime.now() : DateTime(2020, 1, 1);
            _json(request, {
              'active': scenario == 'active',
              'routine': scenario != 'no_routine',
              'next_plan_item': {
                'id': plan,
                'routine_id': 'routine',
                'parent_id': parent,
                'child_id': child,
                'takhti_number': 1,
                'lesson_date': date.toIso8601String(),
                'status': 'scheduled',
              },
            });
          } else if (path.endsWith('/refresh_study_forecast')) {
            refreshes++;
            _json(request, null);
          } else {
            throw StateError('Unexpected request $path');
          }
        });
        final client = await _client(server);
        try {
          final launch = await LearnerCurriculumService(
            client: client,
          ).launchLesson(child);
          if (scenario == 'no_routine') {
            expect(launch, isNull);
            expect(refreshes, 0);
          }
          if (scenario == 'expired') {
            expect(launch?.studyPlanItemId, plan);
            expect(refreshes, 1);
          }
          if (scenario == 'active' || scenario == 'older_backend') {
            expect(launch?.lessonDate, DateTime(2020, 1, 1));
            expect(refreshes, 0);
          }
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
  test(
    'revision query keeps deterministic order, parent scope and bounded pages',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final offsets = <int>[];
      final server = await _server((request, body) async {
        final q = request.uri.queryParameters;
        expect(request.uri.path, endsWith('/learner_review_items'));
        expect(q['parent_id'], 'eq.$parent');
        expect(q['child_id'], 'eq.$child');
        expect(q['takhti_number'], 'eq.3');
        expect(
          q['order']?.replaceAll('.nullslast', ''),
          'takhti_number.asc,item_order.asc,item_id.asc',
        );
        final offset = int.parse(q['offset'] ?? '0');
        final limit = int.parse(q['limit'] ?? '25');
        offsets.add(offset);
        _json(request, [
          for (var i = offset; i < offset + limit && i < 53; i++)
            {'item_id': 'item-$i'},
        ]);
      });
      final client = await _client(server);
      try {
        final service = LearnerCurriculumService(client: client);
        final ids = <String>{};
        while (true) {
          final rows = await service.revisionItems(
            child,
            takhti: 3,
            offset: ids.length,
          );
          ids.addAll(rows.take(24).map((r) => r['item_id'] as String));
          if (rows.length <= 24) break;
        }
        expect(ids.length, 53);
        expect(offsets, [0, 24, 48]);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );
  setUpAll(() async {
    final latin = FontLoader('Roboto')
      ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'));
    final arabic = FontLoader('NotoNaskhArabic')
      ..addFont(rootBundle.load('fonts/NotoNaskhArabic-Regular.ttf'));
    await latin.load();
    await arabic.load();
  });
  test('generated SQL catalog matches every unchanged Dart practice item', () {
    final vowels = File('supabase/migrations/20261016151038_separate_takhti_seven_vowels.sql').readAsStringSync();

    final sql = File(
      'supabase/migrations/20260905075154_seed_practice_catalog.sql',
    ).readAsStringSync();
    final ids = <String>{};
    final referenceFix = File(
      'supabase/migrations/20260905194844_correct_qaida_reading_references.sql',
    ).readAsStringSync();
    final curriculumFix = File(
      'supabase/migrations/20260919090000_limit_curriculum_to_takhti_10.sql',
    ).readAsStringSync();
    for (var t = 1; t <= 10; t++) {
      for (final item in catalogPracticeItems(t)) {
        expect(ids.add(item.id), isTrue);
        String q(String s) => "'${s.replaceAll("'", "''")}'";
        final correction =
            '(${q(item.id)}, ${q(item.arabicText)}, ${q(item.spokenReference)})';
        if (t == 7) {
          expect(vowels, contains('${q(item.id)}, ${q(item.lessonId)}, ${item.orderIndex}, ${q(item.arabicText)}, ${q(item.spokenReference)})'));
          continue;
        }
        if (curriculumFix.contains(correction)) {
          continue;
        }
        expect(
          t <= 3 ? referenceFix : sql,
          contains(
            t <= 3
                ? '(${q(item.id)}, ${q(item.arabicText)}, ${q(item.spokenReference)})'
                : '(${q(item.id)}, ${q(item.lessonId)}, $t, ${item.orderIndex}, ${q(item.arabicText)}, ${q(item.spokenReference)})',
          ),
        );
      }
    }
    expect(
      sql.split('\n').where((s) => s.startsWith("('")),
      hasLength(greaterThanOrEqualTo(ids.length)),
    );
  });
  test('a recovered result consumes the visit allowance once', () {
    final visit = PracticeVisitAttempts(maxAttempts: 3);
    visit.recordAssessment(passed: false, resultId: 'same');
    visit.recordAssessment(passed: false, resultId: 'same');
    expect(visit.assessedAttempts, 1);
    visit.recordAssessment(passed: true, resultId: 'pass');
    visit.recordAssessment(passed: true, resultId: 'pass');
    expect(visit.assessedAttempts, 2);
    expect(visit.canAssess, isFalse);
  });

  test(
    'selected learner survives dashboard refresh and invalidation',
    () async {
      final client = SupabaseClient(
        'http://localhost',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final container = ProviderContainer(
        overrides: [
          familyServiceProvider.overrideWithValue(_FamilyFixture(client)),
        ],
      );
      final subscription = container.listen(
        familyDashboardProvider,
        (_, __) {},
      );
      try {
        await container.read(familyDashboardProvider.future);
        container.read(familyDashboardProvider.notifier).selectChild('second');
        await container.read(familyDashboardProvider.notifier).refresh();
        expect(
          container.read(familyDashboardProvider).requireValue.selectedChildId,
          'second',
        );
        container.invalidate(familyDashboardProvider);
        expect(
          (await container.read(
            familyDashboardProvider.future,
          )).selectedChildId,
          'second',
        );
      } finally {
        subscription.close();
        container.dispose();
        await client.dispose();
      }
    },
  );

  for (final status in ['pending', 'uploaded', 'submitted', 'failed']) {
    test(
      'page-entry restoration does not retry $status recordings',
      () => HttpOverrides.runWithHttpOverrides(() async {
        final requests = <String>[];
        final server = await _server((request, body) async {
          requests.add('${request.method} ${request.uri.path}');
          if (request.uri.path.endsWith('/assessment_effective_result')) { _json(request, {'effective_verdict':'unavailable'}); return; }
          _json(request, [
            {
              'id': attempt,
              'status': status,
              'error_message': 'Assessment interrupted. Retry this recording.',
            },
          ]);
        });
        final client = await _client(server);
        try {
          final result = await LessonAssessmentService(client: client)
              .recoverLatest(
                childId: child,
                studyPlanItemId: plan,
                practiceItemId: 'takhti-1-alif-0',
                retryIncomplete: false,
              );
          expect(result, isNull);
          expect(requests, ['GET /rest/v1/recitation_attempts','POST /rest/v1/rpc/assessment_effective_result']);
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }
  test(
    'page entry reads a saved completed result without invoking assessment',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final requests = <String>[];
      final server = await _server((request, body) async {
        requests.add('${request.method} ${request.uri.path}');
        if (request.uri.path.endsWith('/assessment_effective_result')) {
          _json(request, {
            'effective_verdict':'correct',
              'id': 'saved-result',
              'attempt_id': attempt,
              'parent_id': parent,
              'child_id': child,
              'provider': 'modal_ensemble',
              'pronunciation_score': 90,
              'passed': true,
          });
        } else {
          _json(request, [
            {'id': attempt, 'status': 'assessed', 'error_message': null},
          ]);
        }
      });
      final client = await _client(server);
      try {
        final result = await LessonAssessmentService(client: client)
            .recoverLatest(
              childId: child,
              studyPlanItemId: plan,
              practiceItemId: 'takhti-1-alif-0',
              retryIncomplete: false,
            );
        expect(result?.id, 'saved-result');
        expect(requests, [
          'GET /rest/v1/recitation_attempts',
          'POST /rest/v1/rpc/assessment_effective_result',
        ]);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );

  test('fresh reward survives effective-result refresh but is absent on recovery',
    () => HttpOverrides.runWithHttpOverrides(() async {
      var assessed = false;
      final result = {'id':'reward-result','attempt_id':attempt,'parent_id':parent,'child_id':child,
        'provider':'modal_ensemble','passed':true,'effective_verdict':'correct'};
      final server = await _server((request, _) async {
        if (request.uri.path.endsWith('/recitation_attempts')) {
          _json(request,[{'id':attempt,'status':assessed?'assessed':'uploaded'}]);
        } else if (request.uri.path.endsWith('/assess-recitation')) {
          assessed = true;
          _json(request,{'result':{...result,'new_reward':{'id':'effort-1','stars':1,'kind':'daily_effort'}}});
        } else if (request.uri.path.endsWith('/assessment_effective_result')) {
          _json(request,assessed?result:{'effective_verdict':'unavailable'});
        }
      });
      final client = await _client(server);
      try {
        final service = LessonAssessmentService(client:client);
        Future<PronunciationResult?> recover() => service.recoverLatest(childId:child,
          studyPlanItemId:plan,practiceItemId:'takhti-1-alif-0');
        expect((await recover())?.newReward?.id,'effort-1');
        expect((await recover())?.newReward,isNull);
      } finally { await client.dispose(); await server.close(force:true); }
    }, _RealHttp()),
  );

  test(
    'processing and unusable speech remain recoverable errors rather than scores',
    () => HttpOverrides.runWithHttpOverrides(() async {
      var calls = 0;
      final server = await _server((request, body) async {
        if (request.uri.path.endsWith('/recitation_attempts')) {
          _json(request, [
            {'id': attempt, 'status': 'uploaded', 'error_message': null},
          ]);
        } else if (request.uri.path.endsWith('/assess-recitation')) {
          calls++;
          _json(
            request,
            calls == 1
                ? {'in_progress': true}
                : {'code': 'unusable_speech', 'error': 'Record again'},
            status: calls == 1 ? 202 : 422,
          );
        }
      });
      final client = await _client(server);
      try {
        final service = LessonAssessmentService(client: client);
        Future<dynamic> recover() => service.recoverLatest(
          childId: child,
          studyPlanItemId: plan,
          practiceItemId: 'takhti-1-alif-0',
        );
        await expectLater(
          recover(),
          throwsA(
            isA<AssessmentSubmissionException>().having(
              (e) => e.code,
              'code',
              'in_progress',
            ),
          ),
        );
        await expectLater(
          recover(),
          throwsA(
            isA<AssessmentSubmissionException>().having(
              (e) => e.code,
              'code',
              'unusable_speech',
            ),
          ),
        );
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );

  test(
    'recovery excludes assessments for an obsolete reading reference',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final server = await _server((request, body) async {
        expect(request.uri.path, endsWith('/recitation_attempts'));
        expect(
          request.uri.queryParameters['expected_text'],
          'eq.أَلِف لَام مِيم',
        );
        _json(request, []);
      });
      final client = await _client(server);
      try {
        expect(
          await LessonAssessmentService(client: client).recoverLatest(
            childId: child,
            studyPlanItemId: plan,
            practiceItemId: 'takhti_3/takhti3_page_1/r01_c01-0',
            expectedReference: 'أَلِف لَام مِيم',
          ),
          isNull,
        );
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );

  for (final responseMode in ['lost response', 'already processing', 'missing result', 'lookup interrupted']) {
    test('foreground recovers a delayed result after $responseMode without resubmitting',
      () => HttpOverrides.runWithHttpOverrides(() async {
        var resultReads = 0;
        var assessCalls = 0;
        var uploads = 0;
        var prepared = 0;
        final server = await _server((request, body) async {
          final path = request.uri.path;
          if (path.endsWith('/prepare_recitation')) {
            prepared++;
            expect(body['p_attempt_id'], attempt);
            _json(request, {'id': attempt, 'parent_id': parent, 'child_id': child,
              'study_plan_item_id': plan, 'lesson_item_id': 'takhti-1-alif',
              'storage_path': '$parent/$attempt.wav', 'status': 'pending'});
          } else if (path.contains('/storage/v1/object/')) {
            uploads++;
            _json(request, {'Key': '$parent/$attempt.wav'});
          } else if (path.endsWith('/mark_recitation_uploaded')) {
            _json(request, null);
          } else if (path.endsWith('/assess-recitation')) {
            assessCalls++;
            expect(body['attempt_id'], attempt);
            _json(request, responseMode == 'already processing'
              ? {'in_progress': true} : {'error': 'Response unavailable'},
              status: responseMode == 'lost response' ? 504
                : responseMode == 'already processing' ? 202 : 200);
          } else if (path.endsWith('/assessment_effective_result')) {
            expect(body, {'p_attempt_id': attempt});
            resultReads++;
            _json(request, resultReads < 3 ? {'effective_verdict': 'unavailable'} : {
              'id': 'late-result', 'attempt_id': attempt, 'parent_id': parent,
              'child_id': child, 'provider': 'modal_ensemble', 'passed': true,
              'effective_verdict': 'correct', 'pronunciation_score': 90,
            });
          } else if (path.endsWith('/recitation_attempts')) {
            expect(request.uri.queryParameters['id'], 'eq.$attempt');
            expect(request.uri.queryParameters['parent_id'], 'eq.$parent');
            if (responseMode == 'lookup interrupted' && resultReads == 1) {
              _json(request, {'message': 'Temporary read failure'}, status: 503);
            } else {
              _json(request, {'status': 'submitted',
                'processing_until': DateTime.now().add(const Duration(minutes: 2)).toIso8601String()});
            }
          } else {
            _json(request, {'error': 'Unexpected endpoint'}, status: 404);
          }
        });
        final client = await _client(server);
        try {
          final result = await LessonAssessmentService(client: client).submitRecording(
            childId: child, studyPlanItemId: plan, lessonItem: catalogLessonItems(1).first,
            audioBytes: Uint8List.fromList(List.filled(100, 1)), attemptId: attempt,
            practiceItemId: 'takhti-1-alif-0');
          expect(result.id, 'late-result');
          expect(result.eligibleForMastery, isTrue);
          expect(prepared, 1);
          expect(uploads, 1);
          expect(assessCalls, 1);
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }

  for (final terminal in ['failed', 'unusable', 'expired']) {
    test('foreground result checks stop for $terminal attempts without inventing a score',
      () => HttpOverrides.runWithHttpOverrides(() async {
        var functionCalls = 0;
        var statusReads = 0;
        final server = await _server((request, body) async {
          final path = request.uri.path;
          if (path.endsWith('/recitation_attempts')) {
            if (request.uri.queryParameters.containsKey('id')) {
              statusReads++;
              expect(request.uri.queryParameters['id'], 'eq.$attempt');
              _json(request, {'status': terminal == 'expired' ? 'submitted' : 'failed',
                'processing_until': DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String(),
                'error_message': terminal == 'unusable' ? 'No usable speech was assessed. Record again.' : 'Assessment interrupted.'});
            } else {
              _json(request, [{'id': attempt, 'status': 'uploaded'}]);
            }
          } else if (path.endsWith('/assessment_effective_result')) {
            _json(request, {'effective_verdict': 'unavailable'});
          } else if (path.endsWith('/assess-recitation')) {
            functionCalls++;
            _json(request, {'in_progress': true}, status: 202);
          } else {
            _json(request, {'error': 'Unexpected endpoint'}, status: 404);
          }
        });
        final client = await _client(server);
        try {
          await expectLater(LessonAssessmentService(client: client).recoverLatest(
            childId: child, studyPlanItemId: plan, practiceItemId: 'takhti-1-alif-0'),
            throwsA(isA<AssessmentSubmissionException>().having((e) => e.code, 'code',
              terminal == 'unusable' ? 'unusable_speech' : terminal == 'failed' ? 'assessment_interrupted' : 'in_progress')));
          expect(functionCalls, 1);
          expect(statusReads, 1);
        } finally {
          await client.dispose();
          await server.close(force: true);
        }
      }, _RealHttp()),
    );
  }

  test(
    'upload retry reuses ID; lost assessment response recovers the persisted result',
    () => HttpOverrides.runWithHttpOverrides(() async {
      var uploaded = false;
      var status = 'pending';
      var uploadCalls = 0;
      var assessCalls = 0;
      final preparedIds = <String>[];
      final result = {
        'id': 'result',
        'attempt_id': attempt,
        'parent_id': parent,
        'child_id': child,
        'pronunciation_score': 90,
        'accuracy_score': 90,
        'fluency_score': 90,
        'completeness_score': 90,
        'passed': true,
        'provider': 'modal_ensemble',
        'weak_letters': [],
      };
      final server = await _server((request, body) async {
        final path = request.uri.path;
        if (path.endsWith('/prepare_recitation')) {
          preparedIds.add(body['p_attempt_id'] as String);
          _json(request, {
            'id': attempt,
            'parent_id': parent,
            'child_id': child,
            'study_plan_item_id': plan,
            'lesson_item_id': 'takhti-1-alif',
            'expected_text': 'أَلِف',
            'storage_path': '$parent/$child/$plan/$attempt.wav',
            'status': status,
          });
        } else if (path.contains('/storage/v1/object/')) {
          uploadCalls++;
          if (!uploaded) {
            uploaded = true;
            _json(request, {
              'message': 'Lost upload response',
              'error': 'Unavailable',
            }, status: 503);
          } else {
            _json(request, {
              'statusCode': '409',
              'error': 'Duplicate',
              'message': 'Already exists',
            }, status: 409);
          }
        } else if (path.endsWith('/mark_recitation_uploaded')) {
          status = 'uploaded';
          _json(request, null);
        } else if (path.endsWith('/assess-recitation')) {
          assessCalls++;
          status = 'assessed';
          _json(request, {'error': 'Lost final response'}, status: 500);
        } else if (path.endsWith('/assessment_effective_result')) {
          _json(request, {...result, 'effective_verdict': 'correct'});
        } else {
          _json(request, {'error': 'Unexpected $path'}, status: 404);
        }
      });
      final client = await _client(server);
      try {
        final service = LessonAssessmentService(client: client);
        final item = catalogLessonItems(1).first;
        Future<dynamic> submit() => service.submitRecording(
          childId: child,
          studyPlanItemId: plan,
          lessonItem: item,
          audioBytes: Uint8List.fromList(List.filled(100, 1)),
          attemptId: attempt,
          practiceItemId: '${item.id}-0',
        );
        await expectLater(submit(), throwsA(isA<StorageException>()));
        final recovered = await submit();
        expect(recovered.eligibleForMastery, isTrue);
        expect(preparedIds, [attempt, attempt]);
        expect(uploadCalls, 2);
        expect(assessCalls, 1);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );

  test(
    'history traverses more than 1000 rows using bounded explicit-column pages',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final offsets = <int>[];
      final server = await _server((request, body) async {
        final q = request.uri.queryParameters;
        expect(request.uri.path, endsWith('/learner_attempt_history'));
        expect(q['select'], isNot(contains('*')));
        expect(q['select'], isNot(contains('provider_payload')));
        expect(q['parent_id'], 'eq.$parent');
        expect(q['child_id'], 'eq.$child');
        final offset = int.parse(q['offset'] ?? '0');
        final limit = int.parse(q['limit'] ?? '21');
        offsets.add(offset);
        _json(request, [
          for (var n = offset; n < offset + limit && n < 1023; n++)
            {'id': 'attempt-$n'},
        ]);
      });
      final client = await _client(server);
      try {
        final service = LearningHistoryService(client: client);
        final ids = <String>{};
        var more = true;
        while (more) {
          final page = await service.fetchPage(
            childId: child,
            kind: HistoryKind.attempts,
            offset: ids.length,
          );
          ids.addAll(page.rows.map((r) => r['id'] as String));
          more = page.hasMore;
        }
        expect(ids, hasLength(1023));
        expect(offsets.last, 1020);
      } finally {
        await client.dispose();
        await server.close(force: true);
      }
    }, _RealHttp()),
  );

  for (final width in [320.0, 360.0, 430.0, 800.0]) {
    testWidgets(
      'history remains usable at ${width.toInt()}dp with mixed sources',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final captureKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: captureKey,
            child: ProviderScope(
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                home: LearningHistoryScreen(
                  childId: child,
                  service: _HistoryFixture(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (Platform.environment['QARI_CAPTURE_HISTORY'] == '1') {
          await tester.runAsync(() async {
            final boundary =
                captureKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            Directory('build/history-qa').createSync(recursive: true);
            File(
              'build/history-qa/history-${width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(find.text('30 days'), findsOneWidget);
        expect(find.text('Mastered Takhtis'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Completed sessions')).dy,
          closeTo(tester.getTopLeft(find.text('Mastered Takhtis')).dy, 1),
        );
        await tester.scrollUntilVisible(
          find.text('Attempts'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Attempts'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('Demo only · not assessed'),
          180,
        );
        expect(find.textContaining('Demo only · not assessed'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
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

class _HistoryFixture extends LearningHistoryService {
  _HistoryFixture()
    : super(
        client: SupabaseClient(
          'http://localhost',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  @override
  Future<Map<String, dynamic>> summary(String childId, DateTime? since) async =>
      {
        'completed_sessions': 2,
        'mastered_takhtis': 1,
        'assessed_attempts': 3,
        'passed_attempts': 2,
        'average_score': 85,
        'legacy_completions': 1,
        'suggested_letters': [],
        'daily': [],
      };
  @override
  Future<LearningHistoryPage> fetchPage({
    required String childId,
    required HistoryKind kind,
    DateTime? since,
    int offset = 0,
  }) async => LearningHistoryPage(
    hasMore: false,
    rows: kind == HistoryKind.sessions
        ? [
            {
              'id': 'session',
              'takhti_number': 1,
              'lesson_date': '2026-09-01',
              'attendance_status': 'completed',
              'session_status': 'completed',
              'completed_items': 2,
              'scheduled_items': 2,
            },
          ]
        : [
            {
              'id': 'demo',
              'takhti_number': 1,
              'created_at': '2026-09-01',
              'display_text': 'ب',
              'provider': 'demo_fallback',
              'status': 'assessed',
              'pronunciation_score': 99,
            },
            {
              'id': 'failed',
              'takhti_number': 1,
              'created_at': '2026-09-01',
              'display_text': 'ب',
              'status': 'failed',
              'error_message': 'Please retry.',
            },
          ],
  );
}

class _RealHttp extends HttpOverrides {}

class _FamilyFixture extends FamilyService {
  _FamilyFixture(SupabaseClient client) : super(client: client);
  @override
  Future<FamilySettings> fetchOrCreateSettings() async =>
      FamilySettings.defaults(parent);
  @override
  Future<List<ChildProfile>> fetchChildren() async => [
    for (final id in ['first', 'second'])
      ChildProfile(
        id: id,
        parentId: parent,
        displayName: id,
        learningPace: LearningPace.standard,
        currentTakhti: 1,
        masteryThreshold: 80,
        isActive: true,
      ),
  ];
  @override
  Future<Map<String, ChildLearningSummary>> fetchLearningSummaries(
    List<ChildProfile> children,
  ) async => {};
}

class _SummaryFixture extends _FamilyFixture {
  _SummaryFixture(super.client);
  final List<List<String>> requests = [];
  @override
  Future<Map<String, ChildLearningSummary>> fetchLearningSummaries(
    List<ChildProfile> children,
  ) async {
    requests.add(children.map((c) => c.id).toList());
    return {
      for (final c in children)
        c.id: ChildLearningSummary(
          childId: c.id,
          scheduledCount: 1,
          completedCount: 0,
          missedCount: 0,
        ),
    };
  }
}
