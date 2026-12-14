"""Deploy the pronunciation exception migration and its two Edge Functions."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import urllib.error
import urllib.request

from deploy_openai_decision import ROOT, PROJECT, COUNTS, command

VERSION = '20261013184426'
MIGRATION = 'pronunciation_exceptions'
SQL = ROOT / f'supabase/migrations/{VERSION}_{MIGRATION}.sql'
WORK = ROOT / 'build/pronunciation-exceptions-deployment'
REPORT = ROOT / 'docs/evidence/pronunciation-exceptions-deployment.json'
FUNCTIONS = ('assess-recitation', 'model-pronunciation')
WORK.mkdir(parents=True, exist_ok=True)


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8', newline='\n')
    output = command(['db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)])
    return json.loads(output[output.index('{'):])['rows']


def save(report):
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')


def advisors():
    return json.loads(command(['db', 'advisors', '--linked', '--project-ref', PROJECT,
                               '--type', 'security', '--fail-on', 'none', '--output', 'json']))


def functions():
    rows = json.loads(command(['functions', 'list', '--project-ref', PROJECT, '--output', 'json']))
    selected = [{key: row.get(key) for key in ('slug', 'version', 'verify_jwt', 'status')}
                for row in rows if row.get('slug') in FUNCTIONS]
    assert len(selected) == 2 and all(row['status'] == 'ACTIVE' and row['verify_jwt'] is True for row in selected)
    return selected


def download(folder):
    (folder / 'supabase').mkdir(parents=True, exist_ok=True)
    for name in FUNCTIONS:
        command(['functions', 'download', name, '--project-ref', PROJECT, '--use-api', '--workdir', str(folder)])


def preflight():
    assert f'https://{PROJECT}.supabase.co' in (ROOT / '.env').read_text(encoding='utf-8-sig')
    history = query("select version,name from supabase_migrations.schema_migrations where version in "
                    f"('20261013163234','{VERSION}') order by version", 'history-before')
    assert any(row['version'] == '20261013163234' for row in history), 'Required scoring migration is missing.'
    assert not any(row['version'] == VERSION for row in history), 'Use verify for an already-applied rollout.'
    backup = query("select n.nspname as schema,p.proname as name,pg_get_functiondef(p.oid) as definition "
                   "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                   "where (n.nspname='public' and p.proname='finalize_recitation') or "
                   "(n.nspname='qari_private' and p.proname='decision_sound_score')", 'sql-backup')
    assert len(backup) == 2
    (WORK / 'previous-functions.json').write_text(json.dumps(backup, indent=2), encoding='utf-8')
    report = {'project': PROJECT, 'migration': VERSION, 'status': 'preflight',
              'started_at_utc': datetime.now(timezone.utc).isoformat(),
              'migration_sha256': hashlib.sha256(SQL.read_bytes()).hexdigest(),
              'baseline_counts': query(f'select {COUNTS} as counts', 'counts-before')[0]['counts'],
              'functions_before': functions(), 'security_advisors_before': advisors(),
              'backup_folder': str(WORK)}
    download(WORK / 'before')
    save(report)
    print(json.dumps({key: report[key] for key in ('project', 'status', 'baseline_counts', 'functions_before')}), flush=True)


def deploy():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['migration'] == VERSION
    assert hashlib.sha256(SQL.read_bytes()).hexdigest() == report['migration_sha256']
    sql = SQL.read_text(encoding='utf-8')
    applied = query(f"select version,statements from supabase_migrations.schema_migrations where version='{VERSION}'", 'history-recheck')
    if applied:
        assert applied[0]['statements'] == [sql], 'Existing migration differs; do not overwrite it.'
    else:
        body = sql.replace('begin;', '', 1).rsplit('commit;', 1)[0]
        transaction = f"""begin;
set local lock_timeout='8s';
create temporary table exception_before as select {COUNTS} as counts;
{body}
do $guard$ begin
 if (select counts from exception_before) is distinct from {COUNTS} then
   raise exception 'Learning record counts changed; rolling back';
 end if;
end $guard$;
insert into supabase_migrations.schema_migrations(version,name,statements)
 values('{VERSION}','{MIGRATION}',array[$migration${sql}$migration$]);
commit;
select '{VERSION}' as applied_version,{COUNTS} as preserved_counts;
"""
        report['migration_result'] = query(transaction, 'apply-only-exceptions-migration')
        report['status'] = 'migration_applied'
        save(report)
        print('Exception migration applied; learning record counts preserved.', flush=True)
    for name in FUNCTIONS:
        command(['functions', 'deploy', name, '--project-ref', PROJECT, '--use-api'], timeout=180)
        report.setdefault('deployed_functions', []).append(name)
        save(report)
        print(f'{name} deployed.', flush=True)
    report['status'] = 'deployed_verification_pending'
    save(report)


def verify():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['migration'] == VERSION
    sql = SQL.read_text(encoding='utf-8')
    history = query(f"select version,name,statements from supabase_migrations.schema_migrations where version='{VERSION}'", 'history-after')
    assert len(history) == 1 and history[0]['name'] == MIGRATION and history[0]['statements'] == [sql]
    local = {(schema, name): source.strip() for schema, name, source in re.findall(
        r'create or replace function (\w+)\.(\w+)\(.*?as \$\$(.*?)\$\$;', sql, re.S)}
    rows = query("select n.nspname as schema,p.proname as name,p.prosrc as source,p.prosecdef as security_definer,p.proconfig as config,"
                 "has_function_privilege('anon',p.oid,'execute') as anon_execute,"
                 "has_function_privilege('authenticated',p.oid,'execute') as parent_execute,"
                 "has_function_privilege('service_role',p.oid,'execute') as service_execute "
                 "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                 "where (n.nspname='public' and p.proname='finalize_recitation') or "
                 "(n.nspname='qari_private' and p.proname in ('pronunciation_exception','assessment_sound_score'))", 'sql-after')
    assert len(local) == len(rows) == 3
    for row in rows:
        assert row['source'].replace('\r\n', '\n').strip() == local[(row['schema'], row['name'])]
        assert row['security_definer'] is False and row['config'] == ['search_path=""']
        assert row['anon_execute'] is False and row['parent_execute'] is False and row['service_execute'] is True
    thaa = {'item_id': 'takhti-1-thaa-0', 'status': 'ok', 'verdict': 'different', 'expected_phonemes': 'ثَاا', 'observed_phonemes': 'سَاا'}
    decision = {'status': 'ok', 'provider': 'app_exception', 'rubric': 'qaida-pronunciation-exceptions-v1', 'rule': 'thaa-seen', 'score': 70}
    yeh = dict(thaa, expected_phonemes='یَاا', observed_phonemes='ےَاا')
    yeh_decision = dict(decision, rule='yeh-forms')
    fixtures = [
        ('thaa-seen', dict(thaa, decision=decision), 70),
        ('yeh-forms', dict(yeh, decision=yeh_decision), 70),
        ('reverse-yeh', dict(yeh, expected_phonemes='ےَاا', observed_phonemes='یَاا', decision=yeh_decision), 70),
        ('arabic-yeh', dict(yeh, expected_phonemes='يَاا', observed_phonemes='یَاا', decision=yeh_decision), 70),
        ('secondary-thaa', dict(thaa, status='unavailable', zipformer=thaa, decision=decision), 70),
        ('wrong-consonant', dict(thaa, observed_phonemes='صَاا', decision=decision), None),
        ('wrong-vowel', dict(yeh, observed_phonemes='ےُاا', decision=yeh_decision), None),
        ('wrong-length', dict(yeh, observed_phonemes='ےَا', decision=yeh_decision), None),
        ('wrong-item', dict(thaa, item_id='other', decision=decision), None),
        ('foreign-secondary', dict(thaa, status='unavailable', zipformer=dict(thaa, item_id='other'), decision=decision), None),
        ('inflated-score', dict(thaa, decision=dict(decision, score=100)), None),
    ]
    cases = query("select f->>0 as name,qari_private.assessment_sound_score(f->1) as score from "
                  f"jsonb_array_elements($cases${json.dumps(fixtures, ensure_ascii=False)}$cases$::jsonb) as f", 'live-exception-cases')
    expected = {name: score for name, _, score in fixtures}
    assert len(cases) == len(expected)
    for row in cases:
        assert (None if row['score'] is None else float(row['score'])) == expected[row['name']]
    constraint = query("select pg_get_constraintdef(oid) as definition from pg_constraint where "
                       "conrelid='public.pronunciation_results'::regclass and conname='modal_results_have_supported_scoring'", 'constraint-after')
    assert len(constraint) == 1 and all(policy in constraint[0]['definition'] for policy in (
        'either-model-match-v1', 'either-model-or-openai-score-v1', 'either-model-or-scored-match-v2'))
    after = functions()
    before = {row['slug']: row['version'] for row in report['functions_before']}
    assert all(row['version'] > before[row['slug']] for row in after)
    download(WORK / 'after')
    files = ['_shared/openai_decision.ts', 'assess-recitation/index.ts', 'assess-recitation/assessment.ts', 'model-pronunciation/index.ts', 'model-pronunciation/handler.ts']
    for name in files:
        assert (ROOT / 'supabase/functions' / name).read_text(encoding='utf-8') == (WORK / 'after/supabase/functions' / name).read_text(encoding='utf-8')
    keys = json.loads(command(['projects', 'api-keys', '--project-ref', PROJECT, '--reveal', '--output', 'json']))
    public = next(row['api_key'] for row in keys if row['name'] == 'anon')
    gates = {}
    for name in FUNCTIONS:
        headers = {'apikey': public, 'Content-Type': 'application/json'}
        request = urllib.request.Request(f'https://{PROJECT}.supabase.co/functions/v1/{name}', data=b'{}', headers=headers, method='POST')
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                status = response.status
        except urllib.error.HTTPError as error:
            status = error.code
            error.close()
        assert status == 401
        gates[name] = status
    after_advisors = advisors()
    prior_advisors = {row['cache_key'] for row in report['security_advisors_before']}
    assert not [row for row in after_advisors if row['cache_key'] not in prior_advisors]
    counts = query(f'select {COUNTS} as counts', 'counts-after')[0]['counts']
    assert all(counts[key] >= value for key, value in report['baseline_counts'].items())
    report.update(status='deployed_verified', verified_at_utc=datetime.now(timezone.utc).isoformat(),
                  functions_after=after, security_advisors_after=after_advisors,
                  verification={'sql_source_matches': True, 'deployed_source_matches': files,
                                'service_only_finalization_and_exceptions': True, 'live_score_cases': cases,
                                'authentication_gates': gates, 'history_preserved': True, 'learning_counts_after': counts,
                                'new_security_findings': 0, 'read_only_checks': True,
                                'temporary_records_created': False, 'authenticated_audio_assessment_tested': False})
    save(report)
    print(json.dumps({'status': report['status'], 'functions': after, 'live_exception_cases': len(cases),
                      'authentication_gates': gates, 'history_preserved': True, 'new_security_findings': 0}), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['preflight', 'deploy', 'verify'])
    args = parser.parse_args()
    {'preflight': preflight, 'deploy': deploy, 'verify': verify}[args.action]()
