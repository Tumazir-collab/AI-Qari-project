import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/takhti_9/takhti_9_content.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/features/lessons/services/lesson_service.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const b = QaidaColorGroup.black;
  const d = QaidaColorGroup.darkRed;
  const r = QaidaColorGroup.red;
  const p = QaidaColorGroup.purple;
  const g = QaidaColorGroup.green;

  const expectedArabic = <String>[
    'اٰمَنَ',
    'اٰوٰى',
    'اٰنِيَةٍ',
    'اٖلٰفِ',
    'اَيْنَ',
    'بِهٖ',
    'جَآءَ',
    'جِایْٓءَ',
    'جُوْعٍ',
    'خَوْفٍ',
    'خَيْرٌ',
    'دٰوٗدُ',
    'ذٰلِكَ',
    'رَضُوْا',
    'شَآءَ',
    'مٰلِكِ',
    'شَىْءٍ',
    'طَغٰى',
    'طَغَوْا',
    'طَيْرًا',
    'عَادٍ',
    'عَلٰى',
    'عَيْنٌ',
    'فِيْهِ',
    'قَالَ',
    'قَوْلٌ',
    'كَانَ',
    'كَيْدًا',
    'كَيْفَ',
    'لَوْحٍ',
    'لَيْسَ',
    'مَالًا',
    'نَارًا',
    'مَآءٍ',
    'وَيْلٌ',
    'يَوْمٍ',
    'يَرَهٗ',
    'حَاسِدٍ',
    'حَافِظٌ',
    'دَافِقٍ',
    'شَاهِدٍ',
    'عَابِدٌ',
    'عَآئِلًا',
    'غَاسِقٍ',
    'نَاصِرٍ',
    'وَالِدٍ',
    'اَعُوْذُ',
    'اَكِيْدُ',
    'يَخَافُ',
    'يَدٰهُ',
    'يُقَالُ',
    'تُرٰبًا',
    'حِسَابًا',
    'سُبَاتًا',
    'سِرَاجًا',
    'سَلٰمٌ',
    'شِدَادًا',
    'شَرَابًا',
    'صَوَابًا',
    'طَعَامٍ',
    'عَذَابٌ',
    'عَطَآءً',
    'غُثَآءً',
    'كِتٰبًا',
    'كِرَامًا',
    'لِبَاسًا',
    'لِسَانًا',
    'مَاٰبًا',
    'مَتَاعًا',
    'مُطَاعٍ',
    'مَعَاشًا',
    'مَفَازًا',
    'مِهٰدًا',
    'نَبَاتًا',
    'وِفَاقًا',
    'ثُبُوْرًا',
    'رَسُوْلٍ',
    'شُهُوْدٌ',
    'قُعُوْدٌ',
    'وُجُوْهٌ',
    'اَثِيْمٍ',
    'اَلِيْمٍ',
    'بَصِيْرًا',
    'خَبِيْرًا',
    'رَحِيْقٍ',
    'شَهِيْدٌ',
    'عَظِيْمٍـ',
    'قَرِيْبًا',
    'كَرِيْمٍـ',
    'مَجِيْدٌ',
    'مُحِيْطٌ',
    'نَعِيْمٍ',
    'يَتِيْمًا',
    'يَسِيْرًا',
    'رُوَيْدًا',
    'قُرَيْشٍ',
    'عِيْشَةٍ',
    'مَوْءُدَةٌ',
    'مَوْضُوْعَةٌ',
    'مَوَازِيْنُهُ',
    'يَوْمَئِذٍ',
  ];

  const expectedTransliterations = <String>[
    'Aamana',
    'Aawaa',
    'Aaniyatin',
    'Ilaafi',
    'Ayna',
    'Bihee',
    "Ja'a",
    'جِایْٓءَ',
    "Joo'in",
    'Khawfin',
    'Khayrun',
    'Daawoodu',
    'Zalika',
    'Radoo',
    "Sha'a",
    'Maaliki',
    "Shay'in",
    'Taghaa',
    'Taghaw',
    'Tayran',
    "'Aadin",
    "'Alaa",
    "'Aynun",
    'Feehi',
    'Qaala',
    'Qawlun',
    'Kaana',
    'Kaydan',
    'Kayfa',
    'Lawhin',
    'Laysa',
    'Maalan',
    'Naaran',
    "Maa'in",
    'Waylun',
    'Yawmin',
    'Yarahuu',
    'Haasidin',
    'Haafizun',
    'دَافِقٍ',
    'شَاهِدٍ',
    'عَابِدٌ',
    'عَآئِلًا',
    'غَاسِقٍ',
    'نَاصِرٍ',
    'وَالِدٍ',
    'اَعُوْذُ',
    'اَكِيْدُ',
    'يَخَافُ',
    'يَدٰهُ',
    'يُقَالُ',
    'تُرٰبًا',
    'حِسَابًا',
    'سُبَاتًا',
    'سِرَاجًا',
    'سَلٰمٌ',
    'شِدَادًا',
    'شَرَابًا',
    'صَوَابًا',
    'طَعَامٍ',
    'عَذَابٌ',
    'عَطَآءً',
    'غُثَآءً',
    'كِتٰبًا',
    'كِرَامًا',
    'لِبَاسًا',
    'لِسَانًا',
    'مَاٰبًا',
    'مَتَاعًا',
    'مُطَاعٍ',
    'مَعَاشًا',
    'مَفَازًا',
    'مِهٰدًا',
    'نَبَاتًا',
    'وِفَاقًا',
    'ثُبُوْرًا',
    'رَسُوْلٍ',
    'شُهُوْدٌ',
    'قُعُوْدٌ',
    'وُجُوْهٌ',
    'اَثِيْمٍ',
    'اَلِيْمٍ',
    'بَصِيْرًا',
    'خَبِيْرًا',
    'رَحِيْقٍ',
    'شَهِيْدٌ',
    'عَظِيْمٍـ',
    'قَرِيْبًا',
    'كَرِيْمٍـ',
    'مَجِيْدٌ',
    'مُحِيْطٌ',
    'نَعِيْمٍ',
    'يَتِيْمًا',
    'يَسِيْرًا',
    'رُوَيْدًا',
    'قُرَيْشٍ',
    'عِيْشَةٍ',
    'مَوْءُدَةٌ',
    'مَوْضُوْعَةٌ',
    'مَوَازِيْنُهُ',
    'يَوْمَئِذٍ',
  ];

  const expectedLetterColors = <List<QaidaColorGroup>>[
    [b, p, b],
    [p, b, d],
    [p, r, b, p],
    [b, d, p],
    [d, p, b],
    [d, b],
    [d, b, d],
    [b, p, d, p],
    [d, p, b],
    [g, d, b],
    [g, b, d],
    [b, d, p],
    [d, p, b],
    [g, g, p, b],
    [p, b, d],
    [b, p, d],
    [b, p, d],
    [g, g, b],
    [g, g, d, b],
    [g, b, g, b],
    [d, b, p],
    [d, b, p],
    [d, b, p],
    [b, d, b],
    [g, b, b],
    [g, d, b],
    [d, p, b],
    [d, p, d, b],
    [b, p, b],
    [p, b, d],
    [b, p, b],
    [b, p, d, b],
    [b, d, g, b],
    [b, d, b],
    [d, p, b],
    [p, b, d],
    [p, g, b],
    [d, b, p, b],
    [d, b, p, g],
    [p, b, d, g],
    [b, p, d, b],
    [d, b, p, b],
    [d, b, p, d, b],
    [g, b, g, b],
    [d, b, g, b],
    [p, b, d, b],
    [d, b, d, b],
    [b, d, p, b],
    [p, g, b, b],
    [d, p, b],
    [d, g, b, b],
    [b, g, p, d],
    [p, b, d, b, d],
    [b, d, p, b, d],
    [b, g, b, d, b],
    [b, d, p],
    [b, p, d, b, p],
    [d, g, b, d, b],
    [g, p, b, d, b],
    [g, b, d, p],
    [b, d, p, b],
    [g, b, p, d],
    [d, b, g, p],
    [d, p, b, d],
    [b, p, d, b, b],
    [p, b, d, p, b],
    [p, b, d, b, b],
    [b, d, p, b],
    [b, p, d, g, b],
    [b, g, d, p],
    [b, g, d, p, b],
    [p, b, d, d, b],
    [b, p, d, b],
    [p, b, d, p, b],
    [d, b, b, g, b],
    [p, b, p, g, g],
    [g, g, p, p],
    [d, b, p, d],
    [g, b, d, b],
    [p, b, d, b],
    [d, b, p, d],
    [d, d, p, b],
    [b, b, g, g, g],
    [g, p, g, g, g],
    [g, b, d, g],
    [b, d, p, b],
    [p, g, d, b, b],
    [g, d, p, d, b],
    [d, d, p, b, b],
    [p, d, p, d],
    [b, d, p, g],
    [b, b, p, b],
    [p, b, p, d, b],
    [p, b, p, g, g],
    [g, g, p, d, b],
    [g, d, p, b],
    [b, p, b, b],
    [p, b, d, d, p],
    [d, b, g, p, d, d],
    [d, b, d, d, p, b, b],
    [p, b, d, d, b],
  ];

  test('contains the authoritative 101-word Takhti 9 sequence', () {
    expect(takhtiNineItems, hasLength(101));
    expect(
      takhtiNineItems.map((item) => item.displayArabic).toList(),
      expectedArabic,
    );
    expect(
      takhtiNineItems.map((item) => item.transliteration).toList(),
      expectedTransliterations,
    );
    expect(
      takhtiNineItems.map((item) => item.order),
      List.generate(101, (index) => index + 1),
    );
    expect(
      takhtiNineItems.every((item) => item.explanation.isNotEmpty),
      isTrue,
    );
  });

  test('written descriptions determine every corrected Unicode mark', () {
    expect(takhtiNineItems[3].displayArabic.runes.toList(), [
      0x0627,
      0x0656,
      0x0644,
      0x0670,
      0x0641,
      0x0650,
    ]);
    expect(takhtiNineItems[5].displayArabic, 'بِهٖ');
    expect(takhtiNineItems[5].displayArabic.runes.last, 0x0656);
    expect(takhtiNineItems[7].displayArabic, 'جِایْٓءَ');
    expect(takhtiNineItems[7].displayArabic.runes.toList(), [
      0x062C,
      0x0650,
      0x0627,
      0x06CC,
      0x0652,
      0x0653,
      0x0621,
      0x064E,
    ]);
    expect(takhtiNineItems[7].colorGroups.sublist(3, 6), [d, d, d]);
    expect(takhtiNineItems[7].colorGroups.last, p);
    expect(takhtiNineItems[8].displayArabic, 'جُوْعٍ');
    expect(takhtiNineItems[11].displayArabic, 'دٰوٗدُ');
    expect(takhtiNineItems[11].displayArabic.runes, contains(0x0670));
    expect(takhtiNineItems[13].displayArabic, 'رَضُوْا');
    expect(takhtiNineItems[15].displayArabic, 'مٰلِكِ');
    expect(takhtiNineItems[33].displayArabic, 'مَآءٍ');
    expect(takhtiNineItems[49].displayArabic, 'يَدٰهُ');
    expect(takhtiNineItems[51].displayArabic, 'تُرٰبًا');
    expect(takhtiNineItems[63].displayArabic, 'كِتٰبًا');
    expect(takhtiNineItems[63].displayArabic.runes, contains(0x0670));
    expect(takhtiNineItems[67].displayArabic, 'مَاٰبًا');
    expect(takhtiNineItems[67].displayArabic.runes, contains(0x0670));
    expect(takhtiNineItems[67].displayArabic.runes, isNot(contains(0x0653)));
    expect(takhtiNineItems[86].displayArabic, 'عَظِيْمٍـ');
    expect(takhtiNineItems[86].displayArabic.runes.last, 0x0640);
    expect(takhtiNineItems[88].displayArabic, 'كَرِيْمٍـ');
    expect(takhtiNineItems[88].displayArabic.runes.last, 0x0640);
    expect(takhtiNineItems[23].displayArabic, 'فِيْهِ');
    expect(takhtiNineItems[46].displayArabic, 'اَعُوْذُ');
    expect(takhtiNineItems[47].displayArabic, 'اَكِيْدُ');
    expect(takhtiNineItems[97].displayArabic, 'مَوْءُدَةٌ');
    expect(takhtiNineItems[97].displayArabic.runes, isNot(contains(0x06E5)));
    expect(takhtiNineItems[98].displayArabic, 'مَوْضُوْعَةٌ');
    expect(takhtiNineItems[99].displayArabic, 'مَوَازِيْنُهُ');
    expect(takhtiNineItems[100].displayArabic, 'يَوْمَئِذٍ');

    for (final index in [
      8,
      13,
      23,
      46,
      47,
      ...List.generate(26, (offset) => 75 + offset),
    ]) {
      expect(
        takhtiNineItems[index].displayArabic.runes,
        contains(0x0652),
        reason: takhtiNineItems[index].displayArabic,
      );
    }
  });

  test('reviewed Takhti 9 positions match the requested Arabic', () {
    const expected = <int, String>{
      4: 'اٖلٰفِ',
      8: 'جِایْٓءَ',
      12: 'دٰوٗدُ',
      14: 'رَضُوْا',
      16: 'مٰلِكِ',
      34: 'مَآءٍ',
      50: 'يَدٰهُ',
      52: 'تُرٰبًا',
      64: 'كِتٰبًا',
      68: 'مَاٰبًا',
      87: 'عَظِيْمٍـ',
      89: 'كَرِيْمٍـ',
      98: 'مَوْءُدَةٌ',
      101: 'يَوْمَئِذٍ',
    };
    for (final entry in expected.entries) {
      expect(takhtiNineItems[entry.key - 1].displayArabic, entry.value);
    }

    final migration = File(
      'supabase/migrations/20260919090000_limit_curriculum_to_takhti_10.sql',
    ).readAsStringSync();
    for (final word in [4, 8, 12, 14, 16, 34, 50, 52, 64, 68, 87, 89, 98]) {
      final id = 't9_item_${word.toString().padLeft(3, '0')}-0';
      final spoken = expected[word]!.replaceAll('\u0640', '');
      expect(migration, contains("('$id', '${expected[word]}', '$spoken')"));
    }
  });

  test('picture colours are preserved without deriving Arabic from it', () {
    expect(expectedLetterColors, hasLength(takhtiNineItems.length));
    final usedGroups = <QaidaColorGroup>{};

    for (
      var itemIndex = 0;
      itemIndex < takhtiNineItems.length;
      itemIndex += 1
    ) {
      final item = takhtiNineItems[itemIndex];
      final runes = item.displayArabic.runes.toList();
      expect(item.colorGroups, hasLength(runes.length), reason: item.id);

      final baseLetterColors = <QaidaColorGroup>[];
      for (var runeIndex = 0; runeIndex < runes.length; runeIndex += 1) {
        if (_isTanween(runes[runeIndex])) {
          expect(item.colorGroups[runeIndex], r, reason: item.id);
        }
        if (!_isArabicMark(runes[runeIndex])) {
          baseLetterColors.add(item.colorGroups[runeIndex]);
        }
      }
      expect(
        baseLetterColors,
        expectedLetterColors[itemIndex],
        reason: item.displayArabic,
      );
      usedGroups.addAll(item.colorGroups);
    }

    expect(usedGroups, {b, d, r, p, g});
  });

  test('reflows source sections into five pages of three-word RTL rows', () {
    expect(takhtiNinePages, hasLength(5));
    expect(takhtiNinePages.map((page) => page.cells.length), [
      15,
      24,
      20,
      24,
      18,
    ]);
    expect(takhtiNinePages.map((page) => page.rows.length), [5, 8, 7, 8, 6]);

    for (
      var pageIndex = 0;
      pageIndex < takhtiNinePages.length;
      pageIndex += 1
    ) {
      final page = takhtiNinePages[pageIndex];
      for (var rowIndex = 0; rowIndex < page.rows.length; rowIndex += 1) {
        final row = page.rows[rowIndex];
        final isFinalRow = pageIndex == 2 && rowIndex == page.rows.length - 1;
        if (isFinalRow) {
          expect(row.cells, hasLength(2));
          expect(row.cells.map((cell) => cell.rtlColumn), [1, 2]);
          continue;
        }
        expect(row.cells, hasLength(3));
        expect(row.cells.map((cell) => cell.rtlColumn), [1, 2, 3]);
      }
    }

    expect(
      takhtiNinePages
          .expand((page) => page.cells)
          .map((cell) => cell.mainArabicDisplay)
          .toList(),
      expectedArabic,
    );
  });

  test('source row metadata retains each supplied picture sequence', () {
    final sectionRows = <int, Map<int, int>>{};
    for (final item in takhtiNineItems) {
      final rows = sectionRows.putIfAbsent(
        item.originalReferenceSection,
        () => <int, int>{},
      );
      rows.update(
        item.originalReferenceRow,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    expect(sectionRows[1]!.values, [5, 5, 5]);
    expect(sectionRows[2]!.values, [5, 5, 5, 5, 4]);
    expect(sectionRows[3]!.values, [4, 4, 4, 4, 4]);
    expect(sectionRows[4]!.values, [4, 4, 4]);
    expect(sectionRows[5]!.values, [4, 4, 4, 4, 4, 4, 3]);
    expect(sectionRows[6]!.values, [3]);
  });

  test(
    'lesson and practice flows keep the exact words and explanations',
    () async {
      final service = LessonService(
        client: SupabaseClient('http://localhost', 'test-anon-key'),
      );
      final lessonItems = await service.fetchLessonItems(9);

      expect(lessonItems, hasLength(101));
      expect(lessonItems.map((item) => item.takhtiNumber).toSet(), {9});
      expect(lessonItems.map((item) => item.itemType).toSet(), {
        QaidaLessonItemType.words,
      });
      expect(
        lessonItems.map((item) => item.arabicText).toList(),
        expectedArabic,
      );
      expect(
        lessonItems.map((item) => item.instruction).toList(),
        takhtiNineItems.map((item) => item.explanation).toList(),
      );

      final practiceItems = QaidaPracticeItem.fromTakhtiLessonItems(
        items: lessonItems,
        currentIndex: 0,
      );
      expect(
        practiceItems.map((item) => item.arabicText).toList(),
        expectedArabic,
      );
      for (var index = 0; index < practiceItems.length; index++) {
        final previous = expectedTransliterations[index];
        final label = practiceItems[index].displayLabel;
        if (!RegExp(r'[\u0600-\u06FF]').hasMatch(previous)) {
          expect(label, previous, reason: 'Word ${index + 1}');
        } else {
          expect(
            label,
            isNot(matches(RegExp(r'[\u0600-\u06FF]'))),
            reason: 'Word ${index + 1}',
          );
        }
      }
    },
  );

  test('no stale Takhti 9 removal migration remains', () {
    expect(
      File(
        'supabase/migrations/20260805000000_remove_takhti_9_content.sql',
      ).existsSync(),
      isFalse,
    );
  });
}

bool _isTanween(int rune) => rune == 0x064B || rune == 0x064C || rune == 0x064D;

bool _isArabicMark(int rune) {
  return (rune >= 0x0610 && rune <= 0x061A) ||
      (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06ED);
}
