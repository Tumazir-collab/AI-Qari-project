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
create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
grant usage on schema public,auth,storage,extensions to anon,authenticated,service_role;
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant select,insert,update,delete on tables to authenticated;
alter default privileges in schema storage grant all on tables to service_role;
grant all on storage.objects,storage.buckets to service_role;
`);
const dir=path.join(root,'supabase/migrations');const files=fs.readdirSync(dir).filter(x=>x.endsWith('.sql')).sort();
const target=files.find(x=>x.endsWith('_remove_azure_use_modal_assessments.sql'));
assert.ok(target, 'Missing the Modal assessment migration');
function applyMigration(file) {
  const sql = fs.readFileSync(path.join(dir, file), 'utf8').replace(/\r\n/g, '\n');
  return db.exec(sql);
}
let n=0;
for(const file of files.filter(x=>x<target)){
 try{await applyMigration(file);n++;}
 catch(e){console.log('Baseline migration failed:',file,e.message);await db.close();process.exit(1);}
}
console.log('Baseline migrations replayed:',n);
await db.exec(`insert into auth.users(id,email,raw_user_meta_data) values('11000000-0000-0000-0000-000000000001','dev-test@example.invalid','{"full_name":"Test Parent"}');
insert into public.children(id,parent_id,display_name,current_takhti,learning_started) values('22000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001','Test Learner',3,true);
insert into public.child_study_routines(id,child_id,parent_id,study_days,session_time,session_minutes) values('33000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001',array[1,2,3,4,5,6,7],'17:00',30);`);
// Seed pre-migration progress and rewards.
const priorItem=(await db.query('select id,lesson_item_id,reference_text from public.qaida_practice_items where takhti_number=3 order by item_order limit 1')).rows[0];
const priorPlan='44000000-0000-0000-0000-000000000001', priorAttempt='44100000-0000-0000-0000-000000000001', priorResult='44200000-0000-0000-0000-000000000001';
await db.query(`insert into public.study_plan_items(id,routine_id,child_id,parent_id,takhti_number,lesson_date,session_time,session_minutes,reminder_minutes_before,status)
 values($1,'33000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001',3,current_date,'17:00',30,30,'completed')`,[priorPlan]);
await db.query(`insert into public.recitation_attempts(id,parent_id,child_id,study_plan_item_id,lesson_item_id,practice_item_id,expected_text,storage_path,status)
 values($1,'11000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001',$2,$3,$4,$5,'prior.wav','assessed')`,[priorAttempt,priorPlan,priorItem.lesson_item_id,priorItem.id,priorItem.reference_text]);
await db.query(`insert into public.pronunciation_results(id,attempt_id,parent_id,child_id,accuracy_score,fluency_score,completeness_score,pronunciation_score,passed,feedback,provider,provider_payload)
 values($1,$2,'11000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001',90,90,90,90,true,'Previous fixture','azure_speech','{}')`,[priorResult,priorAttempt]);
await db.query(`insert into public.qaida_item_progress(parent_id,child_id,study_plan_item_id,takhti_number,item_id,status,result_id)
 values('11000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001',$1,3,$2,'completed',$3)`,[priorPlan,priorItem.id,priorResult]);
await db.query(`insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,completed_items,total_items,total_attempts,average_score,evidence_source)
 values('11000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001',$1,3,1,1,1,90,'assessment')`,[priorPlan]);
try{await applyMigration(target);}
catch(e){console.log('Modal migration failed:',e.message);await db.close();process.exit(1);}
const child=(await db.query('select current_takhti,learning_started from public.children')).rows[0];assert.equal(child.current_takhti,1);assert.equal(child.learning_started,false);
assert.equal((await db.query('select count(*)::int as n from public.profiles')).rows[0].n,1);
assert.equal((await db.query('select count(*)::int as n from public.child_study_routines')).rows[0].n,1);
assert.ok((await db.query('select count(*)::int as n from public.study_plan_items')).rows[0].n>0);
for(const table of ['recitation_attempts','pronunciation_results','qaida_item_progress','takhti_completions','learner_reward_events','lesson_sessions']){
 assert.equal((await db.query(`select count(*)::int as n from public.${table}`)).rows[0].n,0,`${table} reset`);
}
console.log('Dev reset preserves family/routines and regenerates future plans.');
const developerId = '00000000-0000-0000-0000-000000000123';
await db.query('insert into auth.users(id, email) values ($1, $2)', [
  developerId,
  'tzay9002@gmail.com',
]);
for(const file of files.filter(x=>x>target)) {
 await applyMigration(file);
}
assert.equal(
  (await db.query("select raw_app_meta_data->>'account_type' as account_type from auth.users where id=$1", [developerId])).rows[0].account_type,
  'developer',
);
console.log(`All ${files.length} migrations replayed; developer account migration verified.`);
const old=(await db.query("select p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('public','qari_private') and p.prokind='f' and pg_get_functiondef(p.oid) ilike '%azure%'")).rows;
assert.deepEqual(old,[]);
const match={status:'ok',verdict:'match',expected_phonemes:'ء',observed_phonemes:'ء',differences:[]};
const diff={...match,verdict:'different',observed_phonemes:'ب',differences:[{expected:'ء',observed:'ب'}]};
for(const [a,b,expected] of [[match,diff,true],[diff,match,true],[match,match,true],[diff,diff,false]]){
 const r=(await db.query("select qari_private.model_sound_match($1::jsonb) or qari_private.model_sound_match($2::jsonb) as passed",[JSON.stringify(a),JSON.stringify(b)])).rows[0];assert.equal(r.passed,expected);
}
const parent='11000000-0000-0000-0000-000000000001', childId='22000000-0000-0000-0000-000000000001';
const authSession = '11000000-0000-0000-0000-000000000002';
await db.query('insert into auth.sessions(id,user_id) values($1,$2)', [authSession, parent]);
await db.query("select set_config('request.jwt.claims', $1, false)", [
  JSON.stringify({sub: parent, role: 'authenticated', session_id: authSession}),
]);
const plan=(await db.query('select id from public.study_plan_items order by lesson_date,id limit 1')).rows[0].id;
const items=(await db.query('select id from public.qaida_practice_items where takhti_number=1 order by item_order limit 4')).rows.map(x=>x.id);
const session='55000000-0000-0000-0000-000000000001';
async function sealRecording(attemptId, lease, prepared) {
  const audioSha256 = 'a'.repeat(64);
  await db.query('select public.seal_recitation_recording($1,$2,$3)', [attemptId, lease, audioSha256]);
  return {
    target_version: prepared.target_version,
    assessment_policy_id: prepared.assessment_policy_id,
    audio_sha256: audioSha256,
  };
}
const {catalog_release_id: catalogRelease} = (await db.query(`insert into public.lesson_sessions(id,parent_id,child_id,study_plan_item_id,takhti_number,scheduled_date,scheduled_item_ids,current_item_id,status,started_at)
 values($1,$2,$3,$4,1,current_date,$5,$6,'in_progress',now()) returning catalog_release_id`,[session,parent,childId,plan,items,items[0]])).rows[0];
let step=0;
for(const [a,b,expected] of [[match,diff,true],[diff,match,true],[diff,diff,false],[match,{...diff,status:'unavailable'},true]]){
 const current=(await db.query('select current_item_id from public.lesson_sessions where id=$1',[session])).rows[0].current_item_id;
 const id=`66000000-0000-0000-0000-${String(++step).padStart(12,'0')}`;
 const token=`77000000-0000-0000-0000-${String(step).padStart(12,'0')}`;
 await db.exec('set role authenticated');
 const prepared=(await db.query("select public.prepare_recitation($1,$2,$3,'lesson',$4) as a",[id,plan,current,catalogRelease])).rows[0].a;
 await db.exec('reset role');
 await db.query("insert into storage.objects(bucket_id,name,metadata) values('recitation-recordings',$1,$2::jsonb)",[prepared.storage_path,JSON.stringify({size:32044})]);
 await db.exec('set role authenticated');await db.query('select public.mark_recitation_uploaded($1)',[id]);
 await db.exec('reset role; set role service_role');await db.query('select public.claim_recitation($1,$2,$3)',[id,parent,token]);
 const recording = await sealRecording(id, token, prepared);
 const raw={...a,...recording,item_id:current,attempt_id:id,zipformer:{...b,item_id:current},completion_policy:'either-model-match-v1',combined_verdict:expected?'match':'different'};
 const assessment={provider:'modal_ensemble',passed:!expected,feedback:'Model feedback',weak_letters:[],raw};
 const result=(await db.query("select public.finalize_recitation($1,$2,$3::jsonb,'[]') as r",[id,token,JSON.stringify(assessment)])).rows[0].r;
 assert.equal(result.passed,expected);assert.equal(result.pronunciation_score,null);assert.equal(result.accuracy_score,null);
 await db.exec('reset role; set role authenticated');
 if(expected){
  const completed=(await db.query('select public.complete_lesson_item($1,$2,$3) as s',[session,current,result.id])).rows[0].s;
  assert.ok(completed.completed_item_ids.includes(current));
 }else{
  let rejected=false;try{await db.query('select public.complete_lesson_item($1,$2,$3)',[session,current,result.id]);}catch(e){rejected=e.code==='42501';}
  assert.ok(rejected);assert.equal((await db.query('select current_item_id from public.lesson_sessions where id=$1',[session])).rows[0].current_item_id,current);
 }
 await db.exec('reset role');
}
assert.equal((await db.query("select count(*)::int as n from public.learner_reward_events where kind='daily_effort'")).rows[0].n,1);
for(let guard=0;guard<100;guard++){
 if((await db.query('select current_takhti from public.children where id=$1',[childId])).rows[0].current_takhti===2)break;
 await db.exec('set role authenticated');
 let active=(await db.query("select id,study_plan_item_id,current_item_id,catalog_release_id from public.lesson_sessions where child_id=$1 and status='in_progress' order by created_at limit 1",[childId])).rows[0];
 if(!active){
  const nextPlan=(await db.query("select id from public.study_plan_items where child_id=$1 and status in ('scheduled','rescheduled') order by lesson_date,id limit 1",[childId])).rows[0];
  assert.ok(nextPlan);
  active=(await db.query('select public.start_lesson_session($1) as s',[nextPlan.id])).rows[0].s;
 }
 const count=String(++step).padStart(12,'0');const attemptId=`66000000-0000-0000-0000-${count}`, lease=`77000000-0000-0000-0000-${count}`;
 const prepared=(await db.query("select public.prepare_recitation($1,$2,$3,'lesson',$4) as a",[attemptId,active.study_plan_item_id,active.current_item_id,active.catalog_release_id])).rows[0].a;
 await db.exec('reset role');
 await db.query("insert into storage.objects(bucket_id,name,metadata) values('recitation-recordings',$1,$2::jsonb)",[prepared.storage_path,JSON.stringify({size:32044})]);
 await db.exec('set role authenticated');await db.query('select public.mark_recitation_uploaded($1)',[attemptId]);
 await db.exec('reset role;set role service_role');await db.query('select public.claim_recitation($1,$2,$3)',[attemptId,parent,lease]);
 const recording = await sealRecording(attemptId, lease, prepared);
 const raw={...diff,...recording,item_id:active.current_item_id,zipformer:{...match,item_id:active.current_item_id},completion_policy:'either-model-match-v1',combined_verdict:'match'};
 const assessed=(await db.query("select public.finalize_recitation($1,$2,$3::jsonb,'[]') as r",[attemptId,lease,JSON.stringify({provider:'modal_ensemble',raw,weak_letters:[],feedback:'Zipformer matched'})])).rows[0].r;
 await db.exec('reset role;set role authenticated');await db.query('select public.complete_lesson_item($1,$2,$3)',[active.id,active.current_item_id,assessed.id]);await db.exec('reset role');
}
assert.equal((await db.query('select current_takhti from public.children where id=$1',[childId])).rows[0].current_takhti,2);
const mastered=(await db.query('select average_score,evidence_source from public.takhti_completions where child_id=$1 and takhti_number=1',[childId])).rows[0];
assert.equal(mastered.average_score,null);assert.equal(mastered.evidence_source,'assessment');
assert.equal((await db.query("select count(*)::int as n from public.learner_reward_events where kind='takhti_mastery'")).rows[0].n,1);
console.log('Full canonical Takhti advancement and mastery reward with null scores passed.');
console.log('Actual finalization, OR completion, retry rejection, null scores and daily reward deduplication passed.');
console.log('Either-model-match policy and removal of active provider predicates verified.');
await db.close();
