import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '../tmp/modal-migration-check/node_modules/@electric-sql/pglite/dist/index.js';

const db = new PGlite();
const parent = '10000000-0000-4000-8000-000000000001';
const other = '10000000-0000-4000-8000-000000000002';
const attempt = '20000000-0000-4000-8000-000000000001';
const legacy = '20000000-0000-4000-8000-000000000002';
const lease = '30000000-0000-4000-8000-000000000001';
const operation = '40000000-0000-4000-8000-000000000001';
const digest = 'a'.repeat(64);
const path = `${parent}/learner/plan/item/${attempt}.wav`;

try {
  await db.exec(`create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth; create schema storage; create schema qari_private;
    create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    create function qari_private.current_session_active() returns boolean language sql stable as $$select coalesce(nullif(current_setting('request.test.active',true),''),'false')::boolean$$;
    create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
    create table public.recitation_attempts(id uuid primary key,parent_id uuid,child_id uuid,storage_path text,status text,
      processing_token uuid,processing_until timestamptz,expected_text text,target_version text,practice_item_id text,
      decision_revision bigint default 0,created_at timestamptz default now());
    create table public.pronunciation_results(attempt_id uuid,provider_payload jsonb,id uuid default gen_random_uuid(),passed boolean default false);
    create table public.qaida_practice_items(id text primary key,takhti_number integer);
    create table storage.objects(bucket_id text,name text,metadata jsonb,unique(bucket_id,name));
    create table qari_private.assessment_reviews(id uuid primary key default gen_random_uuid(),attempt_id uuid,revision bigint,
      decision text,audio_quality text);
    create table qari_private.admin_operations(id uuid,action text,status text,parameters jsonb default '{}');
    create table qari_private.learner_consents(child_id uuid,model_training boolean,reference_matching boolean,revision bigint,speaker_id uuid);
    create table qari_private.dataset_exports(id uuid primary key,status text default 'building',manifest jsonb,object_path text);
    create table qari_private.dataset_export_members(export_id uuid,attempt_id uuid,child_id uuid,consent_revision bigint,review_id uuid,
      primary key(export_id,review_id));
    create table qari_private.pronunciation_references(id uuid primary key default gen_random_uuid(),attempt_id uuid,child_id uuid,target_version text,
      item_id text,recognizer text,model_revision text,expected_phonemes text,observed_phonemes text,review_id uuid,
      status text default 'candidate',revision bigint default 0,created_by uuid,activated_by uuid,activated_at timestamptz);
    create table qari_private.reference_evaluations(id uuid primary key default gen_random_uuid(),reference_id uuid,rule_revision bigint,
      report jsonb,evidence_fingerprint text,created_at timestamptz default now());
    create table qari_private.reference_matches(attempt_id uuid primary key,reference_id uuid,rule_revision bigint,target_version text,evidence jsonb);
    create table qari_private.console_release(matching_enabled boolean); insert into qari_private.console_release values(true);
    create function qari_private.begin_admin_request(uuid,text,jsonb,text[]) returns jsonb language sql as $$select null::jsonb$$;
    create function qari_private.finish_admin_request(uuid,text,jsonb,text,text,jsonb,jsonb) returns jsonb language sql as $$select $7$$;
    create function qari_private.review_evidence(jsonb) returns jsonb language sql immutable as $$select $1$$;
    grant usage on schema auth,storage,qari_private to authenticated,service_role;
    grant select on public.recitation_attempts to authenticated;
    grant select,insert,update,delete on storage.objects to authenticated;
    grant all on public.recitation_attempts,storage.objects to service_role;
    alter table public.recitation_attempts enable row level security;
    create policy own_attempt on public.recitation_attempts for select to authenticated using(parent_id=auth.uid());
    alter table storage.objects enable row level security;
    create policy console_storage_account_active on storage.objects as restrictive for all to authenticated
      using(qari_private.current_session_active()) with check(qari_private.current_session_active());`);
  const original = await readFile(new URL('../supabase/migrations/20260701000000_create_recitation_assessment.sql', import.meta.url), 'utf8');
  await db.exec(original.match(/drop policy if exists "Parents can upload own recitation recordings"[\s\S]*?(?=grant select, insert on public\.recitation_attempts)/)[0]);
  const references = await readFile(new URL('../supabase/migrations/20261017091942_management_console_references.sql', import.meta.url), 'utf8');
  for (const name of ['reference_model','rule_matches','propose_reference','reference_evaluation','reference_transition','apply_reference_match']) {
    await db.exec(references.match(new RegExp(`create function qari_private\\.${name}\\([\\s\\S]*?\\$\\$;`))[0]);
  }
  await db.query("insert into public.recitation_attempts(id,parent_id,child_id,storage_path,status,practice_item_id,expected_text) values($1,$2,$2,$3,'pending','word','word'),($4,$2,$2,'legacy.wav','assessed','word','word')", [attempt,parent,path,legacy]);
  await db.query("insert into public.pronunciation_results(attempt_id,provider_payload) values($1,'{}')",[legacy]);
  await db.query("insert into qari_private.assessment_reviews(attempt_id,revision,decision,audio_quality) values($1,0,'correct','usable')",[legacy]);
  await db.exec(await readFile(new URL('../supabase/migrations/20261029120524_recording_integrity.sql', import.meta.url), 'utf8'));
  await assert.rejects(() => db.query("insert into public.pronunciation_results(attempt_id,provider_payload) values($1,'{}')",[attempt]), /evidence mismatch/);
  const actor = async (id, active = true) => db.exec(`reset role; set role authenticated; select set_config('request.jwt.claim.sub','${id}',false); select set_config('request.test.active','${active}',false);`);
  const upload = () => db.query("insert into storage.objects(bucket_id,name) values('recitation-recordings',$1)", [path]);

  await actor(parent, false);
  await assert.rejects(upload, /row-level security/);
  await actor(other);
  await assert.rejects(upload, /row-level security/);
  await actor(parent);
  await upload();
  await assert.rejects(upload, /duplicate key/);
  assert.equal((await db.query('delete from storage.objects where name=$1 returning name',[path])).rows.length,0);
  assert.equal((await db.query("update storage.objects set metadata='{}' where name=$1 returning name",[path])).rows.length,0);
  await assert.rejects(() => db.query("insert into storage.objects(bucket_id,name) values('recitation-recordings',$1)",[`${parent}/unprepared.wav`]), /row-level security/);
  await db.exec('reset role');
  await db.query("update public.recitation_attempts set status='submitted',processing_token=$2,processing_until=now()+interval '2 minutes' where id=$1", [attempt,lease]);
  await actor(parent);
  assert.equal((await db.query("update storage.objects set metadata='{}' where name=$1 returning name",[path])).rows.length,0);
  assert.equal((await db.query('delete from storage.objects where name=$1 returning name',[path])).rows.length,0);
  await assert.rejects(() => db.query('select public.seal_recitation_recording($1,$2,$3)',[attempt,lease,digest]), /permission denied/);
  await db.exec('reset role; set role service_role');
  await assert.rejects(() => db.query('select public.seal_recitation_recording($1,$2,$3)',[attempt,other,digest]), /lease expired/);
  await db.query('select public.seal_recitation_recording($1,$2,$3)',[attempt,lease,digest]);
  await db.query('select public.seal_recitation_recording($1,$2,$3)',[attempt,lease,digest]);
  await assert.rejects(() => db.query('select public.seal_recitation_recording($1,$2,$3)',[attempt,lease,'b'.repeat(64)]), /evidence mismatch/);
  await db.exec('reset role');
  await db.query("update public.recitation_attempts set status='submitted',processing_token=$2,processing_until=now()+interval '2 minutes' where id=$1",[legacy,lease]);
  await db.exec('set role service_role');
  await assert.rejects(() => db.query('select public.seal_recitation_recording($1,$2,$3)',[legacy,lease,digest]), /Historical audio/);
  await db.exec('reset role');
  await assert.rejects(() => db.query("update public.recitation_attempts set audio_sha256=null where id=$1",[attempt]), /immutable/);
  await assert.rejects(() => db.query("insert into public.pronunciation_results(attempt_id,provider_payload) values($1,'{}')",[attempt]), /evidence mismatch/);
  await db.query('insert into public.pronunciation_results(attempt_id,provider_payload) values($1,$2)',[attempt,JSON.stringify({audio_sha256:digest})]);
  await assert.rejects(() => db.query("insert into qari_private.assessment_reviews(attempt_id,revision,decision) values($1,1,'correct')",[legacy]), /unverified/);
  await db.query("insert into qari_private.assessment_reviews(attempt_id,revision,decision,audio_quality) values($1,1,'correct','usable'),($2,1,'cannot_judge','unusable')",[attempt,legacy]);
  assert.equal((await db.query('select audio_sha256 from qari_private.assessment_reviews where attempt_id=$1',[attempt])).rows[0].audio_sha256,digest);
  await db.exec("insert into public.qaida_practice_items values('word',1)");
  await db.query('insert into qari_private.learner_consents values($1,true,false,1,$1)',[parent]);
  await db.query("insert into qari_private.admin_operations(id,action,status) values($1,'export_dataset','running')",[operation]);
  const dataset = (await db.query('select qari_private.prepare_dataset($1) as data',[operation])).rows[0].data;
  assert.equal(dataset.records.length,1);
  assert.equal(dataset.records[0].audio_sha256,digest);
  await assert.rejects(() => db.query('select qari_private.finalize_dataset($1,$2,$3)',[operation,JSON.stringify({records:[{entry_id:attempt,sha256:'b'.repeat(64)}]}),`${operation}/dataset.tar.gz`]), /evidence changed/);
  await db.query('select qari_private.finalize_dataset($1,$2,$3)',[operation,JSON.stringify({records:[{entry_id:attempt,sha256:digest}]}),`${operation}/dataset.tar.gz`]);
  assert.equal((await db.query('select status from qari_private.dataset_exports')).rows[0].status,'ready');

  await db.exec("update public.recitation_attempts set target_version='v1'; update qari_private.learner_consents set reference_matching=true");
  await db.query('update public.recitation_attempts set child_id=$2 where id=$1',[legacy,other]);
  await db.query('insert into qari_private.learner_consents values($1,false,true,1,$1)',[other]);
  await db.query("delete from qari_private.assessment_reviews where attempt_id=$1 and decision='cannot_judge'",[legacy]);
  const model = {item_id:'word',target_version:'v1',model_revision:'fixture',expected_phonemes:'a',observed_phonemes:'b',status:'ok',verdict:'different',audio_quality:{duration_seconds:1}};
  await db.query('update public.pronunciation_results set provider_payload=$2 where attempt_id=$1',[attempt,JSON.stringify({...model,audio_sha256:digest})]);
  await db.query('update public.pronunciation_results set provider_payload=$2 where attempt_id=$1',[legacy,JSON.stringify(model)]);
  await assert.rejects(() => db.query("select qari_private.propose_reference(gen_random_uuid(),$1,'muaalem','Legacy evidence')",[legacy]), /verified, usable/);
  const verifiedRule = (await db.query("select qari_private.propose_reference(gen_random_uuid(),$1,'muaalem','Verified evidence') as r",[attempt])).rows[0].r;
  await db.query("select qari_private.reference_transition(gen_random_uuid(),$1,0,'review','Verify sealed recording')",[verifiedRule.id]);
  assert.equal((await db.query('select qari_private.reference_evaluation($1) as r',[verifiedRule.id])).rows[0].r.correct,0);
  const oldRule = (await db.query(`insert into qari_private.pronunciation_references(attempt_id,child_id,target_version,item_id,recognizer,model_revision,expected_phonemes,observed_phonemes,review_id,status)
    select a.id,a.child_id,'v1','word','muaalem','fixture','a','b',v.id,'active' from public.recitation_attempts a
    join qari_private.assessment_reviews v on v.attempt_id=a.id where a.id=$1 returning id`,[legacy])).rows[0].id;
  await assert.rejects(() => db.query("select qari_private.reference_transition(gen_random_uuid(),$1,0,'review','Promote legacy rule')",[oldRule]), /verified recording label/);
  assert.equal((await db.query('select qari_private.reference_evaluation($1) as r',[oldRule])).rows[0].r.passed,false);
  const incoming = '20000000-0000-4000-8000-000000000003';
  await db.query(`insert into public.recitation_attempts(id,parent_id,child_id,storage_path,status,practice_item_id,target_version,audio_sha256)
    values($1,$2,$2,'new.wav','assessed','word','v1',$3)`,[incoming,parent,digest]);
  await db.query('insert into public.pronunciation_results(attempt_id,provider_payload) values($1,$2)',[incoming,JSON.stringify({...model,audio_sha256:digest})]);
  assert.equal((await db.query('select qari_private.apply_reference_match($1) as r',[incoming])).rows[0].r.matched,false);
  assert.equal((await db.query('select status from qari_private.pronunciation_references where id=$1',[oldRule])).rows[0].status,'active');
  await db.query("update qari_private.pronunciation_references set status='active' where id=$1",[verifiedRule.id]);
  assert.equal((await db.query('select qari_private.apply_reference_match($1) as r',[incoming])).rows[0].r.matched,true);
  await db.query("select qari_private.reference_transition(gen_random_uuid(),$1,0,'disable','Disable legacy rule')",[oldRule]);
  await actor(parent);
  assert.equal((await db.query('delete from storage.objects where name=$1 returning name',[path])).rows.length,0);
  await db.exec('reset role; set role service_role');
  assert.equal((await db.query('delete from storage.objects where name=$1 returning name',[path])).rows.length,1);
  await actor(parent);
  await assert.rejects(upload, /row-level security/);
  console.log('PASS: prepared upload retry, ownership/session denial, immutable bytes, lease-bound evidence, verified dataset, legacy reference exclusion/promotion/matching gates and authorized cleanup.');
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
} finally {
  await db.close();
}
