import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class AppConfig {
  static const String _supabaseUrlDefine = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String _supabaseAnonKeyDefine = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const String _redirectBaseUrlDefine = String.fromEnvironment(
    'SUPABASE_REDIRECT_BASE_URL',
    defaultValue: '',
  );

  static String get supabaseUrl =>
      _envValue('SUPABASE_URL', fallback: _supabaseUrlDefine);

  static String get supabaseAnonKey =>
      _envValue('SUPABASE_ANON_KEY', fallback: _supabaseAnonKeyDefine);

  static String get supabaseRedirectBaseUrl =>
      _envValue('SUPABASE_REDIRECT_BASE_URL', fallback: _redirectBaseUrlDefine);

  static String get appName => _envValue('APP_NAME', fallback: 'AI.QARI');

  static String get appEnv => _envValue('APP_ENV', fallback: 'production');
  static bool get enablePhoneLogin =>
      _envBool('AUTH_ENABLE_PHONE_LOGIN', fallback: false);
  static bool get enableSocialLogin =>
      _envBool('AUTH_ENABLE_SOCIAL_LOGIN', fallback: false);

  static bool get isConfigured {
    return supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  }

  static String? get missingConfigMessage {
    if (isConfigured) {
      return null;
    }

    return [
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ].join(', ');
  }

  static String _envValue(
    String key, {
    String fallback = '',
    bool allowMissing = false,
  }) {
    final dotEnvValue = _configuredValue(_dotEnvValue(key));
    if (dotEnvValue != null) {
      return dotEnvValue;
    }

    final fallbackValue = _configuredValue(_fallbackDefineValue(key));
    if (fallbackValue != null) {
      return fallbackValue;
    }

    return allowMissing ? '' : fallback;
  }

  static String? _dotEnvValue(String key) {
    if (!dotenv.isInitialized) {
      return null;
    }

    return dotenv.env[key];
  }

  static String? _configuredValue(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null ||
        trimmed.isEmpty ||
        trimmed.startsWith('your-') ||
        trimmed.contains('your-supabase-anon-key') ||
        trimmed.contains('your-redirect-base-url') ||
        trimmed.startsWith('<') ||
        trimmed.endsWith('>')) {
      return null;
    }

    return trimmed;
  }

  static bool _envBool(String key, {bool fallback = false}) {
    final raw = _envValue(key, fallback: fallback ? 'true' : 'false');
    return raw.toLowerCase() == 'true';
  }

  static String _fallbackDefineValue(String key) {
    switch (key) {
      case 'SUPABASE_URL':
        return _supabaseUrlDefine;
      case 'SUPABASE_ANON_KEY':
        return _supabaseAnonKeyDefine;
      case 'SUPABASE_REDIRECT_BASE_URL':
        return _redirectBaseUrlDefine;
      default:
        return '';
    }
  }
}
