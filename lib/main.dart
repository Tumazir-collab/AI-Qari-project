import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/config/app_config.dart';
import 'app/ai_qari_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? authInitError;
  await dotenv.load(fileName: '.env', isOptional: true);

  if (AppConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
        debug: AppConfig.appEnv == 'development',
      );
    } catch (error) {
      authInitError = error.toString();
    }
  }

  runApp(ProviderScope(child: AiQariApp(startupError: authInitError)));
}
