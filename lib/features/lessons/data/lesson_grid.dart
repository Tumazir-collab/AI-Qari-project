import 'dart:ui';

import '../../../shared/theme/qaida_huruf_colors.dart';
import '../models/takhti_page.dart';

class GridEntry {
  const GridEntry(
    this.text,
    this.colors, {
    this.id,
    this.span = 1,
    this.confirm = false,
    this.guide = '',
    this.tanween,
  });

  final String text;
  final List<QaidaColorGroup> colors;
  final String? id;
  final int span;
  final bool confirm;
  final String guide;
  final QaidaColorGroup? tanween;
}

TakhtiPage lessonGrid({
  required int takhti,
  required int page,
  required List<List<GridEntry>> rows,
  int? columns,
  bool confirmAll = false,
  double gridLeft = 0,
  double gridWidth = 1,
  double gridTop = 0,
  double gridBottom = 1,
}) {
  final id = 'takhti${takhti}_page_$page';
  final count =
      columns ?? rows.map((row) => row.length).reduce((a, b) => a > b ? a : b);
  final height = (gridBottom - gridTop) / rows.length;
  final width = gridWidth / count;

  TakhtiRow buildRow(int index, List<GridEntry> entries) {
    final cells = <TakhtiCell>[];
    var column = 1;
    for (final entry in entries) {
      final key =
          entry.id ??
          'takhti_$takhti/$id/r${index.toString().padLeft(2, '0')}_c${column.toString().padLeft(2, '0')}';
      cells.add(
        TakhtiCell(
          id: key,
          pageId: id,
          row: index,
          rtlColumn: column,
          normalizedRect: Rect.fromLTWH(
            gridLeft + (count - column - entry.span + 1) * width,
            gridTop + (index - 1) * height,
            width * entry.span,
            height,
          ),
          audioKey: key,
          mainArabicDisplay: entry.text,
          semanticColorData: [
            for (final color in entry.colors)
              TakhtiColorArea(colorGroup: color),
          ],
          helperGlyphs: entry.guide.isEmpty
              ? const []
              : [
                  for (final (i, rune) in entry.guide.runes.indexed)
                    TakhtiHelperGlyph(
                      text: String.fromCharCode(rune),
                      colorGroup:
                          entry.colors.elementAtOrNull(i) ?? entry.colors.last,
                    ),
                ],
          tanweenColorGroup: entry.tanween,
          needsManualConfirmation: confirmAll || entry.confirm,
        ),
      );
      column += entry.span;
    }
    return TakhtiRow(rowNumber: index, cells: cells);
  }

  return TakhtiPage(
    id: id,
    pageNumber: page,
    rows: [for (final (i, row) in rows.indexed) buildRow(i + 1, row)],
  );
}
