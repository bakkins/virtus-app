-- Public identity and mutual friendships.
--
-- Profiles stay owned by the signed-in user. Every authenticated user can read
-- the basic profile card (name, @username, avatar, bio) so they can find people
-- and send friend requests. Personal records and workouts are gated separately
-- by prs_visibility / workouts_visibility in later migrations.

alter table public.profiles
  add column if not exists username text,
  add column if not exists prs_visibility text not null default 'private',
  add column if not exists workouts_visibility text not null default 'private',
  add column if not exists discoverable boolean not null default true;

create unique index if not exists profiles_username_unique
  on public.profiles (lower(username))
  where username is not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'profiles_username_format'
  ) then
    alter table public.profiles
      add constraint profiles_username_format
      check (
        username is null
        or username ~ '^[A-Za-z][A-Za-z0-9_]{2,19}$'
      );
  end if;

  if not exists (
    select 1 from pg_constraint where conname = 'profiles_prs_visibility_check'
  ) then
    alter table public.profiles
      add constraint profiles_prs_visibility_check
      check (prs_visibility in ('private', 'friends', 'everyone'));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_workouts_visibility_check'
  ) then
    alter table public.profiles
      add constraint profiles_workouts_visibility_check
      check (workouts_visibility in ('private', 'friends', 'everyone'));
  end if;
end $$;

drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_select_authenticated on public.profiles;
create policy profiles_select_authenticated on public.profiles
  for select to authenticated using (true);

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references auth.users(id) on delete cascade,
  addressee_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (requester_id <> addressee_id)
);

create unique index if not exists friendships_pair_unique
  on public.friendships (
    least(requester_id, addressee_id),
    greatest(requester_id, addressee_id)
  );

create index if not exists friendships_requester_idx
  on public.friendships (requester_id, status);

create index if not exists friendships_addressee_idx
  on public.friendships (addressee_id, status);

alter table public.friendships enable row level security;

drop policy if exists friendships_select_own on public.friendships;
create policy friendships_select_own on public.friendships
  for select using (
    auth.uid() = requester_id or auth.uid() = addressee_id
  );

drop policy if exists friendships_insert_own on public.friendships;
create policy friendships_insert_own on public.friendships
  for insert with check (
    auth.uid() = requester_id and status = 'pending'
  );

drop policy if exists friendships_update_addressee on public.friendships;
create policy friendships_update_addressee on public.friendships
  for update using (auth.uid() = addressee_id)
  with check (auth.uid() = addressee_id and status = 'accepted');

drop policy if exists friendships_delete_own on public.friendships;
create policy friendships_delete_own on public.friendships
  for delete using (
    auth.uid() = requester_id or auth.uid() = addressee_id
  );

create or replace function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security invoker
set search_path = public
as $$
  select exists (
    select 1
    from public.friendships f
    where f.status = 'accepted'
      and (
        (f.requester_id = a and f.addressee_id = b)
        or (f.requester_id = b and f.addressee_id = a)
      )
  );
$$;
