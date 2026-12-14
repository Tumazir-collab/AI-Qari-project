import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a caller can edit a practice list without affecting the next visit', () {
    for (final n in [1, 8, 11, 16]) {
      final items = catalogPracticeItems(n);
      final count = items.length;
      final first = items.first;
      items[0] = first.copyWith(developerUnlocked: true);
      items.removeLast();
      final next = catalogPracticeItems(n);
      expect(next, hasLength(count));
      expect(next.first.id, first.id);
      expect(next.first.developerUnlocked, isFalse);
      expect(next.first.status, QaidaPracticeItemStatus.current);
    }
    catalogPracticeItems(-1).add(catalogPracticeItems(1).first);
    expect(catalogPracticeItems(-1), isEmpty);
  });

  test('each first-lesson lookup supplies a fresh color list', () {
    final id = catalogLessonItems(1).first.id;
    final colors = catalogCell(1, id)!.semanticColorData;
    final expected = colors.single.colorGroup;
    colors.clear();
    expect(catalogCell(1, id)!.semanticColorData.single.colorGroup, expected);
  });

  test('mixed separators trim each letter and its reading independently', () {
    const item = QaidaLessonItem(
      id: 'row',
      takhtiNumber: 1,
      itemOrder: 1,
      itemType: QaidaLessonItemType.letters,
      isActive: true,
      arabicText: 'ب\u0085 \u0085 ت',
      transliteration: 'ba\u0085, \u0085ta',
    );
    final items = QaidaPracticeItem.fromLessonItem(item: item, currentIndex: 0);
    expect(items.map((i) => i.arabicText), ['ب', 'ت']);
    expect(items.map((i) => i.transliteration), ['ba', 'ta']);
  });
}
