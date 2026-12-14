import 'dart:ui';

import '../../../shared/theme/qaida_huruf_colors.dart';
import 'qaida_lesson_item.dart';

enum ArabicDisplayMode { singleConnectedUnit }

enum TakhtiHelperGlyphRole { guideLetter, pronunciationMark }

class TakhtiColorArea {
  const TakhtiColorArea({required this.colorGroup, this.weight = 1});

  final QaidaColorGroup colorGroup;
  final double weight;
}

class TakhtiHelperGlyph {
  const TakhtiHelperGlyph({
    required this.text,
    required this.colorGroup,
    this.role = TakhtiHelperGlyphRole.guideLetter,
  });

  final String text;
  final QaidaColorGroup colorGroup;
  final TakhtiHelperGlyphRole role;
}

class TakhtiCell {
  const TakhtiCell({
    required this.id,
    required this.pageId,
    required this.row,
    required this.rtlColumn,
    required this.normalizedRect,
    required this.audioKey,
    required this.mainArabicDisplay,
    required this.semanticColorData,
    this.tanweenColorGroup,
    this.displayMode = ArabicDisplayMode.singleConnectedUnit,
    this.helperGlyphs = const [],
    this.needsManualConfirmation = false,
  });

  final String id;
  final String pageId;
  final int row;
  final int rtlColumn;
  final Rect normalizedRect;
  final String audioKey;
  final String mainArabicDisplay;
  final ArabicDisplayMode displayMode;
  final List<TakhtiHelperGlyph> helperGlyphs;
  final List<TakhtiColorArea> semanticColorData;
  final QaidaColorGroup? tanweenColorGroup;
  final bool needsManualConfirmation;

  QaidaLessonItem toLessonItem({required int itemOrder, int takhtiNumber = 2}) {
    return QaidaLessonItem(
      id: id,
      takhtiNumber: takhtiNumber,
      itemOrder: itemOrder,
      itemType: QaidaLessonItemType.letters,
      arabicText: mainArabicDisplay,
      hurufColorGroup: semanticColorData.isEmpty
          ? QaidaColorGroup.black
          : semanticColorData.first.colorGroup,
      transliteration: audioKey,
      instruction: 'Practice the selected Takhti $takhtiNumber item.',
      hintText: takhtiNumber <= 3
          ? 'Read each letter separately by its name.'
          : 'Read the complete connected form as printed.',
      isActive: true,
    );
  }
}

class TakhtiRow {
  const TakhtiRow({required this.rowNumber, required this.cells});

  final int rowNumber;
  final List<TakhtiCell> cells;
}

class TakhtiPage {
  const TakhtiPage({
    required this.id,
    required this.pageNumber,
    required this.rows,
  });

  final String id;
  final int pageNumber;
  final List<TakhtiRow> rows;

  List<TakhtiCell> get cells => [for (final row in rows) ...row.cells];
}

extension LessonPages on List<TakhtiPage> {
  List<QaidaLessonItem> lessonItems(int number) {
    var order = 0;
    return [
      for (final page in this)
        for (final row in page.rows)
          for (final cell in row.cells)
            cell.toLessonItem(itemOrder: ++order, takhtiNumber: number),
    ];
  }
}
