import '../widgets/journey_bush_node.dart';
import '../../family/view_models/family_view_models.dart';
import '../models/qaida_curriculum.dart';
import '../models/qari_guide.dart';
import '../../../shared/widgets/layout/courtyard_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/app_navigation.dart';
import '../../../app/app_routes.dart';
import '../../../shared/index.dart';
import '../models/learner_curriculum.dart';
import '../services/learner_curriculum_service.dart';
import '../view_models/lesson_view_models.dart';
import '../widgets/takhti_journey_scenery.dart';
export '../view_models/lesson_view_models.dart'
    show learnerCurriculumServiceProvider;

class StartResumeLessonButton extends ConsumerStatefulWidget {
  const StartResumeLessonButton({
    required this.childId,
    this.completed = false,
    this.variant = AppButtonVariant.filled,
    this.compact = false,
    this.label,
    this.showArrow = true,
    super.key,
  });
  final String childId;
  final bool completed;
  final AppButtonVariant variant;
  final bool compact, showArrow;
  final String? label;
  @override
  ConsumerState<StartResumeLessonButton> createState() => _StartState();
}

class _StartState extends ConsumerState<StartResumeLessonButton> {
  bool _busy = false;
  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final launch = await ref
          .read(learnerCurriculumServiceProvider)
          .launchLesson(widget.childId);
      if (!mounted) return;
      if (launch == null) {
        AppNavigation.goTo(
          context,
          AppMainDestination.studyPlan,
          childId: widget.childId,
        );
      } else {
        await Navigator.of(
          context,
        ).pushNamed(AppRoutes.lessonPreparation, arguments: launch);
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not open the lesson. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.completed
        ? 'All Takhti completed'
        : widget.label ?? 'Continue lesson';
    if (widget.compact) {
      return FilledButton(
        onPressed: _busy || widget.completed ? null : _start,
        style: FilledButton.styleFrom(
          backgroundColor: widget.variant == AppButtonVariant.filled
              ? AppColors.primary
              : AppColors.appBackground,
          foregroundColor: widget.variant == AppButtonVariant.filled
              ? Colors.white
              : AppColors.primaryDark,
          minimumSize: Size(48, widget.showArrow ? 56 : 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(widget.showArrow ? 14 : 24),
          ),
        ),
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.showArrow) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ],
              ),
      );
    }
    return AppButton(
      label: label,
      onPressed: _busy || widget.completed ? null : _start,
      loading: _busy,
      variant: widget.variant,
      fullWidth: true,
      iconData: Icons.play_arrow_rounded,
    );
  }
}

class LearnLandingScreen extends ConsumerStatefulWidget {
  const LearnLandingScreen({required this.childId, super.key});
  final String childId;
  @override
  ConsumerState<LearnLandingScreen> createState() => _LearnState();
}

class _LearnState extends ConsumerState<LearnLandingScreen> {
  LearnerCurriculum? _curriculum;
  final _scrollController = ScrollController();
  int _request = 0;
  String? _error;
  bool _opening = false;
  bool _positioned = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final data = await ref
          .read(learnerCurriculumServiceProvider)
          .fetch(widget.childId);
      if (!mounted || request != _request) return;
      if (_curriculum?.currentTakhti != data.currentTakhti) {
        _positioned = false;
      }
      setState(() {
        _curriculum = data;
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _positioned || !_scrollController.hasClients) return;
        final index = data.takhtis.indexWhere(
          (stage) => stage.number == data.currentTakhti,
        );
        final rowHeight = TakhtiJourneyPath.rowHeight(context);
        final showPrevious =
            _scrollController.position.viewportDimension >= rowHeight * 2;
        final offset =
            (index - (showPrevious ? 1 : 0)).clamp(0, data.takhtis.length) *
            rowHeight;
        _scrollController.jumpTo(
          offset.clamp(0, _scrollController.position.maxScrollExtent),
        );
        _positioned = true;
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _error = 'Could not load learning progress.');
      }
    }
  }

  Future<void> _openTakhti(int number) async {
    final data = _curriculum;
    final stage = data?.takhtis
        .where((stage) => stage.number == number)
        .firstOrNull;
    if (_opening || stage == null || !stage.isUnlocked(data!.currentTakhti)) {
      return;
    }
    setState(() => _opening = true);
    try {
      if (stage.mastered || number != data.currentTakhti) {
        await Navigator.of(context).pushNamed(
          AppRoutes.takhtiPreview,
          arguments: TakhtiPreviewLaunch(
            childId: widget.childId,
            takhtiNumber: number,
          ),
        );
      } else {
        final launch = await ref
            .read(learnerCurriculumServiceProvider)
            .launchLesson(widget.childId);
        if (!mounted) return;
        if (launch == null) {
          await AppNavigation.goTo(
            context,
            AppMainDestination.studyPlan,
            childId: widget.childId,
          );
        } else {
          await Navigator.of(
            context,
          ).pushNamed(AppRoutes.lessonPreparation, arguments: launch);
        }
      }
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not open the Takhti. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(familyDashboardProvider, (before, after) {
      if (after.hasValue &&
          !after.isLoading &&
          (before?.isLoading == true ||
              before?.value?.learningSummaries[widget.childId] !=
                  after.value?.learningSummaries[widget.childId])) {
        _load();
      }
    });
    final data = _curriculum;
    return Column(
      children: [
        if (MediaQuery.sizeOf(context).height >= 500)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Text(
              'Your Takhti Journey',
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSmall(context),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
              primary: false,
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              key: PageStorageKey('learn-${widget.childId}'),
              slivers: [
                if (_error != null)
                  SliverToBoxAdapter(
                    child: AppInlineError(message: _error!, onRetry: _load),
                  ),
                if (data == null && _error == null)
                  const SliverToBoxAdapter(child: AppPageLoading()),
                if (data != null)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      12 + MediaQuery.paddingOf(context).bottom,
                    ),
                    sliver: LearnerJourneyContent(
                      asSliver: true,
                      childId: widget.childId,
                      curriculum: data,
                      onOpen: _opening ? null : _openTakhti,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LearnerJourneyContent extends StatelessWidget {
  const LearnerJourneyContent({
    required this.curriculum,
    required this.onOpen,
    this.asSliver = false,
    this.childId,
    super.key,
  });
  final LearnerCurriculum curriculum;
  final bool asSliver;
  final String? childId;
  final ValueChanged<int>? onOpen;
  @override
  Widget build(BuildContext context) => TakhtiJourneyPath(
    childId: childId,
    asSliver: asSliver,
    stages: curriculum.takhtis,
    current: curriculum.currentTakhti,
    onOpen: onOpen,
  );
}

class TakhtiJourneyPath extends StatelessWidget {
  const TakhtiJourneyPath({
    required this.stages,
    required this.current,
    this.asSliver = false,
    required this.onOpen,
    this.childId,
    super.key,
  });
  final List<TakhtiProgress> stages;
  final bool asSliver;
  final String? childId;
  final int current;
  final ValueChanged<int>? onOpen;

  static double rowHeight(BuildContext context) =>
      (MediaQuery.sizeOf(context).height < 500 ? 120 : 196) +
      (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 3.0) * 88;

  @override
  Widget build(BuildContext context) {
    final height = rowHeight(context);
    final compact = MediaQuery.sizeOf(context).height < 500;
    Widget row(BuildContext context, int i) {
      final stage = stages[i];
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 728),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TakhtiJourneyScenery(
                  index: i,
                  compact: compact,
                  hasGuide: stage.number == current,
                ),
                CustomPaint(
                  painter: _JourneyRoadPainter(
                    index: i,
                    count: stages.length,
                    nodeCenter: compact ? 61 : 108,
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment(i.isEven ? -.85 : .85, -1),
                    widthFactor: .62,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: _JourneyNode(
                        childId: childId,
                        stage: stage,
                        current: current,
                        onTap: onOpen == null || !stage.isUnlocked(current)
                            ? null
                            : () => onOpen!(stage.number),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (asSliver) {
      return SliverFixedExtentList.builder(
        itemExtent: height,
        itemCount: stages.length,
        itemBuilder: row,
      );
    }
    return Column(
      children: [for (var i = 0; i < stages.length; i++) row(context, i)],
    );
  }
}

class _JourneyNode extends StatelessWidget {
  const _JourneyNode({
    required this.stage,
    required this.current,
    required this.onTap,
    this.childId,
  });
  final TakhtiProgress stage;
  final String? childId;
  final int current;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final active = stage.number == current && !stage.mastered;
    final locked = !stage.isUnlocked(current);
    final status = stage.mastered
        ? 'Mastered'
        : active
        ? 'Current'
        : locked
        ? 'Locked'
        : stage.developerUnlocked && stage.number > current
        ? 'Developer access'
        : 'Revisit';
    final compact = MediaQuery.sizeOf(context).height < 500;
    final title = Text(
      'Takhti ${stage.number}',
      textAlign: TextAlign.center,
      style:
          (compact
                  ? AppTextStyles.titleSmall(context)
                  : AppTextStyles.titleMedium(context))
              .copyWith(color: active ? Colors.white : AppColors.textPrimary),
    );
    final stateLabel = Text(
      status,
      textAlign: TextAlign.center,
      style: AppTextStyles.bodySmall(context).copyWith(
        color: active ? AppColors.secondaryLight : AppColors.textBody,
        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      label:
          'Takhti ${stage.number}, $status${locked
              ? ''
              : !active
              ? '. Revisit Takhti.'
              : '. Open current Takhti.'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            JourneyBushNode(
              childId: childId,
              number: stage.number,
              current: stage.number == current,
              mastered: stage.mastered,
              locked: locked,
              compact: compact,
              onTap: onTap,
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: active ? AppColors.primaryDark : const Color(0xFFF8FDF9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: active ? AppColors.secondary : AppColors.borderLight,
                ),
              ),
              child: compact
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: title),
                        const SizedBox(width: 8),
                        Flexible(child: stateLabel),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [title, stateLabel],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyRoadPainter extends CustomPainter {
  const _JourneyRoadPainter({
    required this.count,
    required this.index,
    required this.nodeCenter,
  });
  final int count, index;
  final double nodeCenter;
  @override
  void paint(Canvas canvas, Size size) {
    if (count < 2) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size, doAntiAlias: false);
    // Each side of a row boundary uses the same curve and tile spacing.
    double x(int i) => size.width * (i.isEven ? .3385 : .6615);
    final road = Path();
    for (var i = index; i <= index + 1; i++) {
      if (i == 0 || i == count) continue;
      final y = nodeCenter + (i - index - 1) * size.height;
      final edge = size.width * (i.isOdd ? .96 : .04);
      road.moveTo(x(i - 1), y);
      road.cubicTo(
        edge,
        y + size.height * .32,
        edge,
        y + size.height * .68,
        x(i),
        y + size.height,
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final width = nodeCenter < 70 ? 24.0 : 32.0;
    void stroke(Offset offset, double thickness, Color color) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.drawPath(
        road,
        paint
          ..strokeWidth = thickness
          ..color = color,
      );
      canvas.restore();
    }

    stroke(const Offset(3, 7), width + 5, const Color(0x183D6250));
    stroke(const Offset(1, 4), width + 1, const Color(0xFFB89468));
    stroke(Offset.zero, width + 1, const Color(0xFFE2C69A));
    stroke(const Offset(-.55, -1), width - 2, const Color(0xFFFFEBC7));
    stroke(Offset.zero, width - 6, const Color(0xFFF1D7AB));

    final seams = Path();
    final inlay = Path();
    for (final metric in road.computeMetrics()) {
      var slab = 0;
      for (double d = 10; d < metric.length; d += width * .74, slab++) {
        final tangent = metric.getTangentForOffset(d)!;
        final center = tangent.position;
        final along = tangent.vector;
        final across = Offset(-along.dy, along.dx);
        final halfTile = width * .5 - 3;
        final a = center - across * halfTile;
        final b = center + across * halfTile;
        seams.moveTo(a.dx, a.dy);
        seams.lineTo(b.dx, b.dy);
        if (slab.isEven) {
          final mid = center + along * (width * .34);
          inlay.addPolygon([
            mid - along * 3.8,
            mid + across * 2.4,
            mid + along * 3.8,
            mid - across * 2.4,
          ], true);
        }
      }
    }
    canvas.drawPath(
      seams,
      paint
        ..color = const Color(0xFFCCAF83)
        ..strokeWidth = .85,
    );
    canvas.drawPath(inlay, Paint()..color = const Color(0xFF799C8A));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JourneyRoadPainter old) =>
      old.count != count || old.index != index || old.nodeCenter != nodeCenter;
}

class PracticeLandingScreen extends ConsumerStatefulWidget {
  const PracticeLandingScreen({required this.childId, super.key});
  final String childId;
  @override
  ConsumerState<PracticeLandingScreen> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<PracticeLandingScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true, _more = false, _opening = false, _completed = false;
  int _takhti = 0, _request = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = ref.read(learnerCurriculumServiceProvider);
      final rows = await service.revisionItems(
        widget.childId,
        takhti: _takhti == 0 ? null : _takhti,
        offset: more ? _items.length : 0,
      );
      if (!mounted || request != _request) return;
      // Only the empty collection has a Continue lesson button.
      final curriculum = more || rows.isNotEmpty
          ? null
          : await service.fetch(widget.childId);
      if (!mounted || request != _request) return;
      setState(() {
        _more = rows.length > LearnerCurriculumService.pageSize;
        _items = more
            ? [..._items, ...rows.take(LearnerCurriculumService.pageSize)]
            : rows.take(LearnerCurriculumService.pageSize).toList();
        if (curriculum != null) _completed = curriculum.completed;
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _error = 'Could not load revision items.');
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _open(String itemId) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final launch = await ref
          .read(learnerCurriculumServiceProvider)
          .revisionLaunch(widget.childId, itemId);
      if (mounted) {
        await Navigator.of(
          context,
        ).pushNamed(AppRoutes.focusedPractice, arguments: launch);
        if (mounted) await _load();
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'This revision item is unavailable. Refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(familyDashboardProvider, (before, after) {
      if (after.hasValue &&
          !after.isLoading &&
          (before?.isLoading == true ||
              before?.value?.learningSummaries[widget.childId] !=
                  after.value?.learningSummaries[widget.childId])) {
        _load();
      }
    });
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        key: PageStorageKey('practice-${widget.childId}/$_takhti'),
        padding: const EdgeInsets.all(16),
        children: [
          CourtyardHeader(
            title: 'Practice',
            subtitle: 'Choose a sound to practise.',
            guideAsset: QariGuide.byId(
              ref
                  .watch(familyDashboardProvider)
                  .value
                  ?.children
                  .where((c) => c.id == widget.childId)
                  .firstOrNull
                  ?.qariGuideId,
            ).assetPath,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _takhti,
            decoration: const InputDecoration(labelText: 'Takhti'),
            items: [
              const DropdownMenuItem(
                value: 0,
                child: Text('All practice words'),
              ),
              for (var n = 1; n <= maxCatalogTakhti; n++)
                DropdownMenuItem(value: n, child: Text('Takhti $n')),
            ],
            onChanged: _loading
                ? null
                : (value) {
                    setState(() {
                      _takhti = value ?? 0;
                      _items = [];
                    });
                    _load();
                  },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = MediaQuery.textScalerOf(context).scale(1) > 1.5
                  ? 1
                  : constraints.maxWidth >= 950
                  ? 3
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final item in _items)
                    SizedBox(
                      width: width,
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: item['word_status'] == 'skipped'
                            ? AppColors.errorContainer
                            : null,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          title: Text(
                            item['display_text'] as String,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: AppTextStyles.qaidaArabicFontFamily,
                              fontFamilyFallback:
                                  AppTextStyles.qaidaArabicFontFallback,
                              fontSize: 42,
                            ),
                          ),
                          subtitle: item['word_status'] == 'skipped'
                              ? Text(
                                  'Takhti ${item['takhti_number']} · Skipped · Retry to clear',
                                )
                              : _takhti == 0
                              ? Text('Takhti ${item['takhti_number']}')
                              : null,
                          trailing: const Icon(Icons.mic_none),
                          onTap: _opening
                              ? null
                              : () => _open(item['item_id'] as String),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: AppPageLoading(),
              ),
            ),
          if (_error != null)
            AppInlineError(message: _error!, onRetry: () => _load()),
          if (!_loading && _error == null && _items.isEmpty)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your practice collection',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _takhti == 0
                        ? 'Finish a lesson to unlock practice.'
                        : 'No mastered words from this Takhti yet. Choose another Takhti or continue your lesson.',
                  ),
                  const SizedBox(height: 16),
                  StartResumeLessonButton(
                    childId: widget.childId,
                    completed: _completed,
                  ),
                ],
              ),
            ),
          if (_more && !_loading)
            TextButton(
              onPressed: () => _load(more: true),
              child: const Text('Load more'),
            ),
        ],
      ),
    );
  }
}
