import 'courtyard_home_header.dart';
import 'flowing_scene_header.dart';
import 'package:flutter/material.dart';
import '../../theme/index.dart';
import 'app_background.dart';

class AppScreenScaffold extends StatelessWidget {
  const AppScreenScaffold({
    required this.title,
    required this.children,
    this.subtitle,
    this.actions,
    this.headerTrailing,
    this.onRefresh,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.padding = const EdgeInsets.all(AppSpacing.screenPadding),
    this.scrollController,
    this.scrollStorageKey,
    this.showHeader = true,
    this.scrollable = true,
    this.footer,
    this.embedded = false,
    this.maxContentWidth,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? headerTrailing;
  final Future<void> Function()? onRefresh;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final EdgeInsetsGeometry padding;
  final ScrollController? scrollController;
  final PageStorageKey<String>? scrollStorageKey;
  final bool showHeader;
  final bool scrollable;
  final Widget? footer;
  final bool embedded;
  final double? maxContentWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final toolbarHeight = BrandedPageTitle.toolbarHeight(context);
    final content = <Widget>[
      if (showHeader &&
          (embedded || subtitle != null || headerTrailing != null)) ...[
        AppWelcomeHeader(
          title: embedded ? title : null,
          subtitle: subtitle,
          trailing: headerTrailing,
        ),
        const SizedBox(height: AppSpacing.sectionSpacingLarge),
      ],
      ...children,
    ];
    final body = SafeArea(
      top: false,
      bottom: footer == null,
      child: scrollable
          ? ListView(
              key: scrollStorageKey,
              primary: false,
              controller: scrollController,
              physics: onRefresh == null
                  ? const ClampingScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              padding: padding,
              children: content,
            )
          : Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: content,
              ),
            ),
    );

    final decoratedBody = AppBackground(
      showPattern: !embedded,
      child: onRefresh == null || !scrollable
          ? body
          : RefreshIndicator(onRefresh: onRefresh!, child: body),
    );
    final pinnedFooter = footer == null
        ? bottomNavigationBar
        : Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Material(
              color: AppColors.appBackground,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxContentWidth ?? double.infinity,
                  ),
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                    ),
                    child: footer!,
                  ),
                ),
              ),
            ),
          );

    if (embedded) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidth ?? 1040),
          child: decoratedBody,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        backgroundColor: AppColors.appBackground,
        centerTitle: false,
        toolbarHeight: toolbarHeight,
        title: BrandedPageTitle(title),
        actions: actions,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidth ?? 1040),
          child: decoratedBody,
        ),
      ),
      bottomNavigationBar: pinnedFooter,
      floatingActionButton: floatingActionButton,
    );
  }
}

class AppWelcomeHeader extends StatelessWidget {
  const AppWelcomeHeader({this.title, this.subtitle, this.trailing, super.key});

  final String? title, subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPaddingLarge),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!, style: AppTextStyles.headlineSmall(context)),
                if (subtitle != null) ...[
                  if (title != null) const SizedBox(height: AppSpacing.sm),
                  Text(subtitle!, style: AppTextStyles.bodyMedium(context)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.md),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class AppAuthScaffold extends StatelessWidget {
  const AppAuthScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
    this.illustrationAsset = AppAssets.authWelcome,
    this.backgroundColor = AppColors.authBackground,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final String illustrationAsset;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: backgroundColor,
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: AppSpacing.authScreenPadding,
                  right: AppSpacing.authScreenPadding,
                  bottom: AppSpacing.xxl,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: CourtyardBrand(),
                      ),
                      _AuthResponsiveLayout(
                        keyboardVisible: keyboardVisible,
                        title: title,
                        subtitle: subtitle,
                        illustrationAsset: illustrationAsset,
                        child: child,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AppAuthCard extends StatelessWidget {
  const AppAuthCard({required this.child, super.key});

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
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class _AuthResponsiveLayout extends StatelessWidget {
  const _AuthResponsiveLayout({
    required this.keyboardVisible,
    required this.title,
    required this.subtitle,
    required this.illustrationAsset,
    required this.child,
  });

  final bool keyboardVisible;
  final String title;
  final String subtitle;
  final String illustrationAsset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final intro = _AuthIntro(
          title: title,
          subtitle: subtitle,
          illustrationAsset: illustrationAsset,
          compact: !wide,
          keyboardVisible: keyboardVisible,
        );
        final form = AppAuthCard(child: child);

        if (wide) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: intro),
              const SizedBox(width: AppSpacing.xxxl),
              Flexible(child: form),
            ],
          );
        }

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: AppSpacing.lg),
            intro,
            const SizedBox(height: AppSpacing.lg),
            form,
            const SizedBox(height: AppSpacing.xxxl),
          ],
        );
      },
    );
  }
}

class _AuthIntro extends StatelessWidget {
  const _AuthIntro({
    required this.keyboardVisible,
    required this.title,
    required this.subtitle,
    required this.illustrationAsset,
    required this.compact,
  });

  final bool keyboardVisible;
  final String title;
  final String subtitle;
  final String illustrationAsset;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: FlowingSceneHeader(
        title: title,
        subtitle: subtitle,
        guideAsset: illustrationAsset == AppAssets.authWelcome
            ? AppAssets.qariaTumazir
            : illustrationAsset,
        minHeight: compact ? 210 : 320,
        compact: keyboardVisible,
      ),
    );
  }
}
