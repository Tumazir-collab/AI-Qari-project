import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';
import '../services/account_access_service.dart';
import '../models/account_access.dart';

final accountAccessServiceProvider = Provider<AccountAccessService>(
  (ref) => AccountAccessService(),
);

// Refresh the server role even for existing sessions.
final accountAccessProvider = FutureProvider<AccountAccess>((ref) async {
  final session = ref.watch(currentAuthSessionProvider);
  if (session == null) return const AccountAccess();
  return ref.read(accountAccessServiceProvider).fetch();
});

final isDeveloperAccountProvider = Provider<bool>((ref) {
  final access = ref.watch(accountAccessProvider);
  return !access.isLoading &&
      !access.hasError &&
      access.value?.isDeveloper == true;
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  final client = Supabase.instance.client;
  return client.auth.onAuthStateChange;
});

final currentAuthSessionProvider = Provider<Session?>((ref) {
  final asyncAuthState = ref.watch(authStateProvider);
  return asyncAuthState.when(
    data: (authState) => authState.session,
    error: (_, __) => Supabase.instance.client.auth.currentSession,
    loading: () => Supabase.instance.client.auth.currentSession,
  );
});

final currentUserEmailProvider = Provider<String>((ref) {
  final session = ref.watch(currentAuthSessionProvider);
  return session?.user.email ?? 'user';
});

final loginViewModelProvider =
    NotifierProvider.autoDispose<LoginViewModel, AuthActionState>(
      LoginViewModel.new,
    );

final signupViewModelProvider =
    NotifierProvider.autoDispose<SignupViewModel, AuthActionState>(
      SignupViewModel.new,
    );

final homeAuthViewModelProvider =
    NotifierProvider.autoDispose<HomeAuthViewModel, AuthActionState>(
      HomeAuthViewModel.new,
    );

class AuthActionState {
  const AuthActionState({
    this.isSubmitting = false,
    this.isResettingPassword = false,
    this.errorMessage,
  });

  final bool isSubmitting;
  final bool isResettingPassword;
  final String? errorMessage;

  AuthActionState copyWith({
    bool? isSubmitting,
    bool? isResettingPassword,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthActionState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isResettingPassword: isResettingPassword ?? this.isResettingPassword,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

enum LoginSubmitStatus { signedIn, emailVerificationRequired, failed }

class LoginSubmitResult {
  const LoginSubmitResult(this.status, {this.message});

  final LoginSubmitStatus status;
  final String? message;
}

enum SignupSubmitStatus { signedIn, emailVerificationRequired, failed }

class SignupSubmitResult {
  const SignupSubmitResult(this.status, {this.message});

  final SignupSubmitStatus status;
  final String? message;
}

class PasswordResetResult {
  const PasswordResetResult({required this.sent, this.message});

  final bool sent;
  final String? message;
}

class AuthOperationResult {
  const AuthOperationResult({required this.success, this.message});

  final bool success;
  final String? message;
}

class LoginViewModel extends Notifier<AuthActionState> {
  @override
  AuthActionState build() => const AuthActionState();

  Future<LoginSubmitResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final response = await ref
          .read(authServiceProvider)
          .signInWithEmail(email: email, password: password);

      if (response.session == null) {
        const message = 'Please verify your email before signing in.';
        if (ref.mounted) state = state.copyWith(errorMessage: message);
        return const LoginSubmitResult(
          LoginSubmitStatus.emailVerificationRequired,
          message: message,
        );
      }

      return const LoginSubmitResult(LoginSubmitStatus.signedIn);
    } catch (error) {
      final message = AuthService.mapAuthError(error, 'sign_in');
      if (ref.mounted) state = state.copyWith(errorMessage: message);
      return LoginSubmitResult(LoginSubmitStatus.failed, message: message);
    } finally {
      if (ref.mounted) state = state.copyWith(isSubmitting: false);
    }
  }

  Future<PasswordResetResult> sendPasswordResetEmail(String email) async {
    state = state.copyWith(isResettingPassword: true, clearError: true);

    try {
      await ref.read(authServiceProvider).sendPasswordResetEmail(email);
      return const PasswordResetResult(sent: true);
    } catch (error) {
      final message = AuthService.mapAuthError(error, 'password_reset');
      if (ref.mounted) state = state.copyWith(errorMessage: message);
      return PasswordResetResult(sent: false, message: message);
    } finally {
      if (ref.mounted) state = state.copyWith(isResettingPassword: false);
    }
  }

  void setValidationError(String message) {
    if (ref.mounted) state = state.copyWith(errorMessage: message);
  }
}

class SignupViewModel extends Notifier<AuthActionState> {
  @override
  AuthActionState build() => const AuthActionState();

  Future<SignupSubmitResult> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required bool termsAccepted,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final response = await ref
          .read(authServiceProvider)
          .signUpWithEmail(
            email: email,
            password: password,
            fullName: fullName,
            termsAccepted: termsAccepted,
          );

      if (response.user == null) {
        const message = 'Could not create account right now.';
        if (ref.mounted) state = state.copyWith(errorMessage: message);
        return const SignupSubmitResult(
          SignupSubmitStatus.failed,
          message: message,
        );
      }

      if (response.session == null) {
        const message =
            'Account created. Please check your email to verify and continue.';
        return const SignupSubmitResult(
          SignupSubmitStatus.emailVerificationRequired,
          message: message,
        );
      }

      return const SignupSubmitResult(SignupSubmitStatus.signedIn);
    } catch (error) {
      final message = AuthService.mapAuthError(error, 'sign_up');
      if (ref.mounted) state = state.copyWith(errorMessage: message);
      return SignupSubmitResult(SignupSubmitStatus.failed, message: message);
    } finally {
      if (ref.mounted) state = state.copyWith(isSubmitting: false);
    }
  }
}

class HomeAuthViewModel extends Notifier<AuthActionState> {
  @override
  AuthActionState build() => const AuthActionState();

  Future<AuthOperationResult> signOut() async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      await ref.read(authServiceProvider).signOut();
      return const AuthOperationResult(success: true);
    } catch (error) {
      final message = AuthService.mapAuthError(error, 'sign_out');
      if (ref.mounted) state = state.copyWith(errorMessage: message);
      return AuthOperationResult(success: false, message: message);
    } finally {
      if (ref.mounted) state = state.copyWith(isSubmitting: false);
    }
  }
}
