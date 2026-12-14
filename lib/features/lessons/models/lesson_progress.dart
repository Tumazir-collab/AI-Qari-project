enum LessonProgressStage { completed, current, locked }

class LessonProgress {
  const LessonProgress({required this.currentIndex, required this.totalItems});

  final int currentIndex;
  final int totalItems;

  int get safeIndex {
    if (totalItems <= 0) {
      return 0;
    }
    return currentIndex.clamp(0, totalItems - 1);
  }

  double get progressValue {
    if (totalItems <= 0) {
      return 0;
    }
    return (safeIndex + 1) / totalItems;
  }

  bool get canGoPrevious => safeIndex > 0;

  bool get canGoNext => safeIndex < totalItems - 1;

  LessonProgress next() {
    return LessonProgress(
      currentIndex: canGoNext ? safeIndex + 1 : safeIndex,
      totalItems: totalItems,
    );
  }

  LessonProgress previous() {
    return LessonProgress(
      currentIndex: canGoPrevious ? safeIndex - 1 : safeIndex,
      totalItems: totalItems,
    );
  }

  LessonProgress restart() {
    return LessonProgress(currentIndex: 0, totalItems: totalItems);
  }

  LessonProgressStage stageFor(int itemIndex) {
    if (itemIndex < safeIndex) {
      return LessonProgressStage.completed;
    }
    if (itemIndex == safeIndex) {
      return LessonProgressStage.current;
    }
    return LessonProgressStage.locked;
  }
}
