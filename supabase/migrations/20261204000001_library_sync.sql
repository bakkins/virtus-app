-- Private library sync for signed-in users: exercise templates, routines,
-- routine exercises and manual personal-record entries.
--
-- All four tables are private to their owner. Templates and manual PRs use a
-- normalized exercise name as their cross-device identity so the same exercise
-- created offline on two devices merges instead of duplicating. Routine
-- exercises store the exercise name and resolve a local template on pull.

create table if not exists public.exercise_templates (
  user_id uuid not null references auth.users(id) on delete cascade,
  normalized_name text not null,
  name text not null,
  category text,
  pr_rep_count integer,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  primary key (user_id, normalized_name)
);

create table if not exists public.routines (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.routine_exercises (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  routine_id uuid not null references public.routines(id) on delete cascade,
  name text not null,
  position integer not null,
  set_count integer not null default 1
);

create table if not exists public.exercise_prs (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  normalized_name text not null,
  exercise_name text not null,
  rep_count integer not null,
  weight double precision not null,
  date timestamptz not null,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists exercise_templates_user_updated_idx
  on public.exercise_templates (user_id, updated_at);

create index if not exists routines_user_updated_idx
  on public.routines (user_id, updated_at);

create index if not exists routine_exercises_routine_idx
  on public.routine_exercises (routine_id, position);

create index if not exists exercise_prs_user_updated_idx
  on public.exercise_prs (user_id, updated_at);

create index if not exists exercise_prs_user_name_idx
  on public.exercise_prs (user_id, normalized_name);

alter table public.exercise_templates enable row level security;
alter table public.routines enable row level security;
alter table public.routine_exercises enable row level security;
alter table public.exercise_prs enable row level security;

drop policy if exists exercise_templates_select_own on public.exercise_templates;
create policy exercise_templates_select_own on public.exercise_templates
  for select using (auth.uid() = user_id);

drop policy if exists exercise_templates_insert_own on public.exercise_templates;
create policy exercise_templates_insert_own on public.exercise_templates
  for insert with check (auth.uid() = user_id);

drop policy if exists exercise_templates_update_own on public.exercise_templates;
create policy exercise_templates_update_own on public.exercise_templates
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists exercise_templates_delete_own on public.exercise_templates;
create policy exercise_templates_delete_own on public.exercise_templates
  for delete using (auth.uid() = user_id);

drop policy if exists routines_select_own on public.routines;
create policy routines_select_own on public.routines
  for select using (auth.uid() = user_id);

drop policy if exists routines_insert_own on public.routines;
create policy routines_insert_own on public.routines
  for insert with check (auth.uid() = user_id);

drop policy if exists routines_update_own on public.routines;
create policy routines_update_own on public.routines
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists routines_delete_own on public.routines;
create policy routines_delete_own on public.routines
  for delete using (auth.uid() = user_id);

drop policy if exists routine_exercises_select_own on public.routine_exercises;
create policy routine_exercises_select_own on public.routine_exercises
  for select using (auth.uid() = user_id);

drop policy if exists routine_exercises_insert_own on public.routine_exercises;
create policy routine_exercises_insert_own on public.routine_exercises
  for insert with check (auth.uid() = user_id);

drop policy if exists routine_exercises_update_own on public.routine_exercises;
create policy routine_exercises_update_own on public.routine_exercises
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists routine_exercises_delete_own on public.routine_exercises;
create policy routine_exercises_delete_own on public.routine_exercises
  for delete using (auth.uid() = user_id);

drop policy if exists exercise_prs_select_own on public.exercise_prs;
create policy exercise_prs_select_own on public.exercise_prs
  for select using (auth.uid() = user_id);

drop policy if exists exercise_prs_insert_own on public.exercise_prs;
create policy exercise_prs_insert_own on public.exercise_prs
  for insert with check (auth.uid() = user_id);

drop policy if exists exercise_prs_update_own on public.exercise_prs;
create policy exercise_prs_update_own on public.exercise_prs
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists exercise_prs_delete_own on public.exercise_prs;
create policy exercise_prs_delete_own on public.exercise_prs
  for delete using (auth.uid() = user_id);
