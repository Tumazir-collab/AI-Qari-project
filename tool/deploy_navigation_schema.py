"""Apply the navigation migration using QARI_DATABASE_URL and the preflight parity report."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
from urllib.parse import urlsplit,unquote
import check_learning_schema_parity as parity

root=Path(__file__).resolve().parents[1]
dsn=os.environ['QARI_DATABASE_URL']
url=urlsplit(dsn)
assert url.hostname=='db.gfqzpfcxjkvfubaauzvx.supabase.co','Unexpected database target.'
expected=json.loads((root/'docs/evidence/navigation-schema-parity.json').read_text())
assert not expected['differences'],'Prior migration parity is not proven.'
version='20260905094833'
migration=root/f'supabase/migrations/{version}_learn_revision_navigation.sql'
sql=migration.read_text(encoding='utf-8')
pg=parity.psycopg

with pg.connect(dsn,sslmode='require',connect_timeout=8,options='-c default_transaction_read_only=on -c statement_timeout=20000') as connection:
    current=parity.definitions(connection)
    fingerprint=hashlib.sha256(json.dumps(current,default=str,sort_keys=True).encode()).hexdigest()
    assert fingerprint==expected['remote_fingerprint'],'Hosted definitions changed after verification; inspect before deploying.'
    with connection.cursor() as cur:
        cur.execute('select version from supabase_migrations.schema_migrations where version=%s',(version,))
        assert cur.fetchone() is None,'Navigation migration is already recorded.'

previous=['20260905074831','20260905075154','20260905075244','20260905090341']
env=dict(os.environ,PGPASSWORD=unquote(url.password),SUPABASE_DB_PASSWORD=unquote(url.password))
clean_url=f'postgresql://postgres@{url.hostname}:5432/postgres?sslmode=require'
npx=shutil.which('npx.cmd') or shutil.which('npx')
assert npx,'Supabase CLI runner not found.'
result=subprocess.run([npx,'--yes','supabase','migration','repair','--db-url',clean_url,'--status','applied',*previous],
    cwd=root,env=env,capture_output=True,text=True,timeout=90)
if result.returncode:
    print((result.stdout+result.stderr).replace(unquote(url.password),'[redacted]'))
    raise RuntimeError('Migration history repair failed; navigation DDL was not applied.')

with pg.connect(dsn,sslmode='require',connect_timeout=8,options='-c statement_timeout=30000 -c lock_timeout=8000') as connection:
    with connection.cursor() as cur:
        cur.execute('select version from supabase_migrations.schema_migrations where version=any(%s)',(previous,))
        assert {row[0] for row in cur.fetchall()}==set(previous),'Prior versions were not fully recorded.'
        cur.execute(sql)
        cur.execute('insert into supabase_migrations.schema_migrations(version,name,statements) values(%s,%s,%s)',
                    (version,'learn_revision_navigation',[sql]))
        cur.execute("notify pgrst,'reload schema'")

report={'target':url.hostname,'applied_version':version,'reconciled_versions':previous,
        'migration_sha256':hashlib.sha256(sql.encode()).hexdigest(),'preserved_extra_columns':expected['preserved_extra_columns']}
(root/'docs/evidence/navigation-deployment.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report))
