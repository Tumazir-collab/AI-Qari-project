import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_10/takhti_10_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const b = QaidaColorGroup.black;
  const d = QaidaColorGroup.darkRed;
  const p = QaidaColorGroup.purple;
  const g = QaidaColorGroup.green;
  const u = QaidaColorGroup.blue;

  const expectedArabic = <String>[
    'اَبۡ',
    'اِبۡ',
    'اُبۡ',
    'اَتۡ',
    'اِتۡ',
    'اُتۡ',
    'اَثۡ',
    'اِثۡ',
    'اُثۡ',
    'اَجۡ',
    'اِجۡ',
    'اُجۡ',
    'اَحۡ',
    'اِحۡ',
    'اُحۡ',
    'اَخۡ',
    'اِخۡ',
    'اُخۡ',
    'اَدۡ',
    'اِدۡ',
    'اُدۡ',
    'اَذۡ',
    'اِذۡ',
    'اُذۡ',
    'اَرۡ',
    'اِرۡ',
    'اُرۡ',
    'اَزۡ',
    'اِزۡ',
    'اُزۡ',
    'اَسۡ',
    'اِسۡ',
    'اُسۡ',
    'اَشۡ',
    'اِشۡ',
    'اُشۡ',
    'اَصۡ',
    'اِصۡ',
    'اُصۡ',
    'اَضۡ',
    'اِضۡ',
    'اُضۡ',
    'اَطۡ',
    'اِطۡ',
    'اُطۡ',
    'اَظۡ',
    'اِظۡ',
    'اُظۡ',
  ];

  const expectedRuneColors = <List<QaidaColorGroup>>[
    [d, d, u, u],
    [b, b, u, u],
    [d, d, u, u],
    [d, d, b, b],
    [p, p, d, d],
    [d, d, b, b],
    [d, d, p, p],
    [d, d, b, b],
    [p, p, d, d],
    [b, b, u, u],
    [d, d, u, u],
    [p, p, u, u],
    [d, d, p, p],
    [d, d, b, b],
    [p, p, d, d],
    [p, p, g, g],
    [d, d, g, g],
    [p, p, g, g],
    [p, p, u, u],
    [d, d, u, u],
    [d, d, u, u],
    [p, p, b, b],
    [b, b, d, d],
    [p, p, b, b],
    [d, d, g, g],
    [p, p, b, b],
    [d, d, g, g],
    [p, p, b, b],
    [b, b, p, p],
    [d, d, b, b],
    [p, p, d, d],
    [d, d, b, b],
    [b, b, d, d],
    [d, d, p, p],
    [d, d, b, b],
    [p, p, b, b],
    [d, d, g, g],
    [p, p, g, g],
    [d, d, g, g],
    [b, b, g, g],
    [d, d, g, g],
    [b, b, g, g],
    [p, p, g, u],
    [b, b, g, u],
    [d, d, g, u],
    [d, d, g, g],
    [b, b, g, g],
    [d, d, g, g],
  ];

  test('all 48 entries match the supplied Takhti 10 sequence exactly', () {
    expect(takhtiTenItems, hasLength(48));
    expect(
      takhtiTenItems.map((item) => item.displayArabic).toList(),
      expectedArabic,
    );
    expect(
      takhtiTenItems.map((item) => item.order),
      List.generate(48, (index) => index + 1),
    );
  });

  test('two reference sections reflow continuously into rows of three', () {
    expect(takhtiTenPages, hasLength(2));
    expect(takhtiTenPages.map((page) => page.id), [
      'takhti10_page_1',
      'takhti10_page_2',
    ]);
    expect(takhtiTenPages.map((page) => page.cells.length), [30, 18]);
    expect(takhtiTenPages.map((page) => page.rows.length), [10, 6]);

    for (final page in takhtiTenPages) {
      for (final row in page.rows) {
        expect(row.cells, hasLength(3));
        expect(row.cells.map((cell) => cell.rtlColumn), [1, 2, 3]);
      }
    }

    expect(
      takhtiTenPages
          .expand((page) => page.cells)
          .map((cell) => cell.mainArabicDisplay)
          .toList(),
      expectedArabic,
    );
    expect(
      takhtiTenPageOne.rows[1].cells
          .map((cell) => cell.mainArabicDisplay)
          .toList(),
      ['اَتۡ', 'اِتۡ', 'اُتۡ'],
      reason: 'The remaining two printed-row entries continue on the next row.',
    );
  });

  test('source row and RTL position metadata remains intact', () {
    final upperRows = <int, int>{};
    final lowerRows = <int, int>{};

    for (final item in takhtiTenItems) {
      final rows = item.originalReferenceSection == 1 ? upperRows : lowerRows;
      rows.update(
        item.originalReferenceRow,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    expect(upperRows.values, [5, 5, 5, 5, 5, 5]);
    expect(lowerRows.values, [5, 5, 5, 3]);
    for (final row in upperRows.keys) {
      expect(
        takhtiTenItems
            .where(
              (item) =>
                  item.originalReferenceSection == 1 &&
                  item.originalReferenceRow == row,
            )
            .map((item) => item.originalRtlPosition),
        [1, 2, 3, 4, 5],
      );
    }
    expect(
      takhtiTenItems
          .where(
            (item) =>
                item.originalReferenceSection == 2 &&
                item.originalReferenceRow == 4,
          )
          .map((item) => item.originalRtlPosition),
      [1, 2, 3],
    );
  });

  test('every vowel and Jazam uses the supplied Unicode mark', () {
    final runes = takhtiTenItems
        .expand((item) => item.displayArabic.runes)
        .toList();

    expect(runes.where((rune) => rune == 0x064E), hasLength(16));
    expect(runes.where((rune) => rune == 0x0650), hasLength(16));
    expect(runes.where((rune) => rune == 0x064F), hasLength(16));
    expect(runes.where((rune) => rune == 0x0652), isEmpty);
    expect(runes.where((rune) => rune == 0x06E1), hasLength(48));
  });

  test('every displayed rune matches the supplied reference colour', () {
    expect(expectedRuneColors, hasLength(takhtiTenItems.length));
    for (var itemIndex = 0; itemIndex < takhtiTenItems.length; itemIndex += 1) {
      final item = takhtiTenItems[itemIndex];
      final runes = item.displayArabic.runes.toList();
      expect(item.colorGroups, hasLength(runes.length), reason: item.id);
      expect(item.colorGroups, expectedRuneColors[itemIndex], reason: item.id);
    }
  });

  test('LessonService returns the dedicated Takhti 10 lesson items', () async {
    final service = LessonService(
      client: SupabaseClient('http://localhost', 'test-anon-key'),
    );
    final lessonItems = await service.fetchLessonItems(10);

    expect(lessonItems, hasLength(48));
    expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {10});
    expect(
      lessonItems.map((item) => item.itemOrder),
      List.generate(48, (index) => index + 1),
    );
    expect(lessonItems.map((item) => item.itemType).toSet(), {
      QaidaLessonItemType.letters,
    });
    expect(lessonItems.map((item) => item.arabicText).toList(), expectedArabic);

    final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );
    expect(practiceItems.take(3).map((item) => item.displayLabel), [
      'ab',
      'ib',
      'ub',
    ]);
    expect(
      practiceItems.every(
        (item) => !RegExp(r'[\u0600-\u06FF]').hasMatch(item.displayLabel),
      ),
      isTrue,
    );
  });

  test('Takhti 10 keeps its card renderer in the paged lesson screen', () {
    final screenSource = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    final serviceSource = File(
      'lib/features/lessons/services/lesson_service.dart',
    ).readAsStringSync();

    expect(screenSource, contains('if (takhtiNumber == 10)'));
    expect(screenSource, contains('class _PagedTakhtiScreen'));
    expect(screenSource, contains('class TakhtiTenItemGrid'));
    expect(screenSource, contains('pageCount: pages.length'));
    expect(serviceSource, contains('return catalogLessonItems(takhtiNumber);'));
  });
}
