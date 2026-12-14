import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../utils/auth_validators.dart';
import '../view_models/auth_view_models.dart';
import '../widgets/auth_footer_switch.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _acceptedTerms = false;
  bool _showTermsError = false;
  String? _confirmationMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validatePasswordConfirmation(String? value) {
    if ((value ?? '').isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != _passwordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<void> _submit() async {
    final isFormValid = _formKey.currentState!.validate();
    setState(() => _showTermsError = !_acceptedTerms);

    if (!isFormValid || !_acceptedTerms) {
      return;
    }

    final result = await ref
        .read(signupViewModelProvider.notifier)
        .signUpWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _nameController.text.trim(),
          termsAccepted: _acceptedTerms,
        );

    if (!mounted) {
      return;
    }

    if (result.status == SignupSubmitStatus.signedIn) {
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
      return;
    }

    if (result.status == SignupSubmitStatus.emailVerificationRequired) {
      setState(() {
        _confirmationMessage =
            result.message ??
            'Account created. Please check your email to verify and continue.';
      });
      return;
    }

    if (result.status == SignupSubmitStatus.failed && result.message != null) {
      showAppMessage(context, result.message!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(signupViewModelProvider);

    if (_confirmationMessage != null) {
      return AppAuthScaffold(
        title: 'Check Your Email',
        subtitle: 'Your parent account was created successfully.',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.mark_email_read_outlined,
              size: 64,
              color: AppColors.success,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              _confirmationMessage!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge(context),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: 'Continue to Sign in',
              onPressed: () => Navigator.of(context).pop(),
              iconData: Icons.login_rounded,
              fullWidth: true,
            ),
          ],
        ),
      );
    }

    return AppAuthScaffold(
      title: 'Create account',
      subtitle: 'Start guiding your child with AI.QARI',
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _nameController,
              label: 'Parent name',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: validateParentName,
            ),
            const SizedBox(height: AppSpacing.fieldSpacingLarge),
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
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: validatePassword,
              helperText: 'At least 6 characters.',
            ),
            const SizedBox(height: AppSpacing.fieldSpacingLarge),
            AppTextField(
              controller: _confirmPasswordController,
              label: 'Confirm password',
              icon: Icons.verified_user_outlined,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              validator: _validatePasswordConfirmation,
            ),
            const SizedBox(height: AppSpacing.md),
            _TermsCheckbox(
              value: _acceptedTerms,
              showError: _showTermsError,
              onChanged: (value) {
                setState(() {
                  _acceptedTerms = value ?? false;
                  _showTermsError = false;
                });
              },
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
            const SizedBox(height: AppSpacing.lg),
            AuthFooterSwitch(
              primaryAction: AppPrimaryAuthButton(
                label: 'Create account',
                loading: authState.isSubmitting,
                onPressed: _submit,
              ),
              prompt: 'Already have an account?',
              actionLabel: 'Sign in',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    required this.value,
    required this.showError,
    required this.onChanged,
  });

  final bool value;
  final bool showError;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          value: value,
          onChanged: onChanged,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.primary,
          title: Text(
            'I agree to create a parent account for supervised learning.',
            style: AppTextStyles.bodyMedium(
              context,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              top: AppSpacing.xs,
            ),
            child: Text(
              'Please accept the parent account agreement.',
              style: AppTextStyles.errorText(context),
            ),
          ),
      ],
    );
  }
}
