-- Friends activity feed: one like per user per visible workout.
--
-- The feed itself is assembled from workouts and profile_personal_records that
-- existing RLS already limits to friends/everyone sharing. Likes are readable
-- on any workout the viewer can see and can only be created for visible
-- workouts. A user can remove only their own like.

create table if not exists public.workout_likes (
  workout_id uuid not null references public.workouts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (workout_id, user_id)
);

alter table public.workout_likes enable row level security;

drop policy if exists workout_likes_select_visible on public.workout_likes;
create policy workout_likes_select_visible on public.workout_likes
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.workouts w
      where w.id = workout_likes.workout_id
        and (
          auth.uid() = w.user_id
          or public.workout_shared_with_viewer(w)
        )
    )
  );

drop policy if exists workout_likes_insert_own on public.workout_likes;
create policy workout_likes_insert_own on public.workout_likes
  for insert with check (
    auth.uid() = user_id
    and exists (
      select 1
      from public.workouts w
      where w.id = workout_likes.workout_id
        and (
          auth.uid() = w.user_id
          or public.workout_shared_with_viewer(w)
        )
    )
  );

drop policy if exists workout_likes_delete_own on public.workout_likes;
create policy workout_likes_delete_own on public.workout_likes
  for delete using (auth.uid() = user_id);
