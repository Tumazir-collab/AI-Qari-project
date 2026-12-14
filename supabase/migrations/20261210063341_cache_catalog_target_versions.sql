begin;

-- Existing and edited releases use the same canonical item bytes as attempt pinning.
create function qari_private.catalog_target_versions(manifest jsonb) returns jsonb
language sql immutable strict security invoker set search_path='' as $$
  select jsonb_object_agg(item->>'id', encode(sha256(convert_to(item::text, 'UTF8')), 'hex'))
  from jsonb_array_elements(manifest->'items') item
$$;
revoke all on function qari_private.catalog_target_versions(jsonb) from public, anon, authenticated;

alter table qari_private.catalog_releases add column target_versions jsonb
  generated always as (qari_private.catalog_target_versions(manifest)) stored;

create or replace function qari_private.catalog_manifest(p_release uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare release qari_private.catalog_releases%rowtype;
begin
 perform qari_private.assert_parent_session();
 select * into release from qari_private.catalog_releases where id=coalesce(p_release,(select catalog_id from qari_private.published_configuration));
 if release.id is null or (release.status='draft' and coalesce(qari_private.console_role(),'') not in ('owner','manager')) then
   raise exception 'Catalog unavailable.' using errcode='42501';
 end if;
 return jsonb_build_object('id',release.id,'sha256',release.manifest_sha256,'manifest_text',release.manifest::text,
   'target_versions',release.target_versions);
end $$;

create or replace function qari_private.service_catalog(p_release uuid) returns jsonb language sql security definer set search_path='' as $$
 select jsonb_build_object('id',id,'manifest_text',manifest::text,'sha256',manifest_sha256,
 'target_versions',target_versions)
 from qari_private.catalog_releases where id=p_release
$$;

commit;
