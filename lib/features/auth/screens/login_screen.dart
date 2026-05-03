import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../core/config/app_config.dart';
import '../../../shared/index.dart';
import '../utils/auth_validators.dart';
import '../view_models/auth_view_models.dart';
import '../widgets/auth_footer_switch.dart';
import '../widgets/social_auth_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final result = await ref
        .read(loginViewModelProvider.notifier)
        .signInWithEmail(email: email, password: password);

    if (!mounted) {
      return;
    }

    if (result.status == LoginSubmitStatus.signedIn) {
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
      return;
    }

    if (result.status == LoginSubmitStatus.failed && result.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();
    final emailError = validateEmail(email);
    if (emailError != null) {
      ref
          .read(loginViewModelProvider.notifier)
          .setValidationError('Enter your email first to reset password.');
      return;
    }

    final result = await ref
        .read(loginViewModelProvider.notifier)
        .sendPasswordResetEmail(email);

    if (!mounted) {
      return;
    }

    if (result.sent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent. Check your email inbox.'),
        ),
      );
      return;
    }

    if (result.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
    }
  }

  void _showAuthPlaceholder(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$provider sign-in will be connected later.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(loginViewModelProvider);

    return AppAuthScaffold(
      title: 'Welcome Back!',
      subtitle: 'Continue your Quran learning journey',
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _emailController,
              label: 'Email',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: validateEmail,
            ),
            const SizedBox(height: AppSpacing.fieldSpacingLarge),
            AppTextField(
              controller: _passwordController,
              label: 'Password',
              icon: Icons.lock_outline_rounded,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              validator: validatePassword,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: authState.isResettingPassword
                    ? null
                    : _sendPasswordReset,
                child: authState.isResettingPassword
                    ? const Text('Sending reset...')
                    : const Text('Forgot Password?'),
              ),
            ),
            if (authState.errorMessage != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  authState.errorMessage!,
                  style: AppTextStyles.errorText(context),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            const SizedBox(height: AppSpacing.md),
            AppPrimaryAuthButton(
              label: "Let's Go!",
              loading: authState.isSubmitting,
              onPressed: _submit,
            ),
            if (AppConfig.enableSocialLogin) ...[
              const SizedBox(height: AppSpacing.xxl),
              const _SocialDivider(),
              const SizedBox(height: AppSpacing.lg),
              _SocialButtons(onProviderTap: _showAuthPlaceholder),
            ],
            const SizedBox(height: AppSpacing.xxl),
            AuthFooterSwitch(
              prompt: "New here? Let's start learning!",
              actionLabel: 'Sign Up',
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.signup),
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialDivider extends StatelessWidget {
  const _SocialDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.socialDivider)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.star_rounded,
                color: AppColors.socialStar,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'or continue with',
                style: AppTextStyles.bodyMedium(context).copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                Icons.star_rounded,
                color: AppColors.socialStar,
                size: 18,
              ),
            ],
          ),
        ),
        const Expanded(child: Divider(color: AppColors.socialDivider)),
      ],
    );
  }
}

class _SocialButtons extends StatelessWidget {
  const _SocialButtons({required this.onProviderTap});

  final ValueChanged<String> onProviderTap;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      SocialAuthButton(
        label: 'Google',
        onPressed: () => onProviderTap('Google'),
        leading: const Text(
          'G',
          style: TextStyle(
            color: AppColors.googleBlue,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      SocialAuthButton(
        label: 'Apple',
        onPressed: () => onProviderTap('Apple'),
        leading: const Icon(Icons.apple, color: AppColors.appleBlack, size: 28),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 350) {
          return Column(
            children: [
              buttons.first,
              const SizedBox(height: AppSpacing.md),
              buttons.last,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: buttons.first),
            const SizedBox(width: AppSpacing.buttonSpacing),
            Expanded(child: buttons.last),
          ],
        );
      },
    );
  }
}