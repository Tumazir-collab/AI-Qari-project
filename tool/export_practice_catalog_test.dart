import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:ai_qari_project/features/lessons/models/qaida_curriculum.dart';

// Set CATALOG_SQL to the output SQL path.
void main() {
  test('export the unchanged Dart practice catalog', () {
    final output = Platform.environment['CATALOG_SQL'];
    expect(output, isNotNull, reason: 'Set CATALOG_SQL to the output path.');
    String quote(String value) => "'${value.replaceAll("'", "''")}'";
    final rows = [
      for (var t = 1; t <= maxCatalogTakhti; t++)
        for (final item in catalogPracticeItems(t))
          '(${quote(item.id)}, ${quote(item.lessonId)}, $t, '
              '${item.orderIndex}, ${quote(item.arabicText)}, ${quote(item.spokenReference)})',
    ];
    File(output!).writeAsStringSync(
      '-- Generated from the existing Dart catalog. Do not edit words here.\n'
      'insert into public.qaida_practice_items '
      '(id, lesson_item_id, takhti_number, item_order, display_text, reference_text) values\n'
      '${rows.join(',\n')}\non conflict (id) do nothing;\n',
    );
  });
}
