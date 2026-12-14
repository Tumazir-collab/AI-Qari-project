import 'dart:convert';
import 'dart:io';

import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

// Diff against the deployed seed and letter-name migration.
void main() {
  test('export edition corrections with stable catalog identities', () {
    final seed = File(
      'supabase/migrations/20260905075154_seed_practice_catalog.sql',
    ).readAsStringSync();
    final names = File(
      'supabase/migrations/20260905194844_correct_qaida_reading_references.sql',
    ).readAsStringSync();
    final baseline = <String, List<String>>{};
    for (final m in RegExp(
      r"\('((?:''|[^'])*)', '((?:''|[^'])*)', (\d+), (\d+), '((?:''|[^'])*)', '((?:''|[^'])*)'\)",
    ).allMatches(seed)) {
      baseline[m[1]!] = [
        m[5]!.replaceAll("''", "'"),
        m[6]!.replaceAll("''", "'"),
      ];
    }
    for (final m in RegExp(
      r"\('((?:''|[^'])*)', '((?:''|[^'])*)', '((?:''|[^'])*)'\)",
    ).allMatches(names)) {
      baseline[m[1]!] = [
        m[2]!.replaceAll("''", "'"),
        m[3]!.replaceAll("''", "'"),
      ];
    }
    final changes = <Map<String, Object>>[];
    for (final n in catalogItemCounts.keys) {
      for (final item in catalogPracticeItems(n)) {
        final old = baseline[item.id];
        expect(old, isNotNull, reason: item.id);
        if (old![0] != item.arabicText || old[1] != item.spokenReference) {
          changes.add({
            'id': item.id,
            'takhti': n,
            'old_display': old[0],
            'old_reference': old[1],
            'display': item.arabicText,
            'reference': item.spokenReference,
          });
        }
      }
    }
    // ignore: avoid_print
    print('QAIDA_CORRECTIONS=${jsonEncode(changes)}');
  });
}
