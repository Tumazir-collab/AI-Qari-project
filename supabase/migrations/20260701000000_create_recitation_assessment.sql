insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'recitation-recordings',
  'recitation-recordings',
  false,
  10485760,
  array['audio/wav', 'audio/mpeg', 'audio/mp4', 'audio/aac', 'audio/webm']
)
on conflict (id) do update
set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create table if not exists public.recitation_attempts (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  study_plan_item_id uuid not null references public.study_plan_items(id) on delete cascade,
  lesson_item_id text not null,
  expected_text text not null check (char_length(trim(expected_text)) > 0),
  storage_path text not null check (char_length(trim(storage_path)) > 0),
  status text not null default 'pending' check (status in ('pending', 'uploaded', 'submitted', 'assessed', 'failed')),
  error_message text,
  submitted_at timestamptz,
  assessed_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint recitation_attempts_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  constraint recitation_attempts_lesson_item_id_nonblank_check
    check (char_length(btrim(lesson_item_id)) > 0)
);

create table if not exists public.pronunciation_results (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.recitation_attempts(id) on delete cascade,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  accuracy_score numeric not null default 0 check (accuracy_score >= 0 and accuracy_score <= 100),
  fluency_score numeric not null default 0 check (fluency_score >= 0 and fluency_score <= 100),
  completeness_score numeric not null default 0 check (completeness_score >= 0 and completeness_score <= 100),
  pronunciation_score numeric not null default 0 check (pronunciation_score >= 0 and pronunciation_score <= 100),
  passed boolean not null default false,
  weak_letters text[] not null default array[]::text[],
  makharij_hints text[] not null default array[]::text[],
  feedback text not null default '',
  provider text not null default 'azure_speech',
  provider_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint pronunciation_results_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  unique (attempt_id)
);

create index if not exists recitation_attempts_parent_child_plan_idx
on public.recitation_attempts(parent_id, child_id, study_plan_item_id, created_at desc);

create index if not exists recitation_attempts_lesson_item_idx
on public.recitation_attempts(lesson_item_id);

create index if not exists pronunciation_results_parent_child_idx
on public.pronunciation_results(parent_id, child_id, created_at desc);

drop trigger if exists recitation_attempts_set_updated_at on public.recitation_attempts;
create trigger recitation_attempts_set_updated_at
before update on public.recitation_attempts
for each row
execute function public.set_updated_at();

drop trigger if exists pronunciation_results_set_updated_at on public.pronunciation_results;
create trigger pronunciation_results_set_updated_at
before update on public.pronunciation_results
for each row
execute function public.set_updated_at();

alter table public.recitation_attempts enable row level security;
alter table public.pronunciation_results enable row level security;

drop policy if exists "Parents can read own recitation attempts" on public.recitation_attempts;
create policy "Parents can read own recitation attempts"
on public.recitation_attempts
for select
to authenticated
using ((select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own recitation attempts" on public.recitation_attempts;
create policy "Parents can insert own recitation attempts"
on public.recitation_attempts
for insert
to authenticated
with check (
  (select auth.uid()) = parent_id
  and status = 'pending'
);

drop policy if exists "Parents can update own recitation attempts" on public.recitation_attempts;
create policy "Parents can update own recitation attempts"
on public.recitation_attempts
for update
to authenticated
using (
  (select auth.uid()) = parent_id
  and status in ('pending', 'uploaded')
)
with check (
  (select auth.uid()) = parent_id
  and status in ('uploaded', 'failed')
);

drop policy if exists "Parents can read own pronunciation results" on public.pronunciation_results;
create policy "Parents can read own pronunciation results"
on public.pronunciation_results
for select
to authenticated
using ((select auth.uid()) = parent_id);

drop policy if exists "Parents can upload own recitation recordings" on storage.objects;
create policy "Parents can upload own recitation recordings"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'recitation-recordings'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Parents can read own recitation recordings" on storage.objects;
create policy "Parents can read own recitation recordings"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'recitation-recordings'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Parents can update own recitation recordings" on storage.objects;
create policy "Parents can update own recitation recordings"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'recitation-recordings'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'recitation-recordings'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Parents can delete own recitation recordings" on storage.objects;
create policy "Parents can delete own recitation recordings"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'recitation-recordings'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

grant select, insert on public.recitation_attempts to authenticated;
grant update (status, error_message) on public.recitation_attempts to authenticated;
grant select on public.pronunciation_results to authenticated;
grant select, insert, update, delete on public.recitation_attempts
to service_role;
grant select, insert, update, delete on public.pronunciation_results
to service_role;
