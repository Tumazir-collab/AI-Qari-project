import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/takhti_page.dart';
import '../printed_item.dart';

/// Part 2 begins at item 85 on page 4.
class TakhtiEightPartOneItem extends PrintedItem {
  const TakhtiEightPartOneItem({
    required super.id,
    required super.displayArabic,
    required this.assessmentArabic,
    required super.colorGroups,
    required super.originalReferenceRow,
    required super.originalRtlPosition,
    required super.order,
  });

  final String assessmentArabic;
}

// Each printed letter has three forms, in alif, waw, ya order.
const _forms = [
  ('\u064eا', 'ا'),
  ('\u064fو\u06e1ا', 'وا'),
  ('\u0650ی\u06e1', 'ی'),
];

final takhtiEightPartOnePageOneItems = _pageItems(1, 0, 27);
final takhtiEightPartOnePageTwoItems = _pageItems(2, 27, 30);
final takhtiEightPartOnePageThreeItems = _pageItems(3, 57, 27);

List<TakhtiEightPartOneItem> _pageItems(int page, int start, int count) {
  return List.generate(count, (index) {
    final offset = start + index;
    final (base, alif, waw, ya) = _letters[offset ~/ 3];
    // The alif group starts with an isolated hamza in the printed reference.
    final letter = base == 'ا' && offset % 3 == 0 ? 'ء' : base;
    final (display, assessment) = _forms[offset % 3];
    return TakhtiEightPartOneItem(
      id: 't8_p${page}_item_${(index + 1).toString().padLeft(3, '0')}',
      displayArabic: letter + display,
      assessmentArabic: letter + assessment,
      colorGroups: List.of(switch (offset % 3) {
        0 => alif,
        1 => waw,
        _ => ya,
      }),
      originalReferenceRow: offset ~/ 6 + 1,
      originalRtlPosition: offset % 6 + 1,
      order: offset + 1,
    );
  });
}

final takhtiEightPartOneItems = <TakhtiEightPartOneItem>[
  ...takhtiEightPartOnePageOneItems,
  ...takhtiEightPartOnePageTwoItems,
  ...takhtiEightPartOnePageThreeItems,
];

final takhtiEightPartOnePageOne = printedPage(
  8,
  1,
  takhtiEightPartOnePageOneItems,
);
final takhtiEightPartOnePageTwo = printedPage(
  8,
  2,
  takhtiEightPartOnePageTwoItems,
);
final takhtiEightPartOnePageThree = printedPage(
  8,
  3,
  takhtiEightPartOnePageThreeItems,
);

final takhtiEightPartOnePages = <TakhtiPage>[
  takhtiEightPartOnePageOne,
  takhtiEightPartOnePageTwo,
  takhtiEightPartOnePageThree,
];

const b = QaidaColorGroup.black;
const d = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;

const _letters =
    <
      (
        String,
        List<QaidaColorGroup>,
        List<QaidaColorGroup>,
        List<QaidaColorGroup>,
      )
    >[
      ('ب', [p, p, d], [d, p, d, b, b], [b, p, b, b]),
      ('ت', [b, d, d], [p, p, d, b, b], [b, p, b, b]),
      ('ث', [b, b, d], [p, p, d, b, b], [p, p, b, b]),
      ('ح', [b, d, p], [d, p, p, b, b], [b, p, b, b]),
      ('خ', [g, g, g], [g, g, d, b, b], [b, g, b, b]),
      ('ر', [g, g, g], [g, g, d, b, b], [d, b, b, b]),
      ('ز', [p, p, b], [p, b, d, b, b], [b, p, b, b]),
      ('ط', [g, g, g], [g, g, d, b, b], [b, g, b, b]),
      ('ظ', [g, g, g], [g, g, d, b, b], [p, g, b, b]),
      ('ف', [d, d, b], [b, p, p, b, b], [d, d, b, b]),
      ('ه', [b, d, d], [p, p, d, b, b], [b, p, b, b]),
      ('ی', [d, d, p], [d, p, p, b, b], [b, p, b, b]),
      ('ا', [d, p, d], [b, b, p, b, b], [p, p, b, b]),
      ('ج', [p, b, b], [b, d, d, b, b], [b, d, b, b]),
      ('د', [p, p, d], [p, d, d, b, b], [b, d, b, b]),
      ('ذ', [p, p, d], [d, d, d, b, b], [b, d, b, b]),
      ('س', [b, b, d], [p, d, d, b, b], [b, p, b, b]),
      ('ش', [p, p, d], [b, p, d, b, b], [b, d, b, b]),
      ('ص', [g, g, g], [g, g, d, b, b], [p, g, b, b]),
      ('ض', [g, g, g], [g, g, d, b, b], [p, g, b, b]),
      ('ع', [d, d, d], [p, d, d, b, b], [b, d, b, b]),
      ('غ', [g, g, g], [g, g, d, b, b], [b, g, b, b]),
      ('ق', [g, g, g], [b, g, p, b, b], [p, g, b, b]),
      ('ك', [d, p, d], [d, b, d, b, b], [p, b, b, b]),
      ('ل', [d, p, p], [b, d, p, b, b], [p, p, b, b]),
      ('م', [b, d, d], [b, d, d, b, b], [p, d, b, b]),
      ('ن', [b, p, b], [b, d, d, b, b], [d, b, b, b]),
      ('و', [p, p, d], [b, d, d, b, b], [b, d, b, b]),
    ];
