import 'dart:ui';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../../../shared/theme/qaida_huruf_colors.dart';
import '../models/qaida_lesson_item.dart';
import '../models/takhti_page.dart';

const mergedTakhtiThirteenId = 'takhti_13/item_025';

final extendedTakhtiPages = {
  for (final entry in _source.entries)
    entry.key: _buildPages(entry.key, entry.value.trim().split('\n')),
};

List<QaidaLessonItem> extendedTakhtiLessonItems(int number) => [
  for (final (index, cell)
      in extendedTakhtiPages[number]!.expand((page) => page.cells).indexed)
    QaidaLessonItem(
      id: cell.id,
      takhtiNumber: number,
      itemOrder: index + 1,
      itemType: number == 12
          ? QaidaLessonItemType.letters
          : QaidaLessonItemType.words,
      arabicText: cell.mainArabicDisplay,
      instruction: 'Read the complete exercise as printed.',
      isActive: true,
      readAsUnit: true,
    ),
];

List<TakhtiPage> _buildPages(int number, List<String> items) {
  const pageSize = 24;
  const columns = 3;
  return [
    for (var offset = 0; offset < items.length; offset += pageSize)
      _buildPage(number, offset ~/ pageSize + 1, [
        for (final (index, text) in items.skip(offset).take(pageSize).indexed)
          // A blank slot preserves later exercise IDs and page positions.
          if (text.isNotEmpty) (offset + index + 1, text),
      ], columns),
  ];
}

TakhtiPage _buildPage(
  int number,
  int page,
  List<(int, String)> items,
  int columns,
) {
  final pageId = 'takhti${number}_page_$page';
  final rows = (items.length / columns).ceil();
  return TakhtiPage(
    id: pageId,
    pageNumber: page,
    rows: [
      for (var row = 0; row < rows; row++)
        TakhtiRow(
          rowNumber: row + 1,
          cells: List.generate(items.skip(row * columns).take(columns).length, (
            col,
          ) {
            final (numberedItem, text) = items[row * columns + col];
            final audioKey = 'item_${numberedItem.toString().padLeft(3, '0')}';
            return TakhtiCell(
              id: 'takhti_$number/$audioKey',
              pageId: pageId,
              row: row + 1,
              rtlColumn: col + 1,
              normalizedRect: Rect.fromLTWH(
                (columns - col - 1) / columns,
                row / rows,
                1 / columns,
                1 / rows,
              ),
              audioKey: audioKey,
              mainArabicDisplay: text,
              semanticColorData: _exerciseColors(text),
            );
          }),
        ),
    ],
  );
}

List<TakhtiColorArea> _exerciseColors(String arabic) {
  const palette = [
    QaidaColorGroup.darkRed,
    QaidaColorGroup.blue,
    QaidaColorGroup.purple,
    QaidaColorGroup.green,
  ];
  final colors = <TakhtiColorArea>[];
  var letterIndex = 0;
  var letterColor = palette.first;
  for (final cluster in arabic.characters) {
    if (cluster.trim().isNotEmpty && !cluster.startsWith('\u0640')) {
      letterColor = palette[letterIndex % palette.length];
      letterIndex++;
    }
    for (final rune in cluster.runes) {
      colors.add(
        TakhtiColorArea(
          colorGroup: rune >= 0x064B && rune <= 0x064D
              ? QaidaColorGroup.red
              : letterColor,
        ),
      );
    }
  }
  return colors;
}

const _source = <int, String>{
  11: '''
اَنۡتَ
اِهۡدِ
بَعۡدُ
بَطۡشَ
سَعۡىَ
كُنۡتُ
لَسۡتَ
اَمۡرٍ
بَرۡدًا
جَمۡعًا
حَبْلٌ
خُسْرٍ
خَلْقًا
سَبْحًا
سَبْقًا
شَاۡنٌ
صُبْحًا
ضَبْحًا
عَبْدًا
عَدْنٍ
عَشْرٍ
عَصْفٍ
غَرْقًا
غُلۡبًا
فَصْلٌ
قَدْحًا
قَضْبًا
كَـاۡسًا
كَدْحًا
لَغْوًا
مِسْكٌ
نَخْلًا
نَشْطًا
نَفْسٍ
نَقۡعًا
يُسْرًا
اَبْقٰى
تَرْضٰى
تَنْسٰى
يَخْشٰى
يَسْعٰى
يَتْلُوْا
يَدْعُوْا
تَجْرِىْ
يَهْدِىْ
يُغۡنِىۡ
اَلْقَتْ
اَمْهِلْ
اِقْرَأ
فَارْغَبْ
فَانْصَبْ
وَانْحَرْ
اَخْرَجَ
اَرْسَلَ
اَغْطَشَ
اَفْلَحَ
اَكْرَمَ
اَلْهَمَ
اَنْشَرَ
اَنْقَضَ
دَمْدَمَ
عَسْعَسَ
اَعْبُدُ
نَعْبُدُ
يَخْرُجُ
يَحْسَبُ
يَشْرَبُ
يَشْهَدُ
تَرْهَقُ
تَعْرِفُ
اُقْسِمـُ
يُبْدِئُ
يُنْفَخُ
يَنْقَلِبُ
يُوَسْوِسُ
ثَقُلَتْ
حُشِرَتْ
سُطِحَتْ
كُشِطَتْ
نُشِرَتْ
نُصِبَتْ
اَثَرْنَ
وَسَطْنَ
فَرَغْتَ
تَاْتُوْنَ
يُسۡقَوۡنَ
يَفْعَلُوْنَ
يَعۡمَلُوۡنَ
يَعۡلَمُوۡنَ
يَضۡحَكُوۡنَ
يَكۡسِبُوۡنَ
يَدۡخُلُوۡنَ
يَنۡظُرُوۡنَ
تَعۡبُدُوۡنَ
اَنْعَمْتَ
اَنۡذَرۡنَا
اَنۡزَلۡنَا
خَلَقْنَا
رَفَعْنَا
وَضَعْنَا
نُطْفَةٍ
عِبْرَةٌ
زَجْرَةٌ
تَذْكِرَةٌ
مُسْفِرَةٌ
مُؤْصَدَةٌ
مَسْغَبَةٍ
مَقْرَبَةٍ
مَتْرَبَةٍ
تَضْلِيْلٍ
تَقْوِيْمـٍ
تَكۡذِيۡبٍ
تَسۡنِيۡمـٍ
مِسۡكِيۡنًـا
مَمْنُوْنٍ
مَحْفُوْظٍ
مَخْتُوْمٍ
مَسۡرُوۡرًا
مَشْهُوْدٍ
اَبْوَابًا
مَصْفُوْفَةٍ
اَزْوَاجًا
اَشْتَاتًا
اِطْعٰمـٌ
اَعْنَابًا
اَفْوَاجًا
اَلْفَافًا
قُرْاٰنٌ
اَلْحَمْدُ
وَالْفَجْرِ
وَالْفَتْحُ
وَالْعَصْرِ
مِنَ الْمُعْصِرٰتِ
مَعَ الْعُسْرِ
مَا الْقَارِعَةُ
وَاِذَاالۡمَؤُدَةُ
يَنْظُرُ الْمَرْءُ
كَالْفَرَاشِ الْمَبْثُوثِ
كَالْعِهْنِ الْمَنْفُوشِ
لَيْلَةُ الْقَدْرِ
اَخْرَجَتِ اَلْاَرْضُ
مِنۡ اَهۡلِ الۡكِتَابِ
عِنْدَ ذِى الۡعَرۡشِ
يَمۡنَعُوۡنَ الۡمَاعُوۡنَ
وَهُوَ الْغَفُورُ الْوَدُودُ ذُو الْعَرْشِ الْمَجِيدُ
لَقَدْ خَلَقۡنَا الۡاِنۡسَانَ فِىۡ اَحۡسَنِ تَقۡوِيۡمٍ
اَعۡطَيۡنٰكَ الۡكَوۡثَرَ
اٰلۡـٰٔنَ
''',
  12: '''
اَبَّ
اَبِّ
اَبُّ
اِبَّ
اِبِّ
اِبُّ
اُبَّ
اُبِّ
اُبُّ
اَبًّا
اَبٍّ
اَبٌّ
اِبًّا
اِبٍّ
اِبٌّ
اُبًّا
اُبٍّ
اُبٌّ
اَتَّ
اَتِّ
اَتُّ
اِتَّ
اِتِّ
اِتُّ
اُتَّ
اُتِّ
اُتُّ
اَتًّا
اَتٍّ
اَتٌّ
اِتًّا
اِتٍّ
اِتٌّ
اُتًّا
اُتٍّ
اُتٌّ
اَثَّ
اَثِّ
اَثُّ
اِثَّ
اِثِّ
اِثُّ
اُثَّ
اُثِّ
اُثُّ
اَثًّا
اَثٍّ
اَثٌّ
اِثًّا
اِثٍّ
اِثٌّ
اُثًّا
اُثٍّ
اُثٌّ
اَجَّ
اَجِّ
اَجُّ
اِجَّ
اِجِّ
اِجُّ
اُجَّ
اُجِّ
اُجُّ
اَجًّا
اَجٍّ
اَجٌّ
اِجًّا
اِجٍّ
اِجٌّ
''',
  13: '''
بُرِّزَ
حُصِّلَ
صَدَّقَ
عَدَّدَ
قَدَّرَ
كَذَّبَ
نَعَّمـَ
يَظُنُّ
يَحُضُّ
جَنَّةٍ
ذَرَّةٍ
قُوَّةٍ
كَرَّةٌ
سُعِّرَتْ
قَدَّمَتْ
كَذَّبَتْ
زُوِّجَتْ
سُجِّرَتْ
فُجِّرَتْ
سُيِّرَتۡ
عُطِّلَتۡ
كُوِّرَتۡ
تَطَّلِعُ
تُحَدِّثُ
نُيَسِّرُهُمـُ الۡبَيِّنَةُ

قَيِّمَةٌ
عَشِيَّةً
مُذَكِّرٌ
اَيَّانَ
اِيَّاكَ
لِلّٰهِ
تَجَلّٰى
تَصَدّٰى
تَذَكّٰى
تَوَلّٰى
تَوَّابًا
ثَجَّاجًا
غَسَّاقًا
فَعَّالٌ
كِذَّابًا
وَهَّاجًا
مُمَدَّدَةٍ
مُكَرَّمَةٍ
مُطَهَّرَةٍ
وَالسَّمَآءِ
وَالتَّرَآئِبِ
وَالنّٰشِطٰتِ
وَالنّٰزِعٰتِ
وَالسّٰبِحٰتِ
فَالسَّابِقٰتِ
فَالْمُدَبِّرٰتِ
تُبۡلَى السَّرَآئِرُ
فَمَهِّلِ الۡكٰفِرِيۡنَ
بِالۡخُنَّسِ الۡجَوَارِ الۡكُنَّسِ
اِهۡدِنَا الصِّرَاطَ الۡمُسۡتَقِيۡمَ
''',
  14: '''
مَرُّوۡا
رَبِّىۡ
مُدَّتۡ
حُقَّتۡ
خَفَّتۡ
تَبَّتۡ
تَخَلَّتۡ
قَدَّمۡتُ
وَالصُّبْحِ
وَالشَّمْسِ
وَالشَّفْعِ
بِالصَّبْرِ
وَالصَّيْفِ
وَالَّيۡلِ
وَالتِّيۡنِ
وَالزَّيۡتُونِ
سِجِّيۡلٍ
سِجِّيۡنٌ
مُنۡفَكِّيۡنَ
فَاِنَّ الۡجَنَّةَ
لِحُبِّ الۡخَيۡرِ
اِذَا السَّمَآءُ انۡشَقَّتۡ
مَا الطَّارِقُ النَّجۡمـُ الثَّاقِبُ
مِنۡ شَرِّ الۡوَسۡوَاسِ الۡخَنَّاسِ
''',
  15: '''
يَذَّكّٰى
يَذَّكَّرُ
اَلۡمُدَّثِّرُ
اَلۡمُزَّمِّلُ
عِلِّيِّيۡنَ
عِلِّيُّوۡنَ
اِنَّ الَّذِيۡنَ
اِلَّا الَّذِيۡنَ
مِنۡ شَرِّ النَّفّٰثٰتِ
فَعَّالٌ لِّمَا يُرِيۡدُ
''',
  16: '''
ضَآلًّا
دَآبَّةٍ
حَآجَّكَ
حَآجُّوۡكَ
لَضَآلُّوۡنَ
وَلَا الضَّآلِّيۡنَ
اَتُحَآجُّوۡٓنِّىۡ
وَلَا تَحٰضُّوۡنَ
وَالصّٰفّٰتِ
جَآءَتِ الصَّآخَّةُ
فَاِذَا جَآءَتِ الطَّآمَّةُ الۡكُبۡرٰى
''',
};
