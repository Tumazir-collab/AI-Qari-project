import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../lesson_grid.dart';

final takhtiSixPageOne = lessonGrid(
  takhti: 6,
  page: 1,
  confirmAll: true,
  rows: const [
    [
      GridEntry('اَبَدًا', [p, b, b, r, b, b, r]),
      GridEntry('اَحَدٌ', [p, p, b, r, b, b]),
      GridEntry('اَخَذَ', [p, p, g, r, dr, r]),
      GridEntry('اَذِنَ', [p, g, p, r, dr, b]),
      GridEntry('اَمَرَ', [p, g, b, b, g, g]),
      GridEntry('اَنَا', [p, r, p, b, p]),
      GridEntry('بَخِلَ', [b, b, g, b, b, b]),
      GridEntry('بَرَرَةٍ', [p, p, g, g, g, g, g, p]),
      GridEntry('جَعَلَ', [dr, dr, p, p, b, r]),
      GridEntry('جَمَعَ', [dr, p, p, p, b, b]),
    ],
    [
      GridEntry('حَسَدَ', [p, b, b, r, dr, b]),
      GridEntry('حَشَرَ', [g, g, b, b, dr, r]),
      GridEntry('خَشِيَ', [g, r, b, b, b, r]),
      GridEntry('خَلَقَ', [g, g, b, b, g, g]),
      GridEntry('خُلِقَ', [g, g, b, g, b, b]),
      GridEntry('ذَكَرَ', [p, b, g, b, g, b]),
      GridEntry('رَفَعَ', [g, g, b, p, b, b]),
      GridEntry('رَقَبَةٍ', [p, g, g, g, p, p, p, p]),
      GridEntry('سُرُرٌ', [b, g, g, g, g, b]),
      GridEntry('سَفَرَةٍ', [b, b, dr, b, b, p, p, p]),
    ],
    [
      GridEntry('صُحُفًا', [p, g, dr, p, b, p, r]),
      GridEntry('وَسَطًا', [g, p, dr, b, b, r, g]),
      GridEntry('طَبَقٍ', [g, g, b, b, g, p]),
      GridEntry('طَبَقًا', [g, g, b, b, g, p, g]),
      GridEntry('طُوًى', [b, r, b, g, g]),
      GridEntry('عَبَسَ', [p, b, b, b, p, b]),
      GridEntry('عَدَلَ', [b, b, b, p, b, b]),
      GridEntry('عَلَقٍ', [g, r, b, g, b, b]),
      GridEntry('عَمَدٍ', [p, b, b, r, b, p]),
      GridEntry('عِنَبًا', [b, p, b, b, p, b, p]),
    ],
  ],
);

final takhtiSixPageTwo = lessonGrid(
  takhti: 6,
  page: 2,
  confirmAll: true,
  rows: const [
    [
      GridEntry('غَبَرَةٌ', [g, b, b, g, b, dr, b, p]),
      GridEntry('فَعَلَ', [b, b, b, b, b, b]),
      GridEntry('قَتَرَةٌ', [p, p, b, b, p, g, g, p]),
      GridEntry('قُتِلَ', [b, b, b, g, b, b]),
      GridEntry('قَدَرَ', [g, b, b, b, b, b]),
      GridEntry('قُرِئَ', [g, b, g, b, p, b]),
      GridEntry('قَسَمٌ', [p, b, b, p, b, b]),
      GridEntry('كَبَدٍ', [p, b, b, r, b, b]),
    ],
    [
      GridEntry('كُتُبٌ', [p, b, b, p, b, b]),
      GridEntry('كَسَبَ', [r, b, b, b, b, b]),
      GridEntry('كَفَرَ', [g, b, b, b, dr, b]),
      GridEntry('كُفُوًا', [b, b, b, b, g, p, r]),
      GridEntry('لُبَدًا', [dr, b, b, b, r, b, r]),
      GridEntry('لُمَزَةٍ', [p, b, dr, b, b, dr, b, p]),
      GridEntry('لَهَبٍ', [b, b, r, b, b, b]),
      GridEntry('مَسَدٍ', [p, b, dr, b, b, b]),
    ],
    [
      GridEntry('نَخِرَةً', [g, b, dr, b, b, dr, b, p]),
      GridEntry('وَجَدَ', [b, b, b, b, b, b]),
      GridEntry('وَسَقَ', [b, b, g, b, b, b]),
      GridEntry('وَقَبَ', [b, b, g, b, b, b]),
      GridEntry('وَلَدَ', [r, b, b, b, b, b]),
      GridEntry('وَهَبَ', [b, b, b, b, b, b]),
      GridEntry('هُمَزَةٍ', [b, b, b, b, dr, b, dr, p]),
      GridEntry('هُدًى', [b, b, r, r, b]),
    ],
  ],
);

final takhtiSixPages = <TakhtiPage>[takhtiSixPageOne, takhtiSixPageTwo];

List<QaidaLessonItem> takhtiSixLessonItems() => takhtiSixPages.lessonItems(6);

const b = QaidaColorGroup.black;
const r = QaidaColorGroup.red;
const dr = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;
