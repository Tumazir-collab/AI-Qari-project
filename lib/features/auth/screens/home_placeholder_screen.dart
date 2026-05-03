import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../core/config/app_config.dart';
import '../../../shared/index.dart';
import '../view_models/auth_view_models.dart';

class HomePlaceholderScreen extends ConsumerWidget {
  const HomePlaceholderScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(homeAuthViewModelProvider.notifier).signOut();
    if (!context.mounted) {
      return;
    }

    if (result.success) {
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      return;
    }

    if (result.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(homeAuthViewModelProvider);
    final email = ref.watch(currentUserEmailProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppConfig.appName),
        actions: [
          AppIconButton(
            icon: Icons.logout_rounded,
            onPressed: authState.isSubmitting
                ? null
                : () => _signOut(context, ref),
            tooltip: 'Sign out',
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'You are now signed in.',
                style: AppTextStyles.headlineMedium(context),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Welcome back, $email',
                style: AppTextStyles.bodyLarge(context),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppEmptyMessage(
                message: 'Dashboard scope is under development for the next milestone.',
                icon: Icons.info_outline_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}