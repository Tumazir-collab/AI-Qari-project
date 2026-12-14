import '../../../core/learning_date.dart';
import 'family_service.dart';
import '../models/learner_rewards_summary.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum HistoryKind { sessions, attempts }

class LearningHistoryPage {
  const LearningHistoryPage({required this.rows, required this.hasMore});
  final List<Map<String, dynamic>> rows;
  final bool hasMore;
}

class LearningHistoryService {
  LearningHistoryService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  static const pageSize = 20;

  Future<LearnerRewardsSummary?> rewards(String childId) =>
      FamilyService(client: _client).fetchRewards(childId);

  Future<Map<String, dynamic>> summary(String childId, DateTime? since) async {
    final value = await _client.rpc(
      'learner_progress_summary',
      params: {
        'p_child_id': childId,
        'p_since': (since == null
            ? null
            : LearningDate.startUtc(since).toIso8601String()),
      },
    );
    return Map<String, dynamic>.from(value as Map);
  }

  Future<List<int>> completedSessionsThisWeek(
    String childId, {
    DateTime? today,
  }) async {
    final day = today ?? LearningDate.today();
    final start = LearningDate.addDays(day, 1 - day.weekday);
    final counts = List<int>.filled(7, 0);
    final seen = <String>{};
    var offset = 0;
    while (true) {
      final page = await fetchPage(
        childId: childId,
        kind: HistoryKind.sessions,
        since: start,
        offset: offset,
      );
      for (final row in page.rows) {
        if (row['session_status'] != 'completed' ||
            !seen.add(row['id'] as String)) {
          continue;
        }
        final completed = DateTime.tryParse(
          row['completed_at']?.toString() ?? '',
        );
        if (completed == null) continue;
        final date = LearningDate.today(completed);
        final index = DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
        if (index >= 0 && index < 7 && !date.isAfter(day)) counts[index]++;
      }
      if (!page.hasMore) return counts;
      if (page.rows.isEmpty) throw StateError('Incomplete activity history.');
      offset += page.rows.length;
    }
  }

  Future<LearningHistoryPage> fetchPage({
    required String childId,
    required HistoryKind kind,
    DateTime? since,
    int offset = 0,
  }) async {
    final parentId = _client.auth.currentUser?.id;
    if (parentId == null) throw const AuthException('Parent session required.');
    final sessions = kind == HistoryKind.sessions;
    final table = sessions
        ? 'learner_session_history'
        : 'learner_attempt_history';
    final dateColumn = sessions ? 'history_date' : 'created_at';
    final columns = sessions
        ? 'id,takhti_number,lesson_date,session_time,attendance_status,session_status,started_at,completed_at,scheduled_items,completed_items'
        : 'id,study_plan_item_id,practice_item_id,practice_purpose,takhti_number,display_text,created_at,status,error_message,result_id,provider,pronunciation_score,passed,feedback,weak_letters,model_verdict,matched_models,effective_verdict,effective_source,learner_feedback';
    var query = _client
        .from(table)
        .select(columns)
        .eq('parent_id', parentId)
        .eq('child_id', childId);
    if (since != null) {
      query = query.gte(
        dateColumn,
        sessions
            ? _date(since)
            : LearningDate.startUtc(since).toIso8601String(),
      );
    }
    if (sessions) query = query.lte(dateColumn, _date(LearningDate.today()));
    final rows = await query
        .order(dateColumn, ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + pageSize);
    return LearningHistoryPage(
      rows: rows.take(pageSize).toList(),
      hasMore: rows.length > pageSize,
    );
  }

  static String _date(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
