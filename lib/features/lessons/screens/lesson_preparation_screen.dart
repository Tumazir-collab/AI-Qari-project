import '../../../shared/widgets/layout/illustrated_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_routes.dart';
import '../../../core/localization/app_language.dart';
import '../../../shared/index.dart';
import '../../../shared/widgets/navigation/parent_access_button.dart';
import '../../family/view_models/family_view_models.dart';
import '../models/child_checklist_item.dart';
import '../models/lesson_launch.dart';
import '../models/lesson_preparation_state.dart';
import '../models/qari_guide.dart';
import '../services/lesson_guide_service.dart';
import '../view_models/lesson_view_models.dart';
import '../widgets/checklist_label_dialog.dart';
import '../widgets/takhti_journey_marker.dart';

class LessonPreparationScreen extends ConsumerStatefulWidget {
  const LessonPreparationScreen({
    required this.launch,
    this.manage = false,
    super.key,
  });

  final LessonLaunch launch;
  final bool manage;

  @override
  ConsumerState<LessonPreparationScreen> createState() {
    return _LessonPreparationScreenState();
  }
}

class _LessonPreparationScreenState
    extends ConsumerState<LessonPreparationScreen> {
  final Set<String> _checkedIds = {};
  AsyncNotifierProvider<LessonPreparationViewModel, LessonPreparationState>
  get _preparation => widget.manage
      ? parentLessonPreparationProvider(widget.launch)
      : lessonPreparationProvider(widget.launch);
  String? _seededPlanId;
  bool _submitting = false;
  QariMascotMood _mascotMood = QariMascotMood.idle;

  void _markChecklistSeeded() {
    final planId = widget.launch.studyPlanItemId;
    if (_seededPlanId == planId) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _seededPlanId == planId) {
        return;
      }
      setState(() {
        _checkedIds.clear();
        _mascotMood = QariMascotMood.idle;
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
      final current = ref.read(_preparation);
      if (current is AsyncData) {
        _markChecklistSeeded();
      }
    });
  }

  Future<void> _continueToLesson() async {
    if (_submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final completed = await ref
          .read(_preparation.notifier)
          .completeChecklist(_checkedIds.toList());
      if (!mounted) return;
      if (!completed) {
        showAppMessage(context, 'Check each step before you begin.');
        return;
      }
      await Navigator.of(context).pushNamed(
        AppRoutes.lessonContent,
        arguments: ref.read(_preparation).requireValue.launch,
      );
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Could not save your checklist. Your checks are still here. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _addChecklistItem() => _editChecklistLabel(null);

  Future<void> _editChecklistLabel(ChildChecklistItem? item) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChecklistLabelDialog(
        initialLabel: item?.label,
        onSave: (label) async {
          final notifier = ref.read(_preparation.notifier);
          if (item == null) {
            await notifier.addChecklistItem(label);
          } else {
            await notifier.updateChecklistItemLabel(
              itemId: item.id,
              label: label,
            );
          }
        },
      ),
    );
  }

  Future<void> _removeChecklistItem(ChildChecklistItem item) async {
    try {
      await ref.read(_preparation.notifier).removeChecklistItem(item.id);
      if (mounted) setState(() => _checkedIds.remove(item.id));
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not remove the step. Please try again.');
      }
    }
  }

  Future<void> _editChecklistItem(ChildChecklistItem item) =>
      _editChecklistLabel(item);

  Future<void> _selectQariGuide(QariGuide guide) async {
    try {
      await ref.read(_preparation.notifier).updateQariGuide(guide);
      ref.invalidate(familyDashboardProvider);
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Could not change the guide. Please try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preparation = ref.watch(_preparation);
    final strings = ref.watch(appStringsProvider);

    ref.listen(_preparation, (_, next) {
      if (next is AsyncData) {
        _markChecklistSeeded();
      }
    });

    return preparation.when(
      loading: () => const Scaffold(body: AppCenteredLoading()),
      error: (error, _) => Scaffold(
        body: appSafeErrorState(
          error: error,
          debugContext: 'lesson-preparation',
          message: 'We could not prepare this lesson. Please try again.',
          onRetry: () => ref.read(_preparation.notifier).refresh(),
        ),
      ),
      data: (state) {
        final requiredCount = state.checklistItems.length;
        final completedCount = state.checklistItems
            .where((item) => _checkedIds.contains(item.id))
            .length;
        final allChecked = requiredCount > 0 && completedCount == requiredCount;
        final showReadinessGuide = !widget.manage && !widget.launch.isLocked;
        final selectedGuide = QariGuide.byId(state.child.qariGuideId);
        final guideGreeting = const LessonGuideService().preparationGreeting(
          childName: state.child.displayName,
          guide: selectedGuide,
          learningPace: state.child.learningPace,
        );

        return AppScreenScaffold(
          title: widget.manage ? 'Preparation settings' : 'Let’s get ready',
          maxContentWidth: widget.manage ? null : 760,
          actions: widget.manage
              ? null
              : [
                  ParentAccessButton(
                    onAuthorized: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => LessonPreparationScreen(
                            launch: widget.launch,
                            manage: true,
                          ),
                        ),
                      );
                      if (mounted) ref.invalidate(_preparation);
                    },
                  ),
                ],
          showHeader: false,
          footer: widget.manage
              ? null
              : AppButton(
                  label: 'I’m ready',
                  onPressed:
                      allChecked && !state.launch.isLocked && !_submitting
                      ? _continueToLesson
                      : null,
                  iconData: Icons.menu_book_outlined,
                  loading: _submitting,
                  fullWidth: true,
                ),
          children: [
            if (widget.manage &&
                state.child.learningStarted &&
                state.lessonSession?.startedAt == null)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Earlier unassessed items may need practice to unlock the next Takhti.',
                ),
              ),
            if (widget.manage)
              Text(state.takhti.title, style: AppTextStyles.bodyMedium(context))
            else
              _ReadinessBanner(
                childId: widget.launch.childId,
                number: widget.launch.takhtiNumber,
                title: state.takhti.title,
                subtitle: state.takhti.description,
              ),
            SizedBox(height: widget.manage ? AppSpacing.md : 12),
            if (widget.manage)
              _GuideSelectionCard(
                strings: strings,
                selectedGuide: selectedGuide,
                greeting: guideGreeting,
                onSelected: _selectQariGuide,
              ),
            if (widget.manage) const SizedBox(height: AppSpacing.md),
            AppCard(
              key: const ValueKey('preparation-checklist'),
              padding: EdgeInsets.symmetric(vertical: widget.manage ? 16 : 0),
              backgroundColor: !widget.manage && allChecked
                  ? AppColors.primaryContainer
                  : AppColors.surfaceLight,
              borderColor: Colors.transparent,
              child: Column(
                children: [
                  if (widget.manage)
                    AppSectionHeader(
                      title: strings.text('preClassChecklist'),
                      icon: Icons.fact_check_outlined,
                      action: widget.manage
                          ? AppIconButton(
                              icon: Icons.add_circle_outline,
                              onPressed: _addChecklistItem,
                              tooltip: strings.text('addChecklistItem'),
                            )
                          : null,
                    ),
                  for (final item in state.checklistItems) ...[
                    _ChecklistTile(
                      key: ValueKey(item.id),
                      item: item,
                      checked: _checkedIds.contains(item.id),
                      canRemove: state.checklistItems.length > 1,
                      editable: widget.manage,
                      onChanged: (checked) {
                        setState(() {
                          if (checked) {
                            _checkedIds.add(item.id);
                          } else {
                            _checkedIds.remove(item.id);
                          }
                          final complete =
                              state.checklistItems.isNotEmpty &&
                              state.checklistItems.every(
                                (step) => _checkedIds.contains(step.id),
                              );
                          _mascotMood = complete
                              ? QariMascotMood.happy
                              : checked
                              ? QariMascotMood.idle
                              : QariMascotMood.sad;
                        });
                      },
                      onEdit: () => _editChecklistItem(item),
                      onRemove: () => _removeChecklistItem(item),
                    ),
                    if (!widget.manage && item != state.checklistItems.last)
                      const Divider(
                        height: 1,
                        indent: 56,
                        endIndent: 16,
                        color: AppColors.borderLight,
                      ),
                  ],
                ],
              ),
            ),
            if (widget.launch.isLocked) ...[
              const SizedBox(height: AppSpacing.md),
              AppEmptyMessage(
                message: strings.text('lockedLessonMessage'),
                icon: Icons.lock_outline_rounded,
              ),
            ],
            if (showReadinessGuide)
              _ReadinessGuide(
                guide: selectedGuide,
                ready: allChecked,
                mood: _mascotMood,
                height:
                    (MediaQuery.sizeOf(context).height -
                            680 +
                            (5 - requiredCount).clamp(0, 5) * 56)
                        .clamp(120.0, 260.0),
              ),
          ],
        );
      },
    );
  }
}

class _GuideSelectionCard extends StatelessWidget {
  const _GuideSelectionCard({
    required this.strings,
    required this.selectedGuide,
    required this.greeting,
    required this.onSelected,
  });

  final AppStrings strings;
  final QariGuide selectedGuide;
  final String greeting;
  final ValueChanged<QariGuide> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.primaryContainer,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: const QariMascot(
                  height: 56,
                  width: 56,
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
                      strings.text('guideReadyTitle'),
                      style: AppTextStyles.titleMedium(context),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(greeting, style: AppTextStyles.bodyMedium(context)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final guide in QariGuide.values)
                ChoiceChip(
                  label: Text(guide.name),
                  selected: guide.id == selectedGuide.id,
                  onSelected: (_) => onSelected(guide),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadinessGuide extends StatelessWidget {
  const _ReadinessGuide({
    required this.guide,
    required this.ready,
    required this.height,
    required this.mood,
  });
  final QariGuide guide;
  final bool ready;
  final double height;
  final QariMascotMood mood;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: ExcludeSemantics(
              child: QariMascot(mood: mood, height: height, width: height),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ready ? AppColors.secondaryContainer : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ready ? 'All set!' : 'Let’s prepare',
                    style: AppTextStyles.titleMedium(context),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    ready
                        ? 'Take a calm breath. Your lesson is next.'
                        : 'Tick each step, then we can begin.',
                    style: AppTextStyles.bodyMedium(context),
                  ),
                  const SizedBox(height: 10),
                  Text(guide.name, style: AppTextStyles.labelMedium(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReadinessBanner extends StatelessWidget {
  const _ReadinessBanner({
    required this.childId,
    required this.number,
    required this.title,
    required this.subtitle,
  });
  final String childId;
  final int number;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => IllustratedScene(
    asset: 'assets/icons/lesson_study_nook.svg',
    minHeight: 112,
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(title, style: AppTextStyles.titleLarge(context)),
            ),
            const SizedBox(width: 12),
            TakhtiJourneyMarker(childId: childId, number: number),
          ],
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: AppTextStyles.bodyMedium(
              context,
            ).copyWith(color: AppColors.textPrimary),
          ),
        ],
      ],
    ),
  );
}

class _ChecklistTile extends StatefulWidget {
  const _ChecklistTile({
    required this.item,
    required this.checked,
    required this.canRemove,
    this.editable = false,
    required this.onChanged,
    required this.onEdit,
    required this.onRemove,
    super.key,
  });

  final ChildChecklistItem item;
  final bool checked;
  final bool canRemove;
  final bool editable;
  final ValueChanged<bool> onChanged;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  State<_ChecklistTile> createState() => _ChecklistTileState();
}

class _ChecklistTileState extends State<_ChecklistTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.025,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.025,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 65,
    ),
  ]).animate(_pop);
  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant _ChecklistTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.checked &&
        !oldWidget.checked &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.editable) {
      return ListTile(
        title: Text(widget.item.label),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Edit checklist item',
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Remove checklist item',
              onPressed: widget.canRemove ? widget.onRemove : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ],
        ),
      );
    }
    return ScaleTransition(
      scale: _scale,
      child: Material(
        color: widget.checked
            ? AppColors.secondaryContainer
            : Colors.transparent,
        elevation: 0,
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        shadowColor: AppColors.primaryDark.withValues(alpha: .1),
        child: CheckboxListTile(
          value: widget.checked,
          onChanged: (value) => widget.onChanged(value ?? false),
          minTileHeight: 48,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          secondary: ExcludeSemantics(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: widget.checked
                  ? const Icon(
                      Icons.auto_awesome_rounded,
                      key: ValueKey('checked-spark'),
                      size: 20,
                      color: AppColors.secondaryDark,
                    )
                  : const SizedBox(key: ValueKey('no-spark'), width: 20),
            ),
          ),
          title: Text(
            widget.item.label,
            style: AppTextStyles.titleMedium(context),
          ),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ),
    );
  }
}
