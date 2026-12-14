import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_voice_controller.dart';
import 'package:ai_qari_project/features/lessons/widgets/practice_mascot_feedback.dart';
import 'package:ai_qari_project/features/lessons/models/pronunciation_result.dart';

Map<String, dynamic> result({String? verdict, String? source}) => {
  'id': 'result', 'attempt_id': 'attempt', 'parent_id': 'parent', 'child_id': 'child',
  'provider': 'modal_ensemble', 'passed': false,
  'provider_payload': {'combined_verdict': 'uncertain'},
  if (verdict != null) 'effective_verdict': verdict,
  if (source != null) 'effective_source': source,
};
void main() {
  test('human uncertainty overrides negative model reactions', () {
    final data = result(verdict: 'cannot_judge', source: 'admin_review');
    data['provider_payload'] = {'combined_verdict': 'different'};
    final value = PronunciationResult.fromJson(data);
    final mascot = PracticeMascotFeedback()..record(value);
    expect(mascot.consecutiveMisses, 0);
    expect(voiceForResult(value, canRetry: true, consecutiveMisses: 1), isNull);
  });
  test('human acceptance preserves the model verdict without inventing a score', () {
    final value = PronunciationResult.fromJson(result(verdict: 'correct', source: 'admin_review'));
    expect(value.passed, isFalse);
    expect(value.eligibleForMastery, isTrue);
    expect(value.primaryScoreLabel, 'Reviewed and accepted');
    expect(value.soundMatchDecision, isNull);
  });
  test('cannot judge and service failures do not consume a judged attempt', () {
    for (final verdict in ['cannot_judge', 'unavailable']) {
      expect(PronunciationResult.fromJson(result(verdict: verdict, source: 'admin_review')).countsTowardAttemptLimit, isFalse);
    }
  });
  test('reviewed incorrect counts as one judged recording', () {
    final value = PronunciationResult.fromJson(result(verdict: 'incorrect', source: 'admin_review'));
    expect(value.needsRetry, isTrue);
    expect(value.countsTowardAttemptLimit, isTrue);
    expect(value.eligibleForMastery, isFalse);
  });
  test('legacy uncertainty retains its existing behavior', () {
    final value = PronunciationResult.fromJson(result());
    expect(value.isUncertain, isTrue);
    expect(value.eligibleForMastery, isFalse);
  });
}
