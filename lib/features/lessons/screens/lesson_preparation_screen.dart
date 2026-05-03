import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../../family/extensions/study_plan_item_status_l10n.dart';
import '../../family/view_models/family_view_models.dart';
import '../models/child_checklist_item.dart';
import '../models/lesson_launch.dart';
import '../view_models/lesson_view_models.dart';

class LessonPreparationScreen extends ConsumerStatefulWidget {
  const LessonPreparationScreen({required this.launch, super.key});

  final LessonLaunch launch;

  @override
  ConsumerState<LessonPreparationScreen> createState() {
    return _LessonPreparationScreenState();
  }
}

class _LessonPreparationScreenState
    extends ConsumerState<LessonPreparationScreen> {
  final Set<String> _checkedIds = {};
  String? _seededPlanId;
  bool _submitting = false;

  void _scheduleChecklistSeedFromServer(List<String> savedIds) {
    final planId = widget.launch.studyPlanItemId;
    if (_seededPlanId == planId) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _seededPlanId == planId) {
        return;
      }
      setState(() {
        _checkedIds
          ..clear()
          ..addAll(savedIds);
        _seededPlanId = planId;
      });
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final current = ref.read(lessonPreparationProvider(widget.launch));
      if (current case AsyncData(:final value)) {
        _scheduleChecklistSeedFromServer(
          value.sessionChecklist?.checkedItemIds ?? const [],
        );
      }
    });
  }

  Future<void> _continueToLesson() async {
    if (_submitting) {
      return;
    }
    setState(() => _submitting = true);
    final completed = await ref
        .read(lessonPreparationProvider(widget.launch).notifier)
        .completeChecklist(_checkedIds.toList());
    if (!mounted) {
      return;
    }
    setState(() => _submitting = false);
    if (!completed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complete every checklist item first.')),
      );
      return;
    }
    Navigator.of(
      context,
    ).pushNamed(AppRoutes.lessonContent, arguments: widget.launch);
  }

  Future<void> _addChecklistItem() async {
    final controller = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add checklist item'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Item label'),
            textInputAction: TextInputAction.done,
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: 'Add',
              onPressed: () => Navigator.of(context).pop(controller.text),
              variant: AppButtonVariant.filled,
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (label == null || label.trim().length < 2) {
      return;
    }
    await ref
        .read(lessonPreparationProvider(widget.launch).notifier)
        .addChecklistItem(label);
  }

  Future<void> _removeChecklistItem(ChildChecklistItem item) async {
    final removedChecked = _checkedIds.remove(item.id);
    if (removedChecked && mounted) {
      setState(() {});
    }
    await ref
        .read(lessonPreparationProvider(widget.launch).notifier)
        .removeChecklistItem(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final preparation = ref.watch(lessonPreparationProvider(widget.launch));
    final strings = ref.watch(appStringsProvider);

    ref.listen(
      lessonPreparationProvider(widget.launch),
      (_, next) {
        if (next case AsyncData(:final value)) {
          _scheduleChecklistSeedFromServer(
            value.sessionChecklist?.checkedItemIds ?? const [],
          );
        }
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Lesson preparation')),
      body: preparation.when(
        loading: () => const AppCenteredLoading(),
        error: (error, _) => AppErrorState(
          message: error.toString(),
          onRetry: () => ref
              .read(lessonPreparationProvider(widget.launch).notifier)
              .refresh(),
        ),
        data: (state) {
          final requiredCount = state.checklistItems.length;
          final completedCount = state.checklistItems
              .where((item) => _checkedIds.contains(item.id))
              .length;
          final allChecked =
              requiredCount > 0 && completedCount == requiredCount;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              AppSectionHeaderBlock(
                title: state.takhti.title,
                subtitle: state.takhti.description ??
                    'Prepare the learner before opening the lesson.',
              ),
              const SizedBox(height: AppSpacing.lg),
              _ProgressHeader(
                completedCount: completedCount,
                requiredCount: requiredCount,
                statusLabel: widget.launch.status.localized(strings),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                title: 'Pre-class checklist',
                action: AppIconButton(
                  icon: Icons.add_circle_outline,
                  onPressed: _addChecklistItem,
                  tooltip: 'Add checklist item',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final item in state.checklistItems)
                _ChecklistTile(
                  item: item,
                  checked: _checkedIds.contains(item.id),
                  canRemove: state.checklistItems.length > 1,
                  onChanged: (checked) {
                    setState(() {
                      if (checked) {
                        _checkedIds.add(item.id);
                      } else {
                        _checkedIds.remove(item.id);
                      }
                    });
                  },
                  onRemove: () => _removeChecklistItem(item),
                ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Open lesson',
                onPressed: allChecked && !widget.launch.isLocked && !_submitting
                    ? _continueToLesson
                    : null,
                iconData: Icons.menu_book_outlined,
                loading: _submitting,
                fullWidth: true,
              ),
              if (widget.launch.isLocked) ...[
                const SizedBox(height: AppSpacing.md),
                AppEmptyMessage(
                  message:
                      'This planned lesson is locked because it is missed or skipped.',
                  icon: Icons.lock_outline_rounded,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({
    required this.completedCount,
    required this.requiredCount,
    required this.statusLabel,
  });

  final int completedCount;
  final int requiredCount;
  final String statusLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppCompactStatCard(
            label: 'Checklist',
            value: '$completedCount/$requiredCount',
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: AppCompactStatCard(
            label: 'Plan status',
            value: statusLabel,
          ),
        ),
      ],
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.item,
    required this.checked,
    required this.canRemove,
    required this.onChanged,
    required this.onRemove,
  });

  final ChildChecklistItem item;
  final bool checked;
  final bool canRemove;
  final ValueChanged<bool> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppMaterialCard(
      child: CheckboxListTile(
        value: checked,
        onChanged: (value) => onChanged(value ?? false),
        title: Text(item.label),
        secondary: canRemove
            ? AppIconButton(
                onPressed: onRemove,
                icon: Icons.remove_circle_outline,
                tooltip: 'Remove checklist item',
              )
            : null,
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }
}