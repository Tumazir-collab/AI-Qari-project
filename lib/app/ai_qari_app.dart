import '../shared/widgets/layout/app_scroll_behavior.dart';
import 'app_navigation.dart';
import '../features/lessons/screens/pronunciation_check_screen.dart';
import '../features/lessons/services/local_pronunciation_service.dart';
import '../features/lessons/screens/takhti_preview_screen.dart';
import '../features/lessons/models/learner_curriculum.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/signup_screen.dart';
import '../features/family/screens/child_profile_form_screen.dart';
import '../features/family/screens/family_settings_screen.dart';
import '../features/lessons/models/lesson_assessment_launch.dart';
import '../features/lessons/models/focused_practice_launch.dart';
import '../features/lessons/models/lesson_launch.dart';
import '../features/lessons/screens/focused_practice_screen.dart';
import '../features/lessons/screens/lesson_content_screen.dart';
import '../features/lessons/screens/lesson_preparation_screen.dart';
import '../features/lessons/screens/module6_assessment_screen.dart';
import '../features/lessons/screens/takhti_completion_screen.dart';
import '../features/lessons/screens/today_lesson_completed_screen.dart';
import '../features/lessons/widgets/takhti_journey_marker.dart';
import '../shared/index.dart';
import 'app_routes.dart';
import 'app_theme.dart';
import 'auth_gate.dart';
import 'branded_splash_screen.dart';

class AiQariApp extends StatelessWidget {
  const AiQariApp({required this.startupError, super.key});

  final String? startupError;

  @override
  Widget build(BuildContext context) {
    final appTitle = AppConfig.appName;

    if (startupError != null) {
      return MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: StartupStateScreen(
          title: 'Authentication service unavailable',
          message:
              'Could not initialize Supabase with the current credentials.',
          detail: startupError,
          icon: Icons.cloud_off_outlined,
        ),
      );
    }

    if (!AppConfig.isConfigured) {
      final missing = AppConfig.missingConfigMessage;
      return MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: StartupStateScreen(
          title: 'Configuration required',
          message:
              'Missing environment variables: $missing\nRun the app with --dart-define for SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.',
          icon: Icons.settings_suggest_outlined,
        ),
      );
    }

    if (!Supabase.instance.isInitialized) {
      return MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const BrandedSplashScreen(),
      );
    }

    return MaterialApp(
      scrollBehavior: const AppScrollBehavior(),
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
      routes: {
        if (LocalPronunciationService.enabled)
          AppRoutes.pronunciationCheck: (_) =>
              const ParentRouteGate(child: PronunciationCheckScreen()),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.signup: (_) => const SignupScreen(),
        AppRoutes.home: (_) => const AuthGate(),
        AppRoutes.addChild: (_) =>
            const ParentRouteGate(child: ChildProfileFormScreen()),
        AppRoutes.familySettings: (_) =>
            const ParentRouteGate(child: FamilySettingsScreen()),
      },
      onGenerateRoute: (settings) {
        final destination = switch (settings.name) {
          AppRoutes.learningHistory => AppMainDestination.progress,
          AppRoutes.studyPlanner => AppMainDestination.studyPlan,
          AppRoutes.learn => AppMainDestination.learn,
          AppRoutes.practice => AppMainDestination.practice,
          _ => null,
        };
        if (destination != null) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => ShellDestinationRedirect(
              destination: destination,
              childId: settings.arguments as String?,
            ),
          );
        }
        if (settings.name == AppRoutes.takhtiPreview &&
            settings.arguments is TakhtiPreviewLaunch) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => TakhtiPreviewScreen(
              launch: settings.arguments as TakhtiPreviewLaunch,
            ),
          );
        }
        if (settings.name == AppRoutes.editChild) {
          final childId = settings.arguments as String?;
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => ParentRouteGate(
              child: ChildProfileFormScreen(childId: childId),
            ),
          );
        }
        if (settings.name == AppRoutes.lessonPreparation ||
            settings.name == AppRoutes.lessonPreparationSettings) {
          final launch = settings.arguments as LessonLaunch?;
          if (launch != null) {
            Widget builder(BuildContext _) =>
                settings.name == AppRoutes.lessonPreparationSettings
                ? ParentRouteGate(
                    child: LessonPreparationScreen(
                      launch: launch,
                      manage: true,
                    ),
                  )
                : LessonPreparationScreen(launch: launch);
            return settings.name == AppRoutes.lessonPreparationSettings
                ? MaterialPageRoute<void>(settings: settings, builder: builder)
                : LessonJourneyRoute<void>(
                    settings: settings,
                    builder: builder,
                  );
          }
        }
        if (settings.name == AppRoutes.lessonContent) {
          final launch = settings.arguments as LessonLaunch?;
          if (launch != null) {
            return LessonJourneyRoute<void>(
              settings: settings,
              builder: (_) => LessonContentScreen(launch: launch),
            );
          }
        }
        if (settings.name == AppRoutes.focusedPractice) {
          final launch = settings.arguments as FocusedPracticeLaunch?;
          if (launch != null) {
            return LessonJourneyRoute<FocusedPracticeOutcome>(
              settings: settings,
              builder: (_) => FocusedPracticeScreen(launch: launch),
            );
          }
        }
        if (settings.name == AppRoutes.takhtiCompletion) {
          final launch = settings.arguments as TakhtiCompletionLaunch?;
          if (launch != null) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => TakhtiCompletionScreen(launch: launch),
            );
          }
        }
        if (settings.name == AppRoutes.todayLessonCompleted) {
          final launch = settings.arguments as TodayLessonCompletedLaunch?;
          if (launch != null) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => TodayLessonCompletedScreen(launch: launch),
            );
          }
        }
        if (settings.name == AppRoutes.lessonAssessment) {
          final launch = settings.arguments as LessonAssessmentLaunch?;
          if (launch != null) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ParentRouteGate(
                child: Module6AssessmentScreen(launch: launch),
              ),
            );
          }
        }
        return null;
      },
    );
  }
}

class StartupStateScreen extends StatelessWidget {
  const StartupStateScreen({
    required this.title,
    required this.message,
    required this.icon,
    this.detail,
    this.compact = false,
    super.key,
  });

  final String title;
  final String message;
  final String? detail;
  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.authScreenPadding),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      AppAssets.splashMark,
                      height: compact ? 118 : 154,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Icon(icon, color: AppColors.primary, size: 32),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      title,
                      style: AppTextStyles.titleLarge(context),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      message,
                      style: AppTextStyles.bodyMedium(context),
                      textAlign: TextAlign.center,
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        detail!,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall(context),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
