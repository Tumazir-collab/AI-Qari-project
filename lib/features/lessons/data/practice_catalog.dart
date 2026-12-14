import 'dart:ui';
import '../models/qaida_curriculum.dart';
import '../models/takhti_page.dart';
import '../models/focused_practice_launch.dart';
import '../models/qaida_lesson_item.dart';
import 'takhti_one_items.dart';
import 'extended_takhti_content.dart';
export 'extended_takhti_content.dart' show mergedTakhtiThirteenId;
import 'takhti_2/takhti_2_content.dart';
import 'takhti_3/takhti_3_content.dart';
import 'takhti_4/takhti_4_content.dart';
import 'takhti_5/takhti_5_content.dart';
import 'takhti_6/takhti_6_content.dart';
import 'takhti_7/takhti_7_content.dart';
import 'takhti_8/takhti_8_content.dart';
import 'takhti_9/takhti_9_content.dart';
import 'takhti_10/takhti_10_content.dart';

/// Shared source for lesson plans and SQL seeds.
List<QaidaLessonItem> catalogLessonItems(int takhti) => switch (takhti) {
  1 => takhtiOneLessonItems(),
  2 => takhtiTwoLessonItems(),
  3 => takhtiThreeLessonItems(),
  4 => takhtiFourLessonItems(),
  5 => takhtiFiveLessonItems(),
  6 => takhtiSixLessonItems(),
  7 => takhtiSevenLessonItems(),
  8 => takhtiEightLessonItems(),
  9 => takhtiNineLessonItems(),
  10 => takhtiTenLessonItems(),
  >= 11 && <= maxCatalogTakhti => extendedTakhtiLessonItems(takhti),
  _ => const [],
};

// Only bundled, immutable items are shared. Each caller owns its list.
final _practice = <int, List<QaidaPracticeItem>>{};

List<QaidaPracticeItem> catalogPracticeItems(int takhti) {
  if (takhti < 1 || takhti > maxCatalogTakhti) return [];
  final items = _practice.putIfAbsent(
    takhti,
    () => QaidaPracticeItem.fromTakhtiLessonItems(
      items: catalogLessonItems(takhti),
      currentIndex: 0,
    ),
  );
  return List.of(items);
}

final catalogItemCounts = <int, int>{
  for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++)
    takhti: catalogPracticeItems(takhti).length,
};

final _letters = {for (final letter in takhtiOneItems) letter.lessonId: letter};

TakhtiCell _letterCell(TakhtiOneItem item) {
  final row = (item.order - 1) ~/ 5;
  final col = (item.order - 1) % 5;
  return TakhtiCell(
    id: item.lessonId,
    pageId: 'takhti1_page_1',
    row: row + 1,
    rtlColumn: col + 1,
    normalizedRect: Rect.fromLTWH((4 - col) / 5, row / 6, 1 / 5, 1 / 6),
    audioKey: item.id,
    mainArabicDisplay: item.arabic,
    semanticColorData: [TakhtiColorArea(colorGroup: item.hurufColorGroup)],
  );
}

List<TakhtiPage> catalogTakhtiPages(int takhti) => switch (takhti) {
  1 => [
    TakhtiPage(
      id: 'takhti1_page_1',
      pageNumber: 1,
      rows: [
        for (var row = 0; row < 6; row++)
          TakhtiRow(
            rowNumber: row + 1,
            cells: takhtiOneItems
                .skip(row * 5)
                .take(5)
                .map(_letterCell)
                .toList(),
          ),
      ],
    ),
  ],
  2 => takhtiTwoPages,
  3 => takhtiThreePages,
  4 => takhtiFourPages,
  5 => takhtiFivePages,
  6 => takhtiSixPages,
  7 => takhtiSevenPages,
  8 => takhtiEightPages,
  9 => takhtiNinePages,
  10 => takhtiTenPages,
  _ => extendedTakhtiPages[takhti] ?? const [],
};

String? catalogReferenceAudioAsset(int takhtiNumber, String lessonItemId) {
  // The supplied Takhti 11 recording skips ضَبْحًا.
  if (lessonItemId == 'takhti_11/item_018') return null;
  if (lessonItemId == mergedTakhtiThirteenId) {
    return null;
  }
  if (takhtiNumber == 1) {
    final item = _letters[lessonItemId];
    return item == null
        ? null
        : 'assets/audio_lossless/takhti_1/${item.id}.flac';
  }
  final cell = catalogCell(takhtiNumber, lessonItemId);
  if (cell == null) return null;
  final file = cell.audioKey.substring(cell.audioKey.lastIndexOf('/') + 1);
  return 'assets/audio_lossless/takhti_$takhtiNumber/${cell.pageId}/$file.flac';
}

// The bundled pages are static. Index only the lessons actually visited.
final _cellsByTakhti = <int, Map<String, TakhtiCell>>{};

TakhtiCell? catalogCell(int takhtiNumber, String lessonItemId) {
  if (takhtiNumber < 1 || takhtiNumber > maxCatalogTakhti) return null;
  if (takhtiNumber == 1) {
    final item = _letters[lessonItemId];
    return item == null ? null : _letterCell(item);
  }
  final cells = _cellsByTakhti.putIfAbsent(
    takhtiNumber,
    () => {
      for (final page in catalogTakhtiPages(takhtiNumber))
        for (final row in page.rows)
          for (final cell in row.cells) cell.id: cell,
    },
  );
  return cells[lessonItemId];
}
