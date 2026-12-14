import 'dart:async';
import '../features/explore/services/explore_audio.dart';
import '../features/explore/services/prayer_service.dart';
import '../features/family/services/study_reminder_service.dart';
import 'app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/reset_password_screen.dart';
import '../features/auth/view_models/auth_view_models.dart';
import 'main_shell_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authStateProvider, (_, next) {
      if (next.value?.event == AuthChangeEvent.signedOut) {
        AppNavigation.clear(ref);
        unawaited(ExploreAudio.stopActive().catchError((Object _) {}));
        unawaited(PrayerService.clear().catchError((Object _) {}));
        unawaited(
          StudyReminderService.shared.clear().catchError((Object _) {}),
        );
      }
    });
    final authState = ref.watch(authStateProvider);

    return authState.when(
      data: (state) {
        if (state.event == AuthChangeEvent.passwordRecovery) {
          return const ResetPasswordScreen();
        }
        return _screenForSession(state.session);
      },
      error: (_, __) =>
          _screenForSession(Supabase.instance.client.auth.currentSession),
      loading: () =>
          _screenForSession(Supabase.instance.client.auth.currentSession),
    );
  }

  Widget _screenForSession(Session? session) => session == null
      ? const LoginScreen()
      : MainShellScreen(key: ValueKey(session.user.id));
}
