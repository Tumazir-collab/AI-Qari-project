import '../models/qaida_lesson_item.dart';
import '../../../shared/theme/qaida_huruf_colors.dart';

class TakhtiOneItem {
  const TakhtiOneItem({
    required this.id,
    required this.arabic,
    required this.name,
    required this.order,
    required this.hurufColorGroup,
  });

  const TakhtiOneItem._letter(
    this.id,
    this.arabic,
    this.order,
    this.hurufColorGroup, {
    String? name,
  }) : name = name ?? id;

  final String id;
  final String arabic;
  final String name;
  final int order;
  final QaidaColorGroup hurufColorGroup;

  QaidaLessonItemType get itemType => QaidaLessonItemType.letters;

  String get lessonId => 'takhti-1-$id';

  QaidaLessonItem toLessonItem() {
    return QaidaLessonItem(
      id: lessonId,
      takhtiNumber: 1,
      itemOrder: order,
      itemType: itemType,
      arabicText: arabic,
      hurufColorGroup: hurufColorGroup,
      transliteration: name,
      instruction: 'Read the isolated letter.',
      hintText: 'Keep the sound short and clear.',
      isActive: true,
    );
  }
}

const takhtiOneItems = [
  TakhtiOneItem._letter('alif', 'ا', 1, QaidaColorGroup.red),
  TakhtiOneItem._letter('baa', 'ب', 2, QaidaColorGroup.black),
  TakhtiOneItem._letter('taa', 'ت', 3, QaidaColorGroup.purple),
  TakhtiOneItem._letter('thaa', 'ث', 4, QaidaColorGroup.darkRed),
  TakhtiOneItem._letter('jeem', 'ج', 5, QaidaColorGroup.black),
  TakhtiOneItem._letter('haa', 'ح', 6, QaidaColorGroup.purple),
  TakhtiOneItem._letter('khaa', 'خ', 7, QaidaColorGroup.green),
  TakhtiOneItem._letter('daal', 'د', 8, QaidaColorGroup.black),
  TakhtiOneItem._letter('dhaal', 'ذ', 9, QaidaColorGroup.darkRed),
  TakhtiOneItem._letter('raa', 'ر', 10, QaidaColorGroup.green),
  TakhtiOneItem._letter('zaa', 'ز', 11, QaidaColorGroup.black),
  TakhtiOneItem._letter('seen', 'س', 12, QaidaColorGroup.red),
  TakhtiOneItem._letter('sheen', 'ش', 13, QaidaColorGroup.black),
  TakhtiOneItem._letter('saad', 'ص', 14, QaidaColorGroup.green),
  TakhtiOneItem._letter('daad', 'ض', 15, QaidaColorGroup.green),
  TakhtiOneItem._letter(
    'taa_emphatic',
    'ط',
    16,
    QaidaColorGroup.green,
    name: 'taa',
  ),
  TakhtiOneItem._letter(
    'zaa_emphatic',
    'ظ',
    17,
    QaidaColorGroup.green,
    name: 'zaa',
  ),
  TakhtiOneItem._letter('ain', 'ع', 18, QaidaColorGroup.purple),
  TakhtiOneItem._letter('ghain', 'غ', 19, QaidaColorGroup.green),
  TakhtiOneItem._letter('faa', 'ف', 20, QaidaColorGroup.black),
  TakhtiOneItem._letter('qaaf', 'ق', 21, QaidaColorGroup.green),
  TakhtiOneItem._letter('kaaf', 'ك', 22, QaidaColorGroup.black),
  TakhtiOneItem._letter('laam', 'ل', 23, QaidaColorGroup.purple),
  TakhtiOneItem._letter('meem', 'م', 24, QaidaColorGroup.black),
  TakhtiOneItem._letter('noon', 'ن', 25, QaidaColorGroup.darkRed),
  TakhtiOneItem._letter('waaw', 'و', 26, QaidaColorGroup.black),
  TakhtiOneItem._letter(
    'haa_final',
    'ه',
    27,
    QaidaColorGroup.purple,
    name: 'haa',
  ),
  TakhtiOneItem._letter('hamza', 'ء', 28, QaidaColorGroup.black),
  TakhtiOneItem._letter('yaa', 'ي', 29, QaidaColorGroup.darkRed),
  TakhtiOneItem._letter(
    'bari_yaa',
    'ے',
    30,
    QaidaColorGroup.darkRed,
    name: 'bari yaa',
  ),
];

List<QaidaLessonItem> takhtiOneLessonItems() {
  return [for (final item in takhtiOneItems) item.toLessonItem()];
}
