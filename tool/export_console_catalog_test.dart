import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';

void main() {
  test('export exact bundled targets and available teacher assets', () {
    final output = Platform.environment['QARI_CONSOLE_CATALOG'];
    expect(
      output,
      isNotNull,
      reason: 'Set QARI_CONSOLE_CATALOG to a local output file.',
    );
    final items = <Map<String, dynamic>>[];
    for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++) {
      for (final item in catalogPracticeItems(takhti)) {
        final bundled = catalogReferenceAudioAsset(takhti, item.lessonId);
        final path = bundled
            ?.replaceFirst('assets/audio_lossless/', 'assets/audio/')
            .replaceFirst(RegExp(r'\.flac$'), '.wav');
        final bytes = path == null ? null : File(path).readAsBytesSync();
        items.add({
          'id': item.id,
          'reference_text': item.spokenReference,
          'audio_path': path,
          'sha256': bytes == null ? null : sha256.convert(bytes).toString(),
        });
      }
    }
    File(output!).writeAsStringSync(jsonEncode(items));
  });
}
