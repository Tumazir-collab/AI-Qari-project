import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ExploreCatalog {
  ExploreCatalog(
    this.surahs,
    this.juz,
    this.chapters,
    this.daily,
    this.urdu,
    this.editions,
  );
  final List<Map<String, dynamic>> surahs, juz, chapters;
  final List<int> daily;
  final Map<String, dynamic> urdu;
  final Map<String, dynamic> editions;
  static Future<ExploreCatalog>? _cached;
  static Future<ExploreCatalog> load() =>
      _cached ??= _load().catchError((Object error) {
        _cached = null;
        throw error;
      });
  static Future<ExploreCatalog> _load() async {
    // Only the parsed catalog needs caching.
    final sources = await Future.wait([
      rootBundle.loadString('assets/explore/quran.json', cache: false),
      rootBundle.loadString('assets/explore/devotions.json', cache: false),
      rootBundle.loadString('assets/explore/urdu_meanings.json', cache: false),
    ]);
    return compute(_parse, sources, debugLabel: 'explore-catalog');
  }

  static ExploreCatalog _parse(List<String> sources) {
    final q = jsonDecode(sources[0]) as Map;
    final d = jsonDecode(sources[1]) as Map;
    final u = jsonDecode(sources[2]) as Map<String, dynamic>;
    List<Map<String, dynamic>> rows(dynamic v) =>
        (v as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
    final surahs = rows(q['surahs']);
    if (surahs.length != 114 ||
        surahs.fold<int>(0, (n, s) => n + (s['ayahs'] as List).length) !=
            6236) {
      throw const FormatException('The Quran content bundle is incomplete.');
    }
    return ExploreCatalog(
      surahs,
      rows(q['juz']),
      rows(d['chapters']),
      List<int>.from(d['daily'] as List),
      u,
      Map<String, dynamic>.from(q['translation_editions'] as Map),
    );
  }

  Map<String, dynamic> chapter(int id) =>
      chapters.firstWhere((c) => c['id'] == id);
  List<Map<String, dynamic>> items(int chapterId) =>
      (chapter(chapterId)['items'] as List).cast<Map<String, dynamic>>();
  String meaning(Map<String, dynamic> item, String language) => language == 'ur'
      ? (urdu['${item['id']}'] as String? ??
            'اس دعا کا مستند اردو ترجمہ ابھی دستیاب نہیں ہے۔')
      : item['en'] as String;
  static final _marks = RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED]');
  static final _alef = RegExp('[أإآٱ]');

  static String searchable(String value) => value
      .toLowerCase()
      .replaceAll(_marks, '')
      .replaceAll(_alef, 'ا')
      .replaceAll('ى', 'ي');
}
