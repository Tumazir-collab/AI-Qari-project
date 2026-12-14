create table if not exists public.family_settings (
  parent_id uuid primary key references public.profiles(id) on delete cascade,
  study_days_per_week integer not null default 5 check (study_days_per_week between 4 and 6),
  session_minutes integer not null default 30 check (session_minutes between 15 and 60),
  repetitions_per_letter integer not null default 5 check (repetitions_per_letter between 3 and 10),
  reminder_time time,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.children (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 2 and 80),
  birth_year integer check (
    birth_year is null or
    birth_year between 2012 and extract(year from timezone('utc', now()))::integer
  ),
  learning_pace text not null default 'standard' check (learning_pace in ('relaxed', 'standard', 'accelerated')),
  current_takhti integer not null default 1 check (current_takhti >= 1),
  mastery_threshold integer not null default 80 check (mastery_threshold between 60 and 100),
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (id, parent_id)
);

create table if not exists public.learning_sessions (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  takhti_number integer not null check (takhti_number >= 1),
  scheduled_for timestamptz,
  started_at timestamptz,
  ended_at timestamptz,
  status text not null default 'scheduled' check (
    status in ('scheduled', 'in_progress', 'completed', 'missed', 'rescheduled')
  ),
  accuracy_score numeric(5,2) check (accuracy_score is null or accuracy_score between 0 and 100),
  duration_seconds integer check (duration_seconds is null or duration_seconds >= 0),
  repetitions_completed integer not null default 0 check (repetitions_completed >= 0),
  performance_label text check (
    performance_label is null or performance_label in ('sharp', 'normal', 'weak')
  ),
  notes text,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint learning_sessions_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade
);

create index if not exists children_parent_active_idx
on public.children(parent_id, is_active, created_at desc);

create index if not exists learning_sessions_parent_child_started_idx
on public.learning_sessions(parent_id, child_id, started_at desc);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

drop trigger if exists family_settings_set_updated_at on public.family_settings;
create trigger family_settings_set_updated_at
before update on public.family_settings
for each row
execute function public.set_updated_at();

drop trigger if exists children_set_updated_at on public.children;
create trigger children_set_updated_at
before update on public.children
for each row
execute function public.set_updated_at();

drop trigger if exists learning_sessions_set_updated_at on public.learning_sessions;
create trigger learning_sessions_set_updated_at
before update on public.learning_sessions
for each row
execute function public.set_updated_at();

alter table public.family_settings enable row level security;
alter table public.children enable row level security;
alter table public.learning_sessions enable row level security;

drop policy if exists "Parents can read own family settings" on public.family_settings;
create policy "Parents can read own family settings"
on public.family_settings
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own family settings" on public.family_settings;
create policy "Parents can insert own family settings"
on public.family_settings
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own family settings" on public.family_settings;
create policy "Parents can update own family settings"
on public.family_settings
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can read own children" on public.children;
create policy "Parents can read own children"
on public.children
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own children" on public.children;
create policy "Parents can insert own children"
on public.children
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own children" on public.children;
create policy "Parents can update own children"
on public.children
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can read own learning sessions" on public.learning_sessions;
create policy "Parents can read own learning sessions"
on public.learning_sessions
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own learning sessions" on public.learning_sessions;
create policy "Parents can insert own learning sessions"
on public.learning_sessions
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own learning sessions" on public.learning_sessions;
create policy "Parents can update own learning sessions"
on public.learning_sessions
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

grant usage on schema public to authenticated;
grant select, insert, update on public.family_settings to authenticated;
grant select, insert, update on public.children to authenticated;
grant select, insert, update on public.learning_sessions to authenticated;
