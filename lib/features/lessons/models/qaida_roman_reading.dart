abstract final class QaidaRomanReading {
  static const _consonants = <String, String>{
    'ء': "'",
    'أ': "'",
    'إ': "'",
    'ؤ': "'",
    'ئ': "'",
    'ب': 'b',
    'ت': 't',
    'ث': 'th',
    'ج': 'j',
    'ح': 'ḥ',
    'خ': 'kh',
    'د': 'd',
    'ذ': 'dh',
    'ر': 'r',
    'ز': 'z',
    'س': 's',
    'ش': 'sh',
    'ص': 'ṣ',
    'ض': 'ḍ',
    'ط': 'ṭ',
    'ظ': 'ẓ',
    'ع': '‘',
    'غ': 'gh',
    'ف': 'f',
    'ق': 'q',
    'ك': 'k',
    'ل': 'l',
    'م': 'm',
    'ن': 'n',
    'ه': 'h',
    'و': 'w',
    'ي': 'y',
    'ى': 'y',
    'ة': 'h',
  };
  static const _short = <String, String>{'َ': 'a', 'ِ': 'i', 'ُ': 'u'};
  static const _tanween = <String, String>{'ً': 'an', 'ٍ': 'in', 'ٌ': 'un'};
  static const _long = <String, String>{'ٰ': 'aa', 'ٖ': 'ee', 'ٗ': 'oo'};
  static const _aliases = <String, String>{
    'ی': 'ي',
    'ے': 'ي',
    'ک': 'ك',
    'ہ': 'ه',
  };
  static const _marks = 'ًٌٍَُِّْٰٖٓٗۡ';

  static String? forItem(String source, int takhti) {
    if (takhti < 4 || takhti > 10) return null;
    final units = _units(source);
    if (units == null || units.isEmpty) return null;
    if (takhti == 7) {
      if (units.length != 1) return null;
      final vowels = _long.entries.where(
        (entry) => units.first.marks.contains(entry.key),
      );
      if (vowels.length != 1) return null;
      final sound = units.first.base == 'ا'
          ? ''
          : _consonants[units.first.base];
      if (sound == null) return null;
      return '$sound${vowels.single.value}';
    }
    if (takhti == 4 || takhti == 5) {
      final first = units.first;
      final sound = first.base == 'ا'
          ? ''
          : first.base == 'ة' && takhti == 5
          ? 't'
          : _consonants[first.base];
      if (sound == null) return null;
      if (takhti == 4 && units.length == 1) {
        for (final mark in _short.keys) {
          if (first.marks.contains(mark)) return '$sound${_short[mark]}';
        }
      }
      if (takhti == 5 && units.length <= 2) {
        for (final mark in _tanween.keys) {
          if (first.marks.contains(mark)) return '$sound${_tanween[mark]}';
        }
      }
      return null;
    }
    return _word(units);
  }

  static String? _word(List<({String base, String marks})> units) {
    final result = StringBuffer();
    for (var index = 0; index < units.length; index++) {
      final unit = units[index];
      final base = unit.base;
      final marks = unit.marks;
      if (marks.contains('ٓ') && marks.contains('ْ')) return null;
      if (base == 'ا' ||
          base == 'آ' ||
          (index == 0 && (base == 'أ' || base == 'إ'))) {
        if (index != 0) return null;
        final next = index + 1 < units.length ? units[index + 1] : null;
        if (next != null &&
            ((marks.contains('ُ') && next.base == 'و') ||
                (marks.contains('ِ') && next.base == 'ي'))) {
          result.write(marks.contains('ُ') ? 'oo' : 'ee');
          index++;
          if (marks.contains('ُ') &&
              index + 1 < units.length &&
              units[index + 1].base == 'ا') {
            index++;
          }
          continue;
        }
        if (marks.contains('ٖ')) {
          result.write('ee');
        } else if (marks.contains('ٗ')) {
          result.write('oo');
        } else if (marks.contains('ٰ') || base == 'آ' || marks.contains('ٓ')) {
          result.write('aa');
        } else if (marks.contains('ِ')) {
          result.write('i');
        } else if (marks.contains('ُ')) {
          result.write('u');
        } else {
          result.write('a');
        }
        continue;
      }
      if (base == 'ى') {
        result.write('aa');
        continue;
      }
      final sound = _consonants[base];
      if (sound == null) return null;
      if (base == 'ة' && marks.contains(RegExp(r'[ًٌٍَُِ]'))) {
        result.write('t');
      } else {
        result.write(sound);
      }
      if (marks.contains('ّ')) result.write(sound);

      final tanween = _tanween.entries.where(
        (entry) => marks.contains(entry.key),
      );
      if (tanween.isNotEmpty) {
        result.write(tanween.first.value);
        if (index + 1 < units.length &&
            (units[index + 1].base == 'ا' ||
                units[index + 1].base == 'ي' ||
                units[index + 1].base == 'ى')) {
          index++;
        }
        continue;
      }
      final long = _long.entries.where((entry) => marks.contains(entry.key));
      if (long.isNotEmpty) {
        result.write(long.first.value);
        continue;
      }
      if (marks.contains('ٓ')) {
        result.write(
          base == 'ي'
              ? 'ee'
              : base == 'و'
              ? 'oo'
              : 'aa',
        );
        continue;
      }
      final vowel = _short.entries.where((entry) => marks.contains(entry.key));
      if (vowel.isEmpty) continue;
      final mark = vowel.first.key;
      final next = index + 1 < units.length ? units[index + 1] : null;
      final longLetter = mark == 'َ'
          ? 'ا'
          : mark == 'ِ'
          ? 'ي'
          : 'و';
      if (next != null &&
          (next.base == longLetter || (mark == 'َ' && next.base == 'آ')) &&
          !next.marks.contains(RegExp(r'[ًٌٍَُِ]'))) {
        result.write(
          mark == 'َ'
              ? 'aa'
              : mark == 'ِ'
              ? 'ee'
              : 'oo',
        );
        index++;
        if (mark == 'ُ' &&
            index + 1 < units.length &&
            units[index + 1].base == 'ا') {
          index++;
        }
      } else {
        result.write(vowel.first.value);
      }
    }
    return result.isEmpty ? null : result.toString();
  }

  static List<({String base, String marks})>? _units(String source) {
    final units = <({String base, String marks})>[];
    for (final rune in source.runes) {
      final character = String.fromCharCode(rune);
      if (character == 'ـ' || character.trim().isEmpty) continue;
      if (_marks.contains(character)) {
        if (units.isEmpty) return null;
        final last = units.removeLast();
        units.add((base: last.base, marks: '${last.marks}$character'));
      } else {
        units.add((base: _aliases[character] ?? character, marks: ''));
      }
    }
    return units;
  }
}
