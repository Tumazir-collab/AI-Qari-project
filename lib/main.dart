import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/ai_qari_app.dart';
import 'app/app_theme.dart';
import 'app/branded_splash_screen.dart';
import 'app/motion_preferences.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  final container = ProviderContainer();
  final binding = AppMotionBinding(container);
  await container.read(motionPreferenceProvider.notifier).restore();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: AppMotionScope(
        child: FutureBuilder<void>(
          future: binding.waitUntilFirstFrameRasterized,
          builder: (context, frame) => AiQariStartupApp(
            launchFrameReady: frame.connectionState == ConnectionState.done,
          ),
        ),
      ),
    ),
  );
}

class AppMotionBinding extends WidgetsFlutterBinding {
  AppMotionBinding(this.container);

  final ProviderContainer container;

  @override
  bool get disableAnimations =>
      container.read(motionPreferenceProvider).reduced;
}

class AiQariStartupApp extends StatefulWidget {
  const AiQariStartupApp({
    this.initialize,
    this.launchFrameReady = true,
    super.key,
  });
  final Future<String?> Function()? initialize;
  final bool launchFrameReady;
  @override
  State<AiQariStartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<AiQariStartupApp> {
  late final Future<String?> _startup = Future.sync(
    widget.initialize ?? _initialize,
  );
  bool _greetingFinished = false;

  Future<String?> _initialize() async {
    String? authInitError;

    if (AppConfig.isConfigured) {
      try {
        await Supabase.initialize(
          url: AppConfig.supabaseUrl,
          anonKey: AppConfig.supabasePublishableKey,
          debug: AppConfig.appEnv == 'development',
        );
      } catch (error) {
        authInitError = error.toString();
      }
    }

    return authInitError;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done) {
        final error = snapshot.error?.toString() ?? snapshot.data;
        if (error != null || _greetingFinished) {
          return AiQariApp(startupError: error);
        }
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: BrandedSplashScreen(
          launchFrameReady: widget.launchFrameReady,
          onGreetingFinished: () => setState(() => _greetingFinished = true),
        ),
      );
    },
  );
}
