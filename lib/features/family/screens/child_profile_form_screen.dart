import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/index.dart';
import '../models/child_profile.dart';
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
  double _takhti = 1;
  double _mastery = 80;
  bool _seeded = false;
  bool _saving = false;
  bool _deactivating = false;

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
    _takhti = child.currentTakhti.toDouble();
    _mastery = child.masteryThreshold.toDouble();
    _seeded = true;
  }

  String? _validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter the child name.';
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
      return 'Enter a valid child birth year.';
    }
    return null;
  }

  Future<void> _save() async {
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
    );

    try {
      final notifier = ref.read(familyDashboardProvider.notifier);
      if (widget.childId == null) {
        await notifier.addChild(input);
      } else {
        await notifier.updateChild(childId: widget.childId!, input: input);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save child profile: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmDeactivate() async {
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
    setState(() => _deactivating = true);
    try {
      await ref
          .read(familyDashboardProvider.notifier)
          .deactivateChild(childId: widget.childId!);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove profile: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deactivating = false);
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
    final age = approximateAgeFromBirthYear(
      birthYearParsed,
    );

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.childId == null
                ? strings.text('addChild')
                : strings.text('editChild'),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              AppTextField(
                controller: _nameController,
                label: strings.text('childName'),
                icon: Icons.child_care_outlined,
                validator: _validateName,
                textInputAction: TextInputAction.next,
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
                Text(
                  strings.text('approximateAge').replaceAll('{age}', '$age'),
                  style: AppTextStyles.mutedText(context),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              DropdownButtonFormField<LearningPace>(
                initialValue: _pace,
                decoration: InputDecoration(
                  labelText: strings.text('learningPace'),
                  prefixIcon: const Icon(Icons.speed_outlined),
                ),
                items: [
                  for (final pace in LearningPace.values)
                    DropdownMenuItem(value: pace, child: Text(pace.label)),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _pace = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sectionSpacingLarge),
              AppSliderField(
                label: strings.text('takhti'),
                value: _takhti,
                min: 1,
                max: 30,
                divisions: 29,
                suffix: _takhti.round().toString(),
                onChanged: (value) => setState(() => _takhti = value),
              ),
              AppSliderField(
                label: strings.text('mastery'),
                value: _mastery,
                min: 60,
                max: 100,
                divisions: 8,
                suffix: '${_mastery.round()}%',
                onChanged: (value) => setState(() => _mastery = value),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppButton(
                label: strings.text('save'),
                onPressed: _saving || _deactivating ? null : _save,
                iconData: Icons.save_outlined,
                loading: _saving,
                fullWidth: true,
              ),
              if (widget.childId != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: strings.text('removeChildFromDashboard'),
                  onPressed: _saving || _deactivating ? null : _confirmDeactivate,
                  iconData: Icons.person_off_outlined,
                  variant: AppButtonVariant.outlined,
                  loading: _deactivating,
                  fullWidth: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
