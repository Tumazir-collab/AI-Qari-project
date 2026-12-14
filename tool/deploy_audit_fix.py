"""Deploy the recording retry fix and check the live database."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import urllib.error
import urllib.request

from deploy_openai_decision import ROOT, PROJECT, COUNTS, command

WORK = ROOT / 'build/audit-deployment'
REPORT = ROOT / 'docs/evidence/code-audit-deployment-2026-10-15.json'
FILES = ['assess-recitation/index.ts', 'assess-recitation/assessment.ts',
         '_shared/openai_decision.ts', 'model-pronunciation/handler.ts']
WORK.mkdir(parents=True, exist_ok=True)


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8')
    output = command(['db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)])
    return json.loads(output[output.index('{'):])['rows']


def save(report):
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')


def functions():
    rows = json.loads(command(['functions', 'list', '--project-ref', PROJECT, '--output', 'json']))
    return [{key: row.get(key) for key in ('slug', 'version', 'verify_jwt', 'status')}
            for row in rows]


def download(stage):
    folder = WORK / stage
    (folder / 'supabase').mkdir(parents=True, exist_ok=True)
    command(['functions', 'download', 'assess-recitation', '--project-ref', PROJECT,
             '--use-api', '--workdir', str(folder)])
    return folder / 'supabase/functions'


def hashes():
    return {name: hashlib.sha256((ROOT / 'supabase/functions' / name).read_bytes()).hexdigest() for name in FILES}


def inventory():
    return query("""begin read only;
select jsonb_build_object(
 'migrations',(select jsonb_agg(version order by version) from supabase_migrations.schema_migrations),
 'tables',(select jsonb_agg(jsonb_build_object('name',c.relname,'rls',c.relrowsecurity) order by c.relname)
   from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'),
 'views',(select jsonb_agg(jsonb_build_object('name',c.relname,'options',c.reloptions) order by c.relname)
   from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='v'),
 'functions',(select jsonb_agg(jsonb_build_object('signature',p.oid::regprocedure::text,
   'source_hash',md5(p.prosrc),'security_definer',p.prosecdef,'config',p.proconfig,
   'anon_execute',has_function_privilege('anon',p.oid,'execute'),
   'parent_execute',has_function_privilege('authenticated',p.oid,'execute'),
   'service_execute',has_function_privilege('service_role',p.oid,'execute')) order by p.oid::regprocedure::text)
   from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('public','qari_private')
   and p.proname in ('claim_recitation','finalize_recitation','prepare_recitation','skip_lesson_item','complete_lesson_item','account_capabilities')),
 'recording_bucket',(select jsonb_build_object('public',public,'file_size_limit',file_size_limit,'allowed_mime_types',allowed_mime_types)
   from storage.buckets where id='recitation-recordings')
) as audit;
commit;""", 'live-inventory')[0]['audit']


def preflight():
    assert not REPORT.exists(), 'Existing deployment report must be preserved.'
    assert f'https://{PROJECT}.supabase.co' in (ROOT / '.env').read_text(encoding='utf-8-sig')
    deployed = functions()
    target = next(row for row in deployed if row['slug'] == 'assess-recitation')
    assert target['status'] == 'ACTIVE' and target['verify_jwt'] is True
    folder = download('before')
    for name in FILES:
        expected = ROOT / ('build/audit-before/supabase/functions' if name.startswith('assess-recitation/') else 'supabase/functions') / name
        assert (folder / name).read_text(encoding='utf-8') == expected.read_text(encoding='utf-8'), f'Unexpected live source drift: {name}'
    data = inventory()
    local_versions = {p.name.split('_')[0] for p in (ROOT / 'supabase/migrations').glob('*.sql')}
    missing = sorted(local_versions - set(data['migrations']))
    assert not missing, f'Unapplied migrations: {missing}'
    assert all(row['rls'] for row in data['tables']), 'Public table without RLS'
    assert data['recording_bucket']['public'] is False
    for row in data['functions']:
        if row['signature'].startswith(('claim_recitation(', 'finalize_recitation(', 'public.claim_recitation(', 'public.finalize_recitation(')):
            assert not row['anon_execute'] and not row['parent_execute'] and row['service_execute']
    advisors = json.loads(command(['db', 'advisors', '--linked', '--project-ref', PROJECT,
                                  '--type', 'security', '--fail-on', 'none', '--output', 'json']))
    report = {'project': PROJECT, 'status': 'preflight_passed', 'started_at_utc': datetime.now(timezone.utc).isoformat(),
              'source_sha256': hashes(), 'functions_before': deployed, 'database_inventory': data,
              'security_advisors': advisors, 'missing_local_migrations': missing,
              'counts_before': query(f'select {COUNTS} as counts', 'counts-before')[0]['counts']}
    save(report)
    print(json.dumps({'status': report['status'], 'function': target, 'public_tables_with_rls': len(data['tables']),
                      'migration_count': len(data['migrations']), 'security_advisors': advisors}), flush=True)


def deploy():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['status'] == 'preflight_passed' and report['source_sha256'] == hashes()
    command(['functions', 'deploy', 'assess-recitation', '--project-ref', PROJECT, '--use-api'], timeout=180)
    report['status'] = 'deployed_verification_pending'
    save(report)
    print('assess-recitation deployed; verification pending.', flush=True)


def verify():
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    assert report['source_sha256'] == hashes()
    folder = download('after')
    for name in FILES:
        assert (folder / name).read_text(encoding='utf-8') == (ROOT / 'supabase/functions' / name).read_text(encoding='utf-8'), name
    after = functions()
    before = {row['slug']: row for row in report['functions_before']}
    target = next(row for row in after if row['slug'] == 'assess-recitation')
    assert target['version'] > before['assess-recitation']['version']
    assert target['status'] == 'ACTIVE' and target['verify_jwt'] is True
    assert all(row == before[row['slug']] for row in after if row['slug'] != 'assess-recitation')
    assert inventory() == report['database_inventory'], 'Unexpected schema or permissions change'
    tests = (ROOT / 'supabase/tests/account_access_and_word_skip.sql').read_text(encoding='utf-8')
    result = query(tests + "\nselect 'passed' as rollback_validation;", 'functional-rollback')
    assert result == [{'rollback_validation': 'passed'}], result
    assert query("select count(*)::int as n from auth.users where id in ('a1400000-0000-0000-0000-000000000001','a1400000-0000-0000-0000-000000000002')", 'fixture-cleanup') == [{'n': 0}]
    counts = query(f'select {COUNTS} as counts', 'counts-after')[0]['counts']
    env = dict(line.split('=', 1) for line in (ROOT / '.env').read_text(encoding='utf-8-sig').splitlines() if '=' in line and not line.lstrip().startswith('#'))
    public = env['SUPABASE_PUBLISHABLE_KEY'].strip().strip('"\'')
    request = urllib.request.Request(f'https://{PROJECT}.supabase.co/functions/v1/assess-recitation',
        data=b'{}', method='POST', headers={'apikey': public, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            status = response.status
    except urllib.error.HTTPError as error:
        status = error.code
        error.close()
    assert status == 401
    report.update(status='deployed_verified', verified_at_utc=datetime.now(timezone.utc).isoformat(), functions_after=after,
                  counts_after=counts, functional_database_tests='passed_in_rollback', temporary_fixtures_remaining=0,
                  source_matches=True, schema_permissions_unchanged=True, unauthenticated_http_status=status,
                  real_audio_assessment_tested=False)
    save(report)
    print(json.dumps({'status': report['status'], 'function': target, 'database_tests': report['functional_database_tests'],
                      'fixtures_remaining': 0, 'unauthenticated_http_status': status, 'counts_unchanged': counts == report['counts_before']}), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['preflight', 'deploy', 'verify'])
    mode = parser.parse_args().mode
    {'preflight': preflight, 'deploy': deploy, 'verify': verify}[mode]()
