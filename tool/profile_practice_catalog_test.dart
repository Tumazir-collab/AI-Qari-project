import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build every practice list and resolve reference audio', () {
    int exercise() {
      var available = 0;
      for (var number = 1; number <= maxCatalogTakhti; number++) {
        for (final item in catalogPracticeItems(number)) {
          if (catalogReferenceAudioAsset(number, item.lessonId) != null) {
            available++;
          }
        }
      }
      return available;
    }

    final clock = Stopwatch()..start();
    final count = exercise();
    final first = clock.elapsedMicroseconds;
    expect(count, catalogItemCounts.values.reduce((a, b) => a + b) - 2);
    for (var i = 0; i < 5; i++) {
      expect(exercise(), count);
    }
    final samples = <int>[];
    for (var i = 0; i < 51; i++) {
      clock.reset();
      final result = exercise();
      samples.add(clock.elapsedMicroseconds);
      expect(result, count);
    }
    samples.sort();
    // ignore: avoid_print
    print(
      'Catalog ($count playable) first=$first us '
      'median=${samples[25]} us p95=${samples[48]} us',
    );
  });
}
