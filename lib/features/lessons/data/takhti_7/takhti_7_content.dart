import 'dart:ui';

import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';

// The printed reference groups three vowel marks under each base letter.
// Each mark becomes a separate exercise, retaining the printed row and column in its ID.
typedef _Group = (String, QaidaColorGroup, QaidaColorGroup, QaidaColorGroup);

final takhtiSevenPageOne = _page(1, const [
  ('ب', purple, darkRed, black),
  ('ی', black, darkRed, darkRed),
  ('ر', green, darkRed, black),
  ('م', black, darkRed, darkRed),
  ('ل', darkRed, darkRed, black),
  ('و', black, purple, darkRed),
  ('ن', black, darkRed, darkRed),
  ('ء', darkRed, darkRed, black),
  ('ه', black, darkRed, darkRed),
  ('ع', darkRed, darkRed, black),
  ('ح', black, darkRed, purple),
  ('غ', green, purple, black),
  ('خ', green, purple, black),
  ('ت', black, darkRed, darkRed),
  ('ث', purple, darkRed, black),
  ('ج', black, black, darkRed),
  ('د', darkRed, darkRed, black),
  ('ذ', black, darkRed, darkRed),
]);

final takhtiSevenPageTwo = _page(2, const [
  ('ز', purple, black, black),
  ('س', black, darkRed, darkRed),
  ('ش', purple, black, black),
  ('ص', green, purple, black),
  ('ض', green, purple, black),
  ('ط', green, purple, black),
  ('ظ', green, purple, black),
  ('ف', black, darkRed, darkRed),
  ('ق', green, purple, black),
  ('ك', black, darkRed, darkRed),
  ('ا', purple, darkRed, black),
  ('هـ', darkRed, darkRed, black),
  ('و', purple, darkRed, black),
  ('ه', darkRed, darkRed, black),
  ('ء', black, darkRed, darkRed),
]);

final takhtiSevenPages = [takhtiSevenPageOne, takhtiSevenPageTwo];

TakhtiPage _page(int page, List<_Group> groups) {
  const variants = [('aa', '\u0670'), ('ee', '\u0656'), ('oo', '\u0657')];
  final pageId = 'takhti7_page_$page';
  TakhtiRow buildRow(int row) {
    final (letter, base, zair, pesh) = groups[row];
    final colors = [base, zair, pesh];
    final prefix = 't7_p${page}_r${row ~/ 3 + 1}_i${row % 3 + 1}';
    return TakhtiRow(
      rowNumber: row + 1,
      cells: [
        for (final (index, (name, mark)) in variants.indexed)
          TakhtiCell(
            id: '${prefix}_$name',
            pageId: pageId,
            row: row + 1,
            rtlColumn: index + 1,
            normalizedRect: Rect.fromLTWH(
              (2 - index) / 3,
              row / groups.length,
              1 / 3,
              1 / groups.length,
            ),
            audioKey: '${prefix}_$name',
            mainArabicDisplay: '${letter[0]}$mark${letter.substring(1)}',
            semanticColorData: [
              TakhtiColorArea(colorGroup: base),
              TakhtiColorArea(colorGroup: colors[index]),
              if (letter.endsWith('\u0640')) TakhtiColorArea(colorGroup: base),
            ],
          ),
      ],
    );
  }

  return TakhtiPage(
    id: pageId,
    pageNumber: page,
    rows: List.generate(groups.length, buildRow),
  );
}

List<QaidaLessonItem> takhtiSevenLessonItems() =>
    takhtiSevenPages.lessonItems(7);

const darkRed = QaidaColorGroup.darkRed;
const black = QaidaColorGroup.black;
const purple = QaidaColorGroup.purple;
const green = QaidaColorGroup.green;

const darkRedArea = TakhtiColorArea(colorGroup: darkRed);
const blackArea = TakhtiColorArea(colorGroup: black);
