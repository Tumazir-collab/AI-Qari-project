import 'package:ai_qari_project/app/app_routes.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_session.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_session_service.dart';
import 'package:ai_qari_project/features/lessons/services/takhti_completion_service.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_voice_controller.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

void main() {
  useReducedMotionForAmbientMascots();
  for (final skipped in [true, false]) {
    testWidgets(
      '${skipped ? 'skipped' : 'completed'} word stays saved after reopening the cached lesson',
      (tester) async {
        final lessons = _TwoWordLessons();
        final launches = <FocusedPracticeLaunch>[];
        final voiceSession = LessonVoiceSession.shared;
        if (!voiceSession.muted) voiceSession.toggleMute();
        final launch = preview.previewLaunch;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonServiceProvider.overrideWithValue(lessons),
              isDeveloperAccountProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              routes: {
                AppRoutes.lessonContent: (_) =>
                    QaidaLessonOverviewScreen(launch: launch),
              },
              onGenerateRoute: (settings) =>
                  MaterialPageRoute<FocusedPracticeOutcome>(
                    settings: settings,
                    builder: (context) {
                      final practice =
                          settings.arguments! as FocusedPracticeLaunch;
                      launches.add(practice);
                      return Scaffold(
                        body: TextButton(
                          onPressed: () {
                            final session = lessons.initial!.lessonSession!;
                            Navigator.pop(
                              context,
                              FocusedPracticeOutcome(
                                completed: !skipped,
                                skipped: skipped,
                                result: skipped
                                    ? null
                                    : PronunciationResult.fromJson({
                                        'id': 'saved-pass',
                                        'attempt_id': 'attempt',
                                        'parent_id': 'preview',
                                        'child_id': launch.childId,
                                        'passed': true,
                                        'provider': 'modal_ensemble',
                                      }),
                                session: session.copyWith(
                                  skippedItemIds: skipped
                                      ? [practice.selectedItem.id]
                                      : [],
                                  skippedWordIds: skipped
                                      ? [practice.selectedItem.id]
                                      : [],
                                  completedItemIds: skipped
                                      ? []
                                      : [practice.selectedItem.id],
                                  currentItemId: session.scheduledItemIds[1],
                                ),
                              ),
                            );
                          },
                          child: const Text('Save word'),
                        ),
                      );
                    },
                  ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.lessonContent),
                    child: const Text('Open lesson'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open lesson'));
        await tester.pumpAndSettle();
        final grid = tester.widget<QaidaItemGrid>(find.byType(QaidaItemGrid));
        final first = grid.items.first;
        final second = grid.items[1];
        expect(first.status, QaidaPracticeItemStatus.current);
        await tester.ensureVisible(find.byType(QaidaItemTile).first);
        await tester.tap(find.byType(QaidaItemTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save word'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open lesson'));
        await tester.pumpAndSettle();
        final reopened = tester.widget<QaidaItemGrid>(
          find.byType(QaidaItemGrid),
        );
        expect(
          reopened.items.first.status,
          skipped
              ? QaidaPracticeItemStatus.skipped
              : QaidaPracticeItemStatus.completed,
        );
        expect(reopened.items[1].status, QaidaPracticeItemStatus.current);
        expect(
          lessons.loads,
          1,
          reason:
              'The saved session updates the cache without another request.',
        );
        expect(launches, hasLength(1));
        expect(launches.single.selectedItem.id, first.id);
        final state = ProviderScope.containerOf(
          tester.element(find.byType(QaidaLessonOverviewScreen)),
        ).read(lessonPreparationProvider(launch)).value!;
        expect(state.lessonSession!.currentItemId, second.id);
        expect(
          state.lessonSession!.completedItemIds,
          skipped ? isEmpty : [first.id],
        );
        expect(state.lessonSession!.newReward, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }
  for (final fullTakhti in [false, true]) {
    testWidgets(
      'opens the ${fullTakhti ? "Takhti" : "daily"} completion once when metrics fail',
      (tester) async {
        final launch = preview.previewLaunch;
        final lessons = _LastWordLessons(fullTakhti);
        final saves = _CountSaves();
        final metrics = _UnavailableMetrics();
        final completions = <RouteSettings>[];
        final voice = LessonVoiceSession.shared;
        if (!voice.muted) voice.toggleMute();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              lessonServiceProvider.overrideWithValue(lessons),
              lessonSessionServiceProvider.overrideWithValue(saves),
              takhtiCompletionServiceProvider.overrideWithValue(metrics),
              isDeveloperAccountProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: QaidaLessonOverviewScreen(launch: launch),
              onGenerateRoute: (settings) {
                if (settings.name != AppRoutes.focusedPractice) {
                  completions.add(settings);
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => const Scaffold(body: Text('Completion')),
                  );
                }
                final practice = settings.arguments! as FocusedPracticeLaunch;
                return MaterialPageRoute<FocusedPracticeOutcome>(
                  settings: settings,
                  builder: (context) => Scaffold(
                    body: TextButton(
                      child: const Text('Finish word'),
                      onPressed: () async {
                        final result = PronunciationResult.fromJson({
                          'id': 'pass',
                          'attempt_id': 'attempt',
                          'parent_id': 'parent',
                          'child_id': launch.childId,
                          'provider': 'modal_ensemble',
                          'passed': true,
                        });
                        final saved = fullTakhti
                            ? await saves.recordItemResult(
                                session: lessons.session,
                                item: practice.selectedItem,
                                result: result,
                              )
                            : null;
                        if (context.mounted) {
                          Navigator.pop(
                            context,
                            FocusedPracticeOutcome(
                              completed: true,
                              result: result,
                              session: saved,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(QaidaItemTile).first);
        await tester.tap(find.byType(QaidaItemTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Finish word'));
        await tester.pumpAndSettle();
        expect(find.text('Completion'), findsOneWidget);
        expect(saves.calls, 1);
        expect(metrics.calls, 1);
        final route = completions.single;
        if (fullTakhti) {
          expect(route.name, AppRoutes.takhtiCompletion);
          final data = route.arguments! as TakhtiCompletionLaunch;
          expect(data.completedItems, data.totalItems);
          expect(data.totalAttempts, isNull);
          expect(data.averageScore, isNull);
        } else {
          expect(route.name, AppRoutes.todayLessonCompleted);
          final data = route.arguments! as TodayLessonCompletedLaunch;
          expect(data.completedScheduledItems, 1);
          expect(data.retryCount, isNull);
          expect(data.averageScore, isNull);
        }
        final container = ProviderScope.containerOf(
          tester.element(find.text('Completion')),
        );
        expect(
          container
              .read(lessonPreparationProvider(launch))
              .requireValue
              .lessonSession!
              .status,
          LessonSessionStatus.completed,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}

class _LastWordLessons extends preview.PreviewLessons {
  _LastWordLessons(this.fullTakhti);
  final bool fullTakhti;
  late LessonSession session;

  @override
  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    final state = await super.fetchPreparation(launch);
    final initial = state.lessonSession!;
    final words = initial.scheduledItemIds;
    session = initial.copyWith(
      scheduledItemIds: [words.first],
      completedItemIds: fullTakhti ? words.skip(1).toList() : [],
      currentItemId: words.first,
    );
    return state.copyWith(lessonSession: session);
  }
}

class _CountSaves extends LessonSessionService {
  _CountSaves() : super(client: preview.previewClient);
  int calls = 0;
  @override
  Future<LessonSession> recordItemResult({
    required LessonSession session,
    required QaidaPracticeItem item,
    required PronunciationResult result,
  }) async {
    calls++;
    return session.completeItem(item.id);
  }
}

class _UnavailableMetrics extends TakhtiCompletionService {
  _UnavailableMetrics() : super(client: preview.previewClient);
  int calls = 0;
  @override
  Future<TakhtiCompletionMetrics> fetchMetrics({
    required String childId,
    required int takhtiNumber,
    required String studyPlanItemId,
  }) async {
    calls++;
    throw StateError('Metrics unavailable');
  }
}

class _TwoWordLessons extends preview.PreviewLessons {
  int loads = 0;
  LessonPreparationState? initial;

  @override
  Future<LessonPreparationState> fetchPreparation(LessonLaunch launch) async {
    loads++;
    final state = await super.fetchPreparation(launch);
    final session = state.lessonSession!;
    return initial = state.copyWith(
      lessonSession: session.copyWith(
        scheduledItemIds: session.scheduledItemIds.take(2).toList(),
        completedItemIds: [],
        currentItemId: session.scheduledItemIds.first,
      ),
    );
  }
}
