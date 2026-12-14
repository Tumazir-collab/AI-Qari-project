import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../lesson_grid.dart';

final takhtiFourPages = [_page1, _page2, _page3];

List<QaidaLessonItem> takhtiFourLessonItems() => takhtiFourPages.lessonItems(4);

const b = QaidaColorGroup.black;
const dr = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;

const columnCount = 6;

final _page1 = lessonGrid(
  takhti: 4,
  page: 1,
  columns: columnCount,
  rows: [
    [..._forms('ا', b, p, dr), ..._forms('ه', b, dr, b)],
    [..._forms('ع', b, p, dr), ..._forms('ح', b, dr, b)],
    [..._forms('غ', g, g, g), ..._forms('خ', g, g, g)],
    [..._forms('ق', g, g, g), ..._forms('ك', b, dr, b)],
    [..._forms('ج', b, dr, b), ..._forms('ش', p, b, dr)],
    [..._forms('ى', p, dr, b), ..._forms('ض', g, g, g)],
    [..._forms('ل', dr, b, dr), ..._forms('ن', b, dr, b)],
  ],
);
final _page2 = lessonGrid(
  takhti: 4,
  page: 2,
  columns: columnCount,
  rows: [
    [..._forms('ر', p, dr, b, name: 'raa')],
    [..._forms('ط', g, g, g, name: 'taa_emphatic')],
    [..._forms('د', b, dr, b, name: 'daal')],
    [..._forms('ت', p, dr, b, name: 'taa')],
    [..._forms('ص', g, g, g, name: 'saad')],
    [..._forms('س', g, g, g, name: 'seen')],
    [..._forms('ز', p, dr, b, name: 'zaa')],
    [..._forms('ظ', g, g, g, name: 'zaa_emphatic')],
  ],
);
final _page3 = lessonGrid(
  takhti: 4,
  page: 3,
  columns: columnCount,
  rows: [
    [..._forms('ذ', p, b, dr), ..._forms('ث', dr, p, dr)],
    [..._forms('ف', b, p, b), ..._forms('و', b, p, b)],
    [..._forms('ب', p, dr, b), ..._forms('م', dr, b, p)],
  ],
);

List<GridEntry> _forms(
  String letter,
  QaidaColorGroup fatha,
  QaidaColorGroup kasra,
  QaidaColorGroup damma, {
  String? name,
}) {
  // Page two has published IDs that predate the grid coordinates.
  String? key(String mark) => name == null ? null : 't4_p2_${name}_$mark';
  return [
    GridEntry('$letter\u064e', [fatha], id: key('fatha')),
    GridEntry('$letter\u0650', [kasra], id: key('kasra')),
    GridEntry('$letter\u064f', [damma], id: key('damma')),
  ];
}
