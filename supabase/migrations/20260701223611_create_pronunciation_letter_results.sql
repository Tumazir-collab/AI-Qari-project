create table if not exists public.makharij_rules (
  letter text primary key,
  makharij_category text not null,
  hint text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

insert into public.makharij_rules (letter, makharij_category, hint, sort_order)
values
  ('ء', 'Throat', 'Keep the sound clear from the throat.', 10),
  ('ه', 'Throat', 'Let the breath start softly from the throat.', 20),
  ('ع', 'Middle throat', 'Open the throat gently and say it slowly.', 30),
  ('ح', 'Middle throat', 'Make the sound airy from the throat.', 40),
  ('غ', 'Upper throat', 'Lift the back of the tongue near the throat.', 50),
  ('خ', 'Upper throat', 'Keep the back-throat sound clear and steady.', 60),
  ('ق', 'Back tongue', 'Lift the back of the tongue for a strong sound.', 70),
  ('ك', 'Back tongue', 'Touch the back of the tongue lightly.', 80),
  ('ج', 'Middle tongue', 'Keep the middle tongue sound clean.', 90),
  ('ش', 'Middle tongue', 'Spread the middle tongue sound softly.', 100),
  ('ي', 'Middle tongue', 'Keep the middle tongue relaxed.', 110),
  ('ض', 'Side tongue', 'Let the side of the tongue press gently.', 120),
  ('ل', 'Tongue edge', 'Touch the tongue edge clearly.', 130),
  ('ن', 'Tongue tip', 'Use the tongue tip and a gentle nasal sound.', 140),
  ('ر', 'Tongue tip', 'Keep the tongue tip controlled.', 150),
  ('ط', 'Tongue tip', 'Keep the heavy sound strong but not rushed.', 160),
  ('د', 'Tongue tip', 'Touch the tongue tip clearly.', 170),
  ('ت', 'Tongue tip', 'Make a light tongue-tip sound.', 180),
  ('ص', 'Tongue tip', 'Keep the heavy sound clear and stretched.', 190),
  ('ز', 'Tongue tip', 'Keep the buzzing tongue sound steady.', 200),
  ('س', 'Tongue tip', 'Let the sound flow gently from the tongue tip.', 210),
  ('ظ', 'Tongue tip', 'Keep the heavy tongue-tip sound controlled.', 220),
  ('ذ', 'Tongue tip', 'Touch the tongue to the teeth lightly.', 230),
  ('ث', 'Tongue tip', 'Let air pass gently between tongue and teeth.', 240),
  ('ف', 'Lips and teeth', 'Use the lips and teeth carefully.', 250),
  ('ب', 'Lips', 'Close the lips clearly, then release.', 260),
  ('م', 'Lips', 'Close the lips gently with nasal sound.', 270),
  ('و', 'Lips', 'Round the lips clearly.', 280)
on conflict (letter) do update set
  makharij_category = excluded.makharij_category,
  hint = excluded.hint,
  sort_order = excluded.sort_order,
  is_active = true,
  updated_at = timezone('utc', now());

create table if not exists public.pronunciation_letter_results (
  id uuid primary key default gen_random_uuid(),
  result_id uuid not null references public.pronunciation_results(id) on delete cascade,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  letter text not null check (char_length(trim(letter)) > 0),
  makharij_category text not null default 'General',
  letter_score numeric not null default 0 check (letter_score >= 0 and letter_score <= 100),
  hint text not null default '',
  needs_practice boolean not null default false,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (result_id, letter),
  foreign key (child_id, parent_id) references public.children(id, parent_id) on delete cascade
);

create index if not exists pronunciation_letter_results_result_id_idx
  on public.pronunciation_letter_results (result_id);

create index if not exists pronunciation_letter_results_parent_child_idx
  on public.pronunciation_letter_results (parent_id, child_id);

drop trigger if exists update_pronunciation_letter_results_updated_at
  on public.pronunciation_letter_results;
create trigger update_pronunciation_letter_results_updated_at
  before update on public.pronunciation_letter_results
  for each row
  execute function public.set_updated_at();

drop trigger if exists update_makharij_rules_updated_at on public.makharij_rules;
create trigger update_makharij_rules_updated_at
  before update on public.makharij_rules
  for each row
  execute function public.set_updated_at();

alter table public.makharij_rules enable row level security;
alter table public.pronunciation_letter_results enable row level security;

drop policy if exists "Authenticated parents can read active makharij rules"
  on public.makharij_rules;
create policy "Authenticated parents can read active makharij rules"
  on public.makharij_rules
  for select
  to authenticated
  using (is_active);

drop policy if exists "Parents can read their pronunciation letter results"
  on public.pronunciation_letter_results;
create policy "Parents can read their pronunciation letter results"
  on public.pronunciation_letter_results
  for select
  to authenticated
  using ((select auth.uid()) = parent_id);

grant select on public.makharij_rules to authenticated;
grant select on public.pronunciation_letter_results to authenticated;
grant select, insert, update, delete on public.pronunciation_letter_results
to service_role;
