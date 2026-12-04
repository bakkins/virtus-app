-- Per-routine sharing with friends.
--
-- Routines remain private by default. A routine can be shared with accepted
-- friends or everyone. Routine exercises are readable only when their parent
-- routine is shared with the viewer. All writes stay owner-only.

alter table public.routines
  add column if not exists visibility text not null default 'private';

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'routines_visibility_check'
  ) then
    alter table public.routines
      add constraint routines_visibility_check
      check (visibility in ('private', 'friends', 'everyone'));
  end if;
end $$;

create index if not exists routines_user_visibility_updated_idx
  on public.routines (user_id, visibility, updated_at);

create or replace function public.routine_shared_with_viewer(r public.routines)
returns boolean
language sql
stable
security invoker
set search_path = public
as $$
  select r.deleted_at is null
    and (
      r.visibility = 'everyone'
      or (
        r.visibility = 'friends'
        and auth.uid() is not null
        and public.are_friends(auth.uid(), r.user_id)
      )
    );
$$;

drop policy if exists routines_select_own on public.routines;
drop policy if exists routines_select_visible on public.routines;
create policy routines_select_visible on public.routines
  for select using (
    auth.uid() = user_id
    or public.routine_shared_with_viewer(routines)
  );

drop policy if exists routine_exercises_select_own on public.routine_exercises;
drop policy if exists routine_exercises_select_visible
  on public.routine_exercises;
create policy routine_exercises_select_visible on public.routine_exercises
  for select using (
    auth.uid() = user_id
    or exists (
      select 1
      from public.routines r
      where r.id = routine_id
        and public.routine_shared_with_viewer(r)
    )
  );
