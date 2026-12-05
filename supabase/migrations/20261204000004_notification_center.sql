-- In-app notification center for social events.
--
-- Triggers queue one row per recipient for friend requests, accepted requests,
-- workout likes, and workout comments. Recipients can read their own rows and
-- mark them read through security-definer RPCs. The table is also published to
-- Realtime so the app bar badge can update without a refresh.

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references auth.users(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  type text not null check (
    type in (
      'workout_like',
      'workout_comment',
      'friend_request',
      'friend_accepted'
    )
  ),
  title text not null,
  body text not null,
  workout_id uuid references public.workouts(id) on delete set null,
  comment_id uuid references public.workout_comments(id) on delete set null,
  friendship_id uuid references public.friendships(id) on delete set null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists notifications_recipient_created_idx
  on public.notifications (recipient_id, created_at desc);

create index if not exists notifications_unread_idx
  on public.notifications (recipient_id)
  where read_at is null;

alter table public.notifications enable row level security;

revoke all on public.notifications from anon;
revoke insert, update, delete on public.notifications from authenticated;
grant select on public.notifications to authenticated;

drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications
  for select using (auth.uid() = recipient_id);

-- No insert/update/delete policies: rows are written by triggers and read state
-- is changed through the RPCs below.

create or replace function public.mark_notification_read(
  p_notification_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  update public.notifications
  set read_at = coalesce(read_at, now())
  where id = p_notification_id
    and recipient_id = auth.uid();
end;
$$;

create or replace function public.mark_all_notifications_read()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  update public.notifications
  set read_at = now()
  where recipient_id = auth.uid()
    and read_at is null;
end;
$$;

revoke all on function public.mark_notification_read(uuid)
  from public, anon;
revoke all on function public.mark_all_notifications_read()
  from public, anon;
grant execute on function public.mark_notification_read(uuid)
  to authenticated;
grant execute on function public.mark_all_notifications_read()
  to authenticated;

create or replace function public.social_actor_name(p_user_id uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (
      select coalesce(nullif(btrim(display_name), ''), '@' || username)
      from public.profiles
      where id = p_user_id
    ),
    'Someone'
  );
$$;

create or replace function public.queue_social_notification(
  p_recipient_id uuid,
  p_actor_id uuid,
  p_type text,
  p_title text,
  p_body text,
  p_workout_id uuid default null,
  p_comment_id uuid default null,
  p_friendship_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_recipient_id is null or p_recipient_id = p_actor_id then
    return;
  end if;

  insert into public.notifications (
    recipient_id,
    actor_id,
    type,
    title,
    body,
    workout_id,
    comment_id,
    friendship_id
  )
  values (
    p_recipient_id,
    p_actor_id,
    p_type,
    p_title,
    left(p_body, 240),
    p_workout_id,
    p_comment_id,
    p_friendship_id
  );
end;
$$;

revoke all on function public.social_actor_name(uuid)
  from public, anon, authenticated;
revoke all on function public.queue_social_notification(
  uuid, uuid, text, text, text, uuid, uuid, uuid
) from public, anon, authenticated;

create or replace function public.notify_workout_like()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_id uuid;
  v_workout_name text;
begin
  select w.user_id, w.name
  into v_owner_id, v_workout_name
  from public.workouts w
  where w.id = NEW.workout_id;

  if v_owner_id is null or v_owner_id = NEW.user_id then
    return NEW;
  end if;

  -- Avoid notification spam when someone toggles a like repeatedly.
  if exists (
    select 1
    from public.notifications n
    where n.recipient_id = v_owner_id
      and n.actor_id = NEW.user_id
      and n.type = 'workout_like'
      and n.workout_id = NEW.workout_id
      and n.created_at > now() - interval '5 minutes'
  ) then
    return NEW;
  end if;

  perform public.queue_social_notification(
    v_owner_id,
    NEW.user_id,
    'workout_like',
    'New like',
    public.social_actor_name(NEW.user_id)
      || ' liked ' || coalesce(v_workout_name, 'your workout'),
    NEW.workout_id
  );

  return NEW;
end;
$$;

create or replace function public.notify_workout_comment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_id uuid;
  v_workout_name text;
  v_snippet text;
begin
  select w.user_id, w.name
  into v_owner_id, v_workout_name
  from public.workouts w
  where w.id = NEW.workout_id;

  if v_owner_id is null or v_owner_id = NEW.user_id then
    return NEW;
  end if;

  v_snippet := left(regexp_replace(NEW.body, '\s+', ' ', 'g'), 100);

  perform public.queue_social_notification(
    v_owner_id,
    NEW.user_id,
    'workout_comment',
    'New comment',
    public.social_actor_name(NEW.user_id)
      || ' commented on ' || coalesce(v_workout_name, 'your workout')
      || ': "' || v_snippet || '"',
    NEW.workout_id,
    NEW.id
  );

  return NEW;
end;
$$;

create or replace function public.notify_friend_request()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if NEW.status <> 'pending' then
    return NEW;
  end if;

  perform public.queue_social_notification(
    NEW.addressee_id,
    NEW.requester_id,
    'friend_request',
    'Friend request',
    public.social_actor_name(NEW.requester_id)
      || ' sent you a friend request',
    null,
    null,
    NEW.id
  );

  return NEW;
end;
$$;

create or replace function public.notify_friend_accepted()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if NEW.status <> 'accepted' or OLD.status is not distinct from 'accepted' then
    return NEW;
  end if;

  -- Accepting the request clears the pending friend-request notification.
  update public.notifications
  set read_at = coalesce(read_at, now())
  where recipient_id = NEW.addressee_id
    and type = 'friend_request'
    and friendship_id = NEW.id
    and read_at is null;

  perform public.queue_social_notification(
    NEW.requester_id,
    NEW.addressee_id,
    'friend_accepted',
    'Friend request accepted',
    public.social_actor_name(NEW.addressee_id)
      || ' accepted your friend request',
    null,
    null,
    NEW.id
  );

  return NEW;
end;
$$;

create or replace function public.clear_friend_request_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.notifications
  where friendship_id = OLD.id
    and type = 'friend_request';

  return OLD;
end;
$$;

revoke all on function public.notify_workout_like()
  from public, anon, authenticated;
revoke all on function public.notify_workout_comment()
  from public, anon, authenticated;
revoke all on function public.notify_friend_request()
  from public, anon, authenticated;
revoke all on function public.notify_friend_accepted()
  from public, anon, authenticated;
revoke all on function public.clear_friend_request_notification()
  from public, anon, authenticated;

drop trigger if exists workout_likes_notify_owner on public.workout_likes;
create trigger workout_likes_notify_owner
  after insert on public.workout_likes
  for each row execute function public.notify_workout_like();

drop trigger if exists workout_comments_notify_owner
  on public.workout_comments;
create trigger workout_comments_notify_owner
  after insert on public.workout_comments
  for each row execute function public.notify_workout_comment();

drop trigger if exists friendships_notify_addressee on public.friendships;
create trigger friendships_notify_addressee
  after insert on public.friendships
  for each row execute function public.notify_friend_request();

drop trigger if exists friendships_notify_requester on public.friendships;
create trigger friendships_notify_requester
  after update on public.friendships
  for each row execute function public.notify_friend_accepted();

drop trigger if exists friendships_clear_request on public.friendships;
create trigger friendships_clear_request
  before delete on public.friendships
  for each row execute function public.clear_friend_request_notification();

-- Realtime sends inserts and read-state updates to the recipient's device.
do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'notifications'
  ) then
    execute 'alter publication supabase_realtime add table public.notifications';
  end if;
end $$;
