abstract final class AppConfig {
  static const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _legacySupabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static const String authRedirectUrl = 'aiqari://reset-password';
  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'AI.QARI',
  );
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static String get supabaseUrl => _configuredValue(_supabaseUrl) ?? '';

  static String get supabasePublishableKey =>
      _configuredValue(_supabasePublishableKey) ??
      _configuredValue(_legacySupabaseAnonKey) ??
      '';

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static String? get missingConfigMessage {
    if (isConfigured) {
      return null;
    }

    return [
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabasePublishableKey.isEmpty)
        'SUPABASE_PUBLISHABLE_KEY (or legacy SUPABASE_ANON_KEY)',
    ].join(', ');
  }

  static String? _configuredValue(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('your-') ||
        trimmed.contains('your-project.supabase.co') ||
        trimmed.startsWith('<') ||
        trimmed.endsWith('>')) {
      return null;
    }

    return trimmed;
  }
}
