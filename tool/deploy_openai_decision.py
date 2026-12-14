"""Back up and deploy the Decisions scoring migration and Edge Functions."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / 'build/decision-tooling/node_modules/.bin/supabase.cmd'
PROJECT = 'gfqzpfcxjkvfubaauzvx'
VERSION = '20261013163234'
SQL = ROOT / f'supabase/migrations/{VERSION}_openai_decision_scoring.sql'
WORK = ROOT / 'build/openai-decision-deployment'
WORK.mkdir(parents=True, exist_ok=True)
REPORT = ROOT / 'docs/evidence/openai-decision-deployment.json'


def command(args, *, cwd=ROOT, timeout=120):
    result = subprocess.run([str(CLI), *args], cwd=cwd, capture_output=True,
                            text=True, encoding='utf-8', timeout=timeout)
    if result.returncode:
        raise RuntimeError(f'{args[:3]} failed (exit {result.returncode}): {result.stderr[-900:]}')
    return result.stdout


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8')
    output = command(['db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)])
    payload = json.loads(output[output.index('{'):])
    return payload['rows']


COUNTS = """jsonb_build_object(
 'attempts',(select count(*) from public.recitation_attempts),
 'results',(select count(*) from public.pronunciation_results),
 'sessions',(select count(*) from public.lesson_sessions),
 'progress',(select count(*) from public.qaida_item_progress),
 'completions',(select count(*) from public.takhti_completions),
 'rewards',(select count(*) from public.learner_reward_events))"""


def preflight():
    report = {'project': PROJECT, 'migration': VERSION, 'status': 'preflight',
              'started_at_utc': datetime.now(timezone.utc).isoformat()}
    sql = SQL.read_text(encoding='utf-8')
    report['migration_sha256'] = hashlib.sha256(sql.encode()).hexdigest()
    migration_rows = query("select version,name from supabase_migrations.schema_migrations "
                           f"where version in ('20261013152830','{VERSION}') order by version", 'migration-status')
    assert any(row['version'] == '20261013152830' for row in migration_rows), 'Required reliability migration is missing.'
    report['prior_migration_status'] = migration_rows
    report['baseline_counts'] = query(f'select {COUNTS} as counts', 'baseline-counts')[0]['counts']
    functions = query("select p.oid::regprocedure::text as signature,pg_get_functiondef(p.oid) as definition "
                      "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                      "where n.nspname='public' and p.proname in ('finalize_recitation','learner_dashboard_summary')", 'function-backup')
    assert len(functions) == 2, 'Unexpected SQL function inventory.'
    (WORK / 'previous-functions.json').write_text(json.dumps(functions, indent=2), encoding='utf-8')
    constraints = query("select conname,pg_get_constraintdef(oid) as definition from pg_constraint "
                        "where conrelid='public.pronunciation_results'::regclass "
                        "and conname in ('modal_results_have_no_numeric_scores','modal_results_have_supported_scoring')", 'constraint-backup')
    assert len(constraints) == 1, 'Unexpected scoring constraint inventory.'
    (WORK / 'previous-constraints.json').write_text(json.dumps(constraints, indent=2), encoding='utf-8')
    advisors = json.loads(command(['db', 'advisors', '--linked', '--project-ref', PROJECT,
                                   '--type', 'security', '--fail-on', 'none', '--output', 'json']))
    (WORK / 'security-advisors-before.json').write_text(json.dumps(advisors, indent=2), encoding='utf-8')
    report['security_advisors_before'] = advisors
    listing = json.loads(command(['functions', 'list', '--project-ref', PROJECT, '--output', 'json']))
    selected = [row for row in listing if row.get('slug') in ('assess-recitation', 'model-pronunciation')]
    assert len(selected) == 2 and all(row.get('verify_jwt') is True for row in selected), 'Unexpected function/JWT configuration.'
    report['functions_before'] = [{key: row.get(key) for key in ('slug','version','verify_jwt','status')} for row in selected]
    backup = WORK / 'before'
    backup.mkdir(parents=True, exist_ok=True)
    (backup / 'supabase').mkdir(exist_ok=True)
    for name in ('assess-recitation', 'model-pronunciation'):
        command(['functions', 'download', name, '--project-ref', PROJECT, '--use-api', '--workdir', str(backup)])
    report['backup_folder'] = str(WORK)
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: report[key] for key in ('project','prior_migration_status','baseline_counts','functions_before','backup_folder')}), flush=True)


def deploy():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['migration'] == VERSION
    sql = SQL.read_text(encoding='utf-8')
    assert hashlib.sha256(sql.encode()).hexdigest() == report['migration_sha256'], 'Migration changed after preflight.'
    applied = query(f"select version from supabase_migrations.schema_migrations where version='{VERSION}'", 'migration-recheck')
    if not applied:
        assert any(row['conname'] == 'modal_results_have_no_numeric_scores' for row in json.loads((WORK / 'previous-constraints.json').read_text())), 'Expected original constraint missing.'
        body = sql.replace('begin;', '', 1).rsplit('commit;', 1)[0]
        transaction = f"""begin;
set local lock_timeout='8s';
create temporary table decision_before as select {COUNTS} as counts;
{body}
do $guard$ begin
 if (select counts from decision_before) is distinct from {COUNTS} then
   raise exception 'Learning record counts changed; rolling back';
 end if;
end $guard$;
insert into supabase_migrations.schema_migrations(version,name,statements)
 values('{VERSION}','openai_decision_scoring',array[$migration${sql}$migration$]);
commit;
select '{VERSION}' as applied_version,{COUNTS} as preserved_counts;
"""
        report['migration_result'] = query(transaction, 'apply-only-approved-migration')
        report['status'] = 'migration_applied'
        REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
        print('Approved scoring migration applied; learning counts preserved.', flush=True)
    else:
        print('Scoring migration is already recorded; preserving it.', flush=True)
    lines = (ROOT / 'supabase/functions/.env').read_text(encoding='utf-8-sig').splitlines()
    secret = next(line for line in lines if line.startswith('OPENAI_API_KEY='))
    assert len(secret.split('=', 1)[1].strip()) > 30
    secret_file = WORK / '.env.openai'
    secret_file.write_text(secret + '\n', encoding='utf-8')
    try:
        command(['secrets', 'set', '--project-ref', PROJECT, '--env-file', str(secret_file)])
    finally:
        secret_file.unlink(missing_ok=True)
    report['openai_secret_configured'] = True
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print('OpenAI server secret configured.', flush=True)
    for name in ('assess-recitation', 'model-pronunciation'):
        command(['functions', 'deploy', name, '--project-ref', PROJECT, '--use-api'], timeout=180)
        report.setdefault('deployed_functions', []).append(name)
        REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
        print(f'{name} deployed.', flush=True)
    report['status'] = 'deployed_verification_pending'
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')


def verify():
    """Read-only hosted checks; do not create or delete learner/test records."""
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['migration'] == VERSION
    sql = SQL.read_text(encoding='utf-8')
    migration = query(f"select version,name,statements from supabase_migrations.schema_migrations where version='{VERSION}'", 'verify-migration')
    assert len(migration) == 1 and migration[0]['name'] == 'openai_decision_scoring'
    assert len(migration[0]['statements']) == 1 and migration[0]['statements'][0].replace('\r\n', '\n') == sql, 'Recorded migration does not match the approved source.'
    definitions = query("select n.nspname as schema,p.proname as name,p.prosrc as source,p.prosecdef as security_definer,p.proconfig as config,"
                        "has_function_privilege('anon',p.oid,'execute') as anon_execute,"
                        "has_function_privilege('authenticated',p.oid,'execute') as parent_execute,"
                        "has_function_privilege('service_role',p.oid,'execute') as service_execute "
                        "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                        "where (n.nspname='public' and p.proname in ('finalize_recitation','learner_dashboard_summary')) "
                        "or (n.nspname='qari_private' and p.proname='decision_sound_score')", 'verify-definitions')
    local = {(schema, name): source.strip() for schema, name, source in re.findall(
        r'create or replace function (\w+)\.(\w+)\(.*?as \$\$(.*?)\$\$;', sql, re.S)}
    assert len(definitions) == len(local) == 3
    for row in definitions:
        assert row['source'].replace('\r\n', '\n').strip() == local[(row['schema'], row['name'])], 'Hosted SQL source differs.'
        assert row['security_definer'] is False and row['config'] == ['search_path=""']
        assert row['service_execute'] is True
        if row['name'] != 'learner_dashboard_summary':
            assert row['anon_execute'] is False and row['parent_execute'] is False
        else:
            assert row['parent_execute'] is True and row['anon_execute'] is False
    constraint = query("select conname,pg_get_constraintdef(oid) as definition from pg_constraint "
                       "where conrelid='public.pronunciation_results'::regclass "
                       "and conname in ('modal_results_have_no_numeric_scores','modal_results_have_supported_scoring')", 'verify-constraint')
    assert len(constraint) == 1 and constraint[0]['conname'] == 'modal_results_have_supported_scoring'
    assert all(term in constraint[0]['definition'] for term in ('either-model-match-v1', 'either-model-or-openai-score-v1', 'accuracy_score IS NULL', 'pronunciation_score IS NULL'))
    decision = "jsonb_build_object('status','ok','provider','openai_decisions','model','gpt-6-luna','rubric','qaida-phonetic-match-v1','score',score)"
    scores = query(f"select score,qari_private.decision_sound_score({decision}) as parsed,"
                   f"coalesce(qari_private.decision_sound_score({decision})>=70,false) as passed "
                   "from (values(0::numeric),(49.99),(50),(69.99),(70),(100),(-1),(101)) as cases(score) order by score", 'verify-score-boundaries')
    for row in scores:
        score = float(row['score'])
        assert row['parsed'] == row['score'] if 0 <= score <= 100 else row['parsed'] is None
        assert row['passed'] == (70 <= score <= 100)
    invalid = query("select qari_private.decision_sound_score('{\"status\":\"ok\",\"provider\":\"openai_decisions\",\"model\":\"gpt-6-luna\",\"rubric\":\"qaida-phonetic-match-v1\",\"score\":\"100\"}'::jsonb) is null "
                    "and qari_private.decision_sound_score('{\"status\":\"unavailable\",\"score\":100}'::jsonb) is null "
                    "and qari_private.decision_sound_score(null) is null as rejected", 'verify-invalid-scores')
    assert invalid[0]['rejected'] is True
    listing = json.loads(command(['functions', 'list', '--project-ref', PROJECT, '--output', 'json']))
    functions = [row for row in listing if row.get('slug') in ('assess-recitation', 'model-pronunciation')]
    old_versions = {row['slug']: row['version'] for row in report['functions_before']}
    assert len(functions) == 2 and all(row['verify_jwt'] is True and row['status'] == 'ACTIVE' and row['version'] > old_versions[row['slug']] for row in functions)
    after = WORK / 'after'
    (after / 'supabase').mkdir(parents=True, exist_ok=True)
    for name in ('assess-recitation', 'model-pronunciation'):
        command(['functions', 'download', name, '--project-ref', PROJECT, '--use-api', '--workdir', str(after)])
    files = ['_shared/openai_decision.ts', 'assess-recitation/index.ts', 'assess-recitation/assessment.ts', 'model-pronunciation/index.ts', 'model-pronunciation/handler.ts']
    for name in files:
        original = ROOT / 'supabase/functions' / name
        deployed = after / 'supabase/functions' / name
        assert original.read_text(encoding='utf-8') == deployed.read_text(encoding='utf-8'), f'Deployed source differs: {name}'
    secrets_list = json.loads(command(['secrets', 'list', '--project-ref', PROJECT, '--output', 'json']))
    openai = next(row for row in secrets_list if row['name'] == 'OPENAI_API_KEY')
    secret = next(line.split('=', 1)[1].strip().strip('"\'') for line in (ROOT / 'supabase/functions/.env').read_text(encoding='utf-8-sig').splitlines() if line.startswith('OPENAI_API_KEY='))
    # Supabase CLI 2.120 returns the digest in value.
    digest = openai.get('digest', openai.get('value'))
    assert digest == hashlib.sha256(secret.encode()).hexdigest(), 'Hosted server secret differs.'
    keys = json.loads(command(['projects', 'api-keys', '--project-ref', PROJECT, '--reveal', '--output', 'json']))
    public = next(row['api_key'] for row in keys if row['name'] == 'anon')
    gates = {}
    for name in ('assess-recitation', 'model-pronunciation'):
        for label, authorization in [('no_login', None), ('invalid_login', 'Bearer invalid-test-token')]:
            headers = {'apikey': public, 'Content-Type': 'application/json'}
            if authorization:
                headers['Authorization'] = authorization
            request = urllib.request.Request(f'https://{PROJECT}.supabase.co/functions/v1/{name}',
                                             data=b'{"action":"health"}', headers=headers, method='POST')
            try:
                with urllib.request.urlopen(request, timeout=30) as response:
                    status = response.status
            except urllib.error.HTTPError as error:
                status = error.code
                error.close()
            assert status == 401, f'{name} did not reject {label}: {status}'
            gates[f'{name}:{label}'] = status
    advisors = json.loads(command(['db', 'advisors', '--linked', '--project-ref', PROJECT,
                                  '--type', 'security', '--fail-on', 'none', '--output', 'json']))
    (WORK / 'security-advisors-after.json').write_text(json.dumps(advisors, indent=2), encoding='utf-8')
    before_advisors = {row['cache_key'] for row in report['security_advisors_before']}
    new_advisors = [row for row in advisors if row['cache_key'] not in before_advisors]
    assert not new_advisors, 'Deployment introduced new security advisor findings.'
    counts = query(f'select {COUNTS} as counts', 'counts-after-verification')[0]['counts']
    assert all(counts[key] >= count for key, count in report['baseline_counts'].items()), 'Learning record counts decreased.'
    report.update(status='deployed_verified', verified_at_utc=datetime.now(timezone.utc).isoformat(),
                  functions_after=[{key: row.get(key) for key in ('slug', 'version', 'verify_jwt', 'status')} for row in functions],
                  verification={'migration_history_matches': True, 'sql_source_matches': True,
                                'service_only_finalization': True, 'score_boundaries': scores,
                                'invalid_scores_rejected': True, 'deployed_source_matches': files,
                                'server_secret_digest_matches': True, 'authentication_gates': gates,
                                'new_security_advisor_findings': [], 'read_only_checks': True,
                                'learning_counts_after': counts, 'temporary_records_created': False,
                                'authenticated_audio_assessment_tested': False},
                  security_advisors_after=advisors)
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'status': report['status'], 'functions': report['functions_after'],
                      'score_boundaries_verified': True, 'server_secret_verified': True,
                      'authentication_gates': gates, 'learning_counts_preserved': True,
                      'new_security_advisor_findings': 0}), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['preflight', 'deploy', 'verify'])
    args = parser.parse_args()
    {'preflight': preflight, 'deploy': deploy, 'verify': verify}[args.action]()
