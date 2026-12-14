import '../../../../shared/theme/qaida_huruf_colors.dart';
import '../../models/qaida_lesson_item.dart';
import '../../models/takhti_page.dart';
import '../printed_item.dart';

class TakhtiNineItem extends PrintedItem {
  const TakhtiNineItem({
    required super.id,
    required super.displayArabic,
    required this.transliteration,
    required this.explanation,
    required super.colorGroups,
    required this.originalReferenceSection,
    required super.originalReferenceRow,
    required super.originalRtlPosition,
    required super.order,
  });

  final String transliteration;
  final String explanation;
  final int originalReferenceSection;
  QaidaLessonItem toLessonItem() {
    return QaidaLessonItem(
      id: id,
      takhtiNumber: 9,
      itemOrder: order,
      itemType: QaidaLessonItemType.words,
      arabicText: displayArabic,
      hurufColorGroup: colorGroups.first,
      transliteration: transliteration,
      instruction: explanation,
      hintText: 'Read $transliteration slowly and clearly.',
      isActive: true,
    );
  }
}

final takhtiNineItems = List.generate(_sourceWords.length, (index) {
  final (arabic, reading, (section, row, column), colors) = _sourceWords[index];
  return TakhtiNineItem(
    id: 't9_item_${(index + 1).toString().padLeft(3, '0')}',
    displayArabic: arabic,
    transliteration: reading,
    explanation: _explanations[arabic]!,
    colorGroups: _displayRuneColors(arabic, colors),
    originalReferenceSection: section,
    originalReferenceRow: row,
    originalRtlPosition: column,
    order: index + 1,
  );
});

final takhtiNinePageOneItems = takhtiNineItems.sublist(0, 15);
final takhtiNinePageTwoItems = takhtiNineItems.sublist(15, 39);
final takhtiNinePageThreeItems = takhtiNineItems.sublist(39, 59);
final takhtiNinePageFourItems = takhtiNineItems.sublist(59, 83);
final takhtiNinePageFiveItems = takhtiNineItems.sublist(83);

final takhtiNinePageOne = printedPage(9, 1, takhtiNinePageOneItems);
final takhtiNinePageTwo = printedPage(9, 2, takhtiNinePageTwoItems);
final takhtiNinePageThree = printedPage(9, 3, takhtiNinePageThreeItems);
final takhtiNinePageFour = printedPage(9, 4, takhtiNinePageFourItems);
final takhtiNinePageFive = printedPage(9, 5, takhtiNinePageFiveItems);
final takhtiNinePages = <TakhtiPage>[
  takhtiNinePageOne,
  takhtiNinePageTwo,
  takhtiNinePageThree,
  takhtiNinePageFour,
  takhtiNinePageFive,
];

List<QaidaLessonItem> takhtiNineLessonItems() {
  return [for (final item in takhtiNineItems) item.toLessonItem()];
}

const b = QaidaColorGroup.black;
const d = QaidaColorGroup.darkRed;
const r = QaidaColorGroup.red;
const p = QaidaColorGroup.purple;
const g = QaidaColorGroup.green;

// Arabic, reading, printed position (section, row, RTL column), letter colors.
const _sourceWords = <(String, String, (int, int, int), List<QaidaColorGroup>)>[
  ('اٰمَنَ', 'Aamana', (1, 1, 1), [b, p, b]),
  ('اٰوٰى', 'Aawaa', (1, 1, 2), [p, b, d]),
  ('اٰنِيَةٍ', 'Aaniyatin', (1, 1, 3), [p, r, b, p]),
  ('اٖلٰفِ', 'Ilaafi', (1, 1, 4), [b, d, p]),
  ('اَيْنَ', 'Ayna', (1, 1, 5), [d, p, b]),
  ('بِهٖ', 'Bihee', (1, 2, 1), [d, b]),
  ('جَآءَ', "Ja'a", (1, 2, 2), [d, b, d]),
  ('جِایْٓءَ', 'جِایْٓءَ', (1, 2, 3), [b, p, d, p]),
  ('جُوْعٍ', "Joo'in", (1, 2, 4), [d, p, b]),
  ('خَوْفٍ', 'Khawfin', (1, 2, 5), [g, d, b]),
  ('خَيْرٌ', 'Khayrun', (1, 3, 1), [g, b, d]),
  ('دٰوٗدُ', 'Daawoodu', (1, 3, 2), [b, d, p]),
  ('ذٰلِكَ', 'Zalika', (1, 3, 3), [d, p, b]),
  ('رَضُوْا', 'Radoo', (1, 3, 4), [g, g, p, b]),
  ('شَآءَ', "Sha'a", (1, 3, 5), [p, b, d]),
  ('مٰلِكِ', 'Maaliki', (2, 1, 1), [b, p, d]),
  ('شَىْءٍ', "Shay'in", (2, 1, 2), [b, p, d]),
  ('طَغٰى', 'Taghaa', (2, 1, 3), [g, g, b]),
  ('طَغَوْا', 'Taghaw', (2, 1, 4), [g, g, d, b]),
  ('طَيْرًا', 'Tayran', (2, 1, 5), [g, b, g, b]),
  ('عَادٍ', "'Aadin", (2, 2, 1), [d, b, p]),
  ('عَلٰى', "'Alaa", (2, 2, 2), [d, b, p]),
  ('عَيْنٌ', "'Aynun", (2, 2, 3), [d, b, p]),
  ('فِيْهِ', 'Feehi', (2, 2, 4), [b, d, b]),
  ('قَالَ', 'Qaala', (2, 2, 5), [g, b, b]),
  ('قَوْلٌ', 'Qawlun', (2, 3, 1), [g, d, b]),
  ('كَانَ', 'Kaana', (2, 3, 2), [d, p, b]),
  ('كَيْدًا', 'Kaydan', (2, 3, 3), [d, p, d, b]),
  ('كَيْفَ', 'Kayfa', (2, 3, 4), [b, p, b]),
  ('لَوْحٍ', 'Lawhin', (2, 3, 5), [p, b, d]),
  ('لَيْسَ', 'Laysa', (2, 4, 1), [b, p, b]),
  ('مَالًا', 'Maalan', (2, 4, 2), [b, p, d, b]),
  ('نَارًا', 'Naaran', (2, 4, 3), [b, d, g, b]),
  ('مَآءٍ', "Maa'in", (2, 4, 4), [b, d, b]),
  ('وَيْلٌ', 'Waylun', (2, 4, 5), [d, p, b]),
  ('يَوْمٍ', 'Yawmin', (2, 5, 1), [p, b, d]),
  ('يَرَهٗ', 'Yarahuu', (2, 5, 2), [p, g, b]),
  ('حَاسِدٍ', 'Haasidin', (2, 5, 3), [d, b, p, b]),
  ('حَافِظٌ', 'Haafizun', (2, 5, 4), [d, b, p, g]),
  ('دَافِقٍ', 'دَافِقٍ', (3, 1, 1), [p, b, d, g]),
  ('شَاهِدٍ', 'شَاهِدٍ', (3, 1, 2), [b, p, d, b]),
  ('عَابِدٌ', 'عَابِدٌ', (3, 1, 3), [d, b, p, b]),
  ('عَآئِلًا', 'عَآئِلًا', (3, 1, 4), [d, b, p, d, b]),
  ('غَاسِقٍ', 'غَاسِقٍ', (3, 2, 1), [g, b, g, b]),
  ('نَاصِرٍ', 'نَاصِرٍ', (3, 2, 2), [d, b, g, b]),
  ('وَالِدٍ', 'وَالِدٍ', (3, 2, 3), [p, b, d, b]),
  ('اَعُوْذُ', 'اَعُوْذُ', (3, 2, 4), [d, b, d, b]),
  ('اَكِيْدُ', 'اَكِيْدُ', (3, 3, 1), [b, d, p, b]),
  ('يَخَافُ', 'يَخَافُ', (3, 3, 2), [p, g, b, b]),
  ('يَدٰهُ', 'يَدٰهُ', (3, 3, 3), [d, p, b]),
  ('يُقَالُ', 'يُقَالُ', (3, 3, 4), [d, g, b, b]),
  ('تُرٰبًا', 'تُرٰبًا', (3, 4, 1), [b, g, p, d]),
  ('حِسَابًا', 'حِسَابًا', (3, 4, 2), [p, b, d, b, d]),
  ('سُبَاتًا', 'سُبَاتًا', (3, 4, 3), [b, d, p, b, d]),
  ('سِرَاجًا', 'سِرَاجًا', (3, 4, 4), [b, g, b, d, b]),
  ('سَلٰمٌ', 'سَلٰمٌ', (3, 5, 1), [b, d, p]),
  ('شِدَادًا', 'شِدَادًا', (3, 5, 2), [b, p, d, b, p]),
  ('شَرَابًا', 'شَرَابًا', (3, 5, 3), [d, g, b, d, b]),
  ('صَوَابًا', 'صَوَابًا', (3, 5, 4), [g, p, b, d, b]),
  ('طَعَامٍ', 'طَعَامٍ', (4, 1, 1), [g, b, d, p]),
  ('عَذَابٌ', 'عَذَابٌ', (4, 1, 2), [b, d, p, b]),
  ('عَطَآءً', 'عَطَآءً', (4, 1, 3), [g, b, p, d]),
  ('غُثَآءً', 'غُثَآءً', (4, 1, 4), [d, b, g, p]),
  ('كِتٰبًا', 'كِتٰبًا', (4, 2, 1), [d, p, b, d]),
  ('كِرَامًا', 'كِرَامًا', (4, 2, 2), [b, p, d, b, b]),
  ('لِبَاسًا', 'لِبَاسًا', (4, 2, 3), [p, b, d, p, b]),
  ('لِسَانًا', 'لِسَانًا', (4, 2, 4), [p, b, d, b, b]),
  ('مَاٰبًا', 'مَاٰبًا', (4, 3, 1), [b, d, p, b]),
  ('مَتَاعًا', 'مَتَاعًا', (4, 3, 2), [b, p, d, g, b]),
  ('مُطَاعٍ', 'مُطَاعٍ', (4, 3, 3), [b, g, d, p]),
  ('مَعَاشًا', 'مَعَاشًا', (4, 3, 4), [b, g, d, p, b]),
  ('مَفَازًا', 'مَفَازًا', (5, 1, 1), [p, b, d, d, b]),
  ('مِهٰدًا', 'مِهٰدًا', (5, 1, 2), [b, p, d, b]),
  ('نَبَاتًا', 'نَبَاتًا', (5, 1, 3), [p, b, d, p, b]),
  ('وِفَاقًا', 'وِفَاقًا', (5, 1, 4), [d, b, b, g, b]),
  ('ثُبُوْرًا', 'ثُبُوْرًا', (5, 2, 1), [p, b, p, g, g]),
  ('رَسُوْلٍ', 'رَسُوْلٍ', (5, 2, 2), [g, g, p, p]),
  ('شُهُوْدٌ', 'شُهُوْدٌ', (5, 2, 3), [d, b, p, d]),
  ('قُعُوْدٌ', 'قُعُوْدٌ', (5, 2, 4), [g, b, d, b]),
  ('وُجُوْهٌ', 'وُجُوْهٌ', (5, 3, 1), [p, b, d, b]),
  ('اَثِيْمٍ', 'اَثِيْمٍ', (5, 3, 2), [d, b, p, d]),
  ('اَلِيْمٍ', 'اَلِيْمٍ', (5, 3, 3), [d, d, p, b]),
  ('بَصِيْرًا', 'بَصِيْرًا', (5, 3, 4), [b, b, g, g, g]),
  ('خَبِيْرًا', 'خَبِيْرًا', (5, 4, 1), [g, p, g, g, g]),
  ('رَحِيْقٍ', 'رَحِيْقٍ', (5, 4, 2), [g, b, d, g]),
  ('شَهِيْدٌ', 'شَهِيْدٌ', (5, 4, 3), [b, d, p, b]),
  ('عَظِيْمٍـ', 'عَظِيْمٍـ', (5, 4, 4), [p, g, d, b, b]),
  ('قَرِيْبًا', 'قَرِيْبًا', (5, 5, 1), [g, d, p, d, b]),
  ('كَرِيْمٍـ', 'كَرِيْمٍـ', (5, 5, 2), [d, d, p, b, b]),
  ('مَجِيْدٌ', 'مَجِيْدٌ', (5, 5, 3), [p, d, p, d]),
  ('مُحِيْطٌ', 'مُحِيْطٌ', (5, 5, 4), [b, d, p, g]),
  ('نَعِيْمٍ', 'نَعِيْمٍ', (5, 6, 1), [b, b, p, b]),
  ('يَتِيْمًا', 'يَتِيْمًا', (5, 6, 2), [p, b, p, d, b]),
  ('يَسِيْرًا', 'يَسِيْرًا', (5, 6, 3), [p, b, p, g, g]),
  ('رُوَيْدًا', 'رُوَيْدًا', (5, 6, 4), [g, g, p, d, b]),
  ('قُرَيْشٍ', 'قُرَيْشٍ', (5, 7, 1), [g, d, p, b]),
  ('عِيْشَةٍ', 'عِيْشَةٍ', (5, 7, 2), [b, p, b, b]),
  ('مَوْءُدَةٌ', 'مَوْءُدَةٌ', (5, 7, 3), [p, b, d, d, p]),
  ('مَوْضُوْعَةٌ', 'مَوْضُوْعَةٌ', (6, 1, 1), [d, b, g, p, d, d]),
  ('مَوَازِيْنُهُ', 'مَوَازِيْنُهُ', (6, 1, 2), [d, b, d, d, p, b, b]),
  ('يَوْمَئِذٍ', 'يَوْمَئِذٍ', (6, 1, 3), [p, b, d, d, b]),
];

// Preserve the wording of the reference, including exceptions for silent letters.
const _explanations = {
  'اٰمَنَ':
      'Hamza (Alif) has Khari Zabar (Vertical Fatha). Meem has Zabar (Fatha). Noon has Zabar (Fatha).',
  'اٰوٰى':
      'Hamza (Alif) has Khari Zabar (Vertical Fatha). Waw has Khari Zabar (Vertical Fatha). Alif Maqsura (Ya) has no Harakat.',
  'اٰنِيَةٍ':
      'Hamza (Alif) has Khari Zabar (Vertical Fatha). Noon has Zer (Kasra). Ya has Zabar (Fatha). Ta Marbuta has Do Zer (Kasratain/Tanween).',
  'اٖلٰفِ':
      'Alif has Khari Zair (Subscript Alif). Lam has Khari Zabar (Vertical Fatha). Fa has Zer (Kasra).',
  'اَيْنَ':
      'Hamza (Alif) has Zabar (Fatha). Ya has Jazam (Sukun). Noon has Zabar (Fatha).',
  'بِهٖ': 'Ba has Zer (Kasra). Ha has Ultee Zer (Inverted Kasra / Khari Zer).',
  'جَآءَ':
      "Jeem has Zabar (Fatha) with a Madda above. Alif is silent (follows the Madda). Hamza has Zabar (Fatha).",
  'جِایْٓءَ':
      'Jeem has Zer (Kasra). Alif is unmarked. Ya has both Jazam (Sukun) and Madd. The following standalone Hamza has Zabar (Fatha).',
  'جُوْعٍ':
      'Jeem has Pesh (Damma). Waw has Jazam (Sukun). Ain has Do Zer (Kasratain/Tanween).',
  'خَوْفٍ':
      'Kha has Zabar (Fatha). Waw has Jazam (Sukun). Fa has Do Zer (Kasratain/Tanween).',
  'خَيْرٌ':
      'Kha has Zabar (Fatha). Ya has Jazam (Sukun). Ra has Do Pesh (Dammatain/Tanween).',
  'دٰوٗدُ':
      'Dal has Khari Zabar (dagger Alif). Waw has Ulta Pesh (Inverted Damma). The final Dal has Pesh (Damma).',
  'ذٰلِكَ':
      'Zal has Khari Zabar (Vertical Fatha). Lam has Zer (Kasra). Kaf has Zabar (Fatha).',
  'رَضُوْا':
      'Ra has Zabar (Fatha). Zad has Pesh (Damma). Waw has Jazam (Sukun). The final Alif is silent.',
  'شَآءَ':
      "Sheen has Zabar (Fatha) with a Madda above. Alif is silent. Hamza has Zabar (Fatha).",
  'مٰلِكِ': 'Meem has Khari Zabar (dagger Alif). Lam and Kaf have Zer (Kasra).',
  'شَىْءٍ':
      'Sheen has Zabar (Fatha). Ya has Jazam (Sukun). Hamza has Do Zer (Kasratain/Tanween).',
  'طَغٰى':
      'Toa has Zabar (Fatha). Ghain has Khari Zabar (Vertical Fatha). Alif Maqsura (Ya) has no Harakat.',
  'طَغَوْا':
      'Toa has Zabar (Fatha). Ghain has Zabar (Fatha). Waw has Jazam (Sukun). Alif at the end is silent.',
  'طَيْرًا':
      'Toa has Zabar (Fatha). Ya has Jazam (Sukun). Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'عَادٍ':
      'Ain has Zabar (Fatha). Alif has no Harakat. Dal has Do Zer (Kasratain/Tanween).',
  'عَلٰى':
      'Ain has Zabar (Fatha). Lam has Khari Zabar (Vertical Fatha). Alif Maqsura (Ya) has no Harakat.',
  'عَيْنٌ':
      'Ain has Zabar (Fatha). Ya has Jazam (Sukun). Noon has Do Pesh (Dammatain/Tanween).',
  'فِيْهِ': 'Fa has Zer (Kasra). Ya has Jazam (Sukun). Ha has Zer (Kasra).',
  'قَالَ': 'Qaf has Zabar (Fatha). Alif has no Harakat. Lam has Zabar (Fatha).',
  'قَوْلٌ':
      'Qaf has Zabar (Fatha). Waw has Jazam (Sukun). Lam has Do Pesh (Dammatain/Tanween).',
  'كَانَ':
      'Kaf has Zabar (Fatha). Alif has no Harakat. Noon has Zabar (Fatha).',
  'كَيْدًا':
      'Kaf has Zabar (Fatha). Ya has Jazam (Sukun). Dal has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'كَيْفَ':
      'Kaf has Zabar (Fatha). Ya has Jazam (Sukun). Fa has Zabar (Fatha).',
  'لَوْحٍ':
      'Lam has Zabar (Fatha). Waw has Jazam (Sukun). Ha has Do Zer (Kasratain/Tanween).',
  'لَيْسَ':
      'Lam has Zabar (Fatha). Ya has Jazam (Sukun). Seen has Zabar (Fatha).',
  'مَالًا':
      'Meem has Zabar (Fatha). Alif has no Harakat. Lam has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'نَارًا':
      'Noon has Zabar (Fatha). Alif has no Harakat. Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'مَآءٍ':
      'Meem has Zabar (Fatha). Alif has Madd. Hamza has Do Zer (Kasratain/Tanween).',
  'وَيْلٌ':
      'Waw has Zabar (Fatha). Ya has Jazam (Sukun). Lam has Do Pesh (Dammatain/Tanween).',
  'يَوْمٍ':
      'Ya has Zabar (Fatha). Waw has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween).',
  'يَرَهٗ':
      'Ya has Zabar (Fatha). Ra has Zabar (Fatha). Ha has Ulta Pesh (Inverted Damma).',
  'حَاسِدٍ':
      'Ha has Zabar (Fatha). Alif has no Harakat. Seen has Zer (Kasra). Dal has Do Zer (Kasratain/Tanween).',
  'حَافِظٌ':
      'Ha has Zabar (Fatha). Alif has no Harakat. Fa has Zer (Kasra). Zoa has Do Pesh (Dammatain/Tanween).',
  'دَافِقٍ':
      'Dal has Zabar (Fatha). Alif has no Harakat. Fa has Zer (Kasra). Qaf has Do Zer (Kasratain/Tanween).',
  'شَاهِدٍ':
      'Sheen has Zabar (Fatha). Alif has no Harakat. Ha has Zer (Kasra). Dal has Do Zer (Kasratain/Tanween).',
  'عَابِدٌ':
      'Ain has Zabar (Fatha). Alif has no Harakat. Ba has Zer (Kasra). Dal has Do Pesh (Dammatain/Tanween).',
  'عَآئِلًا':
      'Ain has Zabar (Fatha). Alif has Madda above and no separate Harakat. Hamza has Zer (Kasra). Lam has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'غَاسِقٍ':
      'Ghain has Zabar (Fatha). Alif has no Harakat. Seen has Zer (Kasra). Qaf has Do Zer (Kasratain/Tanween).',
  'نَاصِرٍ':
      'Noon has Zabar (Fatha). Alif has no Harakat. Sad has Zer (Kasra). Ra has Do Zer (Kasratain/Tanween).',
  'وَالِدٍ':
      'Waw has Zabar (Fatha). Alif has no Harakat. Lam has Zer (Kasra). Dal has Do Zer (Kasratain/Tanween).',
  'اَعُوْذُ':
      'Hamza (Alif) has Zabar (Fatha). Ain has Pesh (Damma). Waw has Jazam (Sukun). Zal has Pesh (Damma).',
  'اَكِيْدُ':
      'Hamza (Alif) has Zabar (Fatha). Kaf has Zer (Kasra). Ya has Jazam (Sukun). Dal has Pesh (Damma).',
  'يَخَافُ':
      'Ya has Zabar (Fatha). Kha has Zabar (Fatha). Alif has no Harakat. Fa has Pesh (Damma).',
  'يَدٰهُ':
      'Ya has Zabar (Fatha). Dal has Khari Zabar (dagger Alif). Ha has Pesh (Damma).',
  'يُقَالُ':
      'Ya has Pesh (Damma). Qaf has Zabar (Fatha). Alif has no Harakat. Lam has Pesh (Damma).',
  'تُرٰبًا':
      'Ta has Pesh (Damma). Ra has Khari Zabar (Vertical Fatha). Ba has Do Zabar (Fathatain/Tanween). The final Alif is silent.',
  'حِسَابًا':
      'Ha has Zer (Kasra). Seen has Zabar (Fatha). Alif has no Harakat. Ba has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'سُبَاتًا':
      'Seen has Pesh (Damma). Ba has Zabar (Fatha). Alif has no Harakat. Ta has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'سِرَاجًا':
      'Seen has Zer (Kasra). Ra has Zabar (Fatha). Alif has no Harakat. Jeem has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'سَلٰمٌ':
      'Seen has Zabar (Fatha). Lam has Khari Zabar (Vertical Fatha). Meem has Do Pesh (Dammatain/Tanween).',
  'شِدَادًا':
      'Sheen has Zer (Kasra). Dal has Zabar (Fatha). Alif has no Harakat. Dal has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'شَرَابًا':
      'Sheen has Zabar (Fatha). Ra has Zabar (Fatha). Alif has no Harakat. Ba has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'صَوَابًا':
      'Sad has Zabar (Fatha). Waw has Zabar (Fatha). Alif has no Harakat. Ba has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'طَعَامٍ':
      'Toa has Zabar (Fatha). Ain has Zabar (Fatha). Alif has no Harakat. Meem has Do Zer (Kasratain/Tanween).',
  'عَذَابٌ':
      'Ain has Zabar (Fatha). Zal has Zabar (Fatha). Alif has no Harakat. Ba has Do Pesh (Dammatain/Tanween).',
  'عَطَآءً':
      'Ain has Zabar (Fatha). Toa has Zabar (Fatha) with Madda. Alif has no separate Harakat. Hamza has Do Zabar (Fathatain/Tanween).',
  'غُثَآءً':
      'Ghain has Pesh (Damma). Tha has Zabar (Fatha) with Madda. Alif has no separate Harakat. Hamza has Do Zabar (Fathatain/Tanween).',
  'كِتٰبًا':
      'Kaf has Zer (Kasra). Ta has Khari Zabar (dagger Alif). Ba has Do Zabar (Fathatain/Tanween). The final Alif is silent.',
  'كِرَامًا':
      'Kaf has Zer (Kasra). Ra has Zabar (Fatha). Alif has no Harakat. Meem has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'لِبَاسًا':
      'Lam has Zer (Kasra). Ba has Zabar (Fatha). Alif has no Harakat. Seen has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'لِسَانًا':
      'Lam has Zer (Kasra). Seen has Zabar (Fatha). Alif has no Harakat. Noon has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'مَاٰبًا':
      'Meem has Zabar (Fatha). Alif has Khari Zabar (Vertical Fatha). Ba has Do Zabar (Fathatain/Tanween). The final Alif is silent.',
  'مَتَاعًا':
      'Meem has Zabar (Fatha). Ta has Zabar (Fatha). Alif has no Harakat. Ain has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'مُطَاعٍ':
      'Meem has Pesh (Damma). Toa has Zabar (Fatha). Alif has no Harakat. Ain has Do Zer (Kasratain/Tanween).',
  'مَعَاشًا':
      'Meem has Zabar (Fatha). Ain has Zabar (Fatha). Alif has no Harakat. Sheen has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'مَفَازًا':
      'Meem has Zabar (Fatha). Fa has Zabar (Fatha). Alif has no Harakat. Zain has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'مِهٰدًا':
      'Meem has Zer (Kasra). Ha has Khari Zabar (Vertical Fatha). Dal has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'نَبَاتًا':
      'Noon has Zabar (Fatha). Ba has Zabar (Fatha). Alif has no Harakat. Ta has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'وِفَاقًا':
      'Waw has Zer (Kasra). Fa has Zabar (Fatha). Alif has no Harakat. Qaf has Do Zabar (Fathatain/Tanween). The final Alif is silent.',
  'ثُبُوْرًا':
      'Tha has Pesh (Damma). Ba has Pesh (Damma). Waw has Jazam (Sukun). Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'رَسُوْلٍ':
      'Ra has Zabar (Fatha). Seen has Pesh (Damma). Waw has Jazam (Sukun). Lam has Do Zer (Kasratain/Tanween).',
  'شُهُوْدٌ':
      'Sheen has Pesh (Damma). Ha has Pesh (Damma). Waw has Jazam (Sukun). Dal has Do Pesh (Dammatain/Tanween).',
  'قُعُوْدٌ':
      'Qaf has Pesh (Damma). Ain has Pesh (Damma). Waw has Jazam (Sukun). Dal has Do Pesh (Dammatain/Tanween).',
  'وُجُوْهٌ':
      'Waw has Pesh (Damma). Jeem has Pesh (Damma). Waw has Jazam (Sukun). Ha has Do Pesh (Dammatain/Tanween).',
  'اَثِيْمٍ':
      'Hamza (Alif) has Zabar (Fatha). Tha has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween).',
  'اَلِيْمٍ':
      'Hamza (Alif) has Zabar (Fatha). Lam has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween).',
  'بَصِيْرًا':
      'Ba has Zabar (Fatha). Sad has Zer (Kasra). Ya has Jazam (Sukun). Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'خَبِيْرًا':
      'Kha has Zabar (Fatha). Ba has Zer (Kasra). Ya has Jazam (Sukun). Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'رَحِيْقٍ':
      'Ra has Zabar (Fatha). Ha has Zer (Kasra). Ya has Jazam (Sukun). Qaf has Do Zer (Kasratain/Tanween).',
  'شَهِيْدٌ':
      'Sheen has Zabar (Fatha). Ha has Zer (Kasra). Ya has Jazam (Sukun). Dal has Do Pesh (Dammatain/Tanween).',
  'عَظِيْمٍـ':
      'Ain has Zabar (Fatha). Zoa has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween), followed by an unpronounced Tatweel.',
  'قَرِيْبًا':
      'Qaf has Zabar (Fatha). Ra has Zer (Kasra). Ya has Jazam (Sukun). Ba has Do Zabar (Fathatain/Tanween). The final Alif is silent.',
  'كَرِيْمٍـ':
      'Kaf has Zabar (Fatha). Ra has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween), followed by an unpronounced Tatweel.',
  'مَجِيْدٌ':
      'Meem has Zabar (Fatha). Jeem has Zer (Kasra). Ya has Jazam (Sukun). Dal has Do Pesh (Dammatain/Tanween).',
  'مُحِيْطٌ':
      'Meem has Pesh (Damma). Ha has Zer (Kasra). Ya has Jazam (Sukun). Toa has Do Pesh (Dammatain/Tanween).',
  'نَعِيْمٍ':
      'Noon has Zabar (Fatha). Ain has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zer (Kasratain/Tanween).',
  'يَتِيْمًا':
      'Ya has Zabar (Fatha). Ta has Zer (Kasra). Ya has Jazam (Sukun). Meem has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'يَسِيْرًا':
      'Ya has Zabar (Fatha). Seen has Zer (Kasra). Ya has Jazam (Sukun). Ra has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'رُوَيْدًا':
      'Ra has Pesh (Damma). Waw has Zabar (Fatha). Ya has Jazam (Sukun). Dal has Do Zabar (Fathatain/Tanween). Alif at the end is silent.',
  'قُرَيْشٍ':
      'Qaf has Pesh (Damma). Ra has Zabar (Fatha). Ya has Jazam (Sukun). Sheen has Do Zer (Kasratain/Tanween).',
  'عِيْشَةٍ':
      'Ain has Zer (Kasra). Ya has Jazam (Sukun). Sheen has Zabar (Fatha). Ta Marbuta has Do Zer (Kasratain/Tanween).',
  'مَوْءُدَةٌ':
      'Meem has Zabar (Fatha). Waw has Jazam (Sukun). Hamza has Pesh (Damma). Dal has Zabar. Ta Marbuta has Do Pesh (Dammatain/Tanween).',
  'مَوْضُوْعَةٌ':
      'Meem has Zabar (Fatha). Waw has Jazam (Sukun). Zad has Pesh (Damma). Waw has Jazam (Sukun). Ain has Zabar (Fatha). Ta Marbuta has Do Pesh (Dammatain/Tanween).',
  'مَوَازِيْنُهُ':
      'Meem has Zabar (Fatha). Waw has Zabar (Fatha). Alif has no Harakat. Zain has Zer (Kasra). Ya has Jazam (Sukun). Noon has Pesh (Damma). Ha has Pesh (Damma).',
  'يَوْمَئِذٍ':
      'Ya has Zabar (Fatha). Waw has Jazam (Sukun). Meem has Zabar (Fatha). Hamza has Zer (Kasra). Zal has Do Zer (Kasratain/Tanween).',
};

List<QaidaColorGroup> _displayRuneColors(
  String displayArabic,
  List<QaidaColorGroup> letterColorGroups,
) {
  final colors = <QaidaColorGroup>[];
  var letterIndex = -1;

  for (final rune in displayArabic.runes) {
    if (_isArabicMark(rune)) {
      if (letterIndex < 0) {
        throw StateError(
          'Takhti 9 mark appears before its base letter: $displayArabic',
        );
      }
      colors.add(
        _isTanween(rune) ? QaidaColorGroup.red : letterColorGroups[letterIndex],
      );
      continue;
    }

    letterIndex += 1;
    if (letterIndex >= letterColorGroups.length) {
      throw StateError(
        'Takhti 9 colour data is shorter than its Arabic text: $displayArabic',
      );
    }
    colors.add(letterColorGroups[letterIndex]);
  }

  if (letterIndex + 1 != letterColorGroups.length) {
    throw StateError(
      'Takhti 9 colour data does not match its Arabic text: $displayArabic',
    );
  }
  return colors;
}

bool _isTanween(int rune) => rune == 0x064B || rune == 0x064C || rune == 0x064D;

bool _isArabicMark(int rune) {
  return (rune >= 0x0610 && rune <= 0x061A) ||
      (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06ED);
}
