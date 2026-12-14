import '../../family/models/learner_rewards_summary.dart';
import 'sound_match_decision.dart';

class PronunciationResult {
  const PronunciationResult({
    required this.id,
    required this.attemptId,
    required this.parentId,
    required this.childId,
    required this.accuracyScore,
    required this.fluencyScore,
    required this.completenessScore,
    required this.pronunciationScore,
    required this.passed,
    required this.weakLetters,
    this.makharijHints = const [],
    required this.feedback,
    required this.provider,
    this.createdAt,
    this.newReward,
    this.modelDetails = const {},
    this.effectiveVerdict,
    this.effectiveSource,
    this.decisionVersion = 0,
  });

  factory PronunciationResult.fromJson(Map<String, dynamic> json) {
    return PronunciationResult(
      id: json['id'] as String,
      newReward: LearnerRewardGrant.fromJson(json['new_reward']),
      attemptId: json['attempt_id'] as String,
      parentId: json['parent_id'] as String,
      childId: json['child_id'] as String,
      accuracyScore: _num(json['accuracy_score']),
      fluencyScore: _num(json['fluency_score']),
      completenessScore: _num(json['completeness_score']),
      pronunciationScore: _num(json['pronunciation_score']),
      passed: json['passed'] as bool? ?? false,
      weakLetters: [
        for (final value in (json['weak_letters'] as List? ?? const []))
          value.toString(),
      ],
      makharijHints: [
        for (final value in (json['makharij_hints'] as List? ?? const []))
          value.toString(),
      ],
      feedback: json['learner_feedback'] as String? ?? json['feedback'] as String? ?? '',
      effectiveVerdict: json['effective_verdict'] as String?,
      effectiveSource: json['effective_source'] as String?,
      decisionVersion: (json['decision_version'] as num?)?.toInt() ?? 0,
      provider: json['provider'] as String? ?? 'unknown',
      modelDetails: json['provider_payload'] is Map
          ? Map<String, dynamic>.from(json['provider_payload'] as Map)
          : const {},
      createdAt: _dateTime(json['created_at']),
    );
  }

  final String id;
  final String attemptId;
  final String parentId;
  final String childId;
  final double accuracyScore;
  final double fluencyScore;
  final double completenessScore;
  final double pronunciationScore;
  final bool passed;
  final List<String> weakLetters;
  final List<String> makharijHints;
  final String feedback;
  final String provider;
  final DateTime? createdAt;
  final LearnerRewardGrant? newReward;
  final Map<String, dynamic> modelDetails;
  final String? effectiveVerdict;
  final String? effectiveSource;
  final int decisionVersion;

  bool get isDemo => provider == 'demo_fallback';
  bool get isModel => provider == 'modal_ensemble';
  bool get isReviewed => effectiveSource == 'admin_review';
  bool get isReferenceAccepted => effectiveSource == 'reference';
  bool get eligibleForMastery => !isDemo && (effectiveVerdict != null
      ? effectiveVerdict == 'correct'
      : isModel && passed);
  bool get isUncertain =>
      effectiveVerdict != null ? effectiveVerdict == 'cannot_judge'
      : isModel && !passed && modelDetails['combined_verdict'] != 'different';
  bool get needsRetry => effectiveVerdict != null ? effectiveVerdict == 'incorrect'
      : isModel && !passed && !isUncertain;
  bool get countsTowardAttemptLimit => eligibleForMastery || needsRetry;

  SoundMatchDecision? get soundMatchDecision =>
      isModel ? SoundMatchDecision.fromJson(modelDetails['decision']) : null;

  String get primaryScoreLabel => isReviewed
      ? (eligibleForMastery ? 'Reviewed and accepted' : needsRetry ? 'Practice again' : 'Record again')
      : isReferenceAccepted ? 'Reference accepted'
      : !isModel
      ? 'Not assessed'
      : soundMatchDecision != null
      ? soundMatchDecision!.label
      : passed
      ? 'Match'
      : modelDetails['combined_verdict'] == 'different'
      ? 'Practice again'
      : 'Uncertain';
  String get providerLabel => isModel ? 'Muaalem + Zipformer' : 'Assessment';

  static double _num(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _dateTime(Object? value) {
    if (value is DateTime) {
      return value.toUtc();
    }
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed?.toUtc();
  }
}
