import assert from 'node:assert/strict';
import {readFile, readdir} from 'node:fs/promises';
import {PGlite} from '../build/explore-sql/node_modules/@electric-sql/pglite/dist/index.js';

const db = new PGlite();
const a = '00000000-0000-4000-8000-000000000001';
const b = '00000000-0000-4000-8000-000000000002';
const hash = 'a'.repeat(64);
let serial = 0;
const id = () => `10000000-0000-4000-8000-${String(++serial).padStart(12, '0')}`;
await db.exec(`create role authenticated; create role anon; create role service_role;
create schema auth; create schema qari_private;
create table auth.users(id uuid primary key);
insert into auth.users values('${a}'),('${b}');
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create function auth.role() returns text language sql stable as $$select current_setting('request.jwt.claim.role',true)$$;
create function qari_private.assert_parent_session() returns void language plpgsql as $$begin
 if auth.uid() is null or current_setting('request.active',true)<>'true' then raise exception 'Sign in again.'; end if; end$$;
create function qari_private.claim_cleanup(uuid) returns jsonb language plpgsql as $$begin return null; end$$;
grant usage on schema auth,qari_private to authenticated,anon,service_role;
select set_config('request.active','true',false);`);
const migrations = new URL('../supabase/migrations/', import.meta.url);
const migration = (await readdir(migrations)).find(name => name.endsWith('_model_inference_limits.sql'));
assert(migration);
await db.exec(await readFile(new URL(migration, migrations), 'utf8'));
const actor = async (user, role = 'authenticated') => db.exec(`reset role;set role ${role};
 select set_config('request.jwt.claim.sub','${user}',false),set_config('request.jwt.claim.role','${role}',false);`);
const reserve = async (request = id(), action = 'assess', fingerprint = hash) =>
 (await db.query('select public.reserve_model_inference($1,$2,$3) as value', [action, request, fingerprint])).rows[0].value;
const finish = async (user, lease, response = null) => {
 await actor(user, 'service_role');
 await db.query('select public.finish_model_inference($1,$2,$3)', [user, lease, response]);
 await actor(user);
};
const adjust = async sql => {await db.exec('reset role;'+sql); await actor(a);};

await actor(a);
const request = id();
const first = await reserve(request);
assert.equal(first.status, 'admitted');
assert.equal((await reserve(request)).status, 'limited');
assert.equal((await reserve(request, 'assess', 'b'.repeat(64))).status, 'conflict');
const second = await reserve();
assert.equal(second.status, 'admitted');
assert.equal((await reserve()).status, 'limited');
await assert.rejects(() => db.query('select * from qari_private.model_inference_requests'));
await assert.rejects(() => db.query('select public.finish_model_inference($1,$2,$3)', [a, first.lease_token, {}]));
await finish(a, first.lease_token, {status: 200, body: {verdict: 'match'}});
const cached = await reserve(request);
assert.equal(cached.status, 'cached');
assert.deepEqual(cached.response, {status: 200, body: {verdict: 'match'}});
await finish(a, second.lease_token);
assert.equal((await reserve()).status, 'admitted', 'Failure releases concurrency');
await actor(b);
assert.equal((await reserve(request)).status, 'admitted', 'Another parent has independent quotas/cache');

await adjust(`update qari_private.model_inference_usage set minute_calls=20 where parent_id='${a}'`);
assert.equal((await reserve(id(), 'health')).status, 'limited');
await adjust(`update qari_private.model_inference_usage set minute_started_at=now()-interval '2 minutes',daily_calls=600 where parent_id='${a}'`);
assert.equal((await reserve(id(), 'health')).status, 'limited');
await adjust(`update qari_private.model_inference_usage set minute_calls=0,daily_calls=0,daily_assessments=200 where parent_id='${a}';
 update qari_private.model_inference_requests set expires_at=now()-interval '1 second' where parent_id='${a}' and status='running'`);
assert.equal((await reserve()).status, 'limited');
assert.equal((await reserve(id(), 'health')).status, 'admitted', 'Inference budget does not block normal warm-up');
await adjust(`update qari_private.model_inference_usage set usage_date=current_date-1,daily_calls=600,daily_assessments=200 where parent_id='${a}';
 update qari_private.model_inference_requests set expires_at=now()-interval '1 second' where parent_id='${a}'`);
assert.equal((await reserve()).status, 'admitted', 'Expired leases and yesterday budgets recover');
await db.exec("select set_config('request.active','false',false)");
await assert.rejects(() => reserve());
await actor(a, 'anon');
await assert.rejects(() => reserve());
await db.exec('reset role; update qari_private.model_inference_requests set expires_at=now()-interval \'1 second\'');
await db.query('select qari_private.claim_cleanup($1)', [id()]);
assert.equal((await db.query('select count(*)::int as n from qari_private.model_inference_requests')).rows[0].n, 0,
  'Existing cleanup worker prunes expired results even for dormant parents');
await db.close();
console.log('PASS: durable inference rate/daily/concurrency limits, parent isolation, retry cache, changed-audio rejection, trusted completion, expiry and active-session checks.');
