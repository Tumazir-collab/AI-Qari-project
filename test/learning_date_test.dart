import 'package:ai_qari_project/core/learning_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('civil-day arithmetic crosses month and year boundaries', () {
    expect(
      LearningDate.addDays(DateTime(2026, 1, 1), -1),
      DateTime(2025, 12, 31),
    );
    expect(
      LearningDate.addDays(DateTime(2024, 2, 28), 1),
      DateTime(2024, 2, 29),
    );
  });
  test(
    'learning day changes at Pakistan midnight, independent of input offset',
    () {
      expect(
        LearningDate.today(DateTime.parse('2026-10-13T18:59:59Z')),
        DateTime(2026, 10, 13),
      );
      expect(
        LearningDate.today(DateTime.parse('2026-10-13T19:00:00Z')),
        DateTime(2026, 10, 14),
      );
      expect(
        LearningDate.today(DateTime.parse('2026-10-13T12:00:00-07:00')),
        DateTime(2026, 10, 14),
      );
      expect(
        LearningDate.today(DateTime.parse('2026-12-31T19:00:00Z')),
        DateTime(2027, 1, 1),
      );
    },
  );
  test('history filter starts at the same Pakistan midnight as reward day', () {
    final day = DateTime(2026, 10, 14);
    expect(LearningDate.startUtc(day), DateTime.utc(2026, 10, 13, 19));
    expect(LearningDate.iso(day), '2026-10-14');
    expect(LearningDate.today(LearningDate.startUtc(day)), day);
  });
}
