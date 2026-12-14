import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';

void main() {
  test('export canonical audio cell order and model references', () {
    final output = Platform.environment['QARI_AUDIO_CATALOG'];
    expect(
      output,
      isNotNull,
      reason: 'Set QARI_AUDIO_CATALOG to an output JSON path.',
    );
    File(output!).writeAsStringSync(
      jsonEncode([
        for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++)
          for (final page in catalogTakhtiPages(takhti))
            {
              'takhti': takhti,
              'page': page.id,
              'cells': [
                for (final cell in page.cells)
                  {
                    'id': cell.id,
                    'audioKey': cell.audioKey,
                    'arabic': cell.mainArabicDisplay,
                  },
              ],
            },
      ]),
    );
    final referencesOutput = Platform.environment['QARI_MODEL_REFERENCES'];
    if (referencesOutput != null) {
      File(referencesOutput).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          for (var takhti = 1; takhti <= maxCatalogTakhti; takhti++)
            for (final item in catalogPracticeItems(takhti)) item.id: {'takhti': takhti, 'text': item.spokenReference},
        })}\n',
      );
    }
  });
}
