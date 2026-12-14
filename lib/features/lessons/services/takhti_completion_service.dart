import '../../../core/parent_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TakhtiCompletionMetrics {
  const TakhtiCompletionMetrics({
    required this.currentPlanAverageScore,
    required this.currentPlanRetryCount,
    required this.totalAttempts,
    required this.averageScore,
    required this.weakLetters,
  });

  final double? currentPlanAverageScore;
  final int currentPlanRetryCount;
  final int totalAttempts;
  final double? averageScore;
  final List<String> weakLetters;
}

class TakhtiCompletionService {
  TakhtiCompletionService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId => _client.requireParentId;

  Future<TakhtiCompletionMetrics> fetchMetrics({
    required String childId,
    required int takhtiNumber,
    required String studyPlanItemId,
  }) async {
    final data = Map<String, dynamic>.from(
      await _client.rpc(
            'takhti_assessment_metrics',
            params: {
              'p_child_id': childId,
              'p_takhti': takhtiNumber,
              'p_plan_id': studyPlanItemId,
            },
          )
          as Map,
    );
    return TakhtiCompletionMetrics(
      currentPlanAverageScore: (data['current_plan_average_score'] as num?)
          ?.toDouble(),
      currentPlanRetryCount: (data['current_plan_retry_count'] as num).toInt(),
      totalAttempts: (data['total_attempts'] as num).toInt(),
      averageScore: (data['average_score'] as num?)?.toDouble(),
      weakLetters: List<String>.from(data['weak_letters'] as List),
    );
  }
}
