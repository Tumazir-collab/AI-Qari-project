import '../../../core/learning_date.dart';
import '../../../app/app_navigation.dart';
import '../../../shared/widgets/layout/courtyard_home_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../view_models/family_view_models.dart';
import '../models/learner_rewards_summary.dart';
import '../widgets/learner_rewards_card.dart';
import 'package:flutter/material.dart';
import '../../../shared/index.dart';
import '../../../app/app_routes.dart';
import '../../lessons/models/lesson_assessment_launch.dart';
import '../services/learning_history_service.dart';

class LearningHistoryScreen extends ConsumerStatefulWidget {
  const LearningHistoryScreen({
    required this.childId,
    this.service,
    this.embedded = false,
    super.key,
  });
  final String childId;
  final bool embedded;
  final LearningHistoryService? service;

  @override
  ConsumerState<LearningHistoryScreen> createState() =>
      _LearningHistoryScreenState();
}

class _LearningHistoryScreenState extends ConsumerState<LearningHistoryScreen> {
  late final LearningHistoryService _service;
  int? _days = 30;
  HistoryKind _kind = HistoryKind.sessions;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _hasMore = false;
  String? _error;
  LearnerRewardsSummary? _rewards;
  int _request = 0;
  int _activityRequest = 0;
  List<int>? _activity;
  String? _activityError;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? LearningHistoryService();
    _load();
    _loadActivity();
  }

  Future<void> _loadActivity() async {
    final request = ++_activityRequest;
    try {
      final activity = await _service.completedSessionsThisWeek(widget.childId);
      if (!mounted || request != _activityRequest) return;
      setState(() {
        _activity = activity;
        _activityError = null;
      });
    } catch (_) {
      if (mounted && request == _activityRequest) {
        setState(() => _activityError = 'Could not load this week’s activity.');
      }
    }
  }

  Future<void> _refresh() async {
    await (_load(), _loadActivity()).wait;
  }

  void _selectKind(HistoryKind kind) {
    setState(() {
      _kind = kind;
      _rows = [];
    });
    _load();
  }

  DateTime? get _since {
    if (_days == null) return null;
    return LearningDate.addDays(LearningDate.today(), 1 - _days!);
  }

  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final since = _since;
      final (summary, rewards, page) = await (
        more ? Future.value(_summary) : _service.summary(widget.childId, since),
        more ? Future.value(_rewards) : _service.rewards(widget.childId),
        _service.fetchPage(
          childId: widget.childId,
          kind: _kind,
          since: since,
          offset: more ? _rows.length : 0,
        ),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        _summary = summary;
        _rewards = rewards;
        _rows = more ? [..._rows, ...page.rows] : page.rows;
        _hasMore = page.hasMore;
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _error = 'Could not load progress. Please retry.');
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      ref.listen(familyDashboardProvider, (before, after) {
        if (after.hasValue &&
            !after.isLoading &&
            (before?.isLoading == true ||
                before?.value?.learningSummaries[widget.childId] !=
                    after.value?.learningSummaries[widget.childId])) {
          _refresh();
        }
      });
    }
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              toolbarHeight: BrandedPageTitle.toolbarHeight(context),
              title: const BrandedPageTitle('Learning progress'),
            ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              key: PageStorageKey('progress-${widget.childId}'),
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final days in <int?>[7, 30, null])
                      ChoiceChip(
                        label: Text(
                          days == null ? 'All history' : '$days days',
                        ),
                        selected: _days == days,
                        onSelected: _loading
                            ? null
                            : (_) {
                                setState(() {
                                  _days = days;
                                  _rows = [];
                                });
                                _load();
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_activity != null) LearningActivityWeek(counts: _activity!),
                if (_activityError != null)
                  AppInlineError(
                    message: _activityError!,
                    onRetry: _loadActivity,
                  ),
                if (_activity == null && _activityError == null)
                  const LinearProgressIndicator(),
                const SizedBox(height: 16),
                if (_summary.isNotEmpty) ...[
                  AppCard(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final columns =
                            MediaQuery.textScalerOf(context).scale(1) > 1.5
                            ? 1
                            : constraints.maxWidth >= 300
                            ? 3
                            : 2;
                        final width =
                            (constraints.maxWidth - 12 * (columns - 1)) /
                            columns;
                        final stats = [
                          (
                            'Completed sessions',
                            _summary['completed_sessions'],
                          ),
                          ('Mastered Takhtis', _summary['mastered_takhtis']),
                          ('Assessed attempts', _summary['assessed_attempts']),
                        ];
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final stat in stats)
                              _stat(
                                stat.$1,
                                stat.$2,
                                width,
                                onTap: _loading || stat.$1 == 'Mastered Takhtis'
                                    ? null
                                    : () => _selectKind(
                                        stat.$1 == 'Completed sessions'
                                            ? HistoryKind.sessions
                                            : HistoryKind.attempts,
                                      ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Sessions and attempts: ${_days == null ? 'all history' : 'last $_days days'}. Mastery: all time.\nRetry results: ${_summary['retry_attempts'] ?? 0} · Uncertain results: ${_summary['uncertain_attempts'] ?? 0}',
                      style: AppTextStyles.bodySmall(context),
                    ),
                  ),
                  if ((_summary['legacy_completions'] as num? ?? 0) > 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Legacy completions have no verified assessment.',
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                AppCard(
                  backgroundColor: AppColors.primaryContainer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Practise next',
                        style: AppTextStyles.titleLarge(context),
                      ),
                      const SizedBox(height: 8),
                      if ((_summary['suggested_letters'] as List? ?? [])
                          .isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final letter
                                in _summary['suggested_letters'] as List)
                              Chip(
                                label: Text(
                                  letter.toString(),
                                  textDirection: TextDirection.rtl,
                                  style: const TextStyle(
                                    fontFamily: 'NotoNaskhArabic',
                                    fontSize: 28,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const Text(
                          'Suggested sounds to revisit. Suggestions only; not detected errors.',
                        ),
                      ] else
                        const Text(
                          'Choose a sound from your saved practice collection.',
                        ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'Open practice',
                        iconData: Icons.play_arrow_rounded,
                        fullWidth: true,
                        onPressed: () => AppNavigation.goTo(
                          context,
                          AppMainDestination.practice,
                          childId: widget.childId,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (ref
                        .watch(familyDashboardProvider)
                        .value
                        ?.summaryFor(widget.childId)
                        .pronunciation
                        .latestResult !=
                    null)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.lessonAssessment,
                      arguments: LessonAssessmentLaunch.latestForChild(
                        childId: widget.childId,
                        masteryThreshold: ref
                            .read(familyDashboardProvider)
                            .value!
                            .children
                            .firstWhere((c) => c.id == widget.childId)
                            .masteryThreshold,
                      ),
                    ),
                    icon: const Icon(Icons.insights),
                    label: const Text('Latest result'),
                  ),
                if (!_loading)
                  ExpansionTile(
                    key: PageStorageKey('effort-${widget.childId}'),
                    title: const Text('Effort and achievements'),
                    children: [LearnerRewardsCard(summary: _rewards)],
                  ),
                const SizedBox(height: 24),
                Text(
                  'Learning history',
                  style: AppTextStyles.titleLarge(context),
                ),
                const SizedBox(height: 12),
                SegmentedButton<HistoryKind>(
                  segments: const [
                    ButtonSegment(
                      value: HistoryKind.sessions,
                      label: Text('Sessions'),
                    ),
                    ButtonSegment(
                      value: HistoryKind.attempts,
                      label: Text('Attempts'),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: _loading
                      ? null
                      : (value) => _selectKind(value.single),
                ),
                const SizedBox(height: 12),
                for (final row in _rows)
                  _kind == HistoryKind.sessions ? _session(row) : _attempt(row),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: AppPageLoading(message: 'Preparing your history...'),
                  ),
                if (_error != null)
                  AppInlineError(message: _error!, onRetry: () => _load()),
                if (!_loading && _error == null && _rows.isEmpty)
                  AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No learning history in this period.',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Try another time range, or complete a lesson to begin your history.',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_hasMore && !_loading)
                  TextButton(
                    onPressed: () => _load(more: true),
                    child: const Text('Load more'),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(
    String label,
    Object? value,
    double width, {
    VoidCallback? onTap,
  }) => SizedBox(
    width: width,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value?.toString() ?? '0',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );

  Widget _session(Map<String, dynamic> row) => Card(
    child: ExpansionTile(
      key: PageStorageKey('session-${widget.childId}-${row['id']}'),
      title: Text(
        'Takhti ${row['takhti_number']} · ${_date(row['lesson_date'])}',
      ),
      subtitle: Text('Attendance: ${row['attendance_status']}'),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (row['session_status'] != null) ...[
          Text(
            'Practice: ${row['session_status']} · ${row['completed_items']} of ${row['scheduled_items']} items',
          ),
          Text(
            row['started_at'] == null
                ? 'Start time unavailable (legacy record)'
                : 'Started: ${_time(row['started_at'])}',
          ),
          if (row['session_status'] == 'completed')
            Text(
              row['completed_at'] == null
                  ? 'Completion time unavailable (legacy record)'
                  : 'Completed: ${_time(row['completed_at'])}',
            ),
        ] else
          const Text('No practice session recorded.'),
      ],
    ),
  );

  Widget _attempt(Map<String, dynamic> row) {
    final demo = row['provider'] == 'demo_fallback';
    final assessed =
        row['status'] == 'assessed' && row['provider'] == 'modal_ensemble';
    final reviewed = row['effective_source'] == 'admin_review';
    final status = reviewed
        ? row['effective_verdict'] == 'correct'
              ? 'Reviewed and accepted'
              : row['effective_verdict'] == 'incorrect'
              ? 'Reviewed · practice again'
              : 'Reviewed · record again'
        : row['effective_source'] == 'reference'
        ? 'Accepted by verified reference'
        : demo
        ? 'Demo only · not assessed'
        : assessed
        ? row['passed'] == true
              ? 'Sounds matched'
              : row['model_verdict'] == 'different'
              ? 'Practice again'
              : 'Uncertain'
        : 'Submission: ${row['status']}';
    return Card(
      child: ExpansionTile(
        key: PageStorageKey('attempt-${widget.childId}-${row['id']}'),
        title: Text(
          row['display_text']?.toString() ?? '',
          textDirection: TextDirection.rtl,
          style: const TextStyle(fontFamily: 'NotoNaskhArabic', fontSize: 30),
        ),
        subtitle: Text('Takhti ${row['takhti_number']} · $status'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_time(row['created_at'])),
          if (row['learner_feedback'] != null || row['feedback'] != null)
            Text((row['learner_feedback'] ?? row['feedback']).toString()),
          if (!assessed && !demo && row['error_message'] != null)
            Text(row['error_message'].toString()),
        ],
      ),
    );
  }

  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? 'Date unavailable'
        : MaterialLocalizations.of(context).formatMediumDate(date);
  }

  String _time(Object? value) {
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    )?.toUtc().add(LearningDate.offset);
    return date == null
        ? 'Unavailable'
        : '${MaterialLocalizations.of(context).formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
  }
}

class LearningActivityWeek extends StatelessWidget {
  const LearningActivityWeek({required this.counts, super.key});

  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final today = LearningDate.today();
    final start = LearningDate.addDays(today, 1 - today.weekday);
    final peak = counts.fold<int>(
      1,
      (value, count) => count > value ? count : value,
    );
    final total = counts.fold<int>(0, (value, count) => value + count);
    final localizations = MaterialLocalizations.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('This week', style: AppTextStyles.titleLarge(context)),
              Text('$total ${total == 1 ? 'session' : 'sessions'} completed'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${localizations.formatMediumDate(start)} – ${localizations.formatMediumDate(LearningDate.addDays(start, 6))}',
            style: AppTextStyles.bodySmall(context),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < 7; index++)
                Expanded(
                  child: Semantics(
                    label:
                        '${localizations.formatFullDate(LearningDate.addDays(start, index))}: ${counts[index]} completed sessions',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        children: [
                          Text(
                            '${counts[index]}',
                            style: AppTextStyles.labelMedium(context),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 76,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: counts[index] / peak,
                                widthFactor: .65,
                                child: DecoratedBox(
                                  key: ValueKey('activity-bar-$index'),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          const SizedBox(height: 8),
                          Text(localizations.narrowWeekdays[(index + 1) % 7]),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (total == 0) ...[
            const SizedBox(height: 12),
            const Text('Completed practice sessions will appear here.'),
          ],
        ],
      ),
    );
  }
}
