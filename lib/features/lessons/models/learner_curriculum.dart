import 'qaida_curriculum.dart';

class TakhtiProgress {
  const TakhtiProgress({
    required this.number,
    required this.totalItems,
    required this.masteredItems,
    required this.mastered,
    this.developerUnlocked = false,
    this.skippedItems = 0,
  });
  final int number, totalItems, masteredItems;
  final bool mastered;
  final bool developerUnlocked;
  final int skippedItems;
  bool isUnlocked(int current) =>
      developerUnlocked || mastered || number <= current;
  String status(int current) => mastered
      ? 'Mastered'
      : number == current
      ? 'Current Takhti'
      : number > current
      ? 'Future · preview available'
      : 'Earlier level · not assessed in app';
}

class LearnerCurriculum {
  const LearnerCurriculum({required this.currentTakhti, required this.takhtis});
  final int currentTakhti;
  final List<TakhtiProgress> takhtis;
  bool get completed =>
      takhtis.any((t) => t.number == maxCatalogTakhti && t.mastered);
  factory LearnerCurriculum.fromJson(Map<String, dynamic> value) =>
      LearnerCurriculum(
        currentTakhti: (value['current_takhti'] as num).toInt(),
        takhtis: [
          for (final t in value['takhtis'] as List)
            if ((t['takhti_number'] as num) <= maxCatalogTakhti)
              TakhtiProgress(
                number: (t['takhti_number'] as num).toInt(),
                totalItems: (t['total_items'] as num).toInt(),
                masteredItems: (t['mastered_items'] as num).toInt(),
                mastered: t['mastered'] == true,
                developerUnlocked: value['developer_access'] == true,
                skippedItems: (t['skipped_items'] as num?)?.toInt() ?? 0,
              ),
        ],
      );
}

class TakhtiPreviewLaunch {
  const TakhtiPreviewLaunch({
    required this.childId,
    required this.takhtiNumber,
  });
  final String childId;
  final int takhtiNumber;
}
