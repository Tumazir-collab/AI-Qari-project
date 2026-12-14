begin;

alter table public.admin_users add column role text not null default 'viewer'
  check (role in ('owner','manager','reviewer','viewer'));
alter table public.admin_users add column revision bigint not null default 0;
alter table public.children add column revision bigint not null default 0;
alter table public.family_settings add column revision bigint not null default 0;
alter table public.child_study_routines add column revision bigint not null default 0;
alter table public.recitation_attempts add column decision_revision bigint not null default 0,
  add column target_version text;

create table qari_private.console_release (
  singleton boolean primary key default true check(singleton),
  writes_enabled boolean not null default false,
  matching_enabled boolean not null default false
);
insert into qari_private.console_release default values;
create table qari_private.account_restrictions (
  user_id uuid primary key references auth.users(id) on delete cascade,
  suspended boolean not null default false,
  revision bigint not null default 0
);
create table qari_private.admin_audit (
  id bigint generated always as identity primary key,
  actor_id uuid,
  action text not null,
  subject_id text not null,
  request_id uuid not null,
  reason text not null check(length(btrim(reason)) between 3 and 1000),
  changes jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index on qari_private.admin_audit(subject_id,created_at desc);
create table qari_private.admin_requests (
  actor_id uuid not null,
  request_id uuid not null,
  action text not null,
  fingerprint text not null,
  response jsonb not null,
  primary key(actor_id,request_id)
);
create table qari_private.admin_operations (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null,
  action text not null,
  subject_id uuid not null,
  status text not null default 'pending' check(status in ('pending','running','succeeded','failed')),
  parameters jsonb not null default '{}',
  result jsonb,
  failure_code text,
  lease_token uuid,
  lease_until timestamptz,
  revision bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table qari_private.target_versions (
  id text primary key,
  item_id text not null,
  snapshot jsonb not null,
  created_at timestamptz not null default now()
);
alter table public.recitation_attempts add constraint attempt_target_version_fk
  foreign key(target_version) references qari_private.target_versions(id);

create function qari_private.account_active(p_user uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select p_user is not null and exists(select 1 from auth.users where id=p_user)
    and not exists(select 1 from qari_private.account_restrictions where user_id=p_user and suspended)
$$;
create function qari_private.current_session_active() returns boolean
language sql stable security definer set search_path='' as $$
  select qari_private.account_active(auth.uid()) and exists(
    select 1 from auth.sessions s where s.user_id=auth.uid()
      and s.id::text=auth.jwt()->>'session_id')
$$;
create function qari_private.console_role() returns text
language sql stable security definer set search_path='' as $$
  select role from public.admin_users where user_id=auth.uid() and is_active
    and qari_private.current_session_active()
$$;
create function qari_private.require_console(p_roles text[],p_write boolean default true) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_role text:=qari_private.console_role();
begin
  if v_role is null or not(v_role='owner' or v_role=any(p_roles)) then
    raise exception 'This operation is not permitted.' using errcode='42501';
  end if;
  if p_write and not(select writes_enabled from qari_private.console_release) then
    raise exception 'Management changes are not enabled for this release.' using errcode='55000';
  end if;
  return auth.uid();
end $$;
create or replace function private.is_admin() returns boolean
language sql stable security definer set search_path='' as $$
  select qari_private.console_role() is not null
$$;

create function qari_private.begin_admin_request(p_request uuid,p_action text,p_payload jsonb,p_roles text[])
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_actor uuid:=qari_private.require_console(p_roles); v_prior qari_private.admin_requests%rowtype;
begin
  if p_request is null then raise exception 'Request ID is required.' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_actor::text||p_request::text,0));
  select * into v_prior from qari_private.admin_requests where actor_id=v_actor and request_id=p_request;
  if found then
    if v_prior.action<>p_action or v_prior.fingerprint<>md5(p_payload::text) then
      raise exception 'Request ID was already used with different values.' using errcode='22023';
    end if;
    return v_prior.response;
  end if;
  return null;
end $$;
create function qari_private.finish_admin_request(p_request uuid,p_action text,p_payload jsonb,
 p_subject text,p_reason text,p_changes jsonb,p_response jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  insert into qari_private.admin_audit(actor_id,action,subject_id,request_id,reason,changes)
    values(auth.uid(),p_action,p_subject,p_request,p_reason,p_changes);
  insert into qari_private.admin_requests values(auth.uid(),p_request,p_action,md5(p_payload::text),p_response);
  return p_response;
end $$;
create function qari_private.bump_revision() returns trigger language plpgsql set search_path='' as $$
begin new.revision:=old.revision+1; return new; end $$;
create trigger console_child_revision before update on public.children for each row execute function qari_private.bump_revision();
create trigger console_settings_revision before update on public.family_settings for each row execute function qari_private.bump_revision();
create trigger console_routine_revision before update on public.child_study_routines for each row execute function qari_private.bump_revision();
create trigger console_admin_revision before update on public.admin_users for each row execute function qari_private.bump_revision();

create function qari_private.pin_attempt_target() returns trigger
language plpgsql security definer set search_path='' as $$
declare v_snapshot jsonb; v_version text;
begin
  select to_jsonb(c) into v_snapshot from public.qaida_practice_items c
    where id=new.practice_item_id and reference_text=new.expected_text;
  if v_snapshot is null then raise exception 'The target is unavailable.' using errcode='22023'; end if;
  v_version:=encode(sha256(convert_to(v_snapshot::text,'UTF8')),'hex');
  insert into qari_private.target_versions(id,item_id,snapshot) values(v_version,new.practice_item_id,v_snapshot)
    on conflict do nothing;
  new.target_version:=v_version;
  return new;
end $$;
create trigger console_pin_target before insert on public.recitation_attempts
for each row execute function qari_private.pin_attempt_target();

create table qari_private.learner_consents (
  child_id uuid primary key references public.children(id) on delete cascade,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  reference_matching boolean not null default false,
  model_training boolean not null default false,
  revision bigint not null default 0,
  speaker_id uuid not null default gen_random_uuid(),
  updated_at timestamptz not null default now()
);
create table qari_private.consent_events (
  id bigint generated always as identity primary key,
  child_id uuid references public.children(id) on delete cascade,
  parent_id uuid references public.profiles(id) on delete cascade,
  reference_matching boolean not null,
  model_training boolean not null,
  revision bigint not null,
  created_at timestamptz not null default now()
);
create function qari_private.get_consent(p_child uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_consent qari_private.learner_consents%rowtype;
begin
  if not qari_private.current_session_active() or not exists(
    select 1 from public.children where id=p_child and parent_id=auth.uid()) then
    raise exception 'Learner is unavailable.' using errcode='42501';
  end if;
  select * into v_consent from qari_private.learner_consents where child_id=p_child;
  return jsonb_build_object('child_id',p_child,'reference_matching',coalesce(v_consent.reference_matching,false),
    'model_training',coalesce(v_consent.model_training,false),'revision',coalesce(v_consent.revision,0));
end $$;
create function public.learner_audio_consent(p_child_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.get_consent(p_child_id) $$;
create function qari_private.save_consent(p_child uuid,p_revision bigint,p_matching boolean,p_training boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_current jsonb;
begin
  perform 1 from public.children where id=p_child for update;
  v_current:=qari_private.get_consent(p_child);
  if p_revision is distinct from (v_current->>'revision')::bigint then
    raise exception 'Consent changed. Reload before saving.' using errcode='40001';
  end if;
  if p_matching is null or p_training is null then raise exception 'Choose both consent settings.'; end if;
  insert into qari_private.learner_consents(child_id,parent_id,reference_matching,model_training,revision)
    values(p_child,auth.uid(),p_matching,p_training,p_revision+1)
    on conflict(child_id) do update set reference_matching=excluded.reference_matching,
      model_training=excluded.model_training,revision=excluded.revision,updated_at=now();
  insert into qari_private.consent_events(child_id,parent_id,reference_matching,model_training,revision)
    values(p_child,auth.uid(),p_matching,p_training,p_revision+1);
  return qari_private.get_consent(p_child);
end $$;
create function public.save_learner_audio_consent(p_child_id uuid,p_revision bigint,p_reference_matching boolean,p_model_training boolean)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.save_consent(p_child_id,p_revision,p_reference_matching,p_model_training)
$$;

create function public.admin_console_capabilities() returns jsonb
language sql security invoker set search_path='' as $$
 select jsonb_build_object('role',qari_private.console_role(),'contract_version',1)
$$;
create function qari_private.console_status() returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  perform qari_private.require_console(array['viewer','manager','reviewer'],false);
  return (select to_jsonb(r)-'singleton' from qari_private.console_release r);
end $$;
create function public.admin_console_status() returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.console_status()
$$;
create function qari_private.update_admin(p_request uuid,p_user uuid,p_revision bigint,p_role text,p_active boolean,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_payload jsonb:=jsonb_build_array(p_user,p_revision,p_role,p_active,p_reason); v_prior jsonb; v_row public.admin_users%rowtype;
begin
 v_prior:=qari_private.begin_admin_request(p_request,'admin_access',v_payload,'{}');
 if v_prior is not null then return v_prior; end if;
 perform pg_advisory_xact_lock(hashtextextended('console_owner_membership',0));
 select * into v_row from public.admin_users where user_id=p_user for update;
 if not found then raise exception 'Administrator not found.'; end if;
 if v_row.revision is distinct from p_revision then raise exception 'Administrator changed. Reload.' using errcode='40001'; end if;
 if v_row.role='owner' and v_row.is_active and (p_role<>'owner' or not p_active)
   and (select count(*) from public.admin_users where role='owner' and is_active)=1 then
   raise exception 'The last active owner cannot be removed.';
 end if;
 update public.admin_users set role=p_role,is_active=p_active where user_id=p_user returning * into v_row;
 return qari_private.finish_admin_request(p_request,'admin_access',v_payload,p_user::text,p_reason,
   jsonb_build_object('role',p_role,'is_active',p_active),to_jsonb(v_row));
end $$;
create function public.admin_update_access(p_request_id uuid,p_user_id uuid,p_revision bigint,p_role text,p_active boolean,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.update_admin(p_request_id,p_user_id,p_revision,p_role,p_active,p_reason)
$$;

-- Restrictive policies also cover existing parent clients with an outstanding JWT.
do $$ declare t record;
begin
 for t in select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
   where n.nspname='public' and c.relkind='r' and c.relrowsecurity loop
   execute format('create policy console_account_active on public.%I as restrictive for all to authenticated using ((select qari_private.current_session_active())) with check ((select qari_private.current_session_active()))',t.relname);
 end loop;
end $$;
create policy console_storage_account_active on storage.objects as restrictive for all to authenticated
 using ((select qari_private.current_session_active())) with check ((select qari_private.current_session_active()));

do $$ declare t record;
begin
 for t in select tablename from pg_tables where schemaname='qari_private' and tablename in
 ('console_release','account_restrictions','admin_audit','admin_requests','admin_operations','target_versions','learner_consents','consent_events') loop
   execute format('alter table qari_private.%I enable row level security',t.tablename);
   execute format('revoke all on qari_private.%I from public,anon,authenticated',t.tablename);
 end loop;
end $$;
revoke all on function qari_private.account_active(uuid),qari_private.current_session_active(),qari_private.console_role(),
 qari_private.require_console(text[],boolean),qari_private.begin_admin_request(uuid,text,jsonb,text[]),
 qari_private.finish_admin_request(uuid,text,jsonb,text,text,jsonb,jsonb),qari_private.bump_revision(),
 qari_private.pin_attempt_target(),qari_private.get_consent(uuid),qari_private.save_consent(uuid,bigint,boolean,boolean),
 qari_private.console_status(),qari_private.update_admin(uuid,uuid,bigint,text,boolean,text) from public,anon,authenticated;
grant execute on function qari_private.current_session_active(),qari_private.console_role(),qari_private.get_consent(uuid),
 qari_private.save_consent(uuid,bigint,boolean,boolean),qari_private.console_status(),
 qari_private.update_admin(uuid,uuid,bigint,text,boolean,text) to authenticated;
revoke all on function public.admin_console_capabilities(),public.admin_console_status(),
 public.learner_audio_consent(uuid),public.save_learner_audio_consent(uuid,bigint,boolean,boolean),
 public.admin_update_access(uuid,uuid,bigint,text,boolean,text) from public,anon;
grant execute on function public.admin_console_capabilities(),public.admin_console_status(),
 public.learner_audio_consent(uuid),public.save_learner_audio_consent(uuid,bigint,boolean,boolean),
 public.admin_update_access(uuid,uuid,bigint,text,boolean,text) to authenticated;
commit;
