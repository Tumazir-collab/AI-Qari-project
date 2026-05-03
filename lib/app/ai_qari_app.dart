import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/signup_screen.dart';
import '../features/family/screens/child_profile_form_screen.dart';
import '../features/family/screens/family_dashboard_screen.dart';
import '../features/family/screens/family_settings_screen.dart';
import '../features/family/screens/study_planner_screen.dart';
import '../features/lessons/models/lesson_launch.dart';
import '../features/lessons/screens/lesson_content_screen.dart';
import '../features/lessons/screens/lesson_preparation_screen.dart';
import 'app_routes.dart';
import 'app_theme.dart';
import 'auth_gate.dart';

class AiQariApp extends StatelessWidget {
  const AiQariApp({required this.startupError, super.key});

  final String? startupError;

  @override
  Widget build(BuildContext context) {
    final appTitle = AppConfig.appName;

    if (startupError != null) {
      return MaterialApp(
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Authentication service unavailable',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not initialize Supabase with the current credentials.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    startupError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!AppConfig.isConfigured) {
      final missing = AppConfig.missingConfigMessage;
      return MaterialApp(
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Configuration required',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Missing environment variables: $missing',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Run the app with --dart-define for SUPABASE_URL and SUPABASE_ANON_KEY.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!Supabase.instance.isInitialized) {
      return MaterialApp(
        title: appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Center(child: Text('Connecting to authentication service...')),
        ),
      );
    }

    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
      routes: {
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.signup: (_) => const SignupScreen(),
        AppRoutes.home: (_) => const FamilyDashboardScreen(),
        AppRoutes.addChild: (_) => const ChildProfileFormScreen(),
        AppRoutes.familySettings: (_) => const FamilySettingsScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.editChild) {
          final childId = settings.arguments as String?;
          return MaterialPageRoute<void>(
            builder: (_) => ChildProfileFormScreen(childId: childId),
          );
        }
        if (settings.name == AppRoutes.studyPlanner) {
          final childId = settings.arguments as String?;
          if (childId != null) {
            return MaterialPageRoute<void>(
              builder: (_) => StudyPlannerScreen(childId: childId),
            );
          }
        }
        if (settings.name == AppRoutes.lessonPreparation) {
          final launch = settings.arguments as LessonLaunch?;
          if (launch != null) {
            return MaterialPageRoute<void>(
              builder: (_) => LessonPreparationScreen(launch: launch),
            );
          }
        }
        if (settings.name == AppRoutes.lessonContent) {
          final launch = settings.arguments as LessonLaunch?;
          if (launch != null) {
            return MaterialPageRoute<void>(
              builder: (_) => LessonContentScreen(launch: launch),
            );
          }
        }
        return null;
      },
    );
  }
}
