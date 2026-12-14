import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_2/takhti_2_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_3/takhti_3_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_6/takhti_6_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_7/takhti_7_content.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const expectedGroups = <String>[
    '\u0628\u0670\u0656\u0657',
    '\u06cc\u0670\u0656\u0657',
    '\u0631\u0670\u0656\u0657',
    '\u0645\u0670\u0656\u0657',
    '\u0644\u0670\u0656\u0657',
    '\u0648\u0670\u0656\u0657',
    '\u0646\u0670\u0656\u0657',
    '\u0621\u0670\u0656\u0657',
    '\u0647\u0670\u0656\u0657',
    '\u0639\u0670\u0656\u0657',
    '\u062d\u0670\u0656\u0657',
    '\u063a\u0670\u0656\u0657',
    '\u062e\u0670\u0656\u0657',
    '\u062a\u0670\u0656\u0657',
    '\u062b\u0670\u0656\u0657',
    '\u062c\u0670\u0656\u0657',
    '\u062f\u0670\u0656\u0657',
    '\u0630\u0670\u0656\u0657',
    '\u0632\u0670\u0656\u0657',
    '\u0633\u0670\u0656\u0657',
    '\u0634\u0670\u0656\u0657',
    '\u0635\u0670\u0656\u0657',
    '\u0636\u0670\u0656\u0657',
    '\u0637\u0670\u0656\u0657',
    '\u0638\u0670\u0656\u0657',
    '\u0641\u0670\u0656\u0657',
    '\u0642\u0670\u0656\u0657',
    '\u0643\u0670\u0656\u0657',
    '\u0627\u0670\u0656\u0657',
    '\u0647\u0670\u0656\u0657\u0640',
    '\u0648\u0670\u0656\u0657',
    '\u0647\u0670\u0656\u0657',
    '\u0621\u0670\u0656\u0657',
  ];

  const b = QaidaColorGroup.black;
  const d = QaidaColorGroup.darkRed;
  const p = QaidaColorGroup.purple;
  const g = QaidaColorGroup.green;
  const expectedGroupColors = <List<QaidaColorGroup>>[
    [p, p, d, b],
    [b, b, d, d],
    [g, g, d, b],
    [b, b, d, d],
    [d, d, d, b],
    [b, b, p, d],
    [b, b, d, d],
    [d, d, d, b],
    [b, b, d, d],
    [d, d, d, b],
    [b, b, d, p],
    [g, g, p, b],
    [g, g, p, b],
    [b, b, d, d],
    [p, p, d, b],
    [b, b, b, d],
    [d, d, d, b],
    [b, b, d, d],
    [p, p, b, b],
    [b, b, d, d],
    [p, p, b, b],
    [g, g, p, b],
    [g, g, p, b],
    [g, g, p, b],
    [g, g, p, b],
    [b, b, d, d],
    [g, g, p, b],
    [b, b, d, d],
    [p, p, d, b],
    [d, d, d, b, d],
    [p, p, d, b],
    [d, d, d, b],
    [b, b, d, d],
  ];

  final expectedDisplayArabic = [
    for (final group in expectedGroups)
      for (final mark in ['\u0670', '\u0656', '\u0657'])
        '${group[0]}$mark${group.endsWith('\u0640') ? '\u0640' : ''}',
  ];
  final expectedColors = [
    for (final group in expectedGroupColors)
      for (var vowel = 0; vowel < 3; vowel++)
        [group.first, group[vowel + 1], if (group.length == 5) group.last],
  ];

  test('Takhti 7 exists as two explicit ordered pages', () {
    expect(takhtiSevenPages, hasLength(2));
    expect(takhtiSevenPages.map((page) => page.id), [
      'takhti7_page_1',
      'takhti7_page_2',
    ]);
    expect(takhtiSevenPages.map((page) => page.pageNumber), [1, 2]);
    expect(takhtiSevenPageOne.rows, hasLength(18));
    expect(takhtiSevenPageTwo.rows, hasLength(15));
    expect(takhtiSevenPageOne.cells, hasLength(54));
    expect(takhtiSevenPageTwo.cells, hasLength(45));
    expect(
      (takhtiSevenPageOne.cells.length - takhtiSevenPageTwo.cells.length).abs(),
      9,
    );
    expect(takhtiSevenPages.expand((page) => page.cells), hasLength(99));
  });

  test(
    'balanced page boundary preserves the uninterrupted reference order',
    () {
      expect(takhtiSevenPageOne.cells.last.mainArabicDisplay, '\u0630\u0657');
      expect(takhtiSevenPageTwo.cells.first.mainArabicDisplay, '\u0632\u0670');
      expect(
        takhtiSevenPages
            .expand((page) => page.cells)
            .map((cell) => cell.mainArabicDisplay)
            .toList(),
        expectedDisplayArabic,
      );
    },
  );

  test('every Takhti 7 app row contains exactly three RTL items', () {
    for (final page in takhtiSevenPages) {
      for (final row in page.rows) {
        expect(row.cells, hasLength(3));
        expect(row.cells.map((cell) => cell.rtlColumn), [1, 2, 3]);
        expect(row.cells.map((cell) => cell.row).toSet(), {row.rowNumber});
      }
    }
  });

  test('Takhti 7 display content exactly equals the manual transcription', () {
    final actual = [
      for (final page in takhtiSevenPages)
        for (final cell in page.cells) cell.mainArabicDisplay,
    ];
    expect(actual, expectedDisplayArabic);
    expect(actual.every((value) => value.isNotEmpty), isTrue);
  });

  test(
    'special marks remain exact and ordinary Harakat never replace them',
    () {
      for (final cell in takhtiSevenPages.expand((page) => page.cells)) {
        final runes = cell.mainArabicDisplay.runes.toList();
        final withoutTatweel = runes.where((rune) => rune != 0x0640).toList();
        expect(withoutTatweel, hasLength(2));
        expect(
          withoutTatweel.last,
          [0x0670, 0x0656, 0x0657][cell.rtlColumn - 1],
        );
        expect(runes, isNot(contains(0x064e))); // ordinary zabar
        expect(runes, isNot(contains(0x0650))); // ordinary zair
        expect(runes, isNot(contains(0x064f))); // ordinary pesh
      }
    },
  );

  test('instructional color mapping is explicit for every visible rune', () {
    final cells = takhtiSevenPages.expand((page) => page.cells).toList();
    expect(cells, hasLength(expectedColors.length));
    for (var index = 0; index < cells.length; index += 1) {
      final cell = cells[index];
      expect(
        cell.semanticColorData.map((area) => area.colorGroup).toList(),
        expectedColors[index],
        reason: cell.id,
      );
      expect(
        cell.semanticColorData,
        hasLength(cell.mainArabicDisplay.runes.length),
        reason: '${cell.id} must color each printed rune explicitly',
      );
    }
  });

  test('words 30 and 32 retain the requested Heh forms', () {
    final words = [for (final page in takhtiSevenPages) ...page.cells];
    expect(words.sublist(87, 90).map((cell) => cell.mainArabicDisplay), [
      'هٰـ',
      'هٖـ',
      'هٗـ',
    ]);
    expect(words.sublist(93, 96).map((cell) => cell.mainArabicDisplay), [
      'هٰ',
      'هٖ',
      'هٗ',
    ]);
    expect(words[93].mainArabicDisplay.runes, isNot(contains(0x0644)));
  });

  test(
    'real LessonService runtime path returns the exact Takhti 7 list',
    () async {
      final service = LessonService(
        client: SupabaseClient('http://localhost', 'test-anon-key'),
      );
      final items = await service.fetchLessonItems(7);
      expect(items, hasLength(99));
      expect(items.map((item) => item.takhtiNumber).toSet(), {7});
      expect(
        items.map((item) => item.itemOrder),
        List.generate(99, (i) => i + 1),
      );
      expect(
        items.map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );

      final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
        items: items,
        currentIndex: 0,
      );
      expect(
        practiceItems.map((item) => item.arabicText).toList(),
        expectedDisplayArabic,
      );
    },
  );

  test('Takhti 7 screen branch uses the written-card display field', () {
    final source = File(
      'lib/features/lessons/screens/lesson_content_screen.dart',
    ).readAsStringSync();
    expect(source, contains('state.takhti.takhtiNumber == 7'));
    expect(source, contains('class _TakhtiSevenScreen'));
    expect(source, contains('class TakhtiSevenItemGrid'));
    expect(source, contains('ConnectedQaidaArabic'));
    expect(source, contains('cell.mainArabicDisplay'));
    expect(source, isNot(contains('TakhtiImageOverlay')));
  });

  test('Takhtis 1, 2, 3, and 6 retain their pre-existing data snapshots', () {
    expect(takhtiOneItems, hasLength(30));
    expect(takhtiOneItems.first.arabic, '\u0627');
    expect(takhtiOneItems.last.arabic, '\u06d2');
    expect(takhtiTwoPages.map((page) => page.cells.length), [35, 50, 42]);
    expect(takhtiThreePages.single.cells, hasLength(15));
    expect(takhtiSixPages.map((page) => page.cells.length), [30, 24]);
  });
}
