// npm install --prefix build/takhti7-sql-test --no-save --package-lock=false @electric-sql/pglite
// node --test tool/verify_takhti_seven_migration.mjs
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {test} from 'node:test';
import {PGlite} from '../build/takhti7-sql-test/node_modules/@electric-sql/pglite/dist/index.js';

const migration = await readFile(new URL('../supabase/migrations/20261016151038_separate_takhti_seven_vowels.sql', import.meta.url), 'utf8');
const seed = await readFile(new URL('../supabase/migrations/20260905075154_seed_practice_catalog.sql', import.meta.url), 'utf8');
const corrections = await readFile(new URL('../supabase/migrations/20260919090000_limit_curriculum_to_takhti_10.sql', import.meta.url), 'utf8');
const references = JSON.parse(await readFile(new URL('../services/pronunciation/takhti_1_10_references.json', import.meta.url), 'utf8'));
const first = 't7_p1_r1_i1-0';
const skipped = 't7_p1_r1_i2-0';

async function fixture() {
  const db = new PGlite();
  await db.exec(`
    create table public.qaida_practice_items (
      id text primary key, lesson_item_id text not null, takhti_number integer not null,
      item_order integer not null, display_text text not null, reference_text text not null,
      unique(takhti_number,item_order));
    create table public.recitation_attempts (
      id text primary key, practice_item_id text references public.qaida_practice_items(id),
      status text, processing_until timestamptz, processing_token uuid, error_message text,
      expected_text text, audio_path text);
    create table public.lesson_sessions (
      id text primary key, takhti_number integer, status text, scheduled_item_ids text[],
      skipped_item_ids text[], completed_item_ids text[], current_item_id text);
    create table public.qaida_item_progress (
      parent_id text, child_id text, study_plan_item_id text, takhti_number integer,
      item_id text, status text, attempts_count integer, skipped_at timestamptz,
      result_id text, unique(study_plan_item_id,item_id,parent_id));
    create view public.learner_skipped_items as select * from public.qaida_item_progress where status='skipped';
  `);
  await db.exec(seed);
  const correctedCatalog = corrections.match(/update public\.qaida_practice_items as item[\s\S]*?;/);
  assert.ok(correctedCatalog);
  await db.exec(correctedCatalog[0]);
  await db.exec(`
    insert into recitation_attempts values
      ('assessed','${first}','assessed',null,null,null,'بٰٖٗ','saved/recording.wav'),
      ('pending','${first}','pending',null,null,null,'بٰٖٗ','pending/recording.wav');
    insert into qaida_item_progress values
      ('parent','child','plan',7,'${first}','completed',1,null,'real-result'),
      ('parent','child','plan',7,'${skipped}','skipped',1,'2026-10-15',null);
    insert into lesson_sessions values
      ('active',7,'in_progress',array['${first}','${skipped}','t7_p1_r1_i3-0'],
        array['${skipped}'],array['${first}'],'t7_p1_r1_i3-0'),
      ('history',7,'completed',array['${first}'],array[]::text[],array['${first}'],null),
      ('other',6,'in_progress',array['other-item'],array[]::text[],array[]::text[],'other-item');
  `);
  return db;
}

test('99 independent targets preserve history, skips, other Takhtis and active queues', async () => {
  const db = await fixture();
  try {
    const others = (await db.query('select * from qaida_practice_items where takhti_number<>7 order by id')).rows;
    const sessions = (await db.query("select * from lesson_sessions where id<>'active' order by id")).rows;
    const progress = (await db.query('select * from qaida_item_progress order by item_id')).rows;
    await db.exec(migration);
    const items = (await db.query('select * from qaida_practice_items where takhti_number=7 order by item_order')).rows;
    assert.equal(items.length, 99);
    assert.deepEqual(items.slice(0, 3).map(item => item.display_text), ['بٰ', 'بٖ', 'بٗ']);
    for (const [index, item] of items.entries()) {
      assert.equal(item.item_order, index);
      assert.equal(references[item.id]?.text, item.reference_text);
      assert.equal(item.id, `${item.lesson_item_id}-0`);
    }
    assert.deepEqual((await db.query('select * from qaida_practice_items where takhti_number<>7 order by id')).rows, others);
    assert.deepEqual((await db.query("select * from lesson_sessions where id<>'active' order by id")).rows, sessions);
    const active = (await db.query("select * from lesson_sessions where id='active'")).rows[0];
    assert.deepEqual(active.scheduled_item_ids, items.slice(0, 9).map(item => item.id));
    assert.deepEqual(active.skipped_item_ids, items.slice(3, 6).map(item => item.id));
    assert.deepEqual(active.completed_item_ids, [first]);
    assert.equal(active.current_item_id, items[0].id);
    const attempts = (await db.query('select * from recitation_attempts order by id')).rows;
    assert.equal(attempts[0].status, 'assessed');
    assert.equal(attempts[0].audio_path, 'saved/recording.wav');
    assert.equal(attempts[1].status, 'failed');
    assert.ok(attempts.every(item => item.practice_item_id === null && item.expected_text === 'بٰٖٗ'));
    assert.deepEqual((await db.query('select * from qaida_item_progress where item_id=$1 or item_id=$2 order by item_id', [first, skipped])).rows, progress);
    const skips = (await db.query('select * from qaida_item_progress where item_id=any($1::text[]) order by item_id', [active.skipped_item_ids])).rows;
    assert.equal(skips.length, 3);
    assert.ok(skips.every(item => item.status === 'skipped' && item.result_id === null && item.attempts_count === 0));
  } finally {
    await db.close();
  }
});

for (const [name, change, error] of [
  ['an unknown catalog', "update qaida_practice_items set display_text='unexpected' where id='t7_p1_r1_i1-0'", /catalog differs/],
  ['an assessment still running', "update recitation_attempts set status='submitted',processing_until=now()+interval '5 minutes' where id='pending'", /active Takhti 7 assessment/],
  ['an invalid active queue', "update lesson_sessions set scheduled_item_ids=array['unknown'] where id='active'", /queue cannot be converted safely/],
]) {
  test(`migration rolls back for ${name}`, async () => {
    const db = await fixture();
    try {
      await db.exec(change);
      await assert.rejects(db.exec(migration), error);
      await db.exec('rollback');
      assert.equal((await db.query('select count(*)::int as count from qaida_practice_items where takhti_number=7')).rows[0].count, 33);
      assert.equal((await db.query("select practice_item_id from recitation_attempts where id='assessed'")).rows[0].practice_item_id, first);
    } finally {
      await db.close();
    }
  });
}
