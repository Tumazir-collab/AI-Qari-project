import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_qari_project/features/lessons/data/practice_catalog.dart';

void main() {
  test('export corrected references without changing IDs or printed Arabic', () {
    final output = Platform.environment['REFERENCE_FIX_SQL'];
    expect(
      output,
      isNotNull,
      reason: 'Set REFERENCE_FIX_SQL to the new migration path.',
    );
    String q(String s) => "'${s.replaceAll("'", "''")}'";
    final rows = [
      for (var n = 1; n <= 3; n++)
        for (final item in catalogPracticeItems(n))
          '(${q(item.id)}, ${q(item.arabicText)}, ${q(item.spokenReference)})',
    ];
    File(output!).writeAsStringSync(
      '''-- Correct letter-name reading for Takhtis 1-3. Printed text and IDs stay unchanged.
-- Historical recordings/results keep their original reference snapshots.
create temporary table qaida_reference_fix(id text primary key,display_text text not null,reference_text text not null);
insert into pg_temp.qaida_reference_fix(id,display_text,reference_text) values
${rows.join(',\n')};
do \$\$ begin
  if exists(select 1 from pg_temp.qaida_reference_fix f left join public.qaida_practice_items c on c.id=f.id
    where c.id is null or c.display_text is distinct from f.display_text or c.takhti_number not between 1 and 3) then
    raise exception 'Reading-reference fix does not match this catalog; inspect before applying.';
  end if;
end \$\$;
update public.qaida_practice_items c set reference_text=f.reference_text from pg_temp.qaida_reference_fix f
where c.id=f.id and c.reference_text is distinct from f.reference_text;
update public.qaida_takhtis set description='Huroof Muqatta''at: read each letter separately by its name.' where takhti_number=3;
drop table pg_temp.qaida_reference_fix;
notify pgrst,'reload schema';
''',
    );
    // ignore: avoid_print
    print('Exported ${rows.length} canonical reference checks.');
  });
}
