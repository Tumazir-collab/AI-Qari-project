"""Update only the two existing scoring functions; no schema or learner writes."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import urllib.error
import urllib.request

from deploy_pronunciation_exceptions import ROOT, PROJECT, COUNTS, command, functions, download, advisors

WORK = ROOT / 'build/per-model-decision-deployment'
REPORT = ROOT / 'docs/evidence/per-model-decision-deployment.json'
FILES = ['_shared/openai_decision.ts', 'assess-recitation/index.ts', 'assess-recitation/assessment.ts',
         'model-pronunciation/index.ts', 'model-pronunciation/handler.ts']
WORK.mkdir(parents=True, exist_ok=True)


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8', newline='\n')
    output = command(['db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)])
    return json.loads(output[output.index('{'):])['rows']


def schema_fingerprint():
    return query("select n.nspname as schema,p.proname as name,md5(p.prosrc) as source_hash "
                 "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                 "where (n.nspname='public' and p.proname in ('finalize_recitation','learner_dashboard_summary')) "
                 "or (n.nspname='qari_private' and p.proname in ('decision_sound_score','assessment_sound_score','pronunciation_exception')) "
                 "order by n.nspname,p.proname", 'schema-fingerprint')


def hashes():
    return {name: hashlib.sha256((ROOT / 'supabase/functions' / name).read_bytes()).hexdigest() for name in FILES}


def save(report):
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')


def preflight():
    assert not REPORT.exists(), 'Preserve existing rollout evidence; use deploy or verify to continue.'
    assert f'https://{PROJECT}.supabase.co' in (ROOT / '.env').read_text(encoding='utf-8-sig')
    assert query("select version from supabase_migrations.schema_migrations where version='20261013184426'", 'required-migration')
    before = schema_fingerprint()
    assert len(before) == 5
    report = {'project': PROJECT, 'status': 'preflight', 'scoring_method': 'per-model-max-v1',
              'started_at_utc': datetime.now(timezone.utc).isoformat(), 'source_sha256': hashes(),
              'functions_before': functions(), 'schema_before': before,
              'baseline_counts': query(f'select {COUNTS} as counts', 'counts-before')[0]['counts'],
              'security_advisors_before': advisors(), 'migration_applied': False}
    download(WORK / 'before')
    for name in FILES[1:]:
        assert (ROOT / 'supabase/functions' / name).read_text(encoding='utf-8') == (WORK / 'before/supabase/functions' / name).read_text(encoding='utf-8'), f'Unexpected unrelated deployed difference: {name}'
    save(report)
    print(json.dumps({'project': PROJECT, 'status': report['status'], 'functions_before': report['functions_before'], 'baseline_counts': report['baseline_counts']}), flush=True)


def deploy():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['source_sha256'] == hashes()
    for name in ('assess-recitation', 'model-pronunciation'):
        command(['functions', 'deploy', name, '--project-ref', PROJECT, '--use-api'], timeout=180)
        report.setdefault('deployed_functions', []).append(name)
        save(report)
        print(f'{name} deployed.', flush=True)
    report['status'] = 'deployed_verification_pending'
    save(report)


def verify():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['project'] == PROJECT and report['source_sha256'] == hashes()
    after = functions()
    old = {row['slug']: row['version'] for row in report['functions_before']}
    assert all(row['version'] > old[row['slug']] for row in after)
    download(WORK / 'after')
    for name in FILES:
        assert (ROOT / 'supabase/functions' / name).read_text(encoding='utf-8') == (WORK / 'after/supabase/functions' / name).read_text(encoding='utf-8'), f'Deployed source differs: {name}'
    assert schema_fingerprint() == report['schema_before'], 'Unexpected database function changes.'
    count = query(f'select {COUNTS} as counts', 'counts-after')[0]['counts']
    assert all(count[key] >= value for key, value in report['baseline_counts'].items())
    hosted = json.loads(command(['secrets', 'list', '--project-ref', PROJECT, '--output', 'json']))
    key = next(line.split('=', 1)[1].strip().strip('"\'') for line in (ROOT / 'supabase/functions/.env').read_text(encoding='utf-8-sig').splitlines() if line.startswith('OPENAI_API_KEY='))
    secret = next(row for row in hosted if row['name'] == 'OPENAI_API_KEY')
    assert secret.get('digest', secret.get('value')) == hashlib.sha256(key.encode()).hexdigest()
    keys = json.loads(command(['projects', 'api-keys', '--project-ref', PROJECT, '--reveal', '--output', 'json']))
    public = next(row['api_key'] for row in keys if row['name'] == 'anon')
    gates = {}
    for name in ('assess-recitation', 'model-pronunciation'):
        request = urllib.request.Request(f'https://{PROJECT}.supabase.co/functions/v1/{name}', data=b'{}', method='POST',
                                         headers={'apikey': public, 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                status = response.status
        except urllib.error.HTTPError as error:
            status = error.code
            error.close()
        assert status == 401
        gates[name] = status
    security = advisors()
    known = {row['cache_key'] for row in report['security_advisors_before']}
    assert not [row for row in security if row['cache_key'] not in known]
    report.update(status='deployed_verified', verified_at_utc=datetime.now(timezone.utc).isoformat(), functions_after=after,
                  verification={'source_matches': FILES, 'schema_functions_unchanged': True, 'learning_counts_after': count,
                                'server_key_digest_matches': True, 'authentication_gates': gates, 'new_security_findings': 0,
                                'read_only_checks': True, 'temporary_records_created': False, 'authenticated_audio_assessment_tested': False})
    save(report)
    print(json.dumps({'status': report['status'], 'functions': after, 'schema_unchanged': True,
                      'server_key_verified': True, 'authentication_gates': gates, 'new_security_findings': 0}), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['preflight', 'deploy', 'verify'])
    args = parser.parse_args()
    {'preflight': preflight, 'deploy': deploy, 'verify': verify}[args.action]()
