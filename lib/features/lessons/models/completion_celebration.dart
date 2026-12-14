enum CompletionMilestone { takhti, dailyLesson }

/// One-shot celebration for newly saved progress.
class CompletionCelebration {
  CompletionCelebration(this.milestone);

  final CompletionMilestone milestone;
  bool _consumed = false;

  bool consume() {
    if (_consumed) return false;
    _consumed = true;
    return true;
  }
}
