-- Share profile content with friends or everyone.
--
-- Workout rows carry a denormalized summary so other people can see a workout
-- card without reading its sets. Full exercises and sets are only readable when
-- the owner allows details. Personal records are snapshotted separately so they
-- can be shared even when workout details are hidden.

alter table public.workouts
  add column if not exists show_details boolean not null default true,
  add column if not exists exercise_count integer not null default 0,
  add column if not exists set_count integer not null default 0,
  add column if not exists total_volume double precision not null default 0;

-- Backfill summaries for workouts synced before these columns existed.
update public.workouts w
set exercise_count = summary.exercise_count,
    set_count = summary.set_count,
    total_volume = summary.total_volume
from (
  select
    w2.id,
    count(distinct e.id)::integer as exercise_count,
    count(s.id)::integer as set_count,
    coalesce(sum(s.weight * s.reps), 0)::double precision as total_volume
  from public.workouts w2
  left join public.workout_exercises e on e.workout_id = w2.id
  left join public.workout_sets s on s.exercise_id = e.id
  group by w2.id
) summary
where summary.id = w.id;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'workouts_visibility_check'
  ) then
    alter table public.workouts
      add constraint workouts_visibility_check
      check (visibility in ('private', 'friends', 'everyone'));
  end if;
end $$;

create table if not exists public.profile_personal_records (
  user_id uuid not null references auth.users(id) on delete cascade,
  normalized_name text not null,
  exercise_name text not null,
  set_count integer not null default 0,
  best_weight double precision not null default 0,
  best_weight_reps integer not null default 0,
  best_e1rm double precision not null default 0,
  best_e1rm_weight double precision not null default 0,
  best_e1rm_reps integer not null default 0,
  best_volume double precision not null default 0,
  best_volume_weight double precision not null default 0,
  best_volume_reps integer not null default 0,
  best_reps integer not null default 0,
  best_reps_weight double precision not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, normalized_name)
);

create index if not exists profile_personal_records_user_idx
  on public.profile_personal_records (user_id, best_e1rm desc);

alter table public.profile_personal_records enable row level security;

drop policy if exists profile_personal_records_select_visible
  on public.profile_personal_records;
create policy profile_personal_records_select_visible
  on public.profile_personal_records
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.profiles p
      where p.id = user_id
        and (
          p.prs_visibility = 'everyone'
          or (
            p.prs_visibility = 'friends'
            and auth.uid() is not null
            and public.are_friends(auth.uid(), user_id)
          )
        )
    )
  );

drop policy if exists profile_personal_records_insert_own
  on public.profile_personal_records;
create policy profile_personal_records_insert_own
  on public.profile_personal_records
  for insert with check (auth.uid() = user_id);

drop policy if exists profile_personal_records_update_own
  on public.profile_personal_records;
create policy profile_personal_records_update_own
  on public.profile_personal_records
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists profile_personal_records_delete_own
  on public.profile_personal_records;
create policy profile_personal_records_delete_own
  on public.profile_personal_records
  for delete using (auth.uid() = user_id);

-- Profile-level workout sharing. A viewer must be allowed by both the profile
-- section setting (workouts_visibility) and the individual workout setting.
create or replace function public.profile_workouts_visible(owner uuid)
returns boolean
language sql
stable
security invoker
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = owner
      and (
        p.workouts_visibility = 'everyone'
        or (
          p.workouts_visibility = 'friends'
          and auth.uid() is not null
          and public.are_friends(auth.uid(), owner)
        )
      )
  );
$$;

create or replace function public.workout_shared_with_viewer(w public.workouts)
returns boolean
language sql
stable
security invoker
set search_path = public
as $$
  select w.status = 'completed'
    and w.deleted_at is null
    and public.profile_workouts_visible(w.user_id)
    and (
      w.visibility = 'everyone'
      or (
        w.visibility = 'friends'
        and auth.uid() is not null
        and public.are_friends(auth.uid(), w.user_id)
      )
    );
$$;

-- Shared workouts: owner, or a completed workout shared with the viewer.
drop policy if exists workouts_select_own on public.workouts;
drop policy if exists workouts_select_visible on public.workouts;
create policy workouts_select_visible on public.workouts
  for select using (
    auth.uid() = user_id
    or public.workout_shared_with_viewer(workouts)
  );

-- Details are only readable when the owner allows them.
drop policy if exists workout_exercises_select_own on public.workout_exercises;
drop policy if exists workout_exercises_select_visible
  on public.workout_exercises;
create policy workout_exercises_select_visible on public.workout_exercises
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.workouts w
      where w.id = workout_id
        and w.show_details = true
        and public.workout_shared_with_viewer(w)
    )
  );

drop policy if exists workout_sets_select_own on public.workout_sets;
drop policy if exists workout_sets_select_visible on public.workout_sets;
create policy workout_sets_select_visible on public.workout_sets
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.workout_exercises e
      join public.workouts w on w.id = e.workout_id
      where e.id = exercise_id
        and w.show_details = true
        and public.workout_shared_with_viewer(w)
    )
  );
