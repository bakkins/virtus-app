-- Workout comments for the friends activity feed.
--
-- A comment can be read on any workout the viewer can see, and can only be
-- created for a visible workout. Comment authors can delete their own comments,
-- and a workout owner can remove comments left on their workout.

create table if not exists public.workout_comments (
  id uuid primary key default gen_random_uuid(),
  workout_id uuid not null references public.workouts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index if not exists workout_comments_workout_idx
  on public.workout_comments (workout_id, created_at);

alter table public.workout_comments enable row level security;

drop policy if exists workout_comments_select_visible on public.workout_comments;
create policy workout_comments_select_visible on public.workout_comments
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.workouts w
      where w.id = workout_comments.workout_id
        and (
          auth.uid() = w.user_id
          or public.workout_shared_with_viewer(w)
        )
    )
  );

drop policy if exists workout_comments_insert_own on public.workout_comments;
create policy workout_comments_insert_own on public.workout_comments
  for insert with check (
    auth.uid() = user_id
    and exists (
      select 1
      from public.workouts w
      where w.id = workout_comments.workout_id
        and (
          auth.uid() = w.user_id
          or public.workout_shared_with_viewer(w)
        )
    )
  );

drop policy if exists workout_comments_delete_own_or_owner
  on public.workout_comments;
create policy workout_comments_delete_own_or_owner on public.workout_comments
  for delete using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.workouts w
      where w.id = workout_comments.workout_id
        and auth.uid() = w.user_id
    )
  );
