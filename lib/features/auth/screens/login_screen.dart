import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../utils/auth_validators.dart';
import '../view_models/auth_view_models.dart';
import '../widgets/auth_footer_switch.dart';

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
      showAppMessage(context, result.message!);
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
      showAppMessage(
        context,
        'Password reset link sent. Check your email inbox.',
      );
      return;
    }

    if (result.message != null) {
      showAppMessage(context, result.message!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(loginViewModelProvider);

    return AppAuthScaffold(
      title: 'Welcome back',
      subtitle: 'Sign in to your parent account.',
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
                    : const Text('Forgot password?'),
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
            AuthFooterSwitch(
              primaryAction: AppPrimaryAuthButton(
                label: 'Sign in',
                loading: authState.isSubmitting,
                onPressed: _submit,
              ),
              prompt: 'New to AI.QARI?',
              actionLabel: 'Create account',
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.signup),
            ),
          ],
        ),
      ),
    );
  }
}
