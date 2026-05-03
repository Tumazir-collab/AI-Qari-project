import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../core/config/app_config.dart';
import '../../../core/localization/app_language.dart';
import '../../auth/view_models/auth_view_models.dart';
import '../../../shared/index.dart';
import '../models/child_profile.dart';
import '../utils/child_age.dart';
import '../view_models/family_view_models.dart';

class FamilyDashboardScreen extends ConsumerWidget {
  const FamilyDashboardScreen({super.key});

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
    final dashboard = ref.watch(familyDashboardProvider);
    final strings = ref.watch(appStringsProvider);
    final authState = ref.watch(homeAuthViewModelProvider);
    final email = ref.watch(currentUserEmailProvider);

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppConfig.appName),
          actions: [
            AppIconButton(
              icon: Icons.settings_outlined,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.familySettings),
              tooltip: strings.text('settings'),
            ),
            AppIconButton(
              icon: Icons.logout_rounded,
              onPressed: authState.isSubmitting
                  ? null
                  : () => _signOut(context, ref),
              tooltip: strings.text('signOut'),
            ),
          ],
        ),
        body: dashboard.when(
          loading: () => const AppCenteredLoading(),
          error: (error, _) => AppErrorState(
            message: error.toString(),
            onRetry: () => ref.read(familyDashboardProvider.notifier).refresh(),
          ),
          data: (state) {
            final selectedChild = state.selectedChild;
            return RefreshIndicator(
              onRefresh: () =>
                  ref.read(familyDashboardProvider.notifier).refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                children: [
                  AppSectionHeaderBlock(
                    title: strings.text('dashboardTitle'),
                    subtitle: '${strings.text('signedInAs')} $email',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      AppButton(
                        label: strings.text('addChild'),
                        onPressed: () =>
                            Navigator.of(context).pushNamed(AppRoutes.addChild),
                        iconData: Icons.person_add_alt_1_outlined,
                        variant: AppButtonVariant.filledTonal,
                      ),
                      AppButton(
                        label: strings.text('settings'),
                        onPressed: () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.familySettings),
                        iconData: Icons.tune_rounded,
                        variant: AppButtonVariant.filledTonal,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionSpacingLarge),
                  AppSectionHeader(
                    title: strings.text('selectChild'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (state.children.isEmpty)
                    AppEmptyState(
                      message: strings.text('noChildren'),
                      icon: Icons.child_care_outlined,
                    )
                  else
                    _ChildSelector(
                      strings: strings,
                      children: state.children,
                      selectedChildId: selectedChild?.id,
                      onSelected: ref
                          .read(familyDashboardProvider.notifier)
                          .selectChild,
                      onEdit: (child) => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.editChild, arguments: child.id),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  if (selectedChild != null) ...[
                    AppButton(
                      label: strings.text('openStudyPlanner'),
                      onPressed: () => Navigator.of(context).pushNamed(
                        AppRoutes.studyPlanner,
                        arguments: selectedChild.id,
                      ),
                      iconData: Icons.calendar_month_outlined,
                      fullWidth: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppStatCard(
                      icon: Icons.menu_book_outlined,
                      label: strings.text('takhti'),
                      value: selectedChild.currentTakhti.toString(),
                    ),
                    const SizedBox(height: AppSpacing.listItemSpacingLarge),
                    AppStatCard(
                      icon: Icons.workspace_premium_outlined,
                      label: strings.text('mastery'),
                      value: '${selectedChild.masteryThreshold}%',
                    ),
                    const SizedBox(height: AppSpacing.listItemSpacingLarge),
                    AppStatCard(
                      icon: Icons.schedule_outlined,
                      label: strings.text('studyPlan'),
                      value:
                          '${state.settings.studyDaysPerWeek} days/week, ${state.settings.sessionMinutes} min',
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChildSelector extends StatelessWidget {
  const _ChildSelector({
    required this.strings,
    required this.children,
    required this.onSelected,
    required this.onEdit,
    this.selectedChildId,
  });

  final AppStrings strings;
  final List<ChildProfile> children;
  final String? selectedChildId;
  final ValueChanged<String> onSelected;
  final ValueChanged<ChildProfile> onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final child in children)
          AppMaterialCard(
            onTap: () => onSelected(child.id),
            child: ListTile(
              leading: AppSelectableChildAvatar(
                name: child.displayName,
                selected: child.id == selectedChildId,
                size: AppAvatarSize.medium,
              ),
              title: Text(child.displayName),
              subtitle: Text(_childSubtitle(child, strings)),
              trailing: AppIconButton(
                icon: Icons.edit_outlined,
                onPressed: () => onEdit(child),
                tooltip: 'Edit',
              ),
            ),
          ),
      ],
    );
  }

  static String _childSubtitle(ChildProfile child, AppStrings strings) {
    final age = approximateAgeFromBirthYear(child.birthYear);
    final pace = child.learningPace.label;
    if (age == null) {
      return pace;
    }
    return '$pace · ${strings.text('approximateAge').replaceAll('{age}', '$age')}';
  }
}