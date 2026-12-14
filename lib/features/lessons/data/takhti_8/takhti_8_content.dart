import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import 'takhti_8_part_one_content.dart';
import 'takhti_8_part_two_content.dart';

export 'takhti_8_part_one_content.dart' hide b, d, g, p;
export 'takhti_8_part_two_content.dart' hide b, d, g, p;

final takhtiEightPages = <TakhtiPage>[
  ...takhtiEightPartOnePages,
  ...takhtiEightPartTwoPages,
];

List<QaidaLessonItem> takhtiEightLessonItems() =>
    takhtiEightPages.lessonItems(8);
