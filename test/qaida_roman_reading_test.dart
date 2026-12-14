import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_roman_reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Roman hints follow the taught short, doubled, and long vowels', () {
    expect(QaidaRomanReading.forItem('مَ', 4), 'ma');
    expect(QaidaRomanReading.forItem('مًا', 5), 'man');
    expect(QaidaRomanReading.forItem('مٍ', 5), 'min');
    expect(QaidaRomanReading.forItem('مٌ', 5), 'mun');
    expect(QaidaRomanReading.forItem('بٰ', 7), 'baa');
    expect(QaidaRomanReading.forItem('بٖ', 7), 'bee');
    expect(QaidaRomanReading.forItem('بٗ', 7), 'boo');
    expect(QaidaRomanReading.forItem('بٰٖٗ', 7), isNull);
    expect(QaidaRomanReading.forItem('بُوۡا', 8), 'boo');
    expect(QaidaRomanReading.forItem('اَبۡ', 10), 'ab');
    expect(QaidaRomanReading.forItem('هُدًى', 6), 'hudan');
  });

  test('only the combined madd and sukoon target needs Roman review', () {
    final unresolved = <String>[];
    var total = 0;
    for (var takhti = 1; takhti <= 10; takhti++) {
      for (final item in catalogPracticeItems(takhti)) {
        total++;
        expect(
          item.displayLabel,
          isNot(matches(RegExp(r'[\u0600-\u06FF]'))),
          reason: item.id,
        );
        if (item.displayLabel == 'Roman reading needs review') {
          unresolved.add(item.id);
        }
      }
    }
    expect(total, 782);
    expect(unresolved, ['t9_item_008-0']);
  });
}
