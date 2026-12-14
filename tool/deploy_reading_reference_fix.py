"""Apply the scoped reference correction using transient QARI_DATABASE_URL."""
import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit

import psycopg

root = Path(__file__).resolve().parents[1]
dsn = os.environ['QARI_DATABASE_URL']
target = urlsplit(dsn)
project = 'gfqzpfcxjkvfubaauzvx'
assert (target.hostname == f'db.{project}.supabase.co' and target.username == 'postgres') or (
    target.hostname == 'aws-1-ap-northeast-1.pooler.supabase.com'
    and target.username == f'postgres.{project}'
), 'Unexpected database target.'
version = '20260905194844'
sql = (root / f'supabase/migrations/{version}_correct_qaida_reading_references.sql').read_text(encoding='utf-8')
history_tables = ['recitation_attempts', 'pronunciation_results', 'lesson_sessions',
                  'qaida_item_progress', 'takhti_completions', 'learner_reward_events']


def snapshot(cur):
    cur.execute('select * from public.qaida_practice_items order by id')
    columns = [c.name for c in cur.description]
    catalog = [dict(zip(columns, row)) for row in cur.fetchall()]
    counts = {}
    for table in history_tables:
        cur.execute(f'select count(*) from public.{table}')
        counts[table] = cur.fetchone()[0]
    return catalog, counts


def stable_catalog(catalog):
    return [{k: v for k, v in row.items() if k != 'reference_text'} for row in catalog]


with psycopg.connect(dsn, sslmode='require', connect_timeout=10,
                     options='-c statement_timeout=30000 -c lock_timeout=8000') as connection:
    with connection.cursor() as cur:
        cur.execute('select version from supabase_migrations.schema_migrations where version=%s', (version,))
        assert cur.fetchone() is None, 'Migration is already recorded; inspect rather than repeat.'
        before, history_before = snapshot(cur)
        assert len(before) == 922, 'Unexpected catalog size.'
        cur.execute(sql)
        after, history_after = snapshot(cur)
        assert stable_catalog(before) == stable_catalog(after), 'Catalog identity or printed content changed.'
        assert history_before == history_after, 'Learning history counts changed during deployment.'
        changes = [old['id'] for old, new in zip(before, after) if old['reference_text'] != new['reference_text']]
        assert all(row['takhti_number'] <= 3 for row in after if row['id'] in changes)
        assert next(row['reference_text'] for row in after if row['id'] == 'takhti_3/takhti3_page_1/r01_c01-0') == 'أَلِف لَام مِيم'
        cur.execute('insert into supabase_migrations.schema_migrations(version,name,statements) values(%s,%s,%s)',
                    (version, 'correct_qaida_reading_references', [sql]))

report = {
    'verified_at_utc': datetime.now(timezone.utc).isoformat(),
    'project': project, 'connection': 'TLS', 'applied_version': version,
    'migration_sha256': hashlib.sha256(sql.encode()).hexdigest(),
    'catalog_rows': len(after), 'changed_reference_rows': len(changes),
    'catalog_identity_and_printed_content_unchanged': True,
    'learning_history_counts_unchanged': history_before == history_after,
    'historical_reference_snapshots_rewritten': False,
    'edge_function_change_required': False,
}
(root / 'docs/evidence/reading-reference-deployment.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
print(json.dumps(report, indent=2))
