import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const words = QaidaLessonItem(
    id: 'words',
    takhtiNumber: 1,
    itemOrder: 1,
    itemType: QaidaLessonItemType.words,
    isActive: true,
    arabicText: '  ب  ت\nج د ه ',
    transliteration: 'ba, ta , jim,dal, ha',
  );

  test(
    'overlapping session queues preserve completion and skip precedence',
    () {
      final items = QaidaPracticeItem.fromTakhtiLessonItems(
        items: const [words],
        currentIndex: 4,
        scheduledItemIds: const ['words-0', 'words-1', 'words-2', 'words-3'],
        completedItemIds: const ['words-0', 'words-0'],
        currentItemId: 'words-1',
        skippedWordIds: const ['words-0', 'words-2'],
      );
      expect(items.map((i) => i.transliteration), [
        'ba',
        'ta',
        'jim',
        'dal',
        'ha',
      ]);
      expect(items.map((i) => i.status), [
        QaidaPracticeItemStatus.completed,
        QaidaPracticeItemStatus.current,
        QaidaPracticeItemStatus.skipped,
        QaidaPracticeItemStatus.scheduledNext,
        QaidaPracticeItemStatus.locked,
      ]);
      expect(items.map((i) => i.isClickable), [true, true, true, false, false]);
    },
  );

  test(
    'account skip overrides a current word without affecting the next build',
    () {
      final items = QaidaPracticeItem.fromTakhtiLessonItems(
        items: const [words],
        currentIndex: 0,
        currentItemId: 'words-1',
        skippedWordIds: const ['words-1'],
        developerUnlocked: true,
      );
      expect(items[1].status, QaidaPracticeItemStatus.skipped);
      expect(items.last.isClickable, isTrue);
      final next = QaidaPracticeItem.fromLessonItem(
        item: words,
        currentIndex: 1,
      );
      expect(next[1].status, QaidaPracticeItemStatus.current);
      expect(next.last.isClickable, isFalse);
    },
  );

  test(
    'missing and cross-lesson IDs stay unavailable after a successful lookup',
    () {
      final id = catalogLessonItems(8).last.id;
      expect(catalogCell(8, id)?.id, id);
      for (final n in [-1, 0, 1, 7, 9, 17, 10000]) {
        expect(catalogCell(n, id), isNull);
        expect(catalogReferenceAudioAsset(n, id), isNull);
      }
      expect(catalogCell(8, 'missing'), isNull);
      expect(catalogCell(8, id)?.id, id);
    },
  );
}
