begin;
create table qari_private.catalog_releases (
 id uuid primary key default gen_random_uuid(),title text not null check(length(btrim(title)) between 3 and 120),
 status text not null default 'draft' check(status in ('draft','published','retired')),
 revision bigint not null default 0,manifest jsonb not null,manifest_sha256 text not null,
 service_revision text,service_ack_hash text,created_by uuid,created_at timestamptz not null default now(),published_at timestamptz
);
create table qari_private.assessment_policies (
 id uuid primary key default gen_random_uuid(),title text not null,status text not null default 'draft' check(status in ('draft','published','retired')),
 revision bigint not null default 0,settings jsonb not null,created_at timestamptz not null default now(),published_at timestamptz
);
create table qari_private.published_configuration (
 singleton boolean primary key default true check(singleton),catalog_id uuid references qari_private.catalog_releases(id),
 policy_id uuid references qari_private.assessment_policies(id)
);
create table qari_private.teacher_assets (
 path text primary key,sha256 text not null,size_bytes integer not null check(size_bytes between 45 and 2000000),
 uploaded_by uuid,created_at timestamptz not null default now()
);
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('teacher-recordings','teacher-recordings',false,2000000,array['audio/wav']) on conflict(id) do nothing;
insert into qari_private.catalog_releases(title,status,manifest,manifest_sha256,published_at)
select 'Bundled curriculum baseline','published',m,encode(sha256(convert_to(m::text,'UTF8')),'hex'),now()
from(select jsonb_build_object('schema_version',1,'items',jsonb_agg(to_jsonb(c) order by takhti_number,item_order)) m
 from public.qaida_practice_items c) baseline;
insert into qari_private.assessment_policies(title,status,settings,published_at) values
 ('Current assessment baseline','published','{"policy":"either-model-or-scored-match-v2","passing_score":70,"reference_matching":false,"repetitions_per_letter":5,"session_minutes":30,"study_days_per_week":5}',now());
insert into qari_private.published_configuration select true,
 (select id from qari_private.catalog_releases limit 1),(select id from qari_private.assessment_policies limit 1);
alter table public.lesson_sessions add column catalog_release_id uuid references qari_private.catalog_releases(id);
alter table public.recitation_attempts add column catalog_release_id uuid references qari_private.catalog_releases(id),
 add column assessment_policy_id uuid references qari_private.assessment_policies(id);
update public.lesson_sessions set catalog_release_id=(select catalog_id from qari_private.published_configuration);

create function qari_private.pin_session_catalog() returns trigger language plpgsql security definer set search_path='' as $$
begin new.catalog_release_id:=(select catalog_id from qari_private.published_configuration); return new; end $$;
create trigger console_pin_session before insert on public.lesson_sessions for each row execute function qari_private.pin_session_catalog();
create or replace function qari_private.pin_attempt_target() returns trigger
language plpgsql security definer set search_path='' as $$
declare snapshot jsonb; version text;
begin
 select catalog_release_id into new.catalog_release_id from public.lesson_sessions where study_plan_item_id=new.study_plan_item_id;
 select policy_id into new.assessment_policy_id from qari_private.published_configuration;
 select item into snapshot from qari_private.catalog_releases r,
   lateral jsonb_array_elements(r.manifest->'items') item
   where r.id=new.catalog_release_id and item->>'id'=new.practice_item_id;
 if snapshot is null then raise exception 'This lesson target is unavailable. Update the app and reopen the lesson.'; end if;
 new.expected_text:=snapshot->>'reference_text';
 version:=encode(sha256(convert_to(snapshot::text,'UTF8')),'hex');
 insert into qari_private.target_versions values(version,new.practice_item_id,snapshot,now()) on conflict do nothing;
 new.target_version:=version; return new;
end $$;

create function qari_private.catalog_manifest(p_release uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare release qari_private.catalog_releases%rowtype;
begin
 perform qari_private.assert_parent_session();
 select * into release from qari_private.catalog_releases where id=coalesce(p_release,(select catalog_id from qari_private.published_configuration));
 if release.id is null or (release.status='draft' and coalesce(qari_private.console_role(),'') not in ('owner','manager')) then
   raise exception 'Catalog unavailable.' using errcode='42501';
 end if;
 return jsonb_build_object('id',release.id,'sha256',release.manifest_sha256,'manifest_text',release.manifest::text,
   'target_versions',(select jsonb_object_agg(item->>'id',encode(sha256(convert_to(item::text,'UTF8')),'hex')) from jsonb_array_elements(release.manifest->'items') item));
end $$;
create function public.published_catalog(p_release_id uuid default null) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.catalog_manifest(p_release_id) $$;

create function qari_private.save_catalog(p_request uuid,p_release uuid,p_revision bigint,p_title text,p_item_id text,p_changes jsonb,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_release,p_revision,p_title,p_item_id,p_changes,p_reason); prior jsonb;
 r qari_private.catalog_releases%rowtype; item jsonb; updated jsonb;
begin
 prior:=qari_private.begin_admin_request(p_request,'catalog_draft',payload,array['manager']);
 if prior is not null then return prior; end if;
 if p_release is null then
   select * into r from qari_private.catalog_releases where id=(select catalog_id from qari_private.published_configuration);
   r.id:=gen_random_uuid(); r.revision:=0; r.status:='draft';
 else
   select * into r from qari_private.catalog_releases where id=p_release for update;
   if not found or r.status<>'draft' then raise exception 'Only drafts can be edited.'; end if;
   if r.revision is distinct from p_revision then raise exception 'Draft changed. Reload.' using errcode='40001'; end if;
 end if;
 select i into item from jsonb_array_elements(r.manifest->'items') i where i->>'id'=p_item_id;
 if item is null then raise exception 'Choose an existing curriculum item.'; end if;
 if length(btrim(coalesce(p_changes->>'reference_text',''))) not between 1 and 2048
  or length(coalesce(p_changes->>'description',''))>2000 or length(coalesce(p_changes->>'makharij_hint',''))>1000 then
  raise exception 'Check the target and guidance lengths.';
 end if;
 if nullif(p_changes->>'teacher_audio_path','') is not null and not exists(select 1 from qari_private.teacher_assets where path=p_changes->>'teacher_audio_path') then
   raise exception 'Upload and verify the teacher audio first.';
 end if;
 updated:=item||jsonb_build_object('reference_text',btrim(p_changes->>'reference_text'),'description',coalesce(p_changes->>'description',''),
  'makharij_hint',coalesce(p_changes->>'makharij_hint',''),'teacher_audio',
  (select jsonb_build_object('path',path,'sha256',sha256,'size_bytes',size_bytes) from qari_private.teacher_assets where path=p_changes->>'teacher_audio_path'));
 select jsonb_set(r.manifest,'{items}',jsonb_agg(case when i->>'id'=p_item_id then updated else i end order by ord))
 into r.manifest from jsonb_array_elements(r.manifest->'items') with ordinality q(i,ord);
 r.manifest_sha256:=encode(sha256(convert_to(r.manifest::text,'UTF8')),'hex');
 insert into qari_private.catalog_releases(id,title,status,revision,manifest,manifest_sha256,created_by)
 values(r.id,p_title,'draft',r.revision+1,r.manifest,r.manifest_sha256,auth.uid())
 on conflict(id) do update set title=excluded.title,revision=excluded.revision,manifest=excluded.manifest,
   manifest_sha256=excluded.manifest_sha256,service_ack_hash=null,service_revision=null;
 return qari_private.finish_admin_request(p_request,'catalog_draft',payload,r.id::text,p_reason,
  jsonb_build_object('item_id',p_item_id),jsonb_build_object('id',r.id,'revision',r.revision+1));
end $$;
create function public.admin_save_catalog_draft(p_request_id uuid,p_release_id uuid,p_revision bigint,p_title text,p_item_id text,p_changes jsonb,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$ select qari_private.save_catalog(p_request_id,p_release_id,p_revision,p_title,p_item_id,p_changes,p_reason) $$;

create function qari_private.publish_catalog(p_request uuid,p_release uuid,p_revision bigint,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_release,p_revision,p_reason); prior jsonb; r qari_private.catalog_releases%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'publish_catalog',payload,'{}');
 if prior is not null then return prior; end if;
 perform 1 from qari_private.published_configuration for update;
 select * into r from qari_private.catalog_releases where id=p_release for update;
 if not found or r.status not in ('draft','retired') then raise exception 'Select a draft or retired release.'; end if;
 if r.revision is distinct from p_revision then raise exception 'Catalog changed. Preview again.' using errcode='40001'; end if;
 if r.service_ack_hash is distinct from r.manifest_sha256 or r.service_revision is null then
   raise exception 'The pronunciation service must verify this exact catalog before publishing.';
 end if;
 update qari_private.catalog_releases set status='retired' where status='published';
 update qari_private.catalog_releases set status='published',published_at=now(),revision=revision+1 where id=r.id;
 update qari_private.published_configuration set catalog_id=r.id;
 update public.qaida_practice_items c set reference_text=i->>'reference_text'
 from jsonb_array_elements(r.manifest->'items') i where c.id=i->>'id';
 return qari_private.finish_admin_request(p_request,'publish_catalog',payload,r.id::text,p_reason,
  jsonb_build_object('manifest_sha256',r.manifest_sha256),jsonb_build_object('published',true,'id',r.id));
end $$;
create function public.admin_publish_catalog(p_request_id uuid,p_release_id uuid,p_revision bigint,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.publish_catalog(p_request_id,p_release_id,p_revision,p_reason) $$;

create function qari_private.service_catalog(p_release uuid) returns jsonb language sql security definer set search_path='' as $$
 select jsonb_build_object('id',id,'manifest_text',manifest::text,'sha256',manifest_sha256,
 'target_versions',(select jsonb_object_agg(i->>'id',encode(sha256(convert_to(i::text,'UTF8')),'hex')) from jsonb_array_elements(manifest->'items') i))
 from qari_private.catalog_releases where id=p_release
$$;
create function public.service_catalog(p_release_id uuid) returns jsonb language sql security invoker set search_path='' as $$ select qari_private.service_catalog(p_release_id) $$;
create function qari_private.ack_catalog(p_release uuid,p_hash text,p_service text) returns void language plpgsql security definer set search_path='' as $$
begin
 if length(coalesce(p_service,'')) not between 1 and 120 then raise exception 'Service version is required.'; end if;
 update qari_private.catalog_releases set service_ack_hash=p_hash,service_revision=p_service where id=p_release and manifest_sha256=p_hash;
 if not found then raise exception 'Catalog hash mismatch.'; end if;
end $$;
create function public.service_ack_catalog(p_release_id uuid,p_sha256 text,p_service_revision text) returns void
language sql security invoker set search_path='' as $$ select qari_private.ack_catalog(p_release_id,p_sha256,p_service_revision) $$;

do $$ declare t text;
begin
 foreach t in array array['catalog_releases','assessment_policies','published_configuration','teacher_assets'] loop
 execute format('alter table qari_private.%I enable row level security',t);
 execute format('revoke all on qari_private.%I from public,anon,authenticated',t);
 end loop;
end $$;
revoke all on function qari_private.pin_session_catalog(),qari_private.catalog_manifest(uuid),
 qari_private.save_catalog(uuid,uuid,bigint,text,text,jsonb,text),qari_private.publish_catalog(uuid,uuid,bigint,text),
 qari_private.service_catalog(uuid),qari_private.ack_catalog(uuid,text,text) from public,anon,authenticated;
grant execute on function qari_private.catalog_manifest(uuid),qari_private.save_catalog(uuid,uuid,bigint,text,text,jsonb,text),
 qari_private.publish_catalog(uuid,uuid,bigint,text) to authenticated;
grant execute on function qari_private.service_catalog(uuid),qari_private.ack_catalog(uuid,text,text) to service_role;
revoke all on function public.published_catalog(uuid),public.admin_save_catalog_draft(uuid,uuid,bigint,text,text,jsonb,text),
 public.admin_publish_catalog(uuid,uuid,bigint,text) from public,anon;
grant execute on function public.published_catalog(uuid),public.admin_save_catalog_draft(uuid,uuid,bigint,text,text,jsonb,text),
 public.admin_publish_catalog(uuid,uuid,bigint,text) to authenticated;
revoke all on function public.service_catalog(uuid),public.service_ack_catalog(uuid,text,text) from public,anon,authenticated;
grant execute on function public.service_catalog(uuid),public.service_ack_catalog(uuid,text,text) to service_role;
commit;
