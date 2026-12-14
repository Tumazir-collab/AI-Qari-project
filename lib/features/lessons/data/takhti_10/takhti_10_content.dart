import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../printed_item.dart';

/// Takhti 10 follows printed RTL order across five-entry rows.
class TakhtiTenItem extends PrintedItem {
  const TakhtiTenItem({
    required super.id,
    required super.displayArabic,
    required super.colorGroups,
    required this.originalReferenceSection,
    required super.originalReferenceRow,
    required super.originalRtlPosition,
    required super.order,
  });

  final int originalReferenceSection;
  QaidaLessonItem toLessonItem() {
    return QaidaLessonItem(
      id: id,
      takhtiNumber: 10,
      itemOrder: order,
      itemType: QaidaLessonItemType.letters,
      arabicText: displayArabic,
      hurufColorGroup: colorGroups.first,
      transliteration: displayArabic,
      instruction: 'Read the complete Takhti 10 sound.',
      hintText: 'Read the first vowel, then stop on the letter with Jazam.',
      isActive: true,
    );
  }
}

final takhtiTenItems = List.generate(_sourceWords.length, (index) {
  final (arabic, colors) = _sourceWords[index];
  final first = index < _pageOneItemCount;
  final offset = first ? index : index - _pageOneItemCount;
  return TakhtiTenItem(
    id: 't10_item_${(index + 1).toString().padLeft(3, '0')}',
    displayArabic: arabic,
    colorGroups: colors,
    originalReferenceSection: first ? 1 : 2,
    originalReferenceRow: offset ~/ 5 + 1,
    originalRtlPosition: offset % 5 + 1,
    order: index + 1,
  );
});

const _pageOneItemCount = 30;

final takhtiTenPageOneItems = takhtiTenItems.sublist(0, _pageOneItemCount);
final takhtiTenPageTwoItems = takhtiTenItems.sublist(_pageOneItemCount);

final takhtiTenPageOne = printedPage(10, 1, takhtiTenPageOneItems);
final takhtiTenPageTwo = printedPage(10, 2, takhtiTenPageTwoItems);

final takhtiTenPages = <TakhtiPage>[takhtiTenPageOne, takhtiTenPageTwo];

List<QaidaLessonItem> takhtiTenLessonItems() {
  return [for (final item in takhtiTenItems) item.toLessonItem()];
}

const b = QaidaColorGroup.black;
const d = QaidaColorGroup.darkRed;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;
const u = QaidaColorGroup.blue;

const _sourceWords = <(String, List<QaidaColorGroup>)>[
  // Upper reference, row 1.
  ('اَبۡ', [d, d, u, u]),
  ('اِبۡ', [b, b, u, u]),
  ('اُبۡ', [d, d, u, u]),
  ('اَتۡ', [d, d, b, b]),
  ('اِتۡ', [p, p, d, d]),

  ('اُتۡ', [d, d, b, b]),
  ('اَثۡ', [d, d, p, p]),
  ('اِثۡ', [d, d, b, b]),
  ('اُثۡ', [p, p, d, d]),
  ('اَجۡ', [b, b, u, u]),

  ('اِجۡ', [d, d, u, u]),
  ('اُجۡ', [p, p, u, u]),
  ('اَحۡ', [d, d, p, p]),
  ('اِحۡ', [d, d, b, b]),
  ('اُحۡ', [p, p, d, d]),

  ('اَخۡ', [p, p, g, g]),
  ('اِخۡ', [d, d, g, g]),
  ('اُخۡ', [p, p, g, g]),
  ('اَدۡ', [p, p, u, u]),
  ('اِدۡ', [d, d, u, u]),

  ('اُدۡ', [d, d, u, u]),
  ('اَذۡ', [p, p, b, b]),
  ('اِذۡ', [b, b, d, d]),
  ('اُذۡ', [p, p, b, b]),
  ('اَرۡ', [d, d, g, g]),

  ('اِرۡ', [p, p, b, b]),
  ('اُرۡ', [d, d, g, g]),
  ('اَزۡ', [p, p, b, b]),
  ('اِزۡ', [b, b, p, p]),
  ('اُزۡ', [d, d, b, b]),

  // Page 19, row 1.
  ('اَسۡ', [p, p, d, d]),
  ('اِسۡ', [d, d, b, b]),
  ('اُسۡ', [b, b, d, d]),
  ('اَشۡ', [d, d, p, p]),
  ('اِشۡ', [d, d, b, b]),

  ('اُشۡ', [p, p, b, b]),
  ('اَصۡ', [d, d, g, g]),
  ('اِصۡ', [p, p, g, g]),
  ('اُصۡ', [d, d, g, g]),
  ('اَضۡ', [b, b, g, g]),

  ('اِضۡ', [d, d, g, g]),
  ('اُضۡ', [b, b, g, g]),
  ('اَطۡ', [p, p, g, u]),
  ('اِطۡ', [b, b, g, u]),
  ('اُطۡ', [d, d, g, u]),

  ('اَظۡ', [d, d, g, g]),
  ('اِظۡ', [b, b, g, g]),
  ('اُظۡ', [d, d, g, g]),
];
