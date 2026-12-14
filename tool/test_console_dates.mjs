// Requires Node 22.18+ and the local PGlite build.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PGlite } from '../build/explore-sql/node_modules/@electric-sql/pglite/dist/index.js';
import { csv } from '../supabase/functions/admin-operation/exports.ts';

const db = new PGlite();
const migration = name => readFile(new URL('../supabase/migrations/' + name, import.meta.url), 'utf8');
async function installFunction(file, name) {
  const source = await migration(file);
  const start = source.indexOf('create function qari_private.' + name + '(');
  assert.ok(start >= 0);
  const end = source.indexOf('$$;', start);
  assert.ok(end > start);
  await db.exec(source.slice(start, end + 3));
}
async function list(resource, since, page = 1, pageSize = 50) {
  const result = await db.query('select qari_private.console_list($1, null, $2, null, $3, null, null, null, $4) as page', [resource, page, since, pageSize]);
  return result.rows[0].page;
}

try {
  await db.exec(`
    create schema qari_private;
    create function qari_private.require_console(text[], boolean) returns void language sql as $$ select $$;
    create table qari_private.admin_operations(id uuid primary key default gen_random_uuid(), action text,
      subject_id uuid, status text, failure_code text, revision int, created_at timestamptz, updated_at timestamptz, parameters jsonb);
    create table public.qaida_practice_items(id text primary key, display_text text, takhti_number integer);
    create table public.recitation_attempts(id uuid primary key default gen_random_uuid(), child_id uuid, practice_item_id text, status text, created_at timestamptz);
    create table qari_private.learner_consents(child_id uuid, model_training boolean);
    create table qari_private.assessment_reviews(id uuid, attempt_id uuid, revision integer, decision text, created_at timestamptz);
    create function qari_private.effective_result(uuid) returns jsonb language sql as $$ select '{"effective_verdict":"correct"}'::jsonb $$;
  `);
  await installFunction('20261017092656_management_console_queries.sql', 'report_rows');
  await installFunction('20261017100034_management_console_release_controls.sql', 'export_report');
  await installFunction('20261209111401_simplify_console_paging_and_retire_scoring_exceptions.sql', 'console_list');

  const midnight = '2026-11-29T00:00:00+05:00';
  await db.query(`insert into qari_private.admin_operations(action, status, created_at)
    select 'check', 'completed', $1::timestamptz + n * interval '1 second' from generate_series(-1,50) n`, [midnight]);
  const first = await list('operations', midnight);
  const second = await list('operations', midnight, 2);
  assert.equal(first.total, 51);
  assert.equal(first.rows.length, 50);
  assert.equal(first.has_more, true);
  assert.equal(second.total, 51);
  assert.equal(second.has_more, false);
  assert.equal(second.rows.length, 1);
  assert.equal(new Date(second.rows[0].created_at).getTime(), Date.parse(midnight));
  assert.equal(new Set([...first.rows, ...second.rows].map(row => row.id)).size, 51);
  assert.equal((await list('operations', null)).total, 52);
  for (const size of [5, 10]) {
    const page = await list('operations', midnight, 2, size);
    assert.deepEqual(page.rows, first.rows.slice(size, 2 * size));
    assert.equal(page.total, 51);
  }
  assert.deepEqual(await list('operations', midnight, 12, 5), { rows: [], total: 51, has_more: false });

  await db.exec("insert into public.qaida_practice_items values ('word', 'Example', 2)");
  await db.query(`insert into public.recitation_attempts(practice_item_id, status, created_at)
    select 'word', 'assessed', $1::timestamptz + n * interval '1 second' from generate_series(-1,1) n`, [midnight]);
  const { rows: [operation] } = await db.query(`insert into qari_private.admin_operations(action, status, parameters)
    values ('export_report', 'running', jsonb_build_object('since', $1::text)) returning id`, [midnight]);
  const report = await list('reports', midnight);
  assert.equal(report.rows[0].recordings, 2);
  assert.equal(report.rows[0].accepted, 2);
  assert.equal((await list('reports', null)).rows[0].recordings, 3);
  const { rows: [exported] } = await db.query('select qari_private.export_report($1) as data', [operation.id]);
  assert.deepEqual(exported.data.rows, report.rows);
  const [header, row] = csv(exported.data.rows).split('\r\n').map(line => line.split(','));
  assert.equal(row[header.indexOf('"recordings"')], '"2"');
  console.log('PASS: Karachi midnight, operations pagination and totals, report rows and CSV counts.');
} finally {
  await db.close();
}
