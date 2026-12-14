import 'dart:ui';

import '../../../shared/theme/qaida_huruf_colors.dart';
import '../models/takhti_page.dart';

/// Source positions follow the book. The app reflows these into three columns.
abstract class PrintedItem {
  const PrintedItem({
    required this.id,
    required this.displayArabic,
    required this.colorGroups,
    required this.originalReferenceRow,
    required this.originalRtlPosition,
    required this.order,
  });

  final String id;
  final String displayArabic;
  final List<QaidaColorGroup> colorGroups;
  final int originalReferenceRow;
  final int originalRtlPosition;
  final int order;

  TakhtiCell toCell({
    required String pageId,
    required int appRow,
    required int appRtlPosition,
    required int appRowCount,
  }) {
    const width = 1 / 3;
    final height = 1 / appRowCount;
    return TakhtiCell(
      id: id,
      pageId: pageId,
      row: appRow,
      rtlColumn: appRtlPosition,
      normalizedRect: Rect.fromLTWH(
        (3 - appRtlPosition) * width,
        (appRow - 1) * height,
        width,
        height,
      ),
      audioKey: id,
      mainArabicDisplay: displayArabic,
      semanticColorData: [
        for (final color in colorGroups) TakhtiColorArea(colorGroup: color),
      ],
    );
  }
}

TakhtiPage printedPage(int takhti, int page, List<PrintedItem> items) {
  final id = 'takhti${takhti}_page_$page';
  final rows = (items.length / 3).ceil();
  return TakhtiPage(
    id: id,
    pageNumber: page,
    rows: [
      for (var start = 0; start < items.length; start += 3)
        TakhtiRow(
          rowNumber: start ~/ 3 + 1,
          cells: [
            for (var i = start; i < start + 3 && i < items.length; i++)
              items[i].toCell(
                pageId: id,
                appRow: start ~/ 3 + 1,
                appRtlPosition: i % 3 + 1,
                appRowCount: rows,
              ),
          ],
        ),
    ],
  );
}
