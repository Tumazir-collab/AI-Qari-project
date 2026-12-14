import 'dart:convert';
import 'dart:io';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';
import 'package:ai_qari_project/features/lessons/models/qari_guide.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Tumazir and legacy saved guides use the supplied recording catalog',
    () {
      expect(QariGuide.values.map((guide) => guide.name), ['Qaria Tumazir']);
      for (final savedId in [
        null,
        'qari_guide_green',
        'qari_guide_gold',
        'qari_guide_blue',
      ]) {
        final guide = QariGuide.byId(savedId);
        expect(guide, QariGuide.tumazir);
        for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++) {
          for (final item in catalogPracticeItems(takhti)) {
            expect(
              guide.referenceAudioAsset(takhti, item.lessonId),
              catalogReferenceAudioAsset(takhti, item.lessonId),
            );
          }
        }
      }
    },
  );
  test(
    'every recorded catalog item is bundled, with no orphan FLAC files or bundled WAV originals',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final bundled = manifest
          .listAssets()
          .where((path) => path.endsWith('.flac'))
          .toSet();
      final expected = <String>{};
      for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++) {
        for (final item in catalogPracticeItems(takhti)) {
          final asset = catalogReferenceAudioAsset(takhti, item.lessonId);
          if (asset != null) expected.add(asset);
        }
      }
      expect(expected, hasLength(1097));
      expect(bundled, expected);
      expect(
        manifest.listAssets().where((path) => path.endsWith('.wav')),
        isEmpty,
      );
      final onDisk = Directory('assets/audio_lossless')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.flac'))
          .map((file) => file.path.replaceAll('\\', '/'))
          .toSet();
      expect(onDisk, expected);
    },
  );
  test(
    'Takhti 6, 7, 9 and 10 recordings cover every separate practice item',
    () async {
      final clips =
          (jsonDecode(
                    File(
                      'docs/evidence/takhti6-7-9-10-audio-map.json',
                    ).readAsStringSync(),
                  )
                  as Map)['clips']
              as List;
      final byId = {for (final clip in clips) clip['item_id']: clip};
      expect(clips, hasLength(302));
      for (final takhti in [6, 7, 9, 10]) {
        final items = catalogPracticeItems(takhti);
        expect(items, hasLength({6: 54, 7: 99, 9: 101, 10: 48}[takhti]!));
        for (final item in items) {
          final clip = byId[item.lessonId] as Map;
          final asset = catalogReferenceAudioAsset(takhti, item.lessonId)!;
          expect(clip['arabic'], item.arabicText);
          expect(_losslessPath(clip['asset'] as String), asset);
          expect(
            (clip['end'] as num) - (clip['start'] as num),
            greaterThan(.25),
          );
          final bytes = File(asset).readAsBytesSync();
          final bundled = await rootBundle.load(asset);
          expect(
            bundled.buffer.asUint8List(
              bundled.offsetInBytes,
              bundled.lengthInBytes,
            ),
            bytes,
          );
        }
      }
      final seventh = clips.where((clip) => clip['takhti'] == 7).toList();
      expect(seventh.take(3).map((clip) => clip['arabic']), ['بٰ', 'بٖ', 'بٗ']);
      expect(
        seventh.take(3).map((clip) => clip['asset']).toSet(),
        hasLength(3),
      );
      expect(seventh[44]['source'], 't7 part1.m4a.mp4');
      expect(seventh[44]['arabic'], 'ثٗ');
      expect(seventh[45]['source'], 'T7 Part 2.m4a.mp4');
      expect(seventh[45]['arabic'], 'جٰ');
      final ninth = clips.where((clip) => clip['takhti'] == 9).toList();
      expect(ninth[51]['source'], 'T9 p1.m4a.mp4');
      expect(ninth[51]['arabic'], 'تُرٰبًا');
      expect(ninth[52]['source'], 'T9 P2.m4a.mp4');
      expect(ninth[52]['arabic'], 'حِسَابًا');
    },
  );
  test(
    'Takhti 2-5 recordings match canonical items and are bundled as lossless FLAC',
    () async {
      final manifest =
          jsonDecode(
                File(
                  'docs/evidence/takhti2-5-audio-map.json',
                ).readAsStringSync(),
              )
              as Map;
      final clips = manifest['clips'] as List;
      final byId = {for (final clip in clips) (clip as Map)['item_id']: clip};
      expect(clips, hasLength(310));
      expect(byId, hasLength(310));
      final paths = <String>{};
      for (final entry in {2: 127, 3: 15, 4: 84, 5: 84}.entries) {
        final items = catalogPracticeItems(entry.key);
        expect(items, hasLength(entry.value));
        for (final item in items) {
          final clip = byId[item.lessonId] as Map;
          final path = catalogReferenceAudioAsset(entry.key, item.lessonId)!;
          expect(clip['arabic'], item.arabicText);
          expect(_losslessPath(clip['asset'] as String), path);
          expect(paths.add(path), isTrue);
          final bytes = File(path).readAsBytesSync();
          expect(String.fromCharCodes(bytes.take(4)), 'fLaC');
          final bundled = await rootBundle.load(path);
          expect(
            bundled.buffer.asUint8List(
              bundled.offsetInBytes,
              bundled.lengthInBytes,
            ),
            bytes,
          );
        }
      }
      expect(catalogReferenceAudioAsset(2, 'unknown'), isNull);
    },
  );

  test(
    'recording parts cross page boundaries without shifting Takhti 4 or 5',
    () {
      final clips =
          (jsonDecode(
                    File(
                      'docs/evidence/takhti2-5-audio-map.json',
                    ).readAsStringSync(),
                  )
                  as Map)['clips']
              as List;
      final fourth = clips.where((clip) => clip['takhti'] == 4).toList();
      expect(fourth[56]['source'], 'T4 P1.m4a.mp4');
      expect(fourth[56]['arabic'], 'صُ');
      expect(fourth[57]['source'], 'T4 P2.m4a.mp4');
      expect(fourth[57]['arabic'], 'سَ');
      final fifth = clips.where((clip) => clip['takhti'] == 5).toList();
      expect(fifth[44]['source'], 'T 5 P1.m4a.mp4');
      expect(fifth[44]['arabic'], 'نٌ');
      expect(fifth[45]['source'], 'T5 P2.m4a.mp4');
      expect(fifth[45]['arabic'], 'لًا');
      final third = clips.where((clip) => clip['takhti'] == 3).toList();
      expect(third[11]['end'], 118.0);
      expect(third[12]['start'], 118.0);
    },
  );

  test(
    'the supplied archive covers the new and replaced audio by item ID',
    () async {
      final evidence =
          jsonDecode(
                File(
                  'docs/evidence/takhti-archive-audio-map.json',
                ).readAsStringSync(),
              )
              as Map;
      final clips = evidence['clips'] as List;
      final byId = {for (final clip in clips) clip['item_id']: clip};
      expect(clips, hasLength(587));
      expect(byId, hasLength(clips.length));
      final missing = <String>[];
      for (final takhti in [5, 8, 10, 11, 12, 13, 14, 15, 16]) {
        for (final item in catalogPracticeItems(takhti)) {
          final asset = catalogReferenceAudioAsset(takhti, item.lessonId);
          if (asset == null) {
            missing.add(item.lessonId);
            continue;
          }
          final clip = byId[item.lessonId] as Map;
          expect(clip['arabic'], item.arabicText);
          expect(clip['flac'], asset);
          expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
        }
      }
      expect(missing, evidence['missing_item_ids']);
    },
  );
}

String _losslessPath(String source) => source
    .replaceFirst('assets/audio/', 'assets/audio_lossless/')
    .replaceFirst(RegExp(r'\.wav$'), '.flac');
