import '../../../shared/widgets/misc/qari_mascot.dart';
import '../models/pronunciation_result.dart';

class PracticeMascotFeedback {
  QariMascotMood mood = QariMascotMood.idle;
  int reaction = 0;
  int consecutiveMisses = 0;
  final Set<String> _seenResults = {};

  void record(PronunciationResult result) {
    if (!_seenResults.add(result.id)) return;
    reaction++;
    if (result.eligibleForMastery) {
      consecutiveMisses = 0;
      mood = QariMascotMood.excited;
    } else if (result.needsRetry) {
      consecutiveMisses++;
      mood = consecutiveMisses >= 3
          ? QariMascotMood.sad
          : QariMascotMood.encouraging;
    } else {
      consecutiveMisses = 0;
      mood = QariMascotMood.idle;
    }
  }
}
