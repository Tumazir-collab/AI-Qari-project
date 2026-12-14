import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/foundation.dart' show listEquals;
import '../../../core/learning_date.dart';
import '../../lessons/models/qari_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/app_navigation.dart';
import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../../../shared/widgets/layout/courtyard_home_header.dart';
import '../models/child_profile.dart';
import '../models/family_dashboard_state.dart';
import '../view_models/family_view_models.dart';

class FamilyDashboardScreen extends ConsumerWidget {
  const FamilyDashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(familyDashboardProvider);
    return dashboard.when(
      loading: () => const AppPageLoading(),
      error: (error, _) => appSafeErrorState(
        error: error,
        debugContext: 'family-dashboard',
        message: 'Your learners could not be loaded.',
        onRetry: () => ref.read(familyDashboardProvider.notifier).refresh(),
      ),
      data: (state) => RefreshIndicator(
        onRefresh: () => ref.read(familyDashboardProvider.notifier).refresh(),
        child: SingleChildScrollView(
          primary: false,
          key: const PageStorageKey('parent-home'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: ParentHomeContent(
                state: state,
                parentName: state.parentName,
                onAccount: () =>
                    Navigator.pushNamed(context, AppRoutes.familySettings),
                onAdd: () => Navigator.pushNamed(context, AppRoutes.addChild),
                onEdit: (child) => Navigator.pushNamed(
                  context,
                  AppRoutes.editChild,
                  arguments: child.id,
                ),
                onStart: (child) => AppNavigation.goTo(
                  context,
                  AppMainDestination.learn,
                  childId: child.id,
                ),
                onPlan: (child) => AppNavigation.goTo(
                  context,
                  AppMainDestination.studyPlan,
                  childId: child.id,
                ),
                onProgress: (child) => AppNavigation.goTo(
                  context,
                  AppMainDestination.progress,
                  childId: child.id,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ParentHomeContent extends StatelessWidget {
  const ParentHomeContent({
    required this.state,
    this.parentName,
    this.onAccount,
    this.showHeaderControls = true,
    required this.onAdd,
    required this.onStart,
    required this.onPlan,
    required this.onProgress,
    required this.onEdit,
    super.key,
  });
  final FamilyDashboardState state;
  final String? parentName;
  final VoidCallback? onAccount;
  final bool showHeaderControls;
  final VoidCallback onAdd;
  final ValueChanged<ChildProfile> onStart, onPlan, onProgress, onEdit;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CourtyardHomeHeader(
        parentName: parentName,
        onAccount: onAccount,
        showControls: showHeaderControls,
        guideAsset: QariGuide.byId(state.selectedChild?.qariGuideId).assetPath,
        actionLabel: state.selectedChild == null ? 'Set up a learner' : null,
        onAction: state.selectedChild == null ? onAdd : null,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              children: [
                Text('Your learners', style: AppTextStyles.titleLarge(context)),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: const Text('Add learner'),
                ),
              ],
            ),
            const SizedBox(height: 2),
            if (state.children.isEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  AppAssets.authWelcome,
                  height: 200,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Welcome to AI.QARI',
                style: AppTextStyles.titleLarge(context),
              ),
              const SizedBox(height: 8),
              const Text('Add a learner to get started.'),
              const SizedBox(height: 24),
              AppButton(
                label: 'Add your first learner',
                onPressed: onAdd,
                fullWidth: true,
                iconData: Icons.add,
              ),
            ] else
              ParentLearnerDeck(
                state: state,
                onStart: onStart,
                onPlan: onPlan,
                onProgress: onProgress,
                onEdit: onEdit,
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ],
  );
}

class ParentLearnerDeck extends StatefulWidget {
  const ParentLearnerDeck({
    required this.state,
    required this.onStart,
    required this.onPlan,
    required this.onProgress,
    required this.onEdit,
    super.key,
  });

  final FamilyDashboardState state;
  final ValueChanged<ChildProfile> onStart, onPlan, onProgress, onEdit;

  @override
  State<ParentLearnerDeck> createState() => _ParentLearnerDeckState();
}

typedef _LearnerCardPose = ({Offset offset, double scale, double angle});

class _ParentLearnerDeckState extends State<ParentLearnerDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shuffle;
  String? _frontId;
  String? _pendingId;
  int _shuffleCount = 0;
  int _slot = 0;
  double _exitSide = 1;
  bool get _moving => _pendingId != null;
  double get _swapAt => const [.455, .455, .5, .59][_slot];

  int get _index {
    final found = widget.state.children.indexWhere(
      (child) => child.id == _frontId,
    );
    return found < 0 ? 0 : found;
  }

  @override
  void initState() {
    super.initState();
    _frontId =
        widget.state.selectedChildId ?? widget.state.children.firstOrNull?.id;
    _shuffle = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _moving) {
          setState(() {
            _frontId = _pendingId;
            _pendingId = null;
          });
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_moving && MediaQuery.disableAnimationsOf(context)) {
      _shuffle.value = 1;
    }
  }

  @override
  void didUpdateWidget(ParentLearnerDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(
      oldWidget.state.children.map((child) => child.id).toList(),
      widget.state.children.map((child) => child.id).toList(),
    )) {
      _shuffle.stop();
      _pendingId = null;
    }
    if (!widget.state.children.any((child) => child.id == _frontId)) {
      _frontId = widget.state.children.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _shuffle.dispose();
    super.dispose();
  }

  void _cycle(int direction, {double? exitSide}) {
    final children = widget.state.children;
    if (_moving || children.length < 2) return;
    final nextId = children[(_index + direction) % children.length].id;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _frontId = nextId);
      return;
    }
    setState(() {
      _slot = _shuffleCount++ % 4;
      _exitSide = exitSide ?? const [1.0, -1.0, 1.0, -1.0][_slot] * direction;
      _pendingId = nextId;
    });
    _shuffle.duration = Duration(milliseconds: _slot == 3 ? 384 : 367);
    _shuffle.forward(from: 0);
  }

  int _depth(int index, int front) =>
      (index - front) % widget.state.children.length;

  _LearnerCardPose _rest(int depth) => switch (depth) {
    0 => (offset: Offset.zero, scale: 1, angle: 0),
    1 => (offset: const Offset(8, -20), scale: .965, angle: .045),
    _ => (offset: const Offset(-5, -28), scale: .93, angle: -.055),
  };

  _LearnerCardPose _mix(_LearnerCardPose a, _LearnerCardPose b, double t) => (
    offset: Offset.lerp(a.offset, b.offset, t)!,
    scale: lerpDouble(a.scale, b.scale, t)!,
    angle: lerpDouble(a.angle, b.angle, t)!,
  );

  double _promotion(double t) {
    if (t <= .25) return 0;
    if (t < .5) return (t - .25) / .25 * .55;
    return .55 + .45 * Curves.easeOutCubic.transform((t - .5) / .5);
  }

  _LearnerCardPose _pose(int index, int next, double width) {
    final start = _rest(_depth(index, _index));
    if (!_moving) return start;
    final t = _shuffle.value;
    final end = _rest(_depth(index, next));
    if (index != _index) return _mix(start, end, _promotion(t));
    final peak = (
      offset: Offset(width * .82 * _exitSide, width * .045),
      scale: .48,
      angle: const [8.2, 11.0, 19.5, 11.24][_slot] * math.pi / 180 * _exitSide,
    );
    if (t <= _swapAt) {
      final outward = Curves.easeInCubic.transform(t / _swapAt);
      return _mix(start, peak, outward);
    }
    final returning = (t - _swapAt) / (1 - _swapAt);
    final pose = _mix(peak, end, Curves.easeOutCubic.transform(returning));
    return (
      offset:
          pose.offset + Offset(0, math.sin(returning * math.pi) * width * .065),
      scale: pose.scale,
      angle: pose.angle,
    );
  }

  Widget _card(int index, {bool interactive = false, double elevation = 2}) {
    final child = widget.state.children[index];
    return ParentLearnerCard(
      child: child,
      summary: widget.state.summaryFor(child.id),
      elevation: elevation,
      onCycle: interactive && widget.state.children.length > 1
          ? () => _cycle(1)
          : null,
      onStart: () => widget.onStart(child),
      onPlan: () => widget.onPlan(child),
      onProgress: () => widget.onProgress(child),
      onEdit: () => widget.onEdit(child),
    );
  }

  Widget _stack(double width) {
    final count = widget.state.children.length;
    final front = _index;
    final next = _moving
        ? widget.state.children.indexWhere((child) => child.id == _pendingId)
        : front;
    final layers = <int>{
      for (var depth = 0; depth < math.min(count, 3); depth++)
        (front + depth) % count,
      if (_moving)
        for (var depth = 0; depth < math.min(count, 3); depth++)
          (next + depth) % count,
    }.toList();
    final behind = _moving && _shuffle.value >= _swapAt;
    layers.sort((a, b) {
      int layer(int index) {
        if (_moving && index == front) return behind ? -count - 1 : 1;
        return -_depth(index, behind ? next : front);
      }

      return layer(a).compareTo(layer(b));
    });
    return Stack(
      key: const ValueKey('learner-deck-stack'),
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [for (final index in layers) _layer(index, next, width)],
    );
  }

  Widget _layer(int index, int next, double width) {
    final id = widget.state.children[index].id;
    final interactive = !_moving && index == _index;
    final pose = _pose(index, next, width);
    final lift = index == _index && _moving
        ? math.sin(math.pi * _shuffle.value)
        : 0.0;
    return KeyedSubtree(
      key: ValueKey('learner-layer-$id'),
      child: ExcludeSemantics(
        excluding: !interactive,
        child: ExcludeFocus(
          excluding: !interactive,
          child: IgnorePointer(
            ignoring: !interactive,
            child: Transform(
              key: ValueKey('learner-pose-$id'),
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(pose.scale, pose.scale, 1)
                ..rotateZ(pose.angle)
                ..setTranslationRaw(pose.offset.dx, pose.offset.dy, 0),
              child: RepaintBoundary(
                child: _card(
                  index,
                  interactive: interactive,
                  elevation: index == _index ? 3 + lift * 10 : 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.state.children.length;
    if (count == 0) return const SizedBox.shrink();
    if (count == 1) return _card(0, interactive: true);
    return AnimatedBuilder(
      animation: _shuffle,
      builder: (context, _) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Previous learner',
                onPressed: _moving ? null : () => _cycle(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  label: 'Learner ${_index + 1} of $count',
                  child: Text(
                    '${widget.state.children[_index].displayName} · ${_index + 1} / $count',
                    style: AppTextStyles.labelLarge(context),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next learner',
                onPressed: _moving ? null : () => _cycle(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 28, 8, 18),
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                final speed = details.primaryVelocity ?? 0;
                if (speed.abs() > 100) {
                  _cycle(speed < 0 ? 1 : -1, exitSide: speed.sign);
                }
              },
              child: LayoutBuilder(
                builder: (context, constraints) => _stack(constraints.maxWidth),
              ),
            ),
          ),
          if (count <= 7)
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _index
                            ? AppColors.primary
                            : AppColors.borderDefault,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ParentLearnerCard extends StatelessWidget {
  const ParentLearnerCard({
    required this.child,
    required this.summary,
    required this.onStart,
    required this.onPlan,
    required this.onProgress,
    required this.onEdit,
    this.onCycle,
    this.elevation = 2,
    super.key,
  });
  final VoidCallback? onCycle;
  final double elevation;
  final ChildProfile child;
  final ChildLearningSummary summary;
  final VoidCallback onStart, onPlan, onProgress, onEdit;
  @override
  Widget build(BuildContext context) {
    final noRoutine =
        summary.rewards != null &&
        !summary.rewards!.hasActiveRoutine &&
        summary.rewards!.todayStatus == 'no_routine';
    final next = summary.nextPlanItem;
    final now = LearningDate.today();
    final today = next != null && DateUtils.isSameDay(now, next.lessonDate);
    final timeParts = next?.sessionTime.split(':') ?? const <String>[];
    final hour = timeParts.isEmpty ? 0 : int.tryParse(timeParts.first) ?? 0;
    final minute = timeParts.length < 2 ? 0 : int.tryParse(timeParts[1]) ?? 0;
    final date = next == null
        ? 'No upcoming session'
        : '${today ? 'Today' : MaterialLocalizations.of(context).formatShortDate(next.lessonDate)}, ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59)), alwaysUse24HourFormat: false)}';
    return AppCard(
      key: ValueKey('learner-${child.id}'),
      onTap: onCycle,
      elevation: elevation,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: noRoutine
                    ? AppColors.secondaryContainer
                    : AppColors.primaryContainer,
                foregroundColor: AppColors.textPrimary,
                child: Text(
                  child.displayName.characters.firstOrNull?.toUpperCase() ??
                      '?',
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.displayName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Takhti ${child.currentTakhti}${child.currentTakhti == 1
                          ? ' · Arabic letters'
                          : child.currentTakhti == 2
                          ? ' · Joining letters'
                          : ''}',
                      style: AppTextStyles.bodyMedium(context),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Options for ${child.displayName}',
                icon: const Icon(Icons.more_vert, size: 21),
                onSelected: (value) =>
                    value == 'edit' ? onEdit() : onProgress(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit learner')),
                  PopupMenuItem(
                    value: 'progress',
                    child: Text('View progress'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          if (noRoutine) ...[
            const SizedBox(height: 8),
            Text(
              'Routine needed',
              style: AppTextStyles.titleMedium(
                context,
              ).copyWith(color: AppColors.secondaryDark),
            ),
            const SizedBox(height: 8),
            const Text('Choose study days to get started.'),
          ] else ...[
            _Detail(label: 'Next session', value: date),
            const Divider(height: 1),
            _Detail(
              label: 'Completed lessons',
              value: '${summary.completedCount}',
            ),
          ],
          const SizedBox(height: 14),
          AppButton(
            key: ValueKey('start-${child.id}'),
            label: noRoutine ? 'Set up routine' : 'Start learning',
            onPressed: noRoutine ? onPlan : onStart,
            fullWidth: true,
            size: AppButtonSize.small,
            variant: noRoutine
                ? AppButtonVariant.outlined
                : AppButtonVariant.filled,
            iconData: noRoutine ? null : Icons.play_arrow_rounded,
          ),
          if (!noRoutine)
            TextButton(
              onPressed: onProgress,
              child: const Text('View progress'),
            ),
          if (noRoutine) const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: AppTextStyles.bodyMedium(context))),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTextStyles.titleSmall(context),
          ),
        ),
      ],
    ),
  );
}
