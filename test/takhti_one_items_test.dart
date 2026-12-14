import 'dart:io';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/data/takhti_one_items.dart';
import 'package:ai_qari_project/features/lessons/models/focused_practice_launch.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_lesson_item.dart';
import 'package:ai_qari_project/shared/theme/qaida_huruf_colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every Takhti One word maps to a distinct playable lossless FLAC', () {
    final paths = <String>{};
    for (final item in catalogPracticeItems(1)) {
      final path = catalogReferenceAudioAsset(1, item.lessonId)!;
      expect(paths.add(path), isTrue);
      final bytes = File(path).readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(4)), 'fLaC');
      expect(bytes.length, greaterThan(42));
    }
    expect(paths, hasLength(30));
    expect(paths, contains('assets/audio_lossless/takhti_1/bari_yaa.flac'));
    expect(catalogReferenceAudioAsset(1, 'unknown'), isNull);
    expect(
      File(
        catalogReferenceAudioAsset(6, catalogPracticeItems(6).first.lessonId)!,
      ).existsSync(),
      isTrue,
    );
  });

  test('Takhti 1 runtime dataset is exactly 30 isolated approved Huruf', () {
    const expectedItems = [
      {'id': 'alif', 'arabic': 'ا', 'label': 'alif', 'order': 1},
      {'id': 'baa', 'arabic': 'ب', 'label': 'baa', 'order': 2},
      {'id': 'taa', 'arabic': 'ت', 'label': 'taa', 'order': 3},
      {'id': 'thaa', 'arabic': 'ث', 'label': 'thaa', 'order': 4},
      {'id': 'jeem', 'arabic': 'ج', 'label': 'jeem', 'order': 5},
      {'id': 'haa', 'arabic': 'ح', 'label': 'haa', 'order': 6},
      {'id': 'khaa', 'arabic': 'خ', 'label': 'khaa', 'order': 7},
      {'id': 'daal', 'arabic': 'د', 'label': 'daal', 'order': 8},
      {'id': 'dhaal', 'arabic': 'ذ', 'label': 'dhaal', 'order': 9},
      {'id': 'raa', 'arabic': 'ر', 'label': 'raa', 'order': 10},
      {'id': 'zaa', 'arabic': 'ز', 'label': 'zaa', 'order': 11},
      {'id': 'seen', 'arabic': 'س', 'label': 'seen', 'order': 12},
      {'id': 'sheen', 'arabic': 'ش', 'label': 'sheen', 'order': 13},
      {'id': 'saad', 'arabic': 'ص', 'label': 'saad', 'order': 14},
      {'id': 'daad', 'arabic': 'ض', 'label': 'daad', 'order': 15},
      {'id': 'taa_emphatic', 'arabic': 'ط', 'label': 'taa', 'order': 16},
      {'id': 'zaa_emphatic', 'arabic': 'ظ', 'label': 'zaa', 'order': 17},
      {'id': 'ain', 'arabic': 'ع', 'label': 'ain', 'order': 18},
      {'id': 'ghain', 'arabic': 'غ', 'label': 'ghain', 'order': 19},
      {'id': 'faa', 'arabic': 'ف', 'label': 'faa', 'order': 20},
      {'id': 'qaaf', 'arabic': 'ق', 'label': 'qaaf', 'order': 21},
      {'id': 'kaaf', 'arabic': 'ك', 'label': 'kaaf', 'order': 22},
      {'id': 'laam', 'arabic': 'ل', 'label': 'laam', 'order': 23},
      {'id': 'meem', 'arabic': 'م', 'label': 'meem', 'order': 24},
      {'id': 'noon', 'arabic': 'ن', 'label': 'noon', 'order': 25},
      {'id': 'waaw', 'arabic': 'و', 'label': 'waaw', 'order': 26},
      {'id': 'haa_final', 'arabic': 'ه', 'label': 'haa', 'order': 27},
      {'id': 'hamza', 'arabic': 'ء', 'label': 'hamza', 'order': 28},
      {'id': 'yaa', 'arabic': 'ي', 'label': 'yaa', 'order': 29},
      {'id': 'bari_yaa', 'arabic': 'ے', 'label': 'bari yaa', 'order': 30},
    ];

    final actualItems = takhtiOneItems
        .map(
          (item) => {
            'id': item.id,
            'arabic': item.arabic,
            'label': item.name,
            'order': item.order,
          },
        )
        .toList();

    expect(actualItems, expectedItems);

    final arabicItems = takhtiOneItems.map((item) => item.arabic).toList();
    expect(takhtiOneItems, hasLength(30));
    expect(arabicItems.first, 'ا');
    expect(arabicItems[arabicItems.indexOf('م') + 1], 'ن');
    expect(arabicItems[arabicItems.indexOf('ن') + 1], 'و');
    expect(arabicItems[arabicItems.indexOf('و') + 1], 'ه');
    expect(arabicItems[arabicItems.indexOf('ه') + 1], 'ء');
    expect(arabicItems[arabicItems.indexOf('ء') + 1], 'ي');
    expect(arabicItems.last, 'ے');
    expect(takhtiOneItems.map((item) => item.id).toSet(), hasLength(30));
    expect(arabicItems.toSet(), hasLength(30));

    final lessonItems = takhtiOneLessonItems();
    expect(lessonItems, hasLength(30));
    expect(lessonItems.map((item) => item.itemType).toSet(), {
      QaidaLessonItemType.letters,
    });

    const harakat = {
      '\u064b',
      '\u064c',
      '\u064d',
      '\u064e',
      '\u064f',
      '\u0650',
      '\u0651',
      '\u0652',
    };
    for (final item in lessonItems) {
      expect(item.arabicText.runes, hasLength(1));
      expect(item.takhtiNumber, 1);
      expect(item.itemType, QaidaLessonItemType.letters);
      expect(
        item.arabicText.runes.any(
          (rune) => harakat.contains(String.fromCharCode(rune)),
        ),
        isFalse,
      );
    }
  });

  test('Takhti 1 Huruf use the Noorani Qaida semantic color groups', () {
    const expectedGroups = {
      'alif': QaidaColorGroup.red,
      'baa': QaidaColorGroup.black,
      'taa': QaidaColorGroup.purple,
      'thaa': QaidaColorGroup.darkRed,
      'jeem': QaidaColorGroup.black,
      'haa': QaidaColorGroup.purple,
      'khaa': QaidaColorGroup.green,
      'daal': QaidaColorGroup.black,
      'dhaal': QaidaColorGroup.darkRed,
      'raa': QaidaColorGroup.green,
      'zaa': QaidaColorGroup.black,
      'seen': QaidaColorGroup.red,
      'sheen': QaidaColorGroup.black,
      'saad': QaidaColorGroup.green,
      'daad': QaidaColorGroup.green,
      'taa_emphatic': QaidaColorGroup.green,
      'zaa_emphatic': QaidaColorGroup.green,
      'ain': QaidaColorGroup.purple,
      'ghain': QaidaColorGroup.green,
      'faa': QaidaColorGroup.black,
      'qaaf': QaidaColorGroup.green,
      'kaaf': QaidaColorGroup.black,
      'laam': QaidaColorGroup.purple,
      'meem': QaidaColorGroup.black,
      'noon': QaidaColorGroup.darkRed,
      'waaw': QaidaColorGroup.black,
      'haa_final': QaidaColorGroup.purple,
      'hamza': QaidaColorGroup.black,
      'yaa': QaidaColorGroup.darkRed,
      'bari_yaa': QaidaColorGroup.darkRed,
    };

    expect(takhtiOneItems, hasLength(30));
    expect(
      takhtiOneItems.map((item) => item.hurufColorGroup).toSet(),
      containsAll(expectedGroups.values.toSet()),
    );

    for (final item in takhtiOneItems) {
      expect(item.hurufColorGroup, expectedGroups[item.id]);
    }

    final lessonGroups = {
      for (final item in takhtiOneLessonItems()) item.id: item.hurufColorGroup,
    };
    expect(lessonGroups['takhti-1-alif'], QaidaColorGroup.red);
    expect(lessonGroups['takhti-1-baa'], QaidaColorGroup.black);
    expect(lessonGroups['takhti-1-taa'], QaidaColorGroup.purple);
    expect(lessonGroups['takhti-1-khaa'], QaidaColorGroup.green);
    expect(lessonGroups['takhti-1-noon'], QaidaColorGroup.darkRed);
    expect(lessonGroups['takhti-1-hamza'], QaidaColorGroup.black);
  });

  test('Huruf color groups survive locked and completed practice states', () {
    final lessonItems = takhtiOneLessonItems();
    final lockedItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 0,
    );
    final completedItems = QaidaPracticeItem.fromTakhtiLessonItems(
      items: lessonItems,
      currentIndex: 30,
    );

    final lockedNoon = lockedItems.singleWhere(
      (item) => item.lessonId == 'takhti-1-noon',
    );
    final completedNoon = completedItems.singleWhere(
      (item) => item.lessonId == 'takhti-1-noon',
    );

    expect(lockedNoon.status, QaidaPracticeItemStatus.locked);
    expect(completedNoon.status, QaidaPracticeItemStatus.completed);
    expect(lockedNoon.hurufColorGroup, QaidaColorGroup.darkRed);
    expect(completedNoon.hurufColorGroup, QaidaColorGroup.darkRed);
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(lockedNoon.hurufColorGroup),
      QaidaHurufColors.qaidaDarkRed,
    );
  });

  test('Huruf color resolver returns stable display colors', () {
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.red),
      QaidaHurufColors.qaidaRed,
    );
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.black),
      QaidaHurufColors.qaidaBlack,
    );
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.purple),
      QaidaHurufColors.qaidaPurple,
    );
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.green),
      QaidaHurufColors.qaidaGreen,
    );
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.darkRed),
      QaidaHurufColors.qaidaDarkRed,
    );
    expect(
      QaidaHurufColorResolver.hurufColorForGroup(QaidaColorGroup.blue),
      QaidaHurufColors.qaidaBlue,
    );
  });
}
