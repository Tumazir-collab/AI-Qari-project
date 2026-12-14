/// Takhti 2 covers letter forms. Takhti 3 names the Muqatta'at separately.
abstract final class QaidaReadingReference {
  static bool namesLetters(int takhti) => takhti == 2 || takhti == 3;

  static String? letterLabel(String text, int takhti) =>
      _sequence(text, takhti)?.map((letter) => letter.$1).join(' ');

  static String spoken(String text, int takhti, {bool forAudio = false}) {
    if (namesLetters(takhti)) {
      final letters = _sequence(text, takhti);
      if (letters != null) {
        // Commas separate spoken letter names in TTS.
        return letters.map((letter) => letter.$2).join(forAudio ? '، ' : ' ');
      }
    }
    final displayWithoutTatweel = text.trim().replaceAll('\u0640', '');
    if (takhti == 11) {
      // The printed spellings differ from the versioned spoken references.
      final reference = _takhtiElevenReferences[displayWithoutTatweel];
      if (reference != null) return reference;
    }
    final bare = _aliases[displayWithoutTatweel] ?? displayWithoutTatweel;
    return _letters[bare]?.$2 ?? displayWithoutTatweel;
  }

  static const _takhtiElevenReferences = {
    'اِقْرَأ': 'اِقْرَأْ',
    'وَاِذَاالۡمَؤُدَةُ': 'وَاِذَا الۡمَوۡءُوۡدَةُ',
    'مِنۡ اَهۡلِ الۡكِتَابِ': 'مِنْ أَهْلِ الْكِتَابِ',
  };

  static List<(String, String)>? _sequence(String text, int takhti) {
    final bare = text.replaceAll(
      RegExp(
        r'[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED\u200C\u200D\s]',
      ),
      '',
    );
    if (bare.isEmpty) return null;
    final result = <(String, String)>[];
    for (final rune in bare.runes) {
      final original = String.fromCharCode(rune);
      final key = _aliases[original] ?? original;
      final letter = _letters[key];
      if (letter == null) return null;
      result.add((
        letter.$1,
        takhti == 3 ? _muqattaatShortNames[key] ?? letter.$2 : letter.$2,
      ));
    }
    return result;
  }

  static const _aliases = <String, String>{
    'ی': 'ي',
    'ى': 'ي',
    'ے': 'ي',
    'ک': 'ك',
    'ہ': 'ه',
    'أ': 'ء',
    'ؤ': 'ء',
    'ئ': 'ء',
    'إ': 'ء',
    'ة': 'ت',
  };
  static const _muqattaatShortNames = <String, String>{
    'ح': 'حَا',
    'ه': 'هَا',
    'ط': 'طَا',
    'ي': 'يَا',
    'ر': 'رَا',
  };
  static const _letters = <String, (String, String)>{
    'ء': ('Hamza', 'هَمْزَة'),
    'ا': ('Alif', 'أَلِف'),
    'ب': ('Baa', 'بَاء'),
    'ت': ('Taa', 'تَاء'),
    'ث': ('Thaa', 'ثَاء'),
    'ج': ('Jeem', 'جِيم'),
    'ح': ('Haa', 'حَاء'),
    'خ': ('Khaa', 'خَاء'),
    'د': ('Daal', 'دَال'),
    'ذ': ('Dhaal', 'ذَال'),
    'ر': ('Raa', 'رَاء'),
    'ز': ('Zay', 'زَاي'),
    'س': ('Seen', 'سِين'),
    'ش': ('Sheen', 'شِين'),
    'ص': ('Saad', 'صَاد'),
    'ض': ('Daad', 'ضَاد'),
    'ط': ('Taa', 'طَاء'),
    'ظ': ('Zaa', 'ظَاء'),
    'ع': ('Ayn', 'عَيْن'),
    'غ': ('Ghayn', 'غَيْن'),
    'ف': ('Faa', 'فَاء'),
    'ق': ('Qaaf', 'قَاف'),
    'ك': ('Kaaf', 'كَاف'),
    'ل': ('Laam', 'لَام'),
    'م': ('Meem', 'مِيم'),
    'ن': ('Noon', 'نُون'),
    'ه': ('Haa', 'هَاء'),
    'و': ('Waaw', 'وَاو'),
    'ي': ('Yaa', 'يَاء'),
  };
}
