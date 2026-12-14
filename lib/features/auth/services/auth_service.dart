import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';

class AuthService {
  AuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required bool termsAccepted,
  }) {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName, 'terms_accepted': termsAccepted},
    );
  }

  Future<void> signOut() {
    return _client.auth.signOut();
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _client.auth.resetPasswordForEmail(
      email,
      redirectTo: AppConfig.authRedirectUrl,
    );
  }

  Future<UserResponse> updatePassword(String password) {
    return _client.auth.updateUser(UserAttributes(password: password));
  }

  static String mapAuthError(Object error, String contextLabel) {
    _logAuthError(error, contextLabel);

    if (error is AuthException) {
      if (error is AuthRetryableFetchException) {
        return 'Please check your internet connection or Supabase setup.';
      }

      final message = error.message.toLowerCase();

      if (message.contains('email not confirmed') ||
          message.contains('not confirmed') ||
          message.contains('email not verified') ||
          message.contains('verify your email')) {
        return 'Please verify your email before continuing.';
      }

      if (message.contains('user not found') ||
          message.contains('invalid login credentials') ||
          message.contains('invalid credentials') ||
          message.contains('wrong password')) {
        return 'Invalid email or password.';
      }

      if (message.contains('user already registered') ||
          message.contains('already exists') ||
          message.contains('already registered')) {
        return 'This email is already registered.';
      }

      if (message.contains('password') && message.contains('weak')) {
        return 'Password is too weak.';
      }

      if (message.contains('network') || message.contains('socket')) {
        return 'Please check your internet connection.';
      }

      return 'Authentication failed. Please try again.';
    }

    if (error is SocketException) {
      return 'Please check your internet connection.';
    }

    if (error is TimeoutException) {
      return 'The request timed out. Please try again.';
    }

    if (!contextLabel.toLowerCase().contains('sign_out')) {
      debugPrint('[AuthService:$contextLabel] Unexpected error');
    }

    return 'Something went wrong. Please try again.';
  }

  static void _logAuthError(Object error, String contextLabel) {
    final safeMessage = error is AuthException
        ? error.message
        : error is Exception
        ? error.toString()
        : error.runtimeType.toString();
    debugPrint(
      '[AuthService:$contextLabel] authentication failure: '
      '${safeMessage.hashCode}: ${safeMessage.length > 120 ? '${safeMessage.substring(0, 117)}...' : safeMessage}',
    );
  }
}
