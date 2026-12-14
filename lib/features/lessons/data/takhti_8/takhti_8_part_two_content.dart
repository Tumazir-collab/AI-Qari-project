import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/takhti_page.dart';
import '../printed_item.dart';

/// Takhti 8 Part 2 follows the printed RTL order from 2026-07-23.
class TakhtiEightPartTwoItem extends PrintedItem {
  const TakhtiEightPartTwoItem({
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

final takhtiEightPartTwoItems = List.generate(_letters.length * 2, (index) {
  final (letter, waw, ya) = _letters[index ~/ 2];
  final leen = index.isEven ? 'و' : 'ی';
  // The first 30 unprefixed page-two IDs already belong to Part 1.
  final prefix = index < 30 ? 't8_part2_item' : 't8_p2_item';
  return TakhtiEightPartTwoItem(
    id: '${prefix}_${(index + 1).toString().padLeft(3, '0')}',
    displayArabic: '$letter\u064e$leen\u06e1',
    assessmentArabic: letter + leen,
    colorGroups: List.of(index.isEven ? waw : ya),
    originalReferenceRow: index ~/ 6 + 1,
    originalRtlPosition: index % 6 + 1,
    order: index + 85,
  );
});

final takhtiEightPartTwoPageFourItems = takhtiEightPartTwoItems.sublist(0, 30);
final takhtiEightPartTwoPageFiveItems = takhtiEightPartTwoItems.sublist(30);

final takhtiEightPartTwoPageFour = printedPage(
  8,
  4,
  takhtiEightPartTwoPageFourItems,
);
final takhtiEightPartTwoPageFive = printedPage(
  8,
  5,
  takhtiEightPartTwoPageFiveItems,
);

final takhtiEightPartTwoPages = <TakhtiPage>[
  takhtiEightPartTwoPageFour,
  takhtiEightPartTwoPageFive,
];

const b = QaidaColorGroup.black;
const d = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;

// Colors for each letter's waw and ya forms, in printed order.
const _letters = <(String, List<QaidaColorGroup>, List<QaidaColorGroup>)>[
  ('ت', [b, d, d, b], [b, p, p, p]),
  ('ث', [d, d, b, b], [b, b, p, p]),
  ('د', [d, d, b, b], [b, b, d, d]),
  ('ذ', [b, d, d, b], [b, p, p, p]),
  ('ر', [g, g, d, d], [g, g, b, b]),
  ('ز', [b, b, p, p], [b, d, b, d]),
  ('س', [p, d, d, b], [p, p, b, b]),
  ('ش', [d, d, b, b], [p, p, b, p]),
  ('ص', [g, g, p, p], [g, g, b, b]),
  ('ض', [g, g, p, p], [g, g, b, b]),
  ('ط', [g, g, d, d], [g, g, b, b]),
  ('ظ', [g, g, d, d], [g, g, b, b]),
  ('ل', [b, p, p, p], [b, d, b, b]),
  ('ن', [d, d, p, p], [b, d, b, b]),
  ('ا', [b, d, d, d], [b, b, d, d]),
  ('ب', [p, d, d, p], [b, d, b, b]),
  ('ج', [d, d, b, b], [p, p, b, b]),
  ('ح', [p, p, d, d], [p, p, b, b]),
  ('خ', [g, g, b, b], [g, g, d, d]),
  ('ع', [b, b, p, p], [d, d, b, b]),
  ('غ', [g, g, b, b], [p, p, p, p]),
  ('ف', [b, d, p, p], [d, d, b, b]),
  ('ق', [g, g, p, p], [g, g, b, b]),
  ('ك', [p, b, b, b], [b, p, p, p]),
  ('م', [d, d, p, p], [d, d, b, b]),
  ('و', [d, d, b, b], [d, d, p, p]),
  ('ه', [b, d, b, b], [b, b, d, d]),
  ('ی', [d, d, p, p], [b, d, b, b]),
];
