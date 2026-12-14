import 'dart:async';
import '../services/lesson_voice_controller.dart';
import '../widgets/lesson_voice_scope.dart';
import '../../../app/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../models/lesson_preparation_state.dart';
import '../../family/view_models/family_view_models.dart';
import '../../family/view_models/study_planner_view_models.dart';
import '../../auth/view_models/auth_view_models.dart';
import '../data/practice_catalog.dart';
import '../data/takhti_2/takhti_2_content.dart';
import '../data/takhti_3/takhti_3_content.dart';
import '../data/takhti_4/takhti_4_content.dart';
import '../data/takhti_5/takhti_5_content.dart';
import '../data/takhti_6/takhti_6_content.dart';
import '../data/takhti_7/takhti_7_content.dart';
import '../data/takhti_8/takhti_8_content.dart';
import '../data/takhti_9/takhti_9_content.dart';
import '../data/takhti_10/takhti_10_content.dart';
import '../models/focused_practice_launch.dart';
import '../models/completion_celebration.dart';
import '../models/lesson_launch.dart';
import '../models/lesson_progress.dart';
import '../models/lesson_session.dart';
import '../models/qari_guide.dart';
import '../models/takhti_page.dart';
import '../services/lesson_guide_service.dart';
import '../services/takhti_completion_service.dart';
import '../view_models/lesson_view_models.dart';
import '../widgets/takhti_journey_marker.dart';

class LessonContentScreen extends StatelessWidget {
  const LessonContentScreen({required this.launch, super.key});

  final LessonLaunch launch;

  @override
  Widget build(BuildContext context) {
    return QaidaLessonOverviewScreen(launch: launch);
  }
}

class QaidaLessonOverviewScreen extends ConsumerStatefulWidget {
  const QaidaLessonOverviewScreen({required this.launch, super.key});

  final LessonLaunch launch;

  @override
  ConsumerState<QaidaLessonOverviewScreen> createState() =>
      _QaidaLessonOverviewScreenState();
}

class _QaidaLessonOverviewScreenState
    extends ConsumerState<QaidaLessonOverviewScreen> {
  int _currentPracticeIndex = 0;
  final ScrollController _scrollController = ScrollController();
  LessonSession? _session;
  final LessonVoiceController _voice = LessonVoiceController();
  String? _greetingScheduledForChild;

  @override
  void dispose() {
    _voice.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openPractice({
    required LessonPreparationState preparation,
    required List<QaidaPracticeItem> practiceItems,
    required QaidaPracticeItem practiceItem,
    required LessonSession session,
    required QariGuide qariGuide,
  }) async {
    if (!practiceItem.isClickable) {
      showAppMessage(context, 'Complete previous lesson first');
      return;
    }

    final lessonLaunch = preparation.launch;
    final child = preparation.child;
    late final FocusedPracticeLaunch practiceLaunch;
    try {
      practiceLaunch =
          practiceItem.isRevision ||
              (practiceItem.status == QaidaPracticeItemStatus.skipped &&
                  practiceItem.id != session.currentItemId)
          ? await ref
                .read(learnerCurriculumServiceProvider)
                .revisionLaunch(lessonLaunch.childId, practiceItem.id)
          : FocusedPracticeLaunch(
              lessonLaunch: lessonLaunch,
              voiceSessionId: session.id,
              practiceItems: practiceItems,
              selectedIndex: practiceItem.orderIndex,
              currentIndex: _currentPracticeIndex,
              childName: child.displayName,
              learningPace: child.learningPace,
              qariGuide: qariGuide,
              masteryThreshold: child.masteryThreshold,
              maxAttempts: preparation.maxAttempts,
              purpose:
                  practiceItem.id != session.currentItemId &&
                      practiceItem.isDevelopmentUnlocked
                  ? PracticePurpose.modelReview
                  : PracticePurpose.lesson,
            );
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'This revision item is unavailable. Refresh the lesson and try again.',
        );
      }
      return;
    }
    if (!mounted) return;
    await _voice.stop();
    if (!mounted) return;
    final outcome = await Navigator.of(context)
        .pushNamed<FocusedPracticeOutcome>(
          AppRoutes.focusedPractice,
          arguments: practiceLaunch,
        );

    if (!mounted) return;
    void saveSession(LessonSession saved, {bool fullTakhtiCompleted = false}) {
      setState(() {
        _session = saved;
        if (fullTakhtiCompleted) _currentPracticeIndex = practiceItems.length;
      });
      ref
          .read(lessonPreparationProvider(widget.launch).notifier)
          .updateLessonSession(saved);
    }

    Future<void> showSummary(
      LessonSession saved, {
      int? retries,
      double? score,
      CompletionCelebration? celebration,
    }) async {
      await Navigator.of(context).pushNamed(
        AppRoutes.todayLessonCompleted,
        arguments: TodayLessonCompletedLaunch(
          lessonLaunch: lessonLaunch,
          childName: child.displayName,
          qariGuide: qariGuide,
          completedScheduledItems: saved.completedScheduledCount,
          totalScheduledItems: saved.scheduledItemIds.length,
          skippedItems: saved.skippedItemIds.length,
          averageScore: score,
          retryCount: retries,
          todayItemIds: saved.scheduledItemIds,
          celebration: celebration,
        ),
      );
    }

    final saved = outcome?.session;
    if (outcome?.skipped == true && saved != null) {
      saveSession(saved);
      if (ref.exists(familyDashboardProvider)) {
        unawaited(
          ref
              .read(familyDashboardProvider.notifier)
              .refreshLearnerSummary(lessonLaunch.childId)
              .catchError((Object error) {
                debugPrint('Progress refresh unavailable: $error');
              }),
        );
      }
      ref.invalidate(studyPlannerProvider(lessonLaunch.childId));
      showAppMessage(
        context,
        'Word skipped. You can retry it from the red word or Practice.',
      );

      if (!saved.hasRemainingScheduled) await showSummary(saved, retries: 0);
      return;
    }
    if (outcome == null ||
        !outcome.completed ||
        (saved != null && saved.id != session.id)) {
      setState(() => _session = null);
      ref.invalidate(lessonPreparationProvider(widget.launch));
      return;
    }
    if (saved == null && practiceItem.id != session.currentItemId) return;
    final result = outcome.result;
    if (result == null || !result.eligibleForMastery) return;

    late final LessonSession updatedSession;
    try {
      updatedSession =
          saved ??
          await ref
              .read(lessonSessionServiceProvider)
              .recordItemResult(
                session: session,
                item: practiceItem,
                result: result,
              );
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Could not save lesson progress. Check your connection and try again.',
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }
    final completedIds = updatedSession.completedItemIds.toSet();
    final fullTakhtiCompleted =
        !updatedSession.hasRemainingScheduled &&
        practiceItems.every((item) => completedIds.contains(item.id));
    saveSession(updatedSession, fullTakhtiCompleted: fullTakhtiCompleted);

    if (updatedSession.hasRemainingScheduled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('MashaAllah! Ready for the next word.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    ref.invalidate(familyDashboardProvider);
    ref.invalidate(studyPlannerProvider(lessonLaunch.childId));
    final celebration =
        session.status != LessonSessionStatus.completed &&
            updatedSession.status == LessonSessionStatus.completed
        ? CompletionCelebration(
            fullTakhtiCompleted
                ? CompletionMilestone.takhti
                : CompletionMilestone.dailyLesson,
          )
        : null;

    TakhtiCompletionMetrics? metrics;
    try {
      metrics = await ref
          .read(takhtiCompletionServiceProvider)
          .fetchMetrics(
            childId: lessonLaunch.childId,
            takhtiNumber: lessonLaunch.takhtiNumber,
            studyPlanItemId: lessonLaunch.studyPlanItemId,
          );
    } catch (_) {
      // A missing statistic does not invalidate the saved session.
    }
    if (!mounted) return;
    if (fullTakhtiCompleted) {
      final completionLaunch = TakhtiCompletionLaunch(
        lessonLaunch: lessonLaunch,
        childName: child.displayName,
        qariGuide: qariGuide,
        completedItems: practiceItems.length,
        newReward: updatedSession.newReward,
        totalItems: practiceItems.length,
        totalAttempts: metrics?.totalAttempts,
        averageScore: metrics?.averageScore,
        weakLetters: metrics?.weakLetters ?? const [],
        celebration: celebration,
      );
      await Navigator.of(
        context,
      ).pushNamed(AppRoutes.takhtiCompletion, arguments: completionLaunch);
      return;
    }

    await showSummary(
      updatedSession,
      score: metrics?.currentPlanAverageScore,
      retries: metrics?.currentPlanRetryCount,
      celebration: celebration,
    );
  }

  String _overviewSubtitle(
    List<QaidaPracticeItem> practiceItems,
    LessonSession session,
  ) {
    if (practiceItems.isEmpty) {
      return 'Completed 0 of 0 items';
    }
    if (session.status == LessonSessionStatus.completed) {
      return 'Today completed ${session.completedScheduledCount} of ${session.scheduledItemIds.length} scheduled items';
    }
    final currentItem = practiceItems.firstWhere(
      (item) => item.id == session.currentItemId,
      orElse: () => practiceItems.first,
    );
    return 'Current item: ${currentItem.displayLabel}';
  }

  @override
  Widget build(BuildContext context) =>
      LessonVoiceHost(controller: _voice, child: _buildLesson(context));

  Widget _buildLesson(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final preparation = ref.watch(lessonPreparationProvider(widget.launch));

    return preparation.when(
      loading: () => const Scaffold(body: AppCenteredLoading()),
      error: (error, _) => Scaffold(
        body: appSafeErrorState(
          error: error,
          debugContext: 'lesson-content',
          message: 'We could not load this lesson. Please try again.',
          onRetry: () => ref
              .read(lessonPreparationProvider(widget.launch).notifier)
              .refresh(),
        ),
      ),
      data: (state) {
        final lessonItems = state.lessonItems;
        if (lessonItems.isEmpty) {
          return Scaffold(
            body: AppEmptyMessage(
              message: strings
                  .text('lessonMissingContent')
                  .replaceAll('{takhti}', state.takhti.title),
              illustrationAsset: AppAssets.lessonReady,
            ),
          );
        }

        final session = _session ?? state.lessonSession;
        if (session == null) {
          return Scaffold(
            body: AppErrorState(
              message: 'Lesson session is unavailable.',
              onRetry: () => ref
                  .read(lessonPreparationProvider(widget.launch).notifier)
                  .refresh(),
            ),
          );
        }
        if (_greetingScheduledForChild != widget.launch.childId) {
          final childId = widget.launch.childId;
          _greetingScheduledForChild = childId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(_voice.greetChild(childId));
            }
          });
        }
        final developer = ref.watch(isDeveloperAccountProvider);
        final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
          items: lessonItems,
          currentIndex: 0,
          scheduledItemIds: session.scheduledItemIds,
          completedItemIds: session.completedItemIds,
          currentItemId: session.currentItemId,
          skippedWordIds: session.skippedWordIds,
          developerUnlocked: developer,
        );
        final completedCount = practiceItems
            .where((item) => item.status == QaidaPracticeItemStatus.completed)
            .length;
        final activeIndex = practiceItems.indexWhere(
          (item) => item.id == session.currentItemId,
        );
        final progress = LessonProgress(
          currentIndex: activeIndex >= 0 ? activeIndex : completedCount,
          totalItems: practiceItems.length,
        );
        final guide = QariGuide.byId(state.child.qariGuideId);

        final number = state.takhti.takhtiNumber;
        final header = LessonProgressHeader(
          childId: session.childId,
          progress: progress,
          practiceItems: practiceItems,
        );
        Future<void> openPractice(QaidaPracticeItem item) => _openPractice(
          preparation: state,
          practiceItems: practiceItems,
          practiceItem: item,
          session: session,
          qariGuide: guide,
        );

        final pages = number < 2
            ? const <TakhtiPage>[]
            : catalogTakhtiPages(number);
        _PagedTakhtiScreen pageForLesson(int index) {
          if (state.takhti.takhtiNumber == 7) return _TakhtiSevenScreen(index);
          if (state.takhti.takhtiNumber == 8) return _TakhtiEightScreen(index);
          return switch (number) {
            2 => _TakhtiTwoScreen(index),
            3 => _TakhtiThreeScreen(),
            4 => _TakhtiFourScreen(index),
            5 => _TakhtiFiveScreen(),
            6 => _TakhtiSixScreen(index),
            9 => _TakhtiNineScreen(index),
            _ => _PagedTakhtiScreen.fromCatalog(number, pages, index),
          };
        }

        if (pages.isNotEmpty) {
          final key = '${widget.launch.childId}/$number/lesson';
          final items = {for (final item in practiceItems) item.lessonId: item};
          final current = items.values
              .where((i) => i.id == session.currentItemId)
              .firstOrNull;
          // A page change only needs new tiles and navigation, not a new queue.
          return Consumer(
            builder: (context, ref, _) {
              final index = ref.watch(
                takhtiPageStateProvider.select((saved) => saved[key] ?? 0),
              );
              final screen = pageForLesson(index.clamp(0, pages.length - 1));
              return AppScreenScaffold(
                title: screen.title,
                showHeader: false,
                subtitle: screen.currentLabel(current),
                scrollController: _scrollController,
                footer: number == 3 || number == 5
                    ? null
                    : TakhtiPageNavigation(
                        activePageIndex: screen.page.pageNumber - 1,
                        pageCount: screen.pageCount,
                        onPageChanged: (index) {
                          ref
                              .read(takhtiPageStateProvider.notifier)
                              .save(key, index);
                          if (_scrollController.hasClients) {
                            _scrollController.jumpTo(0);
                          }
                        },
                      ),
                children: [
                  header,
                  const SizedBox(height: AppSpacing.lg),
                  QariGuideCard(guide: guide, message: screen.message),
                  SizedBox(height: number == 3 ? AppSpacing.lg : AppSpacing.md),
                  screen.grid(items, openPractice),
                ],
              );
            },
          );
        }

        final prompts = const LessonGuideService().promptsFor(
          childName: state.child.displayName,
          learningPace: state.child.learningPace,
          guide: guide,
          itemIndex: activeIndex >= 0 ? activeIndex + 1 : completedCount,
          totalItems: practiceItems.length,
        );

        return AppScreenScaffold(
          title: 'Takhti ${state.takhti.takhtiNumber}',
          showHeader: false,
          subtitle: _overviewSubtitle(practiceItems, session),
          children: [
            header,
            const SizedBox(height: AppSpacing.lg),
            QariGuideCard(guide: guide, message: prompts.greeting),
            const SizedBox(height: AppSpacing.lg),
            QaidaItemGrid(items: practiceItems, onItemTap: openPractice),
          ],
        );
      },
    );
  }
}

/// Per-page copy and layout. The overview owns navigation and the active session.
class _PagedTakhtiScreen {
  const _PagedTakhtiScreen({
    required this.takhtiNumber,
    required this.page,
    required this.message,
    this.pageCount = 1,
  });
  final int takhtiNumber;
  final TakhtiPage page;
  final int pageCount;
  final String message;

  static _PagedTakhtiScreen fromCatalog(
    int number,
    List<TakhtiPage> pages,
    int index,
  ) {
    return _PagedTakhtiScreen(
      takhtiNumber: number,
      page: pages[index],
      pageCount: pages.length,
      message: number == 10
          ? 'Read the vowel first, then stop on the Jazam letter.'
          : 'Read the complete exercise as printed.',
    );
  }

  String get title => 'Takhti $takhtiNumber';
  String get subtitle => 'Page ${page.pageNumber} of $pageCount';
  String currentLabel(QaidaPracticeItem? item) =>
      item == null ? subtitle : '$subtitle - current ${item.arabicText}';

  Widget grid(
    Map<String, QaidaPracticeItem> items,
    ValueChanged<QaidaPracticeItem> onTap,
  ) {
    if (takhtiNumber == 6) {
      return TakhtiSixPagedRows(
        page: page,
        itemByLessonId: items,
        onItemTap: onTap,
        title: title,
        subtitle: subtitle,
        takhtiNumber: takhtiNumber,
      );
    }
    if (takhtiNumber == 10) {
      return TakhtiTenItemGrid(
        page: page,
        itemByLessonId: items,
        onItemTap: onTap,
      );
    }
    final grid = switch (takhtiNumber) {
      7 => TakhtiSevenItemGrid.new,
      8 => TakhtiEightItemGrid.new,
      9 => TakhtiNineItemGrid.new,
      _ => null,
    };
    if (grid != null) {
      return grid(page: page, itemByLessonId: items, onItemTap: onTap);
    }
    return TakhtiTwoItemGrid(
      page: page,
      title: title,
      subtitle: subtitle,
      takhtiNumber: takhtiNumber,
      itemByLessonId: items,
      onItemTap: onTap,
    );
  }
}

class _TakhtiTwoScreen extends _PagedTakhtiScreen {
  _TakhtiTwoScreen(int activePageIndex)
    : super(
        takhtiNumber: 2,
        page: takhtiTwoPages[activePageIndex],
        pageCount: takhtiTwoPages.length,
        message: _pageGuideMessage(takhtiTwoPages[activePageIndex].pageNumber),
      );
  static String _pageGuideMessage(int pageNumber) {
    return switch (pageNumber) {
      1 => 'Let us learn how Huruf change when they join.',
      2 => 'Now let us practise more joined Huruf.',
      3 => 'Let us carefully read these Murakkabat.',
      _ => 'Let us practise these Murakkabat.',
    };
  }
}

class _TakhtiThreeScreen extends _PagedTakhtiScreen {
  _TakhtiThreeScreen()
    : super(
        takhtiNumber: 3,
        page: takhtiThreePage,
        message: 'Read each letter separately by its name.',
      );

  @override
  String get subtitle => "Huroof Muqatta'at - separate letter names";
  @override
  String currentLabel(QaidaPracticeItem? item) =>
      item == null ? title : 'Current item: ${item.arabicText}';
}

class _TakhtiFourScreen extends _PagedTakhtiScreen {
  _TakhtiFourScreen(int activePageIndex)
    : super(
        takhtiNumber: 4,
        page: takhtiFourPages[activePageIndex],
        pageCount: takhtiFourPages.length,
        message: _pageGuideMessage(takhtiFourPages[activePageIndex].pageNumber),
      );
  static String _pageGuideMessage(int pageNumber) {
    return switch (pageNumber) {
      1 => 'Let us read each Harf with zabar, zair, and peesh.',
      2 => 'Keep every short vowel clear as you move across the cards.',
      3 => 'Now revise the next marked Huruf carefully.',
      _ => 'Let us practise these marked Huruf.',
    };
  }
}

class _TakhtiFiveScreen extends _PagedTakhtiScreen {
  _TakhtiFiveScreen()
    : super(
        takhtiNumber: 5,
        page: takhtiFivePage,
        message: 'Let us learn the three Tanween sounds.',
      );
  @override
  String get subtitle => 'Tanween Practice';
}

class _TakhtiSixScreen extends _PagedTakhtiScreen {
  _TakhtiSixScreen(int activePageIndex)
    : super(
        takhtiNumber: 6,
        page: takhtiSixPages[activePageIndex],
        pageCount: takhtiSixPages.length,
        message: 'Let us read these Takhti 6 words carefully.',
      );
}

class _TakhtiSevenScreen extends _PagedTakhtiScreen {
  _TakhtiSevenScreen(int activePageIndex)
    : super(
        takhtiNumber: 7,
        page: takhtiSevenPages[activePageIndex],
        pageCount: takhtiSevenPages.length,
        message:
            'Let us read Khari Zabar, Khari Zair, and Ulta Pesh carefully.',
      );
}

mixin _MaddahAndLeenPages {
  TakhtiPage get page;
  bool get _isPartOne => page.pageNumber <= takhtiEightPartOnePages.length;
  String get title => 'Takhti 8 - Part ${_isPartOne ? 1 : 2}';
  String get subtitle => _isPartOne
      ? 'Page ${page.pageNumber} of ${takhtiEightPartOnePages.length}'
      : 'Page ${page.pageNumber - takhtiEightPartOnePages.length} of ${takhtiEightPartTwoPages.length}';
}

class _TakhtiEightScreen extends _PagedTakhtiScreen with _MaddahAndLeenPages {
  _TakhtiEightScreen(int activePageIndex)
    : super(
        takhtiNumber: 8,
        page: takhtiEightPages[activePageIndex],
        pageCount: takhtiEightPages.length,
        message: 'Let us practise Maddah and Leen sounds carefully.',
      );
}

class _TakhtiNineScreen extends _PagedTakhtiScreen {
  _TakhtiNineScreen(int activePageIndex)
    : super(
        takhtiNumber: 9,
        page: takhtiNinePages[activePageIndex],
        pageCount: takhtiNinePages.length,
        message: 'Read each clear word slowly and follow every harakat.',
      );
}

abstract class _ThreeColumnGrid extends StatelessWidget {
  const _ThreeColumnGrid({
    required this.page,
    required this.takhtiNumber,
    required this.itemByLessonId,
    required this.onItemTap,
    super.key,
  });

  final TakhtiPage page;
  double get spacing => AppSpacing.sm;
  double aspectRatio(List<TakhtiCell> cells) => 0.9;
  String get title;
  String get subtitle;
  final int takhtiNumber;
  final Map<String, QaidaPracticeItem> itemByLessonId;
  final ValueChanged<QaidaPracticeItem> onItemTap;

  @override
  Widget build(BuildContext context) {
    final cells = page.cells;
    final gap = spacing;
    final ratio = aspectRatio(cells);
    return _gridCard(
      title,
      subtitle,
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cells.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          childAspectRatio: ratio,
        ),
        itemBuilder: (context, index) {
          final cell = cells[index];
          final item = itemByLessonId[cell.id];
          return TakhtiTwoItemTile(
            cell: cell,
            item: item,
            takhtiNumber: takhtiNumber,
            onTap: item?.isClickable == true ? () => onItemTap(item!) : null,
          );
        },
      ),
    );
  }
}

class TakhtiSixPagedRows extends _ThreeColumnGrid {
  const TakhtiSixPagedRows({
    required super.page,
    required super.itemByLessonId,
    required super.onItemTap,
    required super.takhtiNumber,
    required this.title,
    required this.subtitle,
    super.key,
  });

  @override
  final String title;
  @override
  final String subtitle;
  @override
  double aspectRatio(List<TakhtiCell> cells) => 1.06;
}

class TakhtiSevenItemGrid extends _ThreeColumnGrid {
  const TakhtiSevenItemGrid({
    required super.page,
    required super.itemByLessonId,
    required super.onItemTap,
    super.key,
  }) : super(takhtiNumber: 7);

  @override
  String get title => 'Takhti 7';
  @override
  String get subtitle =>
      'Page ${page.pageNumber} of ${takhtiSevenPages.length}';
}

class TakhtiEightItemGrid extends _ThreeColumnGrid with _MaddahAndLeenPages {
  const TakhtiEightItemGrid({
    required super.page,
    required super.itemByLessonId,
    required super.onItemTap,
    super.key,
  }) : super(takhtiNumber: 8);
}

class TakhtiNineItemGrid extends _ThreeColumnGrid {
  const TakhtiNineItemGrid({
    required super.page,
    required super.itemByLessonId,
    required super.onItemTap,
    super.key,
  }) : super(takhtiNumber: 9);

  @override
  String get title => 'Takhti 9';
  @override
  String get subtitle => 'Page ${page.pageNumber} of ${takhtiNinePages.length}';

  @override
  double get spacing => AppSpacing.md;
  @override
  double aspectRatio(List<TakhtiCell> cells) =>
      _takhtiNineCardAspectRatio(cells);
}

class TakhtiTenItemGrid extends _ThreeColumnGrid {
  const TakhtiTenItemGrid({
    required super.page,
    required super.itemByLessonId,
    required super.onItemTap,
    super.key,
  }) : super(takhtiNumber: 10);

  @override
  String get title => 'Takhti 10';
  @override
  String get subtitle => 'Page ${page.pageNumber} of ${takhtiTenPages.length}';

  @override
  double get spacing => AppSpacing.md;
  @override
  double aspectRatio(List<TakhtiCell> cells) => 0.82;
}

class TakhtiPageNavigation extends StatelessWidget {
  const TakhtiPageNavigation({
    required this.activePageIndex,
    required this.pageCount,
    required this.onPageChanged,
    super.key,
  });

  final int activePageIndex;
  final int pageCount;
  final ValueChanged<int> onPageChanged;

  bool get canGoPrevious => activePageIndex > 0;
  bool get canGoNext => activePageIndex < pageCount - 1;

  @override
  Widget build(BuildContext context) {
    final previous = AppButton(
      label: 'Previous',
      onPressed: canGoPrevious
          ? () => onPageChanged(activePageIndex - 1)
          : null,
      iconData: Icons.chevron_left_rounded,
      variant: AppButtonVariant.outlined,
    );
    final next = AppButton(
      label: 'Next',
      onPressed: canGoNext ? () => onPageChanged(activePageIndex + 1) : null,
      iconData: Icons.chevron_right_rounded,
      variant: AppButtonVariant.filled,
    );
    final indicator = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Page ${activePageIndex + 1} of $pageCount',
          style: AppTextStyles.labelLarge(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < pageCount; index += 1)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index == activePageIndex
                      ? AppColors.primary
                      : AppColors.borderDefault,
                ),
              ),
          ],
        ),
      ],
    );
    return AppCard(
      backgroundColor: AppColors.surfaceLight,
      child: LayoutBuilder(
        builder: (context, bounds) {
          if (bounds.maxWidth >= 440 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.2) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: previous),
                  const SizedBox(width: AppSpacing.sm),
                  Center(child: indicator),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: next),
                ],
              ),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              indicator,
              const SizedBox(height: AppSpacing.sm),
              AppButtonGroup(
                axis: AppButtonGroup.forWidth(context, bounds.maxWidth),
                children: [previous, next],
              ),
            ],
          );
        },
      ),
    );
  }
}

Widget _gridCard(
  String title,
  String subtitle,
  Widget grid, {
  double padding = AppSpacing.lg,
}) => AppCard(
  padding: EdgeInsets.all(padding),
  backgroundColor: AppColors.surfaceLight,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.lg,
    children: [
      AppSectionHeader(
        title: title,
        subtitle: subtitle,
        icon: Icons.grid_view_rounded,
      ),
      Directionality(textDirection: TextDirection.rtl, child: grid),
    ],
  ),
);

class TakhtiTwoItemGrid extends StatelessWidget {
  const TakhtiTwoItemGrid({
    required this.page,
    required this.title,
    required this.subtitle,
    required this.takhtiNumber,
    this.itemByLessonId = const {},
    this.isPreview = false,
    this.previewActionLabel,
    this.canPreview,
    this.onPreviewTap,
    this.onItemTap,
    super.key,
  });

  final TakhtiPage page;
  final String title;
  final String subtitle;
  final int takhtiNumber;
  final Map<String, QaidaPracticeItem> itemByLessonId;
  final ValueChanged<QaidaPracticeItem>? onItemTap;
  final bool isPreview;
  final String? previewActionLabel;
  final bool Function(TakhtiCell)? canPreview;
  final ValueChanged<TakhtiCell>? onPreviewTap;

  @override
  Widget build(BuildContext context) {
    final cells = page.cells;
    final isTakhtiThree = takhtiNumber == 3;
    final isTakhtiFour = takhtiNumber == 4;
    final isTakhtiFive = takhtiNumber == 5;

    Widget tile(TakhtiCell cell) {
      final item = itemByLessonId[cell.id];
      final previewAvailable = canPreview?.call(cell) ?? true;
      return TakhtiTwoItemTile(
        cell: cell,
        item: item,
        takhtiNumber: takhtiNumber,
        isPreview: isPreview,
        previewAvailable: previewAvailable,
        previewActionLabel: previewActionLabel,
        onTap: isPreview
            ? (onPreviewTap == null || !previewAvailable
                  ? null
                  : () => onPreviewTap!(cell))
            : item?.isClickable == true && onItemTap != null
            ? () => onItemTap!(item!)
            : null,
      );
    }

    return _gridCard(
      title,
      subtitle,
      takhtiNumber >= 11
          ? LayoutBuilder(
              builder: (context, constraints) {
                const gap = AppSpacing.sm;
                final columns = (constraints.maxWidth / 110).floor().clamp(
                  1,
                  4,
                );
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final cell in cells)
                      SizedBox(
                        width:
                            cell.mainArabicDisplay.contains(' ') ||
                                cell.mainArabicDisplay.runes.length >= 14
                            ? constraints.maxWidth
                            : width,
                        height: 106,
                        child: tile(cell),
                      ),
                  ],
                );
              },
            )
          : GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cells.length,
              gridDelegate: isTakhtiThree
                  ? const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisExtent: 190,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                    )
                  : isTakhtiFour
                  ? const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 148,
                      mainAxisExtent: 148,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                    )
                  : isTakhtiFive
                  ? const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 148,
                      mainAxisExtent: 158,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                    )
                  : const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 164,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 1.08,
                    ),
              itemBuilder: (context, index) => tile(cells[index]),
            ),
      padding: isTakhtiThree || isTakhtiFour || isTakhtiFive
          ? AppSpacing.md
          : AppSpacing.lg,
    );
  }
}

class TakhtiTwoItemTile extends StatelessWidget {
  const TakhtiTwoItemTile({
    required this.cell,
    required this.item,
    required this.takhtiNumber,
    this.onTap,
    this.isPreview = false,
    this.previewAvailable = true,
    this.previewActionLabel,
    super.key,
  });

  final TakhtiCell cell;
  final QaidaPracticeItem? item;
  final int takhtiNumber;
  final VoidCallback? onTap;
  final bool isPreview;
  final bool previewAvailable;
  final String? previewActionLabel;

  @override
  Widget build(BuildContext context) {
    final status = _tileStatus(item);
    final marked = takhtiNumber >= 3 && takhtiNumber <= 5;
    final horizontal = takhtiNumber == 9 ? AppSpacing.sm : AppSpacing.md;
    final arabic = ConnectedQaidaArabic(
      cell: cell,
      locked: !isPreview && status == QaidaPracticeItemStatus.locked,
      takhtiNumber: takhtiNumber,
    );
    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      label: isPreview
          ? onTap == null
                ? '${previewAvailable ? 'Preview' : 'Reference audio unavailable'}: ${cell.mainArabicDisplay}'
                : '${previewActionLabel ?? 'Hear reference'}: ${cell.mainArabicDisplay}'
          : 'Takhti $takhtiNumber page ${cell.pageId}, row ${cell.row}, column ${cell.rtlColumn}',
      child: _tileFrame(
        status,
        onTap,
        [
          Expanded(
            child: Center(
              child: marked
                  ? arabic
                  : FittedBox(fit: BoxFit.scaleDown, child: arabic),
            ),
          ),
        ],
        padding: EdgeInsets.fromLTRB(
          horizontal,
          marked ? AppSpacing.sm : AppSpacing.md,
          horizontal,
          AppSpacing.md,
        ),
        emphasizeCurrent: !isPreview,
        previewColor: isPreview && previewActionLabel != null
            ? AppColors.primary
            : null,
        previewIcon: !isPreview
            ? null
            : previewActionLabel != null
            ? Icons.mic_none_rounded
            : previewAvailable
            ? Icons.volume_up_outlined
            : Icons.volume_off_outlined,
      ),
    );
  }
}

class ConnectedQaidaArabic extends StatelessWidget {
  const ConnectedQaidaArabic({
    required this.cell,
    required this.locked,
    required this.takhtiNumber,
    this.focused = false,
    super.key,
  });

  final TakhtiCell cell;
  final bool locked;
  final int takhtiNumber;
  final bool focused;

  static const focusedTextStyle = TextStyle(
    fontFamily: AppTextStyles.qaidaArabicFontFamily,
    fontFamilyFallback: AppTextStyles.qaidaArabicFontFallback,
    fontWeight: FontWeight.w400,
    fontSize: 128,
    height: 1.65,
    leadingDistribution: TextLeadingDistribution.even,
  );

  bool get emphasizeSpecialMarks => takhtiNumber == 7;
  bool get emphasizeMaddForms => takhtiNumber == 8;
  bool get emphasizeRevisionWords => takhtiNumber == 9;
  bool get emphasizeSukunPairs => takhtiNumber == 10;

  TextStyle _gridStyle(BuildContext context, bool protectHamza) {
    final (weight, size, height) = switch (takhtiNumber) {
      3 => (FontWeight.w400, _takhtiThreeArabicFontSize(cell), 1.34),
      4 => (FontWeight.w900, 58.0, 1.22),
      5 => (FontWeight.w400, _takhtiFiveArabicFontSize(cell), 1.36),
      7 => (FontWeight.w400, 58.0, 1.12),
      8 => (FontWeight.w500, 50.0, 1.18),
      9 || 10 => (FontWeight.w500, 58.0, 1.18),
      >= 11 => (FontWeight.w500, null, protectHamza ? 1.85 : 1.55),
      _ => (FontWeight.w900, null, 1.05),
    };
    return Theme.of(context).textTheme.displaySmall?.copyWith(
          fontFamily: AppTextStyles.qaidaArabicFontFamily,
          fontFamilyFallback: AppTextStyles.qaidaArabicFontFallback,
          fontWeight: weight,
          fontSize: size,
          height: height,
          leadingDistribution: takhtiNumber >= 11
              ? TextLeadingDistribution.even
              : null,
        ) ??
        AppTextStyles.displaySmall(context);
  }

  @override
  Widget build(BuildContext context) {
    final protectHamza =
        takhtiNumber >= 11 && cell.mainArabicDisplay.contains('ئ');
    final textStyle = focused
        ? focusedTextStyle
        : _gridStyle(context, protectHamza);
    final mainArabic = takhtiNumber == 5
        ? Text(
            cell.mainArabicDisplay,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: textStyle.copyWith(
              color: _qaidaDisplayColor(
                cell.semanticColorData.isEmpty
                    ? QaidaColorGroup.black
                    : cell.semanticColorData.first.colorGroup,
                locked,
              ),
            ),
          )
        : Text.rich(
            TextSpan(
              children: _connectedArabicSpans(
                cell,
                textStyle,
                locked,
                byRune: takhtiNumber >= 7,
                protectHamza: protectHamza,
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            softWrap: false,
            overflow: TextOverflow.visible,
          );

    if (takhtiNumber != 3 || cell.helperGlyphs.isEmpty) {
      return mainArabic;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          mainArabic,
          const SizedBox(height: 2),
          _TakhtiGuideGlyphRow(glyphs: cell.helperGlyphs, locked: locked),
        ],
      ),
    );
  }
}

class _TakhtiGuideGlyphRow extends StatelessWidget {
  const _TakhtiGuideGlyphRow({required this.glyphs, required this.locked});

  final List<TakhtiHelperGlyph> glyphs;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          for (final glyph in glyphs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                glyph.text,
                style: TextStyle(
                  fontFamily: AppTextStyles.qaidaArabicFontFamily,
                  fontFamilyFallback: AppTextStyles.qaidaArabicFontFallback,
                  fontSize: 18,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: _qaidaDisplayColor(glyph.colorGroup, locked),
                ),
                textDirection: TextDirection.rtl,
              ),
            ),
        ],
      ),
    );
  }
}

List<TextSpan> _connectedArabicSpans(
  TakhtiCell cell,
  TextStyle textStyle,
  bool locked, {
  required bool byRune,
  required bool protectHamza,
}) {
  final runes = cell.mainArabicDisplay.runes.toList();
  final spans = <TextSpan>[];
  for (var start = 0; start < runes.length;) {
    var end = start + 1;
    final joinHamza = protectHamza && runes[start] == 0x0626;
    if (!byRune || joinHamza) {
      while (end < runes.length && _isArabicCombiningMark(runes[end])) {
        end++;
      }
    }
    if (joinHamza) {
      // Amiri can paint the hamza into the next joined letter's color run.
      if (end < runes.length &&
          String.fromCharCode(runes[end]).trim().isNotEmpty) {
        end++;
        while (end < runes.length && _isArabicCombiningMark(runes[end])) {
          end++;
        }
      }
    }
    final colors = cell.semanticColorData;
    final colorGroup = colors.isEmpty
        ? QaidaColorGroup.black
        : (colors.elementAtOrNull(byRune ? start : spans.length) ?? colors.last)
              .colorGroup;
    spans.add(
      TextSpan(
        text: String.fromCharCodes(runes, start, end),
        style: textStyle.copyWith(
          color: _qaidaDisplayColor(colorGroup, locked),
        ),
      ),
    );
    start = end;
  }
  return spans;
}

Color _qaidaDisplayColor(QaidaColorGroup colorGroup, bool locked) {
  return locked
      ? QaidaHurufColorResolver.mutedHurufColorForLockedState(colorGroup)
      : QaidaHurufColorResolver.hurufColorForGroup(colorGroup);
}

int _letterCount(TakhtiCell cell) {
  var count = 0;
  for (final rune in cell.mainArabicDisplay.runes) {
    if (count == 0 || !_isArabicCombiningMark(rune)) count++;
  }
  return count;
}

double _takhtiThreeArabicFontSize(TakhtiCell cell) =>
    switch (_letterCount(cell)) {
      <= 1 => 64,
      2 => 60,
      3 => 56,
      _ => 48,
    };

double _takhtiFiveArabicFontSize(TakhtiCell cell) =>
    cell.mainArabicDisplay.runes.length > 2 ? 44 : 48;

double _takhtiNineCardAspectRatio(List<TakhtiCell> cells) {
  var ratio = 0.86;
  for (final cell in cells) {
    final length = _letterCount(cell);
    if (length >= 7) return 0.68;
    if (length == 6) ratio = 0.76;
  }
  return ratio;
}

bool _isArabicCombiningMark(int rune) {
  return rune == 0x0670 || (rune >= 0x064B && rune <= 0x065F);
}

class LessonProgressHeader extends StatelessWidget {
  const LessonProgressHeader({
    this.childId,
    required this.progress,
    required this.practiceItems,
    super.key,
  });

  final String? childId;
  final LessonProgress progress;
  final List<QaidaPracticeItem> practiceItems;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.surfaceLight,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (childId != null && practiceItems.isNotEmpty)
                TakhtiJourneyMarker(
                  childId: childId,
                  number: practiceItems.first.takhtiNumber,
                )
              else
                const Icon(
                  Icons.map_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Current item',
                  style: AppTextStyles.titleSmall(context),
                ),
              ),
              Text(
                '${progress.safeIndex + 1} of ${progress.totalItems}',
                style: AppTextStyles.labelMedium(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: StepProgressBar(
              key: ValueKey((childId, practiceItems.firstOrNull?.takhtiNumber)),
              minHeight: 10,
              value: progress.progressValue,
              semanticsLabel: 'Current item',
              color: AppColors.primary,
              backgroundColor: AppColors.skyLight,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Completed items have a check. Upcoming items unlock in order.',
            style: AppTextStyles.bodySmall(context),
          ),
        ],
      ),
    );
  }
}

class QariGuideCard extends StatelessWidget {
  const QariGuideCard({required this.guide, required this.message, super.key});

  final QariGuide guide;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.primaryContainer,
      borderColor: Colors.transparent,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: const QariMascot(height: 72, width: 72, portrait: true),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(guide.name, style: AppTextStyles.titleSmall(context)),
                const SizedBox(height: AppSpacing.xs),
                Text(message, style: AppTextStyles.bodyMedium(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class QaidaItemGrid extends StatelessWidget {
  const QaidaItemGrid({
    required this.items,
    required this.onItemTap,
    super.key,
  });

  final List<QaidaPracticeItem> items;
  final ValueChanged<QaidaPracticeItem> onItemTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      backgroundColor: AppColors.surfaceLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSmall(context).copyWith(
                fontFamily: AppTextStyles.qaidaArabicFontFamily,
                fontFamilyFallback: AppTextStyles.qaidaArabicFontFallback,
                fontWeight: FontWeight.w400,
                color: AppColors.primaryDark,
                height: 1.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Directionality(
            textDirection: TextDirection.rtl,
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 148,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio:
                    0.92 /
                    MediaQuery.textScalerOf(
                      context,
                    ).scale(1).clamp(1.0, double.infinity),
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return QaidaItemTile(
                  item: item,
                  onTap: item.isClickable ? () => onItemTap(item) : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

QaidaPracticeItemStatus _tileStatus(QaidaPracticeItem? item) {
  final status = item?.status ?? QaidaPracticeItemStatus.locked;
  return status == QaidaPracticeItemStatus.locked &&
          item?.isDevelopmentUnlocked == true
      ? QaidaPracticeItemStatus.scheduledNext
      : status;
}

Widget _tileFrame(
  QaidaPracticeItemStatus status,
  VoidCallback? onTap,
  List<Widget> children, {
  EdgeInsets padding = const EdgeInsets.all(AppSpacing.md),
  bool emphasizeCurrent = false,
  IconData? previewIcon,
  Color? previewColor,
}) {
  final style = _QaidaTileStateStyle.fromStatus(status);
  final radius = BorderRadius.circular(AppRadius.lg);
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Ink(
        padding: padding,
        decoration: BoxDecoration(
          color: previewIcon == null
              ? style.backgroundColor
              : AppColors.surfaceLight,
          borderRadius: radius,
          border: Border.all(
            color: style.borderColor,
            width: emphasizeCurrent && status == QaidaPracticeItemStatus.current
                ? 2
                : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Icon(
                previewIcon ?? style.icon,
                color: previewColor ?? style.iconColor,
                size: 20,
              ),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class _QaidaTileStateStyle {
  const _QaidaTileStateStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
  });

  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;

  factory _QaidaTileStateStyle.fromStatus(QaidaPracticeItemStatus status) {
    return switch (status) {
      QaidaPracticeItemStatus.completed => const _QaidaTileStateStyle(
        backgroundColor: AppColors.successContainer,
        borderColor: AppColors.success,
        icon: Icons.check_circle_rounded,
        iconColor: AppColors.success,
      ),
      QaidaPracticeItemStatus.skipped => const _QaidaTileStateStyle(
        backgroundColor: AppColors.errorContainer,
        borderColor: AppColors.error,
        icon: Icons.skip_next_rounded,
        iconColor: AppColors.error,
      ),
      QaidaPracticeItemStatus.current => const _QaidaTileStateStyle(
        backgroundColor: AppColors.primaryContainer,
        borderColor: AppColors.primary,
        icon: Icons.radio_button_checked_rounded,
        iconColor: AppColors.primary,
      ),
      QaidaPracticeItemStatus.scheduledNext => const _QaidaTileStateStyle(
        backgroundColor: AppColors.skyLight,
        borderColor: AppColors.sky,
        icon: Icons.schedule_rounded,
        iconColor: AppColors.primary,
      ),
      QaidaPracticeItemStatus.locked => const _QaidaTileStateStyle(
        backgroundColor: AppColors.surface,
        borderColor: AppColors.surfaceDark,
        icon: Icons.lock_outline_rounded,
        iconColor: AppColors.textMuted,
      ),
    };
  }
}

class QaidaItemTile extends StatelessWidget {
  const QaidaItemTile({required this.item, this.onTap, super.key});

  final QaidaPracticeItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = _tileStatus(item);
    final locked = status == QaidaPracticeItemStatus.locked;
    final hurufColor = _qaidaDisplayColor(item.hurufColorGroup, locked);
    final transliterationColor =
        QaidaHurufColorResolver.transliterationColorForGroup(
          item.hurufColorGroup,
        );

    return _tileFrame(status, onTap, [
      const Spacer(),
      Text(
        item.arabicText,
        textAlign: TextAlign.center,
        style:
            Theme.of(context).textTheme.displaySmall?.copyWith(
              fontFamily: AppTextStyles.qaidaArabicFontFamily,
              fontFamilyFallback: AppTextStyles.qaidaArabicFontFallback,
              color: hurufColor,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ) ??
            AppTextStyles.displaySmall(context),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        item.displayLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.labelMedium(context).copyWith(
          color: locked
              ? transliterationColor.withValues(alpha: 0.74)
              : transliterationColor,
          fontWeight: FontWeight.w800,
        ),
      ),
      const Spacer(),
    ]);
  }
}
