import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
const require = createRequire(new URL('../tmp/modal-migration-check/package.json',import.meta.url));
const { PGlite } = require('@electric-sql/pglite');
const { pgcrypto } = require('@electric-sql/pglite/contrib/pgcrypto');
const db = new PGlite({extensions:{pgcrypto}});
const root=process.cwd();
await db.exec(`set time zone 'UTC'; create role anon; create role authenticated; create role service_role bypassrls;
create role supabase_auth_admin; create role supabase_storage_admin; create role supabase_admin;
create schema auth;create schema storage;create schema extensions;
create table auth.users(id uuid primary key,instance_id uuid,aud text,role text,email text,encrypted_password text,
 raw_app_meta_data jsonb default '{}',raw_user_meta_data jsonb default '{}',created_at timestamptz default now(),updated_at timestamptz default now());
create table auth.sessions(id uuid primary key,user_id uuid references auth.users(id) on delete cascade);
create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}')$$;
create function auth.uid() returns uuid language sql stable as $$select nullif(auth.jwt()->>'sub','')::uuid$$;
create function auth.role() returns text language sql stable as $$select auth.jwt()->>'role'$$;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text,owner uuid,metadata jsonb,created_at timestamptz default now(),updated_at timestamptz default now());
alter table storage.objects enable row level security;
create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
grant usage on schema public,auth,storage,extensions to anon,authenticated,service_role;
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant select,insert,update,delete on tables to authenticated;
alter default privileges in schema storage grant all on tables to service_role;
grant all on storage.objects,storage.buckets to service_role;
`);

const dir=path.join(root,'supabase/migrations');
const returningParent='11000000-0000-0000-0000-000000000010';
const returningChild='22000000-0000-0000-0000-000000000010';
const formerFinalPlan='33000000-0000-0000-0000-000000000010';
let previousCatalog;
const splitChild = '22000000-0000-0000-0000-000000000013';
const splitPlan = '33000000-0000-0000-0000-000000000013';
let splitCatalog;
for(const file of fs.readdirSync(dir).filter(x=>x.endsWith('.sql')).sort()) {
 try {
  if(file.startsWith('20261014120433_')) await db.query(`insert into auth.users(id,email) values('00000000-0000-0000-0000-000000000123','tzay9002@gmail.com')`);
  if(file.endsWith('_extend_takhti_curriculum.sql')) {
   previousCatalog=(await db.query('select catalog_id from qari_private.published_configuration')).rows[0].catalog_id;
   await db.query("insert into auth.users(id,email) values($1,'returning@example.invalid')",[returningParent]);
   await db.query('insert into auth.sessions(id,user_id) values($1,$1)',[returningParent]);
   await db.query("insert into public.children(id,parent_id,display_name,current_takhti) values($1,$2,'Returning learner',10)",[returningChild,returningParent]);
   await db.query(`with routine as (
     insert into public.child_study_routines(child_id,parent_id,study_days,session_time,session_minutes)
       values($1,$2,array[1,2,3,4,5,6,7],'17:00',30) returning id
    ) insert into public.study_plan_items(id,routine_id,child_id,parent_id,takhti_number,lesson_date,session_time,session_minutes,status)
      select $3,id,$1,$2,10,current_date-1,'17:00',30,'completed' from routine`,[returningChild,returningParent,formerFinalPlan]);
   await db.query(`insert into public.lesson_sessions(child_id,parent_id,study_plan_item_id,takhti_number,scheduled_date,status)
     values($1,$2,$3,10,current_date-1,'completed')`,[returningChild,returningParent,formerFinalPlan]);
   await db.query(`insert into public.takhti_completions(child_id,parent_id,study_plan_item_id,takhti_number,completed_items,total_items,evidence_source)
     values($1,$2,$3,10,48,48,'assessment')`,[returningChild,returningParent,formerFinalPlan]);
  }
  if (file.endsWith('_correct_takhti_eleven_and_thirteen.sql')) {
   splitCatalog = (await db.query('select catalog_id from qari_private.published_configuration')).rows[0].catalog_id;
   await db.query("insert into public.children(id,parent_id,display_name,current_takhti) values($1,$2,'Takhti 13 learner',13)",[splitChild,returningParent]);
   await db.query(`with routine as (
     insert into public.child_study_routines(child_id,parent_id,study_days,session_time,session_minutes)
       values($1,$2,array[1,2,3,4,5,6,7],'17:00',30) returning id
    ) insert into public.study_plan_items(id,routine_id,child_id,parent_id,takhti_number,lesson_date,session_time,session_minutes,status)
       select $3,id,$1,$2,13,current_date,'17:00',30,'scheduled' from routine`,[splitChild,returningParent,splitPlan]);
   await db.query(`insert into public.lesson_sessions(child_id,parent_id,study_plan_item_id,takhti_number,scheduled_date,status,scheduled_item_ids,current_item_id)
     values($1,$2,$3,13,current_date,'in_progress',array['takhti_13/item_026-0'],'takhti_13/item_026-0')`,[splitChild,returningParent,splitPlan]);
  }
  await db.exec(fs.readFileSync(path.join(dir,file),'utf8').replace(/\r\n/g,'\n'));
 }
 catch(e) { console.error(file,e.message); await db.close(); process.exit(1); }
}
const latestCatalog=(await db.query('select catalog_id from qari_private.published_configuration')).rows[0].catalog_id;
const revisedDisplays = (await db.query(`select display_text, reference_text
  from public.qaida_practice_items
  where id in ('takhti_11/item_028-0', 'takhti_11/item_049-0') order by id`)).rows;
assert.deepEqual(revisedDisplays, [
  { display_text: 'كَـاۡسًا', reference_text: 'كَاۡسًا' },
  { display_text: 'اِقْرَأ', reference_text: 'اِقْرَأْ' },
]);
assert.notEqual(latestCatalog,previousCatalog);
assert.equal((await db.query('select catalog_release_id from public.lesson_sessions where study_plan_item_id=$1',[formerFinalPlan])).rows[0].catalog_release_id,previousCatalog);
assert.equal((await db.query('select current_takhti from public.children where id=$1',[returningChild])).rows[0].current_takhti,11);
await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({sub:returningParent,role:'authenticated',session_id:returningParent})]);
await db.exec('set role authenticated');
const curriculum=(await db.query('select public.learner_curriculum_summary($1) as s',[returningChild])).rows[0].s;
assert.equal(curriculum.takhtis.length,16);
assert.equal(curriculum.takhtis[9].mastered,true);
assert.equal(curriculum.takhtis[12].total_items,55);
assert.equal(curriculum.takhtis[15].total_items,11);
const catalogEnvelope=(await db.query('select public.published_catalog() as c')).rows[0].c;
const currentItems = JSON.parse(catalogEnvelope.manifest_text).items;
assert.equal(currentItems.length,1099);
assert.equal(currentItems.find(item => item.id === 'takhti_13/item_012-0').reference_text, 'قُوَّةٍ');
assert.equal(currentItems.find(item => item.id === 'takhti_13/item_025-0').reference_text, 'نُيَسِّرُهُمُ الۡبَيِّنَةُ');
assert.equal(currentItems.some(item => item.id === 'takhti_13/item_026-0'), false);
assert.ok(catalogEnvelope.target_versions['takhti_16/item_011-0']);
const pinnedSplit = (await db.query('select public.start_lesson_session($1) as s',[splitPlan])).rows[0].s;
assert.equal(pinnedSplit.catalog_release_id, splitCatalog);
assert.equal(pinnedSplit.current_item_id, 'takhti_13/item_026-0');
const pinnedAttempt = (await db.query(
 "select public.prepare_recitation($1,$2,$3,'lesson',$4) as a",
 ['44000000-0000-0000-0000-000000000013',splitPlan,pinnedSplit.current_item_id,splitCatalog],
)).rows[0].a;
assert.equal(pinnedAttempt.expected_text, 'اَلۡبَيِّنَةُ');
await db.query('select public.refresh_study_forecast($1,current_date)',[returningChild]);
const firstPlan=(await db.query(`select id,takhti_number from public.study_plan_items
 where child_id=$1 and status='scheduled' order by lesson_date limit 1`,[returningChild])).rows[0];
assert.equal(firstPlan.takhti_number,11);
const firstSession=(await db.query('select public.start_lesson_session($1) as s',[firstPlan.id])).rows[0].s;
assert.equal(firstSession.current_item_id,'takhti_11/item_001-0');
assert.equal(firstSession.catalog_release_id,latestCatalog);
await db.exec('reset role');
const parent='11000000-0000-0000-0000-000000000001', other='11000000-0000-0000-0000-000000000002';
const child='22000000-0000-0000-0000-000000000001';
await db.query(`insert into auth.users(id,email) values($1,'one@example.invalid'),($2,'two@example.invalid')`,[parent,other]);
await db.query(`insert into auth.sessions(id,user_id) values($1,$1),($2,$2)`,[parent,other]);
await db.query(`insert into public.children(id,parent_id,display_name) values($1,$2,'Learner')`,[child,parent]);
await db.query(`insert into public.child_study_routines(id,child_id,parent_id,study_days,session_time,session_minutes)
 values('33000000-0000-0000-0000-000000000001',$1,$2,array[1,2,3,4,5,6,7],'17:00',30)`,[child,parent]);
await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({sub:parent,role:'authenticated',session_id:parent})]);
await db.exec('set role authenticated');
await db.query("select public.refresh_study_forecast($1,(now() at time zone 'Asia/Karachi')::date)",[child]);
const plan=(await db.query('select id from public.study_plan_items where child_id=$1 order by lesson_date limit 1',[child])).rows[0].id;
const session=(await db.query('select public.start_lesson_session($1) as s',[plan])).rows[0].s;
const item=session.current_item_id;
for(const [i, verdict] of ['uncertain','different','match'].entries()) {
 const id=`44000000-0000-0000-0000-${String(i+1).padStart(12,'0')}`;
 const token=`55000000-0000-0000-0000-${String(i+1).padStart(12,'0')}`;
 const prepared=(await db.query("select public.prepare_recitation($1,$2,$3,'lesson',$4) as a",[id,plan,item,session.catalog_release_id])).rows[0].a;
 await db.exec('reset role');
 await db.query("insert into storage.objects(bucket_id,name,metadata) values('recitation-recordings',$1,'{\"size\":32044}')",[prepared.storage_path]);
 await db.exec('set role authenticated'); await db.query('select public.mark_recitation_uploaded($1)',[id]);
 await db.exec('reset role; set role service_role');
 await db.query('select public.claim_recitation($1,$2,$3)',[id,parent,token]);
 const audioSha256='a'.repeat(64);
 await db.query('select public.seal_recitation_recording($1,$2,$3)',[id,token,audioSha256]);
 const model={status:'ok',item_id:item,verdict,expected_phonemes:'ء',observed_phonemes:verdict==='match'?'ء':'ب',differences:verdict==='match'?[]:[{expected:'ء',observed:'ب'}]};
 const letters=verdict==='match'?[]:[{letter:'ء',makharij_category:'Throat',hint:'Keep the sound clear from the throat.',needs_practice:verdict==='different'}];
 const assessment={provider:'modal_ensemble',weak_letters:verdict==='different'?['ء']:[],makharij_hints:letters.map(x=>x.hint),feedback:'Test feedback',raw:{...model,zipformer:model,combined_verdict:verdict,completion_policy:'either-model-match-v1',target_version:prepared.target_version,assessment_policy_id:prepared.assessment_policy_id,audio_sha256:audioSha256}};
 const result=(await db.query('select public.finalize_recitation($1,$2,$3::jsonb,$4::jsonb) as r',[id,token,JSON.stringify(assessment),JSON.stringify(letters)])).rows[0].r;
 assert.equal(result.passed,verdict==='match'); assert.equal(result.makharij_hints.length,letters.length);
 const saved=(await db.query('select letter_score,detail_source,needs_practice from public.pronunciation_letter_results where result_id=$1',[result.id])).rows;
 assert.equal(saved.length,letters.length);
 if(saved.length) {assert.equal(saved[0].letter_score,null);assert.equal(saved[0].detail_source,'rule_mapped');assert.equal(saved[0].needs_practice,verdict==='different');}
 await db.exec('reset role; set role authenticated');
}
let summary=(await db.query('select public.learner_progress_summary($1,null) as s',[child])).rows[0].s;
assert.equal(summary.assessed_attempts,2);assert.equal(summary.retry_attempts,1);assert.equal(summary.uncertain_attempts,1);assert.equal(summary.passed_attempts,1);
const dashboard=(await db.query("select public.learner_dashboard_summary($1,(now() at time zone 'Asia/Karachi')::date) as s",[child])).rows[0].s;
assert.equal(dashboard.latest_result.provider_payload.combined_verdict,'match');
const metrics=(await db.query('select public.takhti_assessment_metrics($1,1,$2) as s',[child,plan])).rows[0].s;
assert.equal(metrics.current_plan_retry_count,1);
await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({sub:other,role:'authenticated',session_id:other})]);
summary=(await db.query('select public.learner_progress_summary($1,null) as s',[child])).rows[0].s;
assert.equal(summary.assessed_attempts,0);
assert.equal((await db.query('select count(*)::int n from public.pronunciation_letter_results')).rows[0].n,0);
await db.exec('reset role');
const definition=(await db.query("select pg_get_functiondef('public.learner_dashboard_summary(uuid,date)'::regprocedure) as sql")).rows[0].sql;
assert.ok(definition.includes('takhti_number<=16'));
assert.ok(definition.includes('takhti_number=16'));
await db.exec(fs.readFileSync(path.join(dir,'20261013152830_learning_reliability_and_guidance.sql'),'utf8'));
assert.equal((await db.query('select count(*)::int n from public.pronunciation_results')).rows[0].n,3);
console.log('All migrations replayed. Verified old catalog pins, Takhti 10→11 progression, the 16-stage curriculum, and existing assessment history.');
await db.close();
