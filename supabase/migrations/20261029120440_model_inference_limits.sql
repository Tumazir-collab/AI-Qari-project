begin;

-- Gateway budgets are shared by all Edge workers; neither table contains audio.
create table qari_private.model_inference_usage (
  parent_id uuid primary key references auth.users(id) on delete cascade,
  minute_started_at timestamptz not null default now(),
  minute_calls integer not null default 0,
  usage_date date not null default (now() at time zone 'UTC')::date,
  daily_calls integer not null default 0,
  daily_assessments integer not null default 0
);
create table qari_private.model_inference_requests (
  lease_token uuid primary key default gen_random_uuid(),
  parent_id uuid not null references auth.users(id) on delete cascade,
  action text not null check(action in ('health','assess','review')),
  request_id uuid not null,
  fingerprint text not null check(fingerprint ~ '^[0-9a-f]{64}$'),
  status text not null check(status in ('running','succeeded','failed')),
  response jsonb,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  unique(parent_id,action,request_id)
);
create index on qari_private.model_inference_requests(expires_at);
alter table qari_private.model_inference_usage enable row level security;
alter table qari_private.model_inference_requests enable row level security;
revoke all on qari_private.model_inference_usage,qari_private.model_inference_requests from public,anon,authenticated;

create function qari_private.reserve_model_inference(p_action text,p_request_id uuid,p_fingerprint text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); moment timestamptz:=clock_timestamp();
  usage qari_private.model_inference_usage%rowtype;
  prior qari_private.model_inference_requests%rowtype; token uuid;
begin
  perform qari_private.assert_parent_session();
  if p_action is null or p_action not in ('health','assess','review') or p_request_id is null
    or p_fingerprint is null or p_fingerprint !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid model request.' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('model-inference:'||actor::text,0));
  delete from qari_private.model_inference_requests where parent_id=actor and expires_at<=moment;
  select * into prior from qari_private.model_inference_requests
    where parent_id=actor and action=p_action and request_id=p_request_id;
  if found and prior.fingerprint<>p_fingerprint then return jsonb_build_object('status','conflict'); end if;
  insert into qari_private.model_inference_usage(parent_id) values(actor) on conflict do nothing;
  select * into usage from qari_private.model_inference_usage where parent_id=actor for update;
  if usage.minute_started_at<=moment-interval '1 minute' then
    usage.minute_started_at:=moment; usage.minute_calls:=0;
  end if;
  if usage.usage_date<>(moment at time zone 'UTC')::date then
    usage.usage_date:=(moment at time zone 'UTC')::date; usage.daily_calls:=0; usage.daily_assessments:=0;
  end if;
  if usage.minute_calls>=20 or usage.daily_calls>=600 then
    return jsonb_build_object('status','limited','retry_after',60);
  end if;
  update qari_private.model_inference_usage set minute_started_at=usage.minute_started_at,
    minute_calls=usage.minute_calls+1,usage_date=usage.usage_date,daily_calls=usage.daily_calls+1,
    daily_assessments=usage.daily_assessments where parent_id=actor;
  if prior.status='succeeded' then return jsonb_build_object('status','cached','response',prior.response); end if;
  if prior.status='running' or (select count(*) from qari_private.model_inference_requests
    where parent_id=actor and status='running')>=2 or (p_action='assess' and usage.daily_assessments>=200) then
    return jsonb_build_object('status','limited','retry_after',60);
  end if;
  token:=gen_random_uuid();
  insert into qari_private.model_inference_requests(lease_token,parent_id,action,request_id,fingerprint,status,expires_at)
    values(token,actor,p_action,p_request_id,p_fingerprint,'running',moment+interval '3 minutes')
    on conflict(parent_id,action,request_id) do update set lease_token=excluded.lease_token,
      status='running',response=null,expires_at=excluded.expires_at,created_at=moment;
  if p_action='assess' then
    update qari_private.model_inference_usage set daily_assessments=daily_assessments+1 where parent_id=actor;
  end if;
  return jsonb_build_object('status','admitted','lease_token',token);
end $$;
create function public.reserve_model_inference(p_action text,p_request_id uuid,p_fingerprint text)
returns jsonb language sql security invoker set search_path='' as $$
  select qari_private.reserve_model_inference(p_action,p_request_id,p_fingerprint)
$$;

-- Only the server may cache a result; parent RPC callers must never forge one.
create function qari_private.finish_model_inference(p_parent_id uuid,p_lease_token uuid,p_response jsonb default null)
returns void language plpgsql security definer set search_path='' as $$
begin
  if auth.role() is distinct from 'service_role' then raise exception 'Not permitted.' using errcode='42501'; end if;
  if p_response is not null and (jsonb_typeof(p_response)<>'object' or octet_length(p_response::text)>65536) then
    raise exception 'Invalid model result.' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('model-inference:'||p_parent_id::text,0));
  update qari_private.model_inference_requests set status=case when p_response is null then 'failed' else 'succeeded' end,
    response=p_response,expires_at=clock_timestamp()+interval '10 minutes'
    where parent_id=p_parent_id and lease_token=p_lease_token and status='running' and expires_at>clock_timestamp();
end $$;
create function public.finish_model_inference(p_parent_id uuid,p_lease_token uuid,p_response jsonb default null)
returns void language sql security invoker set search_path='' as $$
  select qari_private.finish_model_inference(p_parent_id,p_lease_token,p_response)
$$;
revoke all on function qari_private.reserve_model_inference(text,uuid,text),public.reserve_model_inference(text,uuid,text)
  from public,anon,authenticated;
grant execute on function qari_private.reserve_model_inference(text,uuid,text),public.reserve_model_inference(text,uuid,text) to authenticated;
revoke all on function qari_private.finish_model_inference(uuid,uuid,jsonb),public.finish_model_inference(uuid,uuid,jsonb)
  from public,anon,authenticated;
grant execute on function qari_private.finish_model_inference(uuid,uuid,jsonb),public.finish_model_inference(uuid,uuid,jsonb) to service_role;

-- Reuse the existing periodic cleanup worker, including for dormant accounts.
do $$ declare definition text;
begin
  select pg_get_functiondef('qari_private.claim_cleanup(uuid)'::regprocedure) into definition;
  definition:=regexp_replace(definition,'\mBEGIN\M',
    'BEGIN DELETE FROM qari_private.model_inference_requests WHERE expires_at<=now();','i');
  execute definition;
end $$;

commit;
