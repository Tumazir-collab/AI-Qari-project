import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/app/app_routes.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/shared/widgets/buttons/app_button.dart';
import 'package:ai_qari_project/features/lessons/screens/learner_landing_screens.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/services/published_catalog_service.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/shared/widgets/navigation/app_main_navigation.dart';
import 'profile_quran_search.dart' as search;

const parent = 'parent';
const interactive = bool.fromEnvironment('PROFILE_INTERACTIONS');
void main() async {
  try {
    await run();
  } catch (e, st) {
    debugPrint('PERF ERROR $e $st');
    rethrow;
  }
}

Future<void> run() async {
  WidgetsFlutterBinding.ensureInitialized();
  var useSnapshot = false;
  const plan = {
    'id': 'resolved',
    'child_id': 'a',
    'parent_id': parent,
    'routine_id': 'r',
    'lesson_date': '2027-01-01',
    'session_minutes': 45,
  };
  const child = {'id': 'a', 'parent_id': parent, 'display_name': 'Learner'};
  const review = {
    ...plan,
    'study_plan_item_id': 'resolved',
    'item_id': 'takhti-1-alif-0',
    'takhti_number': 1,
    'session_id': 's',
    'display_text': 'ا',
    'word_status': 'completed',
  };
  const settings = {'parent_id': parent, 'repetitions_per_letter': 7};
  const takhti = {'takhti_number': 1, 'title': 'Letters'};
  const checks = [
    {'id': 'custom', 'child_id': 'a', 'parent_id': parent, 'label': 'Custom'},
  ];
  const snapshot = {
    'plan': plan,
    'child': child,
    'settings': settings,
    'takhti': takhti,
    'checklist_items': checks,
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
  final server = MockClient((request) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final path = request.url.pathSegments.last;
    final data = switch (path) {
      'family_settings' => settings,
      'learner_review_items' =>
        request.url.queryParameters.containsKey('item_id') ? review : [review],
      'lesson_sessions' => {'catalog_release_id': 'release'},
      'profiles' => {'full_name': 'Parent'},
      'children' =>
        request.url.queryParameters.containsKey('id') ? child : [child],
      'learner_dashboard_summary' => {
        'scheduled_count': 1,
        'next_plan_item': plan,
        'completed_count': 0,
        'missed_count': 0,
        'progress': {'assessed_attempts': 0, 'passed_attempts': 0},
      },
      'learner_rewards_summary' => {
        'today_status': 'scheduled',
        'has_active_routine': true,
      },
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
        if (useSnapshot) 'preparation': snapshot,
      },
      'study_plan_items' => plan,
      'qaida_takhtis' => takhti,
      'lesson_checklist_items' => checks,
      'study_session_checklists' => <Object>[],
      'published_catalog' => envelope,
      'learner_curriculum_summary' => {
        'current_takhti': 1,
        'takhtis': [
          for (var i = 1; i <= 16; i++)
            {'takhti_number': i, 'total_items': 30, 'mastered_items': 0},
        ],
      },
      'token' => {
        'access_token':
            "eyJhbGciOiJIUzI1NiJ9.${base64Url.encode(utf8.encode(jsonEncode({'sub': parent, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600}))).replaceAll('=', '')}.signature",
        'refresh_token': 'refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': parent,
          'aud': 'authenticated',
          'app_metadata': {},
          'user_metadata': {},
          'created_at': '2026-01-01T00:00:00Z',
        },
      },
      _ => {},
    };

    return http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  });
  await Supabase.initialize(
    url: 'https://local.example',
    anonKey: 'test-key',
    httpClient: server,
    authOptions: const FlutterAuthClientOptions(
      localStorage: EmptyLocalStorage(),
      autoRefreshToken: false,
      detectSessionInUri: false,
    ),
  );
  await Supabase.instance.client.auth.signInWithPassword(
    email: 'local@example.test',
    password: 'fixture',
  );
  for (var i = 0; i < (interactive ? 32 : 24); i++) {
    useSnapshot = interactive || i % 4 == 1 || i % 4 == 2;
    final cold = interactive ? i.isEven : i % 8 < 4;
    if (cold) PublishedCatalogService.clearSession();
    calls = 0;
    final t = Stopwatch()..start();
    runApp(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const MainShellScreen(),
          routes: {
            AppRoutes.focusedPractice: (c) => FocusedPracticeScreen(
              launch:
                  ModalRoute.of(c)!.settings.arguments as FocusedPracticeLaunch,
            ),
            AppRoutes.lessonPreparation: (c) => LessonPreparationScreen(
              launch: ModalRoute.of(c)!.settings.arguments as LessonLaunch,
            ),
          },
        ),
      ),
    );
    await WidgetsBinding.instance.endOfFrame;
    final start = await waitFor<AppButton>(
      (w) => w.key == const ValueKey('start-a') && w.label == 'Start learning',
    );
    start.onPressed!();
    final journey = await waitFor<TakhtiJourneyPath>((w) => w.onOpen != null);
    if (const bool.fromEnvironment('PROFILE_LEARN_SCROLL')) {
      await profileLearnScroll();
      debugPrint('PERF DONE');
      return;
    }
    if (interactive && i % 4 >= 2) {
      final nav = await waitFor<AppMainNavigationBar>(
        (w) => w.selectedDestination == AppMainDestination.learn,
      );
      calls = 0;
      t.reset();
      nav.onDestinationSelected(AppMainDestination.practice);
      final word = await waitFor<ListTile>(
        (w) => w.title is Text && (w.title as Text).data == 'ا',
      );
      final listMs = t.elapsedMilliseconds;
      word.onTap!();
      await waitFor<FocusedPracticeScreen>(
        (w) =>
            w.launch.isRevision &&
            w.launch.selectedItem.id == 'takhti-1-alif-0',
      );
      debugPrint(
        'PERF_PRACTICE $i $cold $listMs ${t.elapsedMilliseconds} $calls',
      );
      continue;
    }
    journey.onOpen!(1);
    await waitFor<AppButton>((w) => w.label == 'I’m ready');
    debugPrint(
      'PERF_ENTRY $i $cold $useSnapshot ${t.elapsedMilliseconds} $calls',
    );
  }
  if (interactive) await search.main();
  debugPrint('PERF DONE');
}

Future<void> profileLearnScroll() async {
  final view = await waitFor<ScrollView>(
    (w) => w.key == const PageStorageKey('learn-a'),
  );
  final position = view.controller!.position;
  await Future<void>.delayed(const Duration(seconds: 1));
  final binding = WidgetsBinding.instance;
  final work = Stopwatch();
  const steps = 120;
  for (var pass = 0; pass < 4; pass++) {
    final samples = <int>[];
    final elapsed = Stopwatch()..start();
    for (var i = 1; i <= steps; i++) {
      binding.scheduleFrameCallback((_) {
        work
          ..reset()
          ..start();
        position.jumpTo(
          position.maxScrollExtent * (pass.isEven ? i : steps - i) / steps,
        );
      });
      await binding.endOfFrame;
      samples.add(work.elapsedMicroseconds);
    }
    elapsed.stop();
    if (position.maxScrollExtent < 1500 ||
        (pass.isEven ? position.extentAfter : position.extentBefore) > 1) {
      throw StateError('Incomplete journey scroll');
    }
    samples.sort();
    debugPrint(
      'PERF_SCROLL $pass ${elapsed.elapsedMilliseconds} '
      '${(samples[steps ~/ 2 - 1] + samples[steps ~/ 2]) / 2} '
      '${samples[(steps * .95).ceil() - 1]}',
    );
  }
}

Future<T> waitFor<T extends Widget>(bool Function(T) match) async {
  final t = Stopwatch()..start();
  while (t.elapsedMilliseconds < 6000) {
    await WidgetsBinding.instance.endOfFrame;
    T? found;
    void visit(Element e) {
      final w = e.widget;
      if (w is T && match(w)) {
        found = w;
      } else if (found == null) {
        e.visitChildren(visit);
      }
    }

    WidgetsBinding.instance.rootElement!.visitChildren(visit);
    if (found != null) return found!;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  final labels = <String>[];
  void dump(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) labels.add(w.data!);
    e.visitChildren(dump);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(dump);
  debugPrint("PERF LABELS ${labels.join('|')}");
  throw StateError('Timed out at $T');
}
