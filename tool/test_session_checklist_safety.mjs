import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '../tmp/modal-migration-check/node_modules/@electric-sql/pglite/dist/index.js';

const db = new PGlite();
const parent = '10000000-0000-4000-8000-000000000001';
const other = '10000000-0000-4000-8000-000000000002';
const fresh = '20000000-0000-4000-8000-000000000001';
const custom = '20000000-0000-4000-8000-000000000002';
const inactive = '20000000-0000-4000-8000-000000000003';
const session = '30000000-0000-4000-8000-000000000001';
const otherSession = '30000000-0000-4000-8000-000000000002';
const mutation = '40000000-0000-4000-8000-000000000001';
const read = name => readFile(new URL('../supabase/migrations/' + name, import.meta.url), 'utf8');
const definition = (source, name) => {
  const start = source.indexOf(`create function qari_private.${name}(`);
  assert(start >= 0, `Missing guard ${name}`);
  return source.slice(start, source.indexOf('$$;', start) + 3);
};

try {
  await db.exec(`create role anon; create role authenticated; create schema auth; create schema qari_private;
    create table auth.users(id uuid primary key);
    create table auth.sessions(id uuid primary key,user_id uuid references auth.users(id));
    create table qari_private.account_restrictions(user_id uuid primary key,suspended boolean default false);
    create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}')$$;
    create function auth.uid() returns uuid language sql stable as $$select (auth.jwt()->>'sub')::uuid$$;
    create table public.profiles(id uuid primary key references auth.users(id));
    create table public.children(id uuid primary key,parent_id uuid references public.profiles(id),unique(id,parent_id));
    create table public.study_plan_items(id uuid primary key);
    create function public.set_updated_at() returns trigger language plpgsql as $$begin new.updated_at=now();return new;end$$;
    grant usage on schema auth,qari_private to authenticated,anon;
    insert into auth.users values('${parent}'),('${other}');
    insert into public.profiles values('${parent}'),('${other}');
    insert into public.children values('${fresh}','${parent}'),('${custom}','${parent}'),('${inactive}','${parent}');
    insert into auth.sessions values('${session}','${parent}'),('${otherSession}','${other}');`);
  await db.exec(await read('20260430020000_create_lesson_preparation.sql'));
  const foundation = await read('20261017090516_management_console_foundation.sql');
  await db.exec(definition(foundation, 'account_active') + definition(foundation, 'current_session_active'));
  await db.exec(definition(await read('20261017091122_management_console_learning_integration.sql'), 'assert_parent_session'));
  await db.exec(`revoke all on function qari_private.account_active(uuid),qari_private.assert_parent_session() from public,anon,authenticated;
    revoke all on function qari_private.current_session_active() from public,anon;
    grant execute on function qari_private.current_session_active() to authenticated;
    create policy console_account_active on public.child_checklist_items as restrictive for all to authenticated
      using((select qari_private.current_session_active())) with check((select qari_private.current_session_active()));`);
  await db.exec(await read('20261022125742_explore_personal_state.sql'));
  await db.exec(await read('20261029124842_session_checklist_safety.sql'));

  const actor = async (id, sid, role = 'authenticated') => {
    await db.exec(`reset role;set role ${role};`);
    await db.query("select set_config('request.jwt.claims',$1,false)", [JSON.stringify({sub:id,session_id:sid})]);
  };
  const checklist = child => db.query('select * from public.lesson_checklist_items($1)', [child]).then(value => value.rows);
  const change = () => db.query("select public.explore_apply_change($1,'saved','quran:1:1','{\"saved\":true}',0,null) as value", [mutation]).then(value => value.rows[0].value);

  await actor(parent, session);
  const [first, concurrent] = await Promise.all([checklist(fresh), checklist(fresh)]);
  const expected = ['Wudu completed','Qaida is ready','Quiet place selected','Sitting properly','Parent is nearby'];
  assert.deepEqual(first.map(row => row.label), expected);
  assert.deepEqual(concurrent.map(row => row.id), first.map(row => row.id));
  assert.deepEqual((await checklist(fresh)).map(row => row.id), first.map(row => row.id));
  assert.equal((await db.query('select count(*)::integer as count from public.child_checklist_items where child_id=$1', [fresh])).rows[0].count, 5);
  await db.query("insert into public.child_checklist_items(parent_id,child_id,label,sort_order,is_active) values($1,$2,'Parent custom',9,true),($1,$2,'Parent custom',10,true),($1,$2,'Old choice',1,false),($1,$3,'Deactivated',1,false)", [parent,custom,inactive]);
  const customized = await checklist(custom);
  assert.deepEqual(customized.map(row => row.label), ['Parent custom','Parent custom']);
  await db.query("update public.child_checklist_items set label='Changed by parent' where id=$1", [customized[0].id]);
  assert.equal((await checklist(custom))[0].label, 'Changed by parent');
  assert.deepEqual(await checklist(inactive), []);
  assert.equal((await db.query('select count(*)::integer as count from public.child_checklist_items where child_id=$1', [inactive])).rows[0].count, 1);
  const saved = await change();
  assert.equal(saved.row.revision, 1);
  assert.deepEqual(await change(), saved);

  await actor(other, otherSession);
  await assert.rejects(() => checklist(fresh), /Learner is unavailable/);
  assert.equal((await db.query('select * from public.explore_state')).rows.length, 0);
  assert.equal((await db.query('select * from public.explore_mutations')).rows.length, 0);
  await assert.rejects(() => db.query("insert into public.explore_state(parent_id,kind,entry_key,value) values($1,'saved','foreign','{}')", [parent]), /row-level security/);

  for (const scenario of ['revoked','suspended','foreign-session']) {
    await db.exec('reset role');
    if (scenario === 'revoked') await db.query('delete from auth.sessions where id=$1', [session]);
    if (scenario === 'suspended') {
      await db.query('insert into auth.sessions values($1,$2)', [session,parent]);
      await db.query('insert into qari_private.account_restrictions values($1,true)', [parent]);
    }
    if (scenario === 'foreign-session') await db.query('delete from qari_private.account_restrictions where user_id=$1', [parent]);
    await actor(parent, scenario === 'foreign-session' ? otherSession : session);
    assert.equal((await db.query('select * from public.explore_state')).rows.length, 0, scenario);
    assert.equal((await db.query('select * from public.explore_mutations')).rows.length, 0, scenario);
    await assert.rejects(change, /row-level security/, scenario);
    await assert.rejects(() => db.query("insert into public.explore_mutations(parent_id,mutation_id,result) values($1,gen_random_uuid(),'{}')", [parent]), /row-level security/, scenario);
    assert.equal((await db.query("update public.explore_state set value='{}' where parent_id=$1 returning *", [parent])).rows.length, 0, scenario);
    await assert.rejects(() => checklist(fresh), /Sign in again/, scenario);
  }
  await actor(parent, session);
  assert.deepEqual(await change(), saved);
  assert.equal((await checklist(fresh)).length, 5);
  await db.exec('reset role');
  await db.exec(await read('20261029124926_tasbih_batch_deltas.sql'));
  await actor(parent, session);
  const batch = '40000000-0000-4000-8000-000000000002';
  const count = () => db.query("select public.explore_apply_change($1,'counter','session','{}',0,1000) as value", [batch]).then(value => value.rows[0].value);
  assert.equal((await count()).row.value.count, 1000);
  assert.equal((await count()).row.value.count, 1000);
  await actor(parent, otherSession);
  await assert.rejects(count, /Authentication required/);
  assert.equal((await db.query('select * from public.explore_mutations')).rows.length, 0);
  await actor(null, null, 'anon');
  await assert.rejects(() => db.query('select * from public.explore_state'), /permission denied/);
  await assert.rejects(change, /permission denied/);
  await assert.rejects(() => checklist(fresh), /permission denied/);
  console.log('PASS: active/revoked/suspended/foreign Explore sessions, cached receipt denial, atomic checklist seeding, and preserved custom/inactive choices.');
} finally {
  await db.close();
}
