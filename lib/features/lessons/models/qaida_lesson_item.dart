import '../../../shared/theme/qaida_huruf_colors.dart';

enum QaidaLessonItemType {
  letters('letters', 'Letters'),
  words('words', 'Words'),
  exercise('exercise', 'Exercise'),
  revision('revision', 'Revision');

  const QaidaLessonItemType(this.value, this.label);

  final String value;
  final String label;

  static QaidaLessonItemType fromValue(String? value) {
    return QaidaLessonItemType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => QaidaLessonItemType.exercise,
    );
  }
}

class QaidaLessonItem {
  const QaidaLessonItem({
    required this.id,
    required this.takhtiNumber,
    required this.itemOrder,
    required this.itemType,
    required this.arabicText,
    required this.isActive,
    this.hurufColorGroup = QaidaColorGroup.black,
    this.transliteration,
    this.instruction,
    this.hintText,
    this.readAsUnit = false,
  });

  final String id;
  final int takhtiNumber;
  final int itemOrder;
  final QaidaLessonItemType itemType;
  final String arabicText;
  final QaidaColorGroup hurufColorGroup;
  final String? transliteration;
  final String? instruction;
  final String? hintText;
  final bool isActive;
  final bool readAsUnit;

  factory QaidaLessonItem.fromJson(Map<String, dynamic> json) {
    return QaidaLessonItem(
      id: json['id'] as String,
      takhtiNumber: json['takhti_number'] as int? ?? 1,
      itemOrder: json['item_order'] as int? ?? 1,
      itemType: QaidaLessonItemType.fromValue(json['item_type'] as String?),
      arabicText: json['arabic_text'] as String? ?? '',
      hurufColorGroup: QaidaColorGroup.fromValue(
        json['huruf_color_group'] as String?,
      ),
      transliteration: json['transliteration'] as String?,
      instruction: json['instruction'] as String?,
      hintText: json['hint_text'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
