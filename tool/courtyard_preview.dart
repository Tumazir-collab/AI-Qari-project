import 'package:ai_qari_project/app/branded_splash_screen.dart';
import 'package:ai_qari_project/core/learning_date.dart';
import 'package:ai_qari_project/features/family/widgets/learner_chooser.dart';
import 'package:ai_qari_project/shared/widgets/layout/courtyard_home_header.dart';
import 'package:ai_qari_project/shared/widgets/layout/app_scroll_behavior.dart';
// flutter run -t tool/courtyard_preview.dart --dart-define=PREVIEW_SCREEN=learn
import 'dart:async';
import 'package:ai_qari_project/features/auth/screens/login_screen.dart';
import 'package:ai_qari_project/features/auth/screens/signup_screen.dart';
import 'package:ai_qari_project/features/auth/screens/reset_password_screen.dart';
import 'package:ai_qari_project/features/auth/services/auth_service.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/family/screens/child_profile_form_screen.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/screens/learning_history_screen.dart';
import 'package:ai_qari_project/features/family/models/study_routine.dart';
import 'package:ai_qari_project/features/family/models/study_planner_state.dart';
import 'package:ai_qari_project/features/family/services/study_planner_service.dart';
import 'package:ai_qari_project/features/family/services/learning_history_service.dart';
import 'package:ai_qari_project/features/family/view_models/study_planner_view_models.dart';
import 'package:ai_qari_project/features/lessons/screens/takhti_completion_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/app/main_shell_screen.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_dashboard_state.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/models/learner_rewards_summary.dart';
import 'package:ai_qari_project/features/family/models/study_plan_item.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/child_checklist_item.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/learner_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_launch.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_preparation_state.dart';
import 'package:ai_qari_project/features/lessons/models/lesson_session.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_takhti.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:ai_qari_project/features/lessons/screens/focused_practice_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_preparation_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/lesson_content_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/takhti_preview_screen.dart';
import 'package:ai_qari_project/features/lessons/screens/today_lesson_completed_screen.dart';
import 'package:ai_qari_project/features/lessons/services/audio_recording_service.dart';
import 'package:ai_qari_project/features/lessons/services/learner_curriculum_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_assessment_service.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/features/lessons/view_models/lesson_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';

const previewChild = ChildProfile(
  id: 'preview-amina',
  parentId: 'preview',
  displayName: 'Amina',
  learningPace: LearningPace.standard,
  currentTakhti: 2,
  masteryThreshold: 80,
  isActive: true,
);
const previewSibling = ChildProfile(
  id: 'preview-yusuf',
  parentId: 'preview',
  displayName: 'Yusuf',
  learningPace: LearningPace.standard,
  currentTakhti: 1,
  masteryThreshold: 80,
  isActive: true,
);
final previewLaunch = LessonLaunch(
  childId: previewChild.id,
  studyPlanItemId: 'preview-plan',
  takhtiNumber: 1,
  lessonDate: DateTime(2026, 9, 29),
  status: StudyPlanItemStatus.scheduled,
);
final previewWeek = List.generate(7, (i) {
  final today = DateTime.now().toUtc().add(const Duration(hours: 5));
  final date = DateTime(today.year, today.month, today.day);
  final monday = date.subtract(Duration(days: date.weekday - 1));
  final day = monday.add(Duration(days: i));
  return LearnerStudyDay(
    date: day,
    status: day.isAfter(date)
        ? 'future'
        : day == date
        ? 'pending'
        : 'practiced',
  );
});
final previewFamily = FamilyDashboardState(
  settings: FamilySettings.defaults('preview'),
  parentName: 'Faisal',
  children: const [previewChild, previewSibling],
  selectedChildId: previewChild.id,
  learningSummaries: {
    previewChild.id: ChildLearningSummary(
      childId: previewChild.id,
      scheduledCount: 12,
      completedCount: 8,
      missedCount: 0,
      pronunciation: ChildPronunciationSummary(
        attemptCount: 10,
        passedCount: 8,
        retryCount: 2,
        latestResult: PronunciationResult.fromJson({
          'id': 'preview-result',
          'attempt_id': 'preview-attempt',
          'parent_id': 'preview',
          'child_id': previewChild.id,
          'accuracy_score': 82,
          'fluency_score': 82,
          'completeness_score': 100,
          'pronunciation_score': 82,
          'passed': true,
          'provider': 'modal_ensemble',
          'provider_payload': {'combined_verdict': 'match'},
          'feedback': 'Sample assessment result',
        }),
      ),
      rewards: LearnerRewardsSummary(
        week: previewWeek,
        totalStars: 12,
        firstStep: true,
        bestStreak: 5,
        currentStreak: 3,
        hasActiveRoutine: true,
        todayStatus: 'pending',
        masteredTakhtis: [1],
      ),
      nextPlanItem: StudyPlanItem(
        id: 'preview-plan',
        routineId: 'preview-routine',
        childId: previewChild.id,
        parentId: 'preview',
        takhtiNumber: 2,
        lessonDate: DateUtils.dateOnly(DateTime.now()),
        sessionTime: '17:00:00',
        sessionMinutes: 30,
        reminderMinutesBefore: 30,
        status: StudyPlanItemStatus.scheduled,
      ),
    ),
    previewSibling.id: ChildLearningSummary(
      childId: previewSibling.id,
      scheduledCount: 0,
      completedCount: 0,
      missedCount: 0,
      rewards: const LearnerRewardsSummary(),
    ),
  },
);
final previewClient = SupabaseClient(
  'http://127.0.0.1:9',
  'preview-only',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CourtyardPreview());
}

class CourtyardPreview extends StatefulWidget {
  const CourtyardPreview({this.initialScreen, super.key});
  final String? initialScreen;
  @override
  State<CourtyardPreview> createState() => _CourtyardPreviewState();
}

class _CourtyardPreviewState extends State<CourtyardPreview> {
  Widget _previewSurface(Widget surface) =>
      !const bool.fromEnvironment('PREVIEW_CONTROLS')
      ? surface
      : Stack(
          children: [
            Positioned.fill(child: surface),
            Positioned(
              top: 4,
              right: 4,
              child: SafeArea(
                child: Material(
                  color: Colors.transparent,
                  child: PopupMenuButton<String>(
                    tooltip: 'Preview screen',
                    icon: const Icon(Icons.tune),
                    onSelected: (value) => setState(() => _screen = value),
                    itemBuilder: (_) => [
                      for (final screen in screens)
                        PopupMenuItem(value: screen, child: Text(screen)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
  static const screens = [
    'parent',
    'learn',
    'practice',
    'lesson',
    'preparation',
    'preview',
    'completion',
    'stars',
    'plan',
    'progress',
    'settings',
    'profile',
    'learner-edit',
    'login',
    'signup',
    'reset',
    'takhti-completion',
  ];
  String _screen = const String.fromEnvironment(
    'PREVIEW_SCREEN',
    defaultValue: 'parent',
  );
  Timer? _cycle;
  final _cycleScreens = const bool.fromEnvironment('PREVIEW_REQUESTED_SCREENS')
      ? const ['parent', 'learn', 'stars', 'preparation']
      : screens;
  @override
  void initState() {
    super.initState();
    if (const bool.fromEnvironment('PREVIEW_CYCLE')) {
      _cycle = Timer.periodic(
        const Duration(seconds: 12),
        (_) => setState(
          () => _screen =
              _cycleScreens[(_cycleScreens.indexOf(_screen) + 1) %
                  _cycleScreens.length],
        ),
      );
    }
  }

  @override
  void dispose() {
    _cycle?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = widget.initialScreen ?? _screen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(seconds: 1), () {
        if (mounted && _screen == screen) debugPrint('COURTYARD_FRAME:$screen');
      });
    });
    final surface = switch (screen) {
      'splash' => const BrandedSplashScreen(),
      'defaults' => LearningDefaultsScreen(settings: previewFamily.settings),
      'learner-settings' => const LearnerSettingsScreen(),
      'account' => const MainShellScreen(
        initialDestination: AppMainDestination.settings,
      ),
      'learn' => const MainShellScreen(
        initialDestination: AppMainDestination.learn,
      ),
      'stars' => const MainShellScreen(
        initialDestination: AppMainDestination.stars,
      ),
      'practice' => FocusedPracticeScreen(
        launch: FocusedPracticeLaunch(
          lessonLaunch: previewLaunch,
          practiceItems: catalogPracticeItems(1),
          selectedIndex: 0,
          currentIndex: 0,
          childName: 'Amina',
          learningPace: LearningPace.standard,
          qariGuide: QariGuide.tumazir,
          masteryThreshold: 80,
          maxAttempts: 3,
        ),
        audioService: PreviewAudio(),
      ),
      'preparation' => LessonPreparationScreen(launch: previewLaunch),
      'lesson' => LessonContentScreen(launch: previewLaunch),
      'preview' => const TakhtiPreviewScreen(
        launch: TakhtiPreviewLaunch(childId: 'preview-amina', takhtiNumber: 2),
      ),
      'completion' => TodayLessonCompletedScreen(
        launch: TodayLessonCompletedLaunch(
          lessonLaunch: previewLaunch,
          childName: 'Amina',
          qariGuide: QariGuide.tumazir,
          completedScheduledItems: 5,
          totalScheduledItems: 5,
          retryCount: 1,
          todayItemIds: const [],
        ),
      ),
      'plan' => const MainShellScreen(
        initialDestination: AppMainDestination.studyPlan,
      ),
      'progress' => Scaffold(
        appBar: AppBar(
          toolbarHeight: BrandedPageTitle.toolbarHeight(context),
          title: const BrandedPageTitle('Progress'),
        ),
        body: Column(
          children: [
            const LearnerChooser(),
            Expanded(
              child: LearningHistoryScreen(
                childId: previewChild.id,
                service: PreviewHistory(),
                embedded: true,
              ),
            ),
          ],
        ),
        bottomNavigationBar: AppMainNavigationBar(
          selectedDestination: AppMainDestination.progress,
          onDestinationSelected: (_) {},
        ),
      ),
      'settings' => const FamilySettingsScreen(),
      'profile' => const ChildProfileFormScreen(),
      'learner-edit' => const ChildProfileFormScreen(childId: 'preview-amina'),
      'login' => const LoginScreen(),
      'signup' => const SignupScreen(),
      'reset' => const ResetPasswordScreen(),
      'takhti-completion' => TakhtiCompletionScreen(
        launch: TakhtiCompletionLaunch(
          lessonLaunch: previewLaunch,
          childName: 'Amina',
          qariGuide: QariGuide.tumazir,
          completedItems: 30,
          totalItems: 30,
          totalAttempts: 40,
          averageScore: 82,
          weakLetters: const [],
          newReward: const LearnerRewardGrant(
            id: 'sample-reward',
            stars: 3,
            kind: 'takhti_mastery',
          ),
        ),
      ),
      _ => const MainShellScreen(),
    };
    return ProviderScope(
      key: ValueKey(screen),
      overrides: [
        familyDashboardProvider.overrideWith(PreviewDashboard.new),
        learnerRewardWeekProvider.overrideWith(
          (ref, childId) async => previewWeek,
        ),
        studyPlannerServiceProvider.overrideWithValue(PreviewPlanner()),
        currentUserEmailProvider.overrideWithValue('parent@example.com'),
        authServiceProvider.overrideWithValue(
          AuthService(client: previewClient),
        ),
        learnerCurriculumServiceProvider.overrideWithValue(PreviewCurriculum()),
        lessonAssessmentServiceProvider.overrideWithValue(PreviewAssessment()),
        lessonServiceProvider.overrideWithValue(PreviewLessons()),
      ],
      child: MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        title: 'AI.QARI design preview',
        builder: (context, child) =>
            !const bool.fromEnvironment('PREVIEW_BANNER', defaultValue: true)
            ? child!
            : ColoredBox(
                color: AppColors.appBackground,
                child: Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Material(
                        color: AppColors.secondaryContainer,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              'Design preview · sample data · $screen',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: child!,
                      ),
                    ),
                  ],
                ),
              ),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => _previewSurface(surface),
        ),
        onGenerateInitialRoutes: (_) => [
          if (!const [
            'parent',
            'account',
            'learn',
            'stars',
            'plan',
            'progress',
            'login',
            'signup',
          ].contains(screen))
            MaterialPageRoute<void>(builder: (_) => const MainShellScreen()),
          MaterialPageRoute<void>(builder: (_) => _previewSurface(surface)),
        ],
      ),
    );
  }
}

class PreviewDashboard extends FamilyDashboardViewModel {
  @override
  Future<FamilyDashboardState> build() async => previewFamily;
}

class PreviewCurriculum extends LearnerCurriculumService {
  PreviewCurriculum() : super(client: previewClient);
  @override
  Future<LearnerCurriculum> fetch(String childId) async => LearnerCurriculum(
    currentTakhti: 2,
    takhtis: [
      for (var n = 1; n <= 10; n++)
        TakhtiProgress(
          number: n,
          totalItems: catalogItemCounts[n]!,
          masteredItems: n == 1 ? catalogItemCounts[1]! : 0,
          mastered: n == 1,
        ),
    ],
  );
  @override
  Future<LessonLaunch?> launchLesson(String childId) async => LessonLaunch(
    childId: childId,
    studyPlanItemId: previewLaunch.studyPlanItemId,
    takhtiNumber: 2,
    lessonDate: previewLaunch.lessonDate,
    status: previewLaunch.status,
  );
  @override
  Future<List<Map<String, dynamic>>> revisionItems(
    String childId, {
    int? takhti,
    int offset = 0,
  }) async => !const bool.fromEnvironment('PREVIEW_PRACTICE_ITEMS')
      ? []
      : [
          for (final item in catalogPracticeItems(
            takhti ?? 1,
          ).skip(offset).take(12))
            {
              'item_id': item.id,
              'display_text': item.arabicText,
              'takhti_number': item.takhtiNumber,
            },
        ];
}

class PreviewAssessment extends LessonAssessmentService {
  PreviewAssessment() : super(client: previewClient);
  @override
  Future<PronunciationResult?> recoverLatest({
    required String childId,
    required String studyPlanItemId,
    required String practiceItemId,
    String? expectedReference,
    bool retryIncomplete = true,
  }) async => null;
}

class PreviewAudio extends AudioRecordingService {
  @override
  Future<MicrophonePermissionState> get permissionState async =>
      MicrophonePermissionState.granted;
  @override
  Future<MicrophonePermissionState> requestPermission() async =>
      MicrophonePermissionState.denied;
}

class PreviewLessons extends LessonService {
  PreviewLessons() : super(client: previewClient);
  @override
  Future<LessonPreparationState> fetchPreparation(
    LessonLaunch launch,
  ) async => LessonPreparationState(
    launch: launch,
    child: previewChild,
    takhti: QaidaTakhti(
      takhtiNumber: launch.takhtiNumber,
      title: 'Takhti ${launch.takhtiNumber}',
      description: launch.takhtiNumber == 1
          ? 'Arabic letters'
          : 'Joining letters',
      isActive: true,
    ),
    lessonItems: catalogLessonItems(launch.takhtiNumber),
    lessonSession: LessonSession(
      id: 'preview-session',
      childId: previewChild.id,
      studyPlanItemId: launch.studyPlanItemId,
      takhtiNumber: launch.takhtiNumber,
      scheduledDate: launch.lessonDate,
      scheduledItemIds: [
        for (final item in catalogPracticeItems(launch.takhtiNumber)) item.id,
      ],
      completedItemIds: [catalogPracticeItems(launch.takhtiNumber).first.id],
      currentItemId: catalogPracticeItems(launch.takhtiNumber)[1].id,
      status: LessonSessionStatus.inProgress,
    ),
    maxAttempts: 3,
    checklistItems: [
      for (final entry in [
        'Find a quiet place',
        'Sit comfortably',
        'Get ready to listen',
      ].asMap().entries)
        ChildChecklistItem(
          id: 'preview-check-${entry.key}',
          parentId: 'preview',
          childId: previewChild.id,
          label: entry.value,
          sortOrder: entry.key,
          isActive: true,
        ),
    ],
  );
}

class PreviewPlanner extends StudyPlannerService {
  PreviewPlanner() : super(client: previewClient);
  @override
  Future<StudyPlannerState> fetchPlanner(String childId) async {
    final today = DateUtils.dateOnly(DateTime.now());
    return StudyPlannerState(
      child: previewChild,
      routine: const StudyRoutine(
        id: 'preview-routine',
        childId: 'preview-amina',
        parentId: 'preview',
        studyDays: [1, 3, 5],
        sessionTime: '17:00:00',
        sessionMinutes: 30,
        reminderMinutesBefore: 30,
        isActive: true,
      ),
      planItems: [
        for (var n = 0; n < 5; n++)
          StudyPlanItem(
            id: 'preview-plan-$n',
            routineId: 'preview-routine',
            childId: childId,
            parentId: 'preview',
            takhtiNumber: 2,
            lessonDate: today.add(Duration(days: n)),
            sessionTime: '17:00:00',
            sessionMinutes: 30,
            reminderMinutesBefore: 30,
            status: StudyPlanItemStatus.scheduled,
          ),
      ],
    );
  }
}

class PreviewHistory extends LearningHistoryService {
  PreviewHistory() : super(client: previewClient);
  @override
  Future<LearnerRewardsSummary?> rewards(String childId) async =>
      previewFamily.summaryFor(previewChild.id).rewards;
  @override
  Future<Map<String, dynamic>> summary(String childId, DateTime? since) async =>
      {
        'completed_sessions': 8,
        'mastered_takhtis': 1,
        'assessed_attempts': 12,
        'passed_attempts': 10,
        'average_score': 82,
        'suggested_letters': <String>[],
        'daily': [
          {'day': '2026-09-27', 'samples': 4, 'average': 78},
          {'day': '2026-09-28', 'samples': 4, 'average': 82},
          {'day': '2026-09-29', 'samples': 4, 'average': 86},
        ],
      };
  @override
  Future<LearningHistoryPage> fetchPage({
    required String childId,
    required HistoryKind kind,
    DateTime? since,
    int offset = 0,
  }) async => LearningHistoryPage(
    hasMore: false,
    rows: [
      if (kind == HistoryKind.sessions)
        for (var n = 0; n < 3; n++)
          {
            'id': 'sample-$n',
            'takhti_number': 2,
            'lesson_date': LearningDate.iso(
              LearningDate.addDays(LearningDate.today(), -n),
            ),
            'attendance_status': 'completed',
            'session_status': 'completed',
            'started_at': LearningDate.startUtc(
              LearningDate.addDays(LearningDate.today(), -n),
            ).add(const Duration(hours: 17)).toIso8601String(),
            'completed_at': LearningDate.startUtc(
              LearningDate.addDays(LearningDate.today(), -n),
            ).add(const Duration(hours: 17, minutes: 20)).toIso8601String(),
            'scheduled_items': 5,
            'completed_items': 5,
          }
      else
        {
          'id': 'sample-attempt',
          'takhti_number': 2,
          'display_text': 'ا',
          'created_at': '2026-09-29T17:00:00Z',
          'status': 'assessed',
          'provider': 'modal_ensemble',
          'provider_payload': {'combined_verdict': 'match'},
          'pronunciation_score': 82,
          'passed': true,
          'feedback': 'Sample feedback',
        },
    ],
  );
}
