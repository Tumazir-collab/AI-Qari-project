import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  QaidaPracticeItem item(String arabicText) {
    return QaidaPracticeItem(
      id: 'item',
      lessonId: 'lesson',
      takhtiNumber: 1,
      arabicText: arabicText,
      orderIndex: 0,
      status: QaidaPracticeItemStatus.current,
    );
  }

  test('bare letters use their spoken Arabic names', () {
    expect(item('ا').spokenReference, 'أَلِف');
    expect(item('ب').spokenReference, 'بَاء');
    expect(item('ع').spokenReference, 'عَيْن');
  });

  test('marked letters and words remain the assessment reference', () {
    expect(item('بَ').spokenReference, 'بَ');
    expect(item('قَالَ').spokenReference, 'قَالَ');
  });
}
