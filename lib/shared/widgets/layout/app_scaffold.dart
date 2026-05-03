import 'package:flutter/material.dart';
import '../../theme/index.dart';

/// A base scaffold wrapper with consistent styling and optional refresh indicator.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.title,
    required this.body,
    this.actions,
    this.onRefresh,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor = AppColors.authBackground,
    super.key,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Future<void> Function()? onRefresh;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final refreshCallback = onRefresh;
    final scaffoldBody = refreshCallback != null
        ? RefreshIndicator(
            onRefresh: refreshCallback,
            child: body,
          )
        : body;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(title),
        actions: actions,
      ),
      body: scaffoldBody,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

/// A scaffold specifically for auth screens with centered content.
class AppAuthScaffold extends StatelessWidget {
  const AppAuthScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
    this.backgroundColor = AppColors.authBackground,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: AppSpacing.authScreenPadding,
                right: AppSpacing.authScreenPadding,
                bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xxl,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: constraints.maxHeight < 700 ? AppSpacing.lg : AppSpacing.xxxl,
                    ),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.authTitle(context),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.authSubtitle(context),
                    ),
                    const SizedBox(height: AppSpacing.lg + AppSpacing.sm),
                    AppAuthCard(child: child),
                    const SizedBox(height: AppSpacing.xxxl),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A styled card for auth screen content.
class AppAuthCard extends StatelessWidget {
  const AppAuthCard({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.authCardPadding,
        AppSpacing.authCardPaddingVertical,
        AppSpacing.authCardPadding,
        AppSpacing.xxl,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.authCardShadow.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}