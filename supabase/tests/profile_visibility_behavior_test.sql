begin;

select plan(4);

-- Two users and two profiles: Alice is not discoverable, Bob is.
insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password,
  email_confirmed_at, created_at, updated_at,
  raw_app_meta_data, raw_user_meta_data
) values
  (
    '00000000-0000-0000-0000-00000000000a',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'alice@example.com', '',
    now(), now(), now(),
    '{"provider":"email","providers":["email"]}', '{}'
  ),
  (
    '00000000-0000-0000-0000-00000000000b',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'bob@example.com', '',
    now(), now(), now(),
    '{"provider":"email","providers":["email"]}', '{}'
  );

insert into public.profiles (id, display_name, username, discoverable)
values
  ('00000000-0000-0000-0000-00000000000a', 'Alice', 'alice', false),
  ('00000000-0000-0000-0000-00000000000b', 'Bob', 'bob', true);

-- Act as Bob. Alice is not discoverable and they are not friends.
set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-00000000000b',
  true
);
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.profiles
   where id = '00000000-0000-0000-0000-00000000000a'),
  0::bigint,
  'a stranger cannot read a non-discoverable profile'
);

select is(
  (select count(*) from public.profiles
   where id = '00000000-0000-0000-0000-00000000000b'),
  1::bigint,
  'a user can always read their own profile'
);

-- Make them friends. Alice's profile should now be readable.
reset role;

insert into public.friendships (requester_id, addressee_id, status)
values (
  '00000000-0000-0000-0000-00000000000a',
  '00000000-0000-0000-0000-00000000000b',
  'accepted'
);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-00000000000b',
  true
);
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.profiles
   where id = '00000000-0000-0000-0000-00000000000a'),
  1::bigint,
  'accepted friends can read a non-discoverable profile'
);

-- A pending request also needs the profile so the recipient can decide.
reset role;

delete from public.friendships
where requester_id = '00000000-0000-0000-0000-00000000000a'
  and addressee_id = '00000000-0000-0000-0000-00000000000b';

insert into public.friendships (requester_id, addressee_id, status)
values (
  '00000000-0000-0000-0000-00000000000a',
  '00000000-0000-0000-0000-00000000000b',
  'pending'
);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-00000000000b',
  true
);
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}',
  true
);

select is(
  (select count(*) from public.profiles
   where id = '00000000-0000-0000-0000-00000000000a'),
  1::bigint,
  'a pending request exposes the profile needed to respond'
);

reset role;

select * from finish();

rollback;
