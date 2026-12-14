"""Apply the account/skip migration and run its rollback fixtures."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
from deploy_openai_decision import ROOT, PROJECT, COUNTS, command

VERSION = '20261014120433'
NAME = 'account_access_and_word_skip'
SQL = ROOT / f'supabase/migrations/{VERSION}_{NAME}.sql'
TEST = ROOT / 'supabase/tests/account_access_and_word_skip.sql'
WORK = ROOT / 'build/account-word-skip'
REPORT = ROOT / 'docs/evidence/account-word-skip-deployment.json'
WORK.mkdir(parents=True, exist_ok=True)


def query(sql, name):
    source = WORK / f'{name}.sql'
    source.write_text(sql, encoding='utf-8', newline='\n')
    output = command(['db', 'query', '--linked', '--project-ref', PROJECT, '--file', str(source)], timeout=45)
    return json.loads(output[output.index('{'):])['rows']


def history():
    return query(f"select version,name,statements from supabase_migrations.schema_migrations where version='{VERSION}'", 'history')


def save(data):
    REPORT.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')


def validate():
    migration = SQL.read_text(encoding='utf-8')
    body = '' if history() else migration.replace('begin;', '', 1).rsplit('commit;', 1)[0]
    tests = TEST.read_text(encoding='utf-8').replace('begin;', '', 1).rsplit('rollback;', 1)[0]
    result = query(f"begin;\nset local lock_timeout='8s';\n{body}\n{tests}\nrollback;\nselect 'passed' as rollback_validation;", 'validate-in-rollback')
    assert result == [{'rollback_validation': 'passed'}], result
    assert not query("select id from auth.users where id in ('a1400000-0000-0000-0000-000000000001','a1400000-0000-0000-0000-000000000002')", 'fixture-cleanup-check')
    print(json.dumps({'functional_database_tests': 'passed', 'fixtures': 'rolled_back'}), flush=True)
    return result


def apply():
    source = SQL.read_text(encoding='utf-8')
    existing = history()
    if existing:
        assert existing[0]['statements'] == [source], 'Applied migration differs; do not overwrite history.'
        print('The identical migration is already applied.', flush=True)
        return
    validate()
    backup = query("select n.nspname as schema,p.proname as name,pg_get_functiondef(p.oid) as definition "
                   "from pg_proc p join pg_namespace n on n.oid=p.pronamespace "
                   "where (n.nspname='qari_private' and p.proname in ('start_lesson_session','prepare_recitation','complete_lesson_item')) "
                   "or (n.nspname='public' and p.proname='learner_curriculum_summary')", 'backup')
    assert len(backup) == 4
    baseline_path = WORK / 'functions-before.json'
    if baseline_path.exists():
        baseline = {(row['schema'], row['name']): row['definition']
                    for row in json.loads(baseline_path.read_text(encoding='utf-8'))}
        for row in backup:
            assert row['definition'].strip() == baseline[(row['schema'], row['name'])].strip(), \
                'A learning function changed after preflight; review the new source before applying.'
    (WORK / 'deployment-functions-before.json').write_text(json.dumps(backup, indent=2), encoding='utf-8')
    account = query("select id,raw_app_meta_data as app_metadata from auth.users where lower(email)='tzay9002@gmail.com'", 'account-backup')
    assert len(account) == 1
    (WORK / 'account-before.json').write_text(json.dumps(account, indent=2), encoding='utf-8')
    report = {'project': PROJECT, 'migration': VERSION, 'status': 'validated',
              'migration_sha256': hashlib.sha256(SQL.read_bytes()).hexdigest(),
              'started_at_utc': datetime.now(timezone.utc).isoformat(),
              'backup_directory': str(WORK), 'database_validation': 'passed_in_rollback'}
    save(report)
    body = source.replace('begin;', '', 1).rsplit('commit;', 1)[0]
    report['migration_result'] = query(f"""begin;
set local lock_timeout='8s';
create temporary table account_skip_before as select {COUNTS} as counts;
{body}
do $guard$ begin
 if (select counts from account_skip_before) is distinct from {COUNTS} then
   raise exception 'Learning row counts changed; rolling back';
 end if;
end $guard$;
insert into supabase_migrations.schema_migrations(version,name,statements)
 values('{VERSION}','{NAME}',array[$migration${source}$migration$]);
commit;
select '{VERSION}' as applied_version,{COUNTS} as preserved_counts;
""", 'apply-authorized-migration')
    report['status'] = 'applied'
    save(report)
    print(json.dumps(report['migration_result']), flush=True)


def verify():
    existing = history()
    assert len(existing) == 1 and existing[0]['statements'] == [SQL.read_text(encoding='utf-8')]
    validate()
    account = query("select id,raw_app_meta_data->>'account_type' as account_type from auth.users where lower(email)='tzay9002@gmail.com'", 'account-after')
    assert len(account) == 1 and account[0]['account_type'] == 'developer'
    access = query("begin;select set_config('request.jwt.claims',jsonb_build_object('sub',"
                   f"'{account[0]['id']}','role','authenticated')::text,true);set local role authenticated;"
                   "do $$ begin if public.account_capabilities()->>'account_type'<>'developer' then "
                   "raise exception 'Developer RPC read failed'; end if; end $$;rollback;"
                   "select jsonb_build_object('account_type',raw_app_meta_data->>'account_type') as capabilities "
                   f"from auth.users where id='{account[0]['id']}';", 'developer-capabilities')
    assert access[0]['capabilities']['account_type'] == 'developer'
    local = {(schema, name): body.strip() for schema, name, body in re.findall(
        r'create (?:or replace )?function (\w+)\.(\w+)\(.*?as \$\$(.*?)\$\$;', SQL.read_text(encoding='utf-8'), re.S | re.I)}
    # Preflight backups use $function$ delimiters.
    local.update({(schema, name): body.strip() for schema, name, body in re.findall(
        r'CREATE OR REPLACE FUNCTION (\w+)\.(\w+)\(.*?AS \$function\$(.*?)\$function\$', SQL.read_text(encoding='utf-8'), re.S)})
    rows = query("select n.nspname as schema,p.proname as name,p.prosrc as source,p.prosecdef as security_definer,p.proconfig as config,"
                 "has_function_privilege('anon',p.oid,'execute') as anon_execute,"
                 "has_function_privilege('authenticated',p.oid,'execute') as parent_execute "
                 "from pg_proc p join pg_namespace n on n.oid=p.pronamespace where "
                 "(n.nspname='public' and p.proname in ('account_capabilities','skip_lesson_item','learner_curriculum_summary')) or "
                 "(n.nspname='qari_private' and p.proname in ('account_capabilities','skip_lesson_item','lesson_session_payload',"
                 "'start_lesson_session','prepare_recitation','complete_lesson_item'))", 'functions-after')
    assert len(local) == len(rows) == 9
    for row in rows:
        assert row['source'].replace('\r\n', '\n').strip() == local[(row['schema'], row['name'])]
        assert row['config'] == ['search_path=""'] and not row['anon_execute']
        assert not row['security_definer'] or row['schema'] == 'qari_private'
        assert row['parent_execute'] == (row['name'] != 'lesson_session_payload')
    report = json.loads(REPORT.read_text(encoding='utf-8'))
    report.update(status='verified', developer_account=account[0]['id'],
                  account_capabilities=access[0]['capabilities'], function_sources_verified=len(rows),
                  verified_at_utc=datetime.now(timezone.utc).isoformat())
    save(report)
    print(json.dumps({key: report[key] for key in ('status','account_capabilities','function_sources_verified')}), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['validate', 'apply', 'verify'])
    args = parser.parse_args()
    {'validate': validate, 'apply': apply, 'verify': verify}[args.mode]()
