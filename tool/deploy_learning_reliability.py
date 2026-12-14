"""Apply the learning reliability migration."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

PROJECT = 'gfqzpfcxjkvfubaauzvx'
VERSION = '20261013152830'
ROOT = Path(__file__).resolve().parents[1]
SQL = ROOT / f'supabase/migrations/{VERSION}_learning_reliability_and_guidance.sql'
WORK = ROOT / 'build/reliability-deployment'
WORK.mkdir(parents=True, exist_ok=True)


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8')
    result = subprocess.run([shutil.which('npx.cmd') or shutil.which('npx'), '--offline',
        'supabase', 'db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)],
        capture_output=True, text=True, encoding='utf-8', timeout=90)
    if result.returncode:
        raise RuntimeError(f'{name} failed: {result.stderr[-1200:]} {result.stdout[-1200:]}')
    payload = json.loads(result.stdout[result.stdout.index('{'):])
    return payload['rows']


names = "'finalize_recitation','learner_progress_summary','learner_dashboard_summary','takhti_assessment_metrics'"
backup = query(f"select p.oid::regprocedure::text as signature,pg_get_functiondef(p.oid) as definition "
    f"from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ({names})", 'backup')
(WORK / 'previous-functions.json').write_text(json.dumps(backup, indent=2), encoding='utf-8')
assert len(backup) == 4, 'Unexpected function inventory; do not apply.'
applied = query(f"select version from supabase_migrations.schema_migrations where version='{VERSION}'", 'history')
assert not applied, 'Migration already recorded; verify instead of repeating.'
sql = SQL.read_text(encoding='utf-8')
body = sql.replace('begin;', '', 1).rsplit('commit;', 1)[0]
counts = """jsonb_build_object(
 'attempts',(select count(*) from public.recitation_attempts),
 'results',(select count(*) from public.pronunciation_results),
 'sessions',(select count(*) from public.lesson_sessions),
 'progress',(select count(*) from public.qaida_item_progress),
 'completions',(select count(*) from public.takhti_completions),
 'rewards',(select count(*) from public.learner_reward_events))"""
transaction = f"""begin;
set local lock_timeout='8s';
create temporary table reliability_before as select {counts} as counts;
{body}
do $guard$ begin
 if (select counts from reliability_before) is distinct from {counts} then
   raise exception 'Learning record counts changed; rolling back';
 end if;
end $guard$;
insert into supabase_migrations.schema_migrations(version,name,statements)
 values('{VERSION}','learning_reliability_and_guidance',array[$migration${sql}$migration$]);
commit;
select '{VERSION}' as applied_version,{counts} as preserved_counts;
"""
report = {'project': PROJECT, 'migration_sha256': hashlib.sha256(sql.encode()).hexdigest(),
          'result': query(transaction, 'apply'), 'previous_functions_backup': str(WORK / 'previous-functions.json')}
(ROOT / 'docs/evidence/learning-reliability-deployment.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
print(json.dumps(report, indent=2))
