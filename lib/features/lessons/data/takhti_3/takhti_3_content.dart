import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../lesson_grid.dart';

final takhtiThreePage = lessonGrid(
  takhti: 3,
  page: 1,
  columns: columnCount,
  rows: const [
    [
      GridEntry('الٓمّٓ', [r, b, p], guide: 'الم'),
      GridEntry('الٓمّٓصٓ', [b, p, p, g], guide: 'المص'),
      GridEntry('الٓرٰ', [b, dr, g], guide: 'الر'),
      GridEntry('الٓمّٓرٰ', [b, p, p, g], guide: 'المر'),
    ],
    [
      GridEntry('كٓهٰيٰعٓصٓ', [p, b, dr, b, g], guide: 'كهيعص'),
      GridEntry('طٰهٰ', [g, b], guide: 'طه'),
      GridEntry('طٰسٓمّٓ', [g, b, p], guide: 'طسم'),
    ],
    [
      GridEntry('طٰسٓ', [g, dr], guide: 'طس'),
      GridEntry('يٰسٓ', [p, b], guide: 'يس'),
      GridEntry('صٓ', [g], guide: 'ص'),
      GridEntry('حٰمٓ', [b, dr], guide: 'حم'),
    ],
    [
      GridEntry('حٰمٓ', [p, b], guide: 'حم'),
      GridEntry('عٓسٓقٓ', [p, b, g], guide: 'عسق'),
      GridEntry('قٓ', [g], guide: 'ق'),
      GridEntry('نٓ', [b], guide: 'ن'),
    ],
  ],
);

final takhtiThreePages = <TakhtiPage>[takhtiThreePage];

List<QaidaLessonItem> takhtiThreeLessonItems() =>
    takhtiThreePages.lessonItems(3);

const b = QaidaColorGroup.black;
const r = QaidaColorGroup.red;
const dr = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;

const columnCount = 4;
