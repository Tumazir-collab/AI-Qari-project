import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
const require = createRequire(new URL('../tmp/modal-migration-check/package.json', import.meta.url));
const { PGlite } = require('@electric-sql/pglite');
const { pgcrypto } = require('@electric-sql/pglite/contrib/pgcrypto');
const db = new PGlite({ extensions: { pgcrypto } });
await db.exec(`set time zone 'UTC'; create role anon; create role authenticated; create role service_role bypassrls;
create role supabase_auth_admin; create role supabase_storage_admin; create role supabase_admin;
create schema auth;create schema storage;create schema extensions;
create table auth.users(id uuid primary key,instance_id uuid,aud text,role text,email text,encrypted_password text,
 raw_app_meta_data jsonb default '{}',raw_user_meta_data jsonb default '{}',created_at timestamptz default now(),updated_at timestamptz default now());
create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}')$$;
create function auth.uid() returns uuid language sql stable as $$select nullif(auth.jwt()->>'sub','')::uuid$$;
create function auth.role() returns text language sql stable as $$select auth.jwt()->>'role'$$;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text,owner uuid,metadata jsonb,created_at timestamptz default now(),updated_at timestamptz default now());
create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
grant usage on schema public,auth,storage,extensions to anon,authenticated,service_role;
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant select,insert,update,delete on tables to authenticated;
alter default privileges in schema storage grant all on tables to service_role;
grant all on storage.objects,storage.buckets to service_role;`);

const dir = path.join(process.cwd(), 'supabase/migrations');
const files = fs.readdirSync(dir).filter(x => x.endsWith('.sql')).sort();
const migration = files.find(x => x.endsWith('_openai_decision_scoring.sql'));
const exceptionsMigration = files.find(x => x.endsWith('_pronunciation_exceptions.sql'));
assert.ok(migration && exceptionsMigration);
for (const file of files.filter(x => x < migration)) {
  try { await db.exec(fs.readFileSync(path.join(dir, file), 'utf8')); }
  catch (error) { throw new Error(`${file}: ${error.message}`); }
}
const parent = '11000000-0000-0000-0000-000000000001', other = '11000000-0000-0000-0000-000000000002';
const child = '22000000-0000-0000-0000-000000000001';
await db.query(`insert into auth.users(id,email) values($1,'one@example.invalid'),($2,'two@example.invalid')`, [parent, other]);
await db.query(`insert into public.children(id,parent_id,display_name) values($1,$2,'Learner')`, [child, parent]);
await db.query(`insert into public.child_study_routines(id,child_id,parent_id,study_days,session_time,session_minutes)
 values('33000000-0000-0000-0000-000000000001',$1,$2,array[1,2,3,4,5,6,7],'17:00',30)`, [child, parent]);
await db.query("select set_config('request.jwt.claims',$1,false)", [JSON.stringify({ sub: parent, role: 'authenticated' })]);
await db.exec('set role authenticated');
await db.query("select public.refresh_study_forecast($1,(now() at time zone 'Asia/Karachi')::date)", [child]);
const plan = (await db.query('select id from public.study_plan_items where child_id=$1 order by lesson_date limit 1', [child])).rows[0].id;
// Multiple items keep all score boundaries in one session.
await db.exec('reset role');
const items = (await db.query('select id from public.qaida_practice_items where takhti_number=1 order by item_order limit 10')).rows.map(x => x.id);
const session = { id: '33000000-0000-0000-0000-000000000002' };
await db.query(`insert into public.lesson_sessions(id,parent_id,child_id,study_plan_item_id,takhti_number,scheduled_date,scheduled_item_ids,current_item_id,status,started_at)
 values($1,$2,$3,$4,1,current_date,$5,$6,'in_progress',now())`, [session.id, parent, child, plan, items, items[0]]);
let sequence = 0;
async function finalize({ score, exact = false, unavailable = false, policy = 'either-model-or-scored-match-v2',
  expected = 'ءَلِف', observed = 'بَلِف', rule } = {}) {
  await db.exec('reset role');
  const item = (await db.query('select current_item_id from public.lesson_sessions where id=$1', [session.id])).rows[0].current_item_id;
  const n = String(++sequence).padStart(12, '0');
  const id = `44000000-0000-0000-0000-${n}`, token = `55000000-0000-0000-0000-${n}`;
  await db.exec('set role authenticated');
  const prepared = (await db.query('select public.prepare_recitation($1,$2,$3) as a', [id, plan, item])).rows[0].a;
  await db.exec('reset role');
  await db.query("insert into storage.objects(bucket_id,name,metadata) values('recitation-recordings',$1,'{\"size\":32044}')", [prepared.storage_path]);
  await db.exec('set role authenticated');
  await db.query('select public.mark_recitation_uploaded($1)', [id]);
  await db.exec('reset role; set role service_role');
  await db.query('select public.claim_recitation($1,$2,$3)', [id, parent, token]);
  const model = { status: 'ok', item_id: item, verdict: exact ? 'match' : 'different',
    expected_phonemes: expected, observed_phonemes: exact ? expected : observed,
    differences: exact ? [] : [{ expected: 'ء', observed: 'ب' }] };
  const raw = { ...model, zipformer: model, completion_policy: policy, combined_verdict: exact ? 'match' : 'different' };
  if (score !== undefined) raw.decision = { status: 'ok', provider: 'openai_decisions', model: 'gpt-6-luna', rubric: 'qaida-phonetic-match-v1', score };
  if (rule) raw.decision = { status: 'ok', provider: 'app_exception', rubric: 'qaida-pronunciation-exceptions-v1', rule, score: score ?? 70 };
  if (unavailable) raw.decision = { status: 'unavailable' };
  const assessment = { provider: 'modal_ensemble', passed: !(exact || score >= 70), weak_letters: ['ء'], feedback: 'Synthetic feedback', raw };
  const result = (await db.query("select public.finalize_recitation($1,$2,$3::jsonb,'[]') as r", [id, token, JSON.stringify(assessment)])).rows[0].r;
  return { result, item };
}
const old = (await finalize({ policy: 'either-model-match-v1' })).result;
const counts = (await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n;
await db.exec('reset role');
await db.exec(fs.readFileSync(path.join(dir, migration), 'utf8'));
assert.equal((await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n, counts);
assert.deepEqual((await db.query('select provider_payload from public.pronunciation_results where id=$1', [old.id])).rows[0].provider_payload, old.provider_payload);

const oldDecision = (await finalize({ score: 70, policy: 'either-model-or-openai-score-v1' })).result;
await db.exec('reset role');
const beforeExceptions = (await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n;
await db.exec(fs.readFileSync(path.join(dir, exceptionsMigration), 'utf8'));
assert.equal((await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n, beforeExceptions);
for (const historical of [old, oldDecision]) {
  const retained = (await db.query('select passed,provider_payload from public.pronunciation_results where id=$1', [historical.id])).rows[0];
  assert.equal(retained.passed, historical.passed);
  assert.deepEqual(retained.provider_payload, historical.provider_payload);
}

for (const score of [0, 49.99, 50, 69.99, 70, 100]) {
  const { result, item } = await finalize({ score });
  assert.equal(result.passed, score >= 70, `score ${score}`);
  assert.equal(result.provider_payload.decision.score, score);
  assert.equal(result.provider_payload.combined_verdict, score >= 70 ? 'match' : 'different');
  assert.equal(result.accuracy_score, null); assert.equal(result.pronunciation_score, null);
  await db.exec('reset role; set role authenticated');
  if (score >= 70) {
    const finished = (await db.query('select public.complete_lesson_item($1,$2,$3) as s', [session.id, item, result.id])).rows[0].s;
    assert.ok(finished.completed_item_ids.includes(item), 'Passing score must allow actual lesson progression');
    const dashboard = (await db.query("select public.learner_dashboard_summary($1,(now() at time zone 'Asia/Karachi')::date) as s", [child])).rows[0].s;
    assert.equal(dashboard.latest_result.provider_payload.decision.score, score);
  } else {
    await assert.rejects(db.query('select public.complete_lesson_item($1,$2,$3)', [session.id, item, result.id]), error => error.code === '42501');
    assert.equal((await db.query('select current_item_id from public.lesson_sessions where id=$1', [session.id])).rows[0].current_item_id, item);
  }
}
const uncertainty = (await finalize({ unavailable: true })).result;
assert.equal(uncertainty.passed, false);
assert.equal(uncertainty.provider_payload.combined_verdict, 'uncertain');
await assert.rejects(finalize({ score: 101 }), error => error.code === '42501');
await assert.rejects(finalize({ score: '100' }), error => error.code === '42501');
assert.equal((await finalize({ exact: true, unavailable: true })).result.passed, true);
assert.equal((await finalize({ score: 100, policy: 'either-model-match-v1' })).result.passed, false, 'Old policy must ignore a decision');
assert.equal((await finalize({ score: 70, policy: 'either-model-or-openai-score-v1' })).result.passed, true, 'The first scoring policy remains compatible');

await db.exec('reset role');
await db.query('update public.lesson_sessions set current_item_id=$1 where id=$2', ['takhti-1-thaa-0', session.id]);
for (const [expected, observed, rule] of [
  ['ثَاا', 'سَاا', 'thaa-seen'], ['یَاا', 'ےَاا', 'yeh-forms'],
  ['ےَاا', 'یَاا', 'yeh-forms'], ['يَاا', 'یَاا', 'yeh-forms'],
]) {
  const { result, item } = await finalize({ expected, observed, rule });
  assert.equal(result.passed, true);
  assert.equal(result.provider_payload.decision.score, 70);
  assert.equal(result.provider_payload.decision.provider, 'app_exception');
  assert.equal(result.provider_payload.combined_verdict, 'match');
  assert.deepEqual(result.weak_letters, []);
  await db.exec('reset role; set role authenticated');
  const completed = (await db.query('select public.complete_lesson_item($1,$2,$3) as s', [session.id, item, result.id])).rows[0].s;
  assert.ok(completed.completed_item_ids.includes(item), 'Exception must unlock real lesson completion');
  const dashboard = (await db.query("select public.learner_dashboard_summary($1,(now() at time zone 'Asia/Karachi')::date) as s", [child])).rows[0].s;
  assert.equal(dashboard.latest_result.provider_payload.decision.provider, 'app_exception');
  assert.equal(dashboard.latest_result.provider_payload.decision.score, 70);
}
for (const invalid of [
  { rule: 'thaa-seen', expected: 'ثَاا', observed: 'صَاا' },
  { rule: 'yeh-forms', expected: 'یَاا', observed: 'ےَا' },
  { rule: 'yeh-forms', expected: 'یَاا', observed: 'ےَاا', score: 100 },
  { rule: 'yeh-forms', expected: 'بِی', observed: 'بَے' },
  { rule: 'unapproved', expected: 'یَاا', observed: 'ےَاا' },
]) await assert.rejects(finalize(invalid), error => error.code === '42501');

await db.exec('reset role; set role service_role');
const thaa = { item_id: 'takhti-1-thaa-0', status: 'ok', verdict: 'different', expected_phonemes: 'ثَاا', observed_phonemes: 'سَاا' };
const exception = { status: 'ok', provider: 'app_exception', rubric: 'qaida-pronunciation-exceptions-v1', rule: 'thaa-seen', score: 70 };
for (const [raw, expectedScore] of [
  [{ ...thaa, decision: exception }, 70],
  [{ ...thaa, status: 'unavailable', zipformer: thaa, decision: exception }, 70],
  [{ ...thaa, status: 'unavailable', zipformer: { ...thaa, item_id: 'foreign' }, decision: exception }, null],
  [{ ...thaa, status: 'unavailable', zipformer: { ...thaa, status: 'unavailable' }, decision: exception }, null],
  [{ ...thaa, item_id: 'other', decision: exception }, null],
  [{ ...thaa, decision: { ...exception, score: 'not-number' } }, null],
]) {
  const parsed = (await db.query('select qari_private.assessment_sound_score($1::jsonb) as score', [JSON.stringify(raw)])).rows[0].score;
  assert.equal(parsed === null ? null : Number(parsed), expectedScore);
}
await db.exec('reset role');
assert.equal((await db.query("select count(*)::int n from public.learner_reward_events where kind='daily_effort'")).rows[0].n, 1);
await db.query("select set_config('request.jwt.claims',$1,false)", [JSON.stringify({ sub: other, role: 'authenticated' })]);
await db.exec('set role authenticated');
assert.equal((await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n, 0);
await assert.rejects(db.query("select public.finalize_recitation(gen_random_uuid(),gen_random_uuid(),'{}','[]')"), error => error.code === '42501');
await assert.rejects(db.query("select qari_private.assessment_sound_score('{}')"), error => error.code === '42501');
console.log('Database checks passed: exception progression, invalid/foreign exception rejection, 70% boundary, exact matches, old-policy/history preservation, reward idempotency and parent isolation.');
await db.close();
