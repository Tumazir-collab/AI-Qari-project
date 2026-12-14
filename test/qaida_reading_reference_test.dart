import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_reading_reference.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';

void main() {
  test(
    'all fifteen Muqattaat groups have complete names and matching spoken targets',
    () {
      final items = catalogPracticeItems(3);
      expect(items.map((i) => i.displayLabel), [
        'Alif Laam Meem',
        'Alif Laam Meem Saad',
        'Alif Laam Raa',
        'Alif Laam Meem Raa',
        'Kaaf Haa Yaa Ayn Saad',
        'Taa Haa',
        'Taa Seen Meem',
        'Taa Seen',
        'Yaa Seen',
        'Saad',
        'Haa Meem',
        'Haa Meem',
        'Ayn Seen Qaaf',
        'Qaaf',
        'Noon',
      ]);
      expect(items.first.spokenReference, 'أَلِف لَام مِيم');
      expect(items.first.referenceAudioText, 'أَلِف، لَام، مِيم');
      expect(items[4].spokenReference, 'كَاف هَا يَا عَيْن صَاد');
      expect(items[5].spokenReference, 'طَا هَا');
      expect(items[12].spokenReference, 'عَيْن سِين قَاف');
      expect(items.last.spokenReference, 'نُون');
    },
  );
  test(
    'joined letter forms are spelled, while vowel exercises remain sounds',
    () {
      expect(QaidaReadingReference.spoken('لا', 2), 'لَام أَلِف');
      expect(QaidaReadingReference.letterLabel('بلب', 2), 'Baa Laam Baa');
      expect(QaidaReadingReference.spoken('ی', 2), 'يَاء');
      expect(QaidaReadingReference.spoken('ے', 1), 'يَاء');
      expect(QaidaReadingReference.spoken('بَ', 4), 'بَ');
      expect(QaidaReadingReference.spoken('قَالَ', 9), 'قَالَ');
      expect(QaidaReadingReference.spoken('عَظِيْمٍـ', 9), 'عَظِيْمٍ');
    },
  );
  test(
    'every first-three-Takhti entry resolves a complete bounded audio reference',
    () {
      for (var n = 1; n <= 3; n++) {
        for (final item in catalogPracticeItems(n)) {
          if (n > 1) {
            expect(
              QaidaReadingReference.letterLabel(item.arabicText, n),
              isNotNull,
              reason: item.id,
            );
          }
          expect(
            item.referenceAudioText.length,
            lessThanOrEqualTo(120),
            reason: item.id,
          );
          expect(item.spokenReference.trim(), isNotEmpty);
        }
      }
    },
  );
  test(
    'multi-letter words without Latin labels never inherit only the first letter name',
    () {
      final item = QaidaPracticeItem.fromLessonItem(
        item: const QaidaLessonItem(
          id: 'word',
          takhtiNumber: 6,
          itemOrder: 1,
          itemType: QaidaLessonItemType.words,
          arabicText: 'أَبَدًا',
          isActive: true,
        ),
        currentIndex: 0,
      ).single;
      expect(item.displayLabel, 'abadan');
      expect(item.spokenReference, 'أَبَدًا');
      final known = catalogPracticeItems(9).first;
      expect(known.displayLabel, 'Aamana');
    },
  );
  test(
    'every current practice item retains its complete source presentation',
    () {
      for (var n = 1; n <= 10; n++) {
        for (final item in catalogPracticeItems(n)) {
          final cell = catalogCell(n, item.lessonId);
          expect(cell, isNotNull, reason: item.id);
          expect(cell!.mainArabicDisplay, item.arabicText, reason: item.id);
        }
      }
    },
  );
}
