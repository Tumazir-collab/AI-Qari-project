import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cleanup migration removes Takhti 11 and 12 content and duplicates', () {
    final migration = File(
      'supabase/migrations/'
      '20260814120000_remove_takhti_11_12_content_and_duplicate_plans.sql',
    ).readAsStringSync();

    expect(migration, contains('takhti_number between 11 and 12'));
    expect(migration, contains("status in ('scheduled', 'rescheduled')"));
    expect(migration, contains('partition by child_id, parent_id'));
    expect(migration, contains('ranked.row_number > 1'));
  });
}
