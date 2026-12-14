import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../lesson_grid.dart';

enum TanweenType { fathatain, kasratain, dammatain }

const columnCount = 6;

// The fathatain spelling varies (alif, ya, or no carrier).
const _groups = <(String, QaidaColorGroup, QaidaColorGroup, QaidaColorGroup)>[
  ('مًا', b, p, dr),
  ('بًا', p, b, dr),
  ('وًا', b, dr, b),
  ('فًا', p, p, b),
  ('ثًا', b, dr, p),
  ('ذًی', b, dr, p),
  ('ظًا', g, g, g),
  ('زًا', b, dr, p),
  ('سًا', p, dr, b),
  ('صًا', g, g, g),
  ('ةً', b, p, b),
  ('دًی', dr, b, p),
  ('طًا', g, g, g),
  ('رًا', g, b, g),
  ('نًا', dr, b, p),
  ('لًا', dr, p, p),
  ('ضًا', g, g, g),
  ('یًا', p, b, p),
  ('شًا', dr, p, b),
  ('جًا', dr, p, b),
  ('كًا', p, b, dr),
  ('قًا', g, g, g),
  ('خًا', g, g, g),
  ('غًا', g, g, g),
  ('حًا', dr, b, p),
  ('عًا', p, b, p),
  ('هًا', p, dr, b),
  ('ءً', dr, b, p),
];

final takhtiFivePages = [
  lessonGrid(
    takhti: 5,
    page: 1,
    columns: columnCount,
    rows: [
      for (var i = 0; i < _groups.length; i += 2)
        [..._forms(i), ..._forms(i + 1)],
    ],
  ),
];

List<GridEntry> _forms(int group) {
  final (first, a, i, u) = _groups[group];
  final base = first[0] == 'ة' ? 'ت' : first[0];
  final variants = [(first, a), ('$base\u064d', i), ('$base\u064c', u)];
  return [
    for (final (index, (text, color)) in variants.indexed)
      GridEntry(
        text,
        [color],
        id: 'takhti_5/takhti5_page_1/item_${(group * 3 + index + 1).toString().padLeft(2, '0')}',
        tanween: r,
        confirm: base == 'ء',
      ),
  ];
}

TakhtiPage get takhtiFivePage => takhtiFivePages.single;

List<List<TakhtiCell>> takhtiFiveGroups() {
  final cells = takhtiFivePage.cells;
  return [
    for (var index = 0; index < cells.length; index += 3)
      cells.sublist(index, index + 3),
  ];
}

List<QaidaLessonItem> takhtiFiveLessonItems() => takhtiFivePages.lessonItems(5);

TanweenType tanweenTypeForTakhtiFiveCell(TakhtiCell cell) {
  final text = cell.mainArabicDisplay;
  if (text.contains('\u064B')) {
    return TanweenType.fathatain;
  }
  if (text.contains('\u064D')) {
    return TanweenType.kasratain;
  }
  if (text.contains('\u064C')) {
    return TanweenType.dammatain;
  }
  throw StateError('Takhti 5 item is missing Tanween: ${cell.id}');
}

const b = QaidaColorGroup.black;
const dr = QaidaColorGroup.darkRed;
const r = QaidaColorGroup.red;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;
