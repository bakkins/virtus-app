begin;

select plan(2);

select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'profiles_select_visible'
  ),
  'profiles has a visibility-aware select policy'
);

select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'profiles_select_authenticated'
  ),
  'the old read-every-profile policy is gone'
);

select * from finish();

rollback;
