import 'package:flutter/material.dart';
import '../../../app/app_navigation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_language.dart';
import '../../../shared/index.dart';
import '../../lessons/models/qari_guide.dart';
import '../models/child_profile.dart';
import '../../lessons/models/qaida_curriculum.dart';
import '../utils/child_age.dart';
import '../view_models/family_view_models.dart';

class ChildProfileFormScreen extends ConsumerStatefulWidget {
  const ChildProfileFormScreen({this.childId, super.key});

  final String? childId;

  @override
  ConsumerState<ChildProfileFormScreen> createState() =>
      _ChildProfileFormScreenState();
}

class _ChildProfileFormScreenState
    extends ConsumerState<ChildProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _birthYearController = TextEditingController();
  LearningPace _pace = LearningPace.standard;
  String _qariGuideId = QariGuide.defaultId;
  double _takhti = 1;
  double _mastery = 80;
  int _step = 0;
  String? _savedChildId;
  bool _seeded = false;
  bool _learningStarted = false;
  bool _saving = false;
  bool _deleting = false;

  void _onBirthYearChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    _birthYearController.addListener(_onBirthYearChanged);
  }

  @override
  void dispose() {
    _birthYearController.removeListener(_onBirthYearChanged);
    _nameController.dispose();
    _birthYearController.dispose();
    super.dispose();
  }

  void _seedForm(ChildProfile? child) {
    if (_seeded || child == null) {
      return;
    }
    _nameController.text = child.displayName;
    _birthYearController.text = child.birthYear?.toString() ?? '';
    _pace = child.learningPace;
    _qariGuideId = QariGuide.byId(child.qariGuideId).id;
    _takhti = child.currentTakhti.toDouble();
    _learningStarted = child.learningStarted;
    _mastery = child.masteryThreshold.toDouble();
    _seeded = true;
  }

  String? _validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter the learner name.';
    }
    if (trimmed.length < 2) {
      return 'Name must be at least 2 characters.';
    }
    return null;
  }

  String? _validateBirthYear(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    final year = int.tryParse(trimmed);
    final currentYear = DateTime.now().year;
    if (year == null || year < 2012 || year > currentYear) {
      return 'Enter a valid learner birth year.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || _deleting) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _saving = true);
    final input = ChildProfileInput(
      displayName: _nameController.text,
      birthYear: int.tryParse(_birthYearController.text.trim()),
      learningPace: _pace,
      currentTakhti: _takhti.round(),
      masteryThreshold: _mastery.round(),
      qariGuideId: _qariGuideId,
    );

    try {
      final notifier = ref.read(familyDashboardProvider.notifier);
      if (widget.childId == null && _savedChildId == null) {
        await notifier.addChild(input);
        _savedChildId = ref
            .read(familyDashboardProvider)
            .value
            ?.selectedChild
            ?.id;
      } else {
        await notifier.updateChild(
          childId: widget.childId ?? _savedChildId!,
          input: input,
        );
      }
      if (mounted) {
        if (widget.childId == null && _savedChildId != null) {
          await AppNavigation.goTo(
            context,
            AppMainDestination.studyPlan,
            childId: _savedChildId,
          );
        } else {
          Navigator.of(context).pop();
        }
      }
    } catch (error) {
      debugPrint('Could not save child profile: $error');
      if (mounted) {
        showAppMessage(
          context,
          'Could not save the learner profile. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final strings = ref.read(appStringsProvider);
    if (widget.childId == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(strings.text('removeChildConfirmTitle')),
          content: Text(strings.text('removeChildConfirmBody')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.text('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(strings.text('removeChildConfirmAction')),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _deleting = true);
    try {
      await ref
          .read(familyDashboardProvider.notifier)
          .deleteChild(childId: widget.childId!);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      debugPrint('Could not delete child profile: $error');
      if (mounted) {
        showAppMessage(
          context,
          'Could not finish deleting the learner. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(familyDashboardProvider);
    final strings = ref.watch(appStringsProvider);
    final child = dashboard.value?.children
        .where((candidate) => candidate.id == widget.childId)
        .firstOrNull;
    _seedForm(child);

    final birthYearParsed = int.tryParse(_birthYearController.text.trim());
    final age = approximateAgeFromBirthYear(birthYearParsed);

    return Directionality(
      textDirection: strings.textDirection,
      child: AppScreenScaffold(
        title: widget.childId == null ? 'Add learner' : 'Edit learner',
        subtitle: widget.childId == null
            ? 'Step ${_step + 1} of 3 · ${_step == 0 ? 'Learner details' : 'Learning preferences'}'
            : 'Learning preferences and profile details',
        headerTrailing: AppSelectableChildAvatar(
          name: _nameController.text.trim().isEmpty
              ? strings.text('childName')
              : _nameController.text,
          selected: true,
          size: AppAvatarSize.large,
        ),
        footer: AppButton(
          label: widget.childId == null
              ? (_step == 0
                    ? 'Next: learning preferences'
                    : 'Save and set routine')
              : strings.text('save'),
          onPressed: _saving || _deleting
              ? null
              : () {
                  if (widget.childId == null && _step == 0) {
                    if (_formKey.currentState!.validate()) {
                      setState(() => _step = 1);
                    }
                  } else {
                    _save();
                  }
                },
          iconData: widget.childId == null && _step == 0
              ? Icons.arrow_forward_rounded
              : Icons.save_outlined,
          loading: _saving,
          fullWidth: true,
        ),
        children: [
          Form(
            key: _formKey,
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.cardPaddingLarge),
              child: Column(
                children: [
                  if (widget.childId != null || _step == 0) ...[
                    AppTextField(
                      controller: _nameController,
                      label: strings.text('childName'),
                      icon: Icons.child_care_outlined,
                      validator: _validateName,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: AppSpacing.fieldSpacing),
                    AppTextField(
                      controller: _birthYearController,
                      label: strings.text('birthYear'),
                      icon: Icons.cake_outlined,
                      keyboardType: TextInputType.number,
                      validator: _validateBirthYear,
                    ),
                    if (age != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          strings
                              .text('approximateAge')
                              .replaceAll('{age}', '$age'),
                          style: AppTextStyles.mutedText(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (widget.childId != null || _step == 1) ...[
                    DropdownButtonFormField<LearningPace>(
                      initialValue: _pace,
                      decoration: InputDecoration(
                        labelText: strings.text('learningPace'),
                        prefixIcon: const Icon(Icons.speed_outlined),
                      ),
                      items: [
                        for (final pace in LearningPace.values)
                          DropdownMenuItem(
                            value: pace,
                            child: Text(pace.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _pace = value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _QariGuideSelector(
                      strings: strings,
                      selectedGuideId: _qariGuideId,
                      onSelected: (guide) {
                        setState(() => _qariGuideId = guide.id);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sectionSpacingLarge),
                    DropdownButtonFormField<int>(
                      initialValue: _takhti.round(),
                      decoration: InputDecoration(
                        labelText: _learningStarted
                            ? 'Current Takhti (progress managed)'
                            : 'Starting Takhti',
                        helperText: _learningStarted
                            ? 'This advances as lessons are completed.'
                            : 'Choose where this learner begins. This does not award mastery.',
                        helperMaxLines: 3,
                      ),
                      items: [
                        for (
                          var number = 1;
                          number <= maxCatalogTakhti;
                          number++
                        )
                          DropdownMenuItem(
                            value: number,
                            child: Text('Takhti $number'),
                          ),
                      ],
                      onChanged: _learningStarted
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _takhti = value.toDouble());
                              }
                            },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (widget.childId == null && _step == 1)
            TextButton(
              onPressed: _saving ? null : () => setState(() => _step = 0),
              child: const Text('Back to learner details'),
            ),
          if (widget.childId != null) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const Text(
              'Remove learner and data',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Permanently removes this learner and their learning records and recordings.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _saving || _deleting ? null : _confirmDelete,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(color: Theme.of(context).colorScheme.error),
                minimumSize: const Size(double.infinity, 56),
              ),
              icon: const Icon(Icons.delete_outline),
              label: Text(_deleting ? 'Deleting learner…' : 'Delete learner'),
            ),
          ],
        ],
      ),
    );
  }
}

class _QariGuideSelector extends StatelessWidget {
  const _QariGuideSelector({
    required this.strings,
    required this.selectedGuideId,
    required this.onSelected,
  });

  final AppStrings strings;
  final String selectedGuideId;
  final ValueChanged<QariGuide> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.text('qariGuide'),
          style: AppTextStyles.titleSmall(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.text('qariGuideSubtitle'),
          style: AppTextStyles.mutedText(context),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final guide in QariGuide.values)
              _QariGuideOption(
                guide: guide,
                selected: guide.id == selectedGuideId,
                onTap: () => onSelected(guide),
              ),
          ],
        ),
      ],
    );
  }
}

class _QariGuideOption extends StatelessWidget {
  const _QariGuideOption({
    required this.guide,
    required this.selected,
    required this.onTap,
  });

  final QariGuide guide;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: const QariMascot(
                height: 64,
                width: 64,
                portrait: true,
                animate: false,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guide.name,
                    style: AppTextStyles.titleMedium(context).copyWith(
                      color: selected
                          ? AppColors.primaryDark
                          : AppColors.textBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
