begin;

select plan(11);

insert into auth.users (
  id,
  instance_id,
  aud,
  role,
  email,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
values
  (
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'admin-test@aiqari.local',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Admin Test","terms_accepted":true}'::jsonb,
    now(),
    now()
  ),
  (
    '20000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'parent-test@aiqari.local',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Parent Test","terms_accepted":true}'::jsonb,
    now(),
    now()
  );

insert into public.admin_users (user_id, display_name)
values ('10000000-0000-0000-0000-000000000001', 'Admin Test');

insert into public.children (id, parent_id, display_name)
values (
  '30000000-0000-0000-0000-000000000003',
  '20000000-0000-0000-0000-000000000002',
  'Learner Test'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"20000000-0000-0000-0000-000000000002","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.admin_parent_profiles),
  0::bigint,
  'A parent cannot read admin monitoring profiles'
);

select is(
  (select count(*) from public.profiles),
  1::bigint,
  'A parent still reads only their own profile'
);

select set_config(
  'request.jwt.claims',
  '{"sub":"10000000-0000-0000-0000-000000000001","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.admin_parent_profiles),
  1::bigint,
  'The active administrator reads the non-admin parent profile'
);

select is(
  (select count(*) from public.admin_children),
  1::bigint,
  'The active administrator reads learner monitoring data'
);

select is(
  (select count(*) from public.profiles),
  1::bigint,
  'The administrator has no cross-family base-table policy'
);

select ok(
  not has_table_privilege('authenticated', 'public.admin_users', 'INSERT'),
  'Authenticated clients cannot provision administrators'
);

select ok(
  (
    select bool_and(coalesce(view_class.reloptions @> array['security_invoker=true'], false))
    from pg_class as view_class
    join pg_namespace as view_schema on view_schema.oid = view_class.relnamespace
    where view_schema.nspname = 'public'
      and view_class.relname like 'admin_%'
      and view_class.relkind = 'v'
  ),
  'Every public admin monitoring view uses security-invoker semantics'
);

select hasnt_column(
  'public',
  'admin_parent_profiles',
  'phone',
  'Parent phone numbers are excluded'
);

select hasnt_column(
  'public',
  'admin_children',
  'birth_year',
  'Learner birth years are excluded'
);

select hasnt_column(
  'public',
  'admin_recitation_attempts',
  'storage_path',
  'Recording paths are excluded'
);

select hasnt_column(
  'public',
  'admin_pronunciation_results',
  'provider_payload',
  'Raw provider payloads are excluded'
);

select * from finish();
rollback;
