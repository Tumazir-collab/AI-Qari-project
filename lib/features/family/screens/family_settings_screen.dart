import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/app_navigation.dart';
import '../../../app/app_routes.dart';
import '../../../app/motion_preferences.dart';
import '../../../shared/index.dart';
import '../../../shared/widgets/inputs/setting_stepper.dart';
import '../../auth/view_models/auth_view_models.dart';
import '../../auth/utils/auth_validators.dart';
import '../../lessons/models/lesson_launch.dart';
import '../../lessons/services/local_pronunciation_service.dart';
import '../models/family_settings.dart';
import '../models/study_plan_item.dart';
import '../view_models/family_view_models.dart';
import 'audio_privacy_screen.dart';
import '../services/study_reminder_service.dart';
import '../widgets/study_reminder_toggle.dart';

class FamilySettingsScreen extends ConsumerWidget {
  const FamilySettingsScreen({this.closeAfterSave = true, super.key});
  final bool closeAfterSave;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyDashboardProvider);
    final email = ref.watch(currentUserEmailProvider);
    return AppScreenScaffold(
      title: 'Settings',
      embedded: !closeAfterSave,
      showHeader: false,
      maxContentWidth: 760,
      children: [
        ...family.when<List<Widget>>(
          loading: () => const [AppPageLoading()],
          error: (error, _) => [
            appSafeErrorState(
              error: error,
              debugContext: 'family-settings',
              message: 'Account settings could not be loaded.',
              onRetry: () =>
                  ref.read(familyDashboardProvider.notifier).refresh(),
            ),
          ],
          data: (state) => [
            const Text('A little setup. A better learning routine.'),
            const SizedBox(height: 24),
            _SettingsGroup(
              title: 'Parent account',
              children: [
                _SettingsRow(
                  icon: Icons.person_outline_rounded,
                  title: state.parentName?.trim().isNotEmpty == true
                      ? state.parentName!
                      : 'Parent profile',
                  subtitle: email,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ParentAccountScreen(),
                    ),
                  ),
                ),
              ],
            ),
            _SettingsGroup(
              title: 'Learning',
              children: [
                _SettingsRow(
                  icon: Icons.tune_rounded,
                  title: 'Learning defaults',
                  subtitle:
                      '${state.settings.studyDaysPerWeek} days a week · ${state.settings.sessionMinutes} min sessions',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LearningDefaultsScreen(settings: state.settings),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Study plans',
                  subtitle: 'Days, time and upcoming sessions',
                  onTap: () =>
                      AppNavigation.goTo(context, AppMainDestination.studyPlan),
                ),
              ],
            ),
            if (StudyReminderService.supported) const StudyReminderToggle(),
            _SettingsGroup(
              title: 'Your learners',
              children: [
                _SettingsRow(
                  icon: Icons.people_outline_rounded,
                  title: 'Manage learners',
                  subtitle:
                      '${state.children.length} learners · Profiles, checklist and Qari guide',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const LearnerSettingsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsRow(
                  icon: Icons.person_add_alt_1_rounded,
                  title: 'Add a learner',
                  subtitle: 'Create their own learning space',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.addChild),
                ),
              ],
            ),
            if (state.children.isNotEmpty)
              _SettingsGroup(
                title: 'Recording privacy',
                children: [
                  for (final learner in state.children)
                    _SettingsRow(
                      icon: Icons.mic_none_rounded,
                      title: learner.displayName,
                      subtitle: 'Optional recording reuse permissions',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => AudioPrivacyScreen(
                            childId: learner.id,
                            learnerName: learner.displayName,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            if (LocalPronunciationService.enabled &&
                ref.watch(isDeveloperAccountProvider))
              _SettingsGroup(
                title: 'Development',
                children: [
                  _SettingsRow(
                    icon: Icons.science_outlined,
                    title: 'Pronunciation check',
                    subtitle: 'Test tools · does not save learning progress',
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.pronunciationCheck,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const _SettingsGroup(
          title: 'On this device',
          children: [_ReduceMotionSwitch()],
        ),
      ],
    );
  }
}

class _ReduceMotionSwitch extends ConsumerWidget {
  const _ReduceMotionSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = ref.watch(motionPreferenceProvider);
    return SwitchListTile(
      secondary: const Icon(Icons.motion_photos_off_outlined),
      title: const Text('Reduce motion'),
      subtitle: const Text(
        'Use still character poses and shorter transitions.',
      ),
      value: motion.reduced,
      onChanged: motion.saving
          ? null
          : (reduced) async {
              try {
                await ref
                    .read(motionPreferenceProvider.notifier)
                    .setReduced(reduced);
              } catch (_) {
                if (context.mounted) {
                  showAppMessage(
                    context,
                    'Could not save motion settings. Try again.',
                  );
                }
              }
            },
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTextStyles.titleMedium(context)),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          borderRadius: 16,
          child: Column(children: children),
        ),
      ],
    ),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    leading: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: AppColors.primary, size: 22),
    ),
    title: Text(title, style: AppTextStyles.titleSmall(context)),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(subtitle),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

class ParentAccountScreen extends ConsumerStatefulWidget {
  const ParentAccountScreen({super.key});
  @override
  ConsumerState<ParentAccountScreen> createState() =>
      _ParentAccountScreenState();
}

class _ParentAccountScreenState extends ConsumerState<ParentAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(familyDashboardProvider.notifier)
          .updateParentName(_name.text);
      if (!mounted) return;
      _name.text =
          ref.read(familyDashboardProvider).requireValue.parentName ?? '';
      FocusScope.of(context).unfocus();
      showAppMessage(context, 'Name updated.');
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save your name. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyDashboardProvider);
    final email = ref.watch(currentUserEmailProvider);
    final auth = ref.watch(homeAuthViewModelProvider);
    return family.when(
      loading: () => const Scaffold(body: AppPageLoading()),
      error: (error, _) => Scaffold(
        body: appSafeErrorState(
          error: error,
          debugContext: 'parent-profile',
          message: 'Your profile could not be loaded.',
          onRetry: () => ref.read(familyDashboardProvider.notifier).refresh(),
        ),
      ),
      data: (state) {
        if (!_initialized) {
          _name.text = state.parentName ?? '';
          _initialized = true;
        }
        final changed = _name.text.trim() != (state.parentName ?? '').trim();
        return AppScreenScaffold(
          title: 'Parent profile',
          maxContentWidth: 760,
          footer: AppButton(
            label: 'Save name',
            loading: _saving,
            onPressed: !_saving && !auth.isSubmitting && changed ? _save : null,
            fullWidth: true,
          ),
          children: [
            _SettingsGroup(
              title: 'Your details',
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: AppTextField(
                      controller: _name,
                      label: 'Parent name',
                      icon: Icons.person_outline_rounded,
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.name],
                      validator: validateParentName,
                      enabled: !_saving && !auth.isSubmitting,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) {
                        if (changed && !_saving && !auth.isSubmitting) _save();
                      },
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 20, endIndent: 20),
                ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const Icon(
                    Icons.email_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Email'),
                  subtitle: Text(email),
                ),
              ],
            ),
            if (_error != null) ...[
              AppInlineError(message: _error!),
              const SizedBox(height: 24),
            ],
            AppButton(
              iconData: Icons.logout_rounded,
              label: 'Sign out',
              variant: AppButtonVariant.outlined,
              fullWidth: true,
              onPressed: auth.isSubmitting || _saving
                  ? null
                  : () async {
                      final result = await ref
                          .read(homeAuthViewModelProvider.notifier)
                          .signOut();
                      if (!context.mounted) return;
                      if (result.success) {
                        AppNavigation.clear(ref);
                        Navigator.of(
                          context,
                        ).popUntil((route) => route.isFirst);
                      } else {
                        showAppMessage(
                          context,
                          result.message ??
                              'Could not sign out. Please try again.',
                        );
                      }
                    },
            ),
          ],
        );
      },
    );
  }
}

class LearnerSettingsScreen extends ConsumerWidget {
  const LearnerSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyDashboardProvider);
    return family.when(
      loading: () => const AppPageLoading(),
      error: (error, _) => appSafeErrorState(
        error: error,
        debugContext: 'learner-settings',
        message: 'Learners could not be loaded.',
        onRetry: () => ref.read(familyDashboardProvider.notifier).refresh(),
      ),
      data: (state) => AppScreenScaffold(
        title: 'Manage learners',
        maxContentWidth: 760,
        children: [
          const Text('Each learner has their own profile and lesson setup.'),
          const SizedBox(height: 20),
          if (state.children.isEmpty)
            const Text('Add your first learner to set up their lessons.'),
          for (final learner in state.children)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AppCard(
                padding: EdgeInsets.zero,
                borderRadius: 16,
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.secondaryContainer,
                        child: Text(
                          learner.displayName.characters.firstOrNull ?? '?',
                        ),
                      ),
                      title: Text(
                        learner.displayName,
                        style: AppTextStyles.titleMedium(context),
                      ),
                      subtitle: Text('Takhti ${learner.currentTakhti}'),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.editChild,
                        arguments: learner.id,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.checklist_rounded),
                      title: const Text('Checklist & Qari guide'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.lessonPreparationSettings,
                        arguments: LessonLaunch(
                          childId: learner.id,
                          studyPlanItemId: 'parent-settings',
                          takhtiNumber: learner.currentTakhti,
                          lessonDate: DateTime(2000),
                          status: StudyPlanItemStatus.scheduled,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          AppButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.addChild),
            iconData: Icons.add_rounded,
            label: 'Add a learner',
            variant: AppButtonVariant.outlined,
            fullWidth: true,
          ),
        ],
      ),
    );
  }
}

class LearningDefaultsScreen extends ConsumerStatefulWidget {
  const LearningDefaultsScreen({required this.settings, super.key});
  final FamilySettings settings;
  @override
  ConsumerState<LearningDefaultsScreen> createState() =>
      _LearningDefaultsScreenState();
}

class _LearningDefaultsScreenState
    extends ConsumerState<LearningDefaultsScreen> {
  late int _days = widget.settings.studyDaysPerWeek;
  late int _minutes = widget.settings.sessionMinutes;
  late int _repetitions = widget.settings.repetitionsPerLetter;
  bool _saving = false;
  String? _error;
  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(familyDashboardProvider.notifier)
          .saveSettings(
            widget.settings.copyWith(
              studyDaysPerWeek: _days,
              sessionMinutes: _minutes,
              repetitionsPerLetter: _repetitions,
            ),
          );
      if (mounted) {
        Navigator.pop(context);
        showAppMessage(context, 'Learning defaults saved.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save. Your choices are still here; try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreenScaffold(
    title: 'Learning defaults',
    maxContentWidth: 760,
    footer: AppButton(
      label: 'Save defaults',
      loading: _saving,
      onPressed: _saving ? null : _save,
      fullWidth: true,
    ),
    children: [
      const Text(
        'Use these starting values for new routines. To change an existing routine, open Plan.',
      ),
      const SizedBox(height: 20),
      _SettingsGroup(
        title: 'New study routines',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                SettingStepper(
                  label: 'Study days per week',
                  value: _days,
                  min: 4,
                  max: 6,
                  unit: 'days',
                  enabled: !_saving,
                  onChanged: (value) => setState(() => _days = value),
                ),
                const Divider(height: 1),
                SettingStepper(
                  label: 'Session length',
                  value: _minutes,
                  min: 15,
                  max: 60,
                  step: 5,
                  unit: 'min',
                  enabled: !_saving,
                  onChanged: (value) => setState(() => _minutes = value),
                ),
              ],
            ),
          ),
        ],
      ),
      _SettingsGroup(
        title: 'Practice',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SettingStepper(
              label: 'Repetitions per letter',
              value: _repetitions,
              min: 3,
              max: 10,
              unit: 'times',
              enabled: !_saving,
              onChanged: (value) => setState(() => _repetitions = value),
            ),
          ),
        ],
      ),
      if (_error != null) AppInlineError(message: _error!),
    ],
  );
}
