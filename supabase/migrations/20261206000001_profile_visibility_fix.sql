-- Qualify the outer profile id so the pending-friendship branch of the
-- visibility policy cannot accidentally compare against friendships.id.

drop policy if exists profiles_select_visible on public.profiles;

create policy profiles_select_visible on public.profiles
  for select to authenticated using (
    auth.uid() = id
    or discoverable = true
    or public.are_friends(auth.uid(), id)
    or exists (
      select 1
      from public.friendships f
      where (f.requester_id = auth.uid() and f.addressee_id = public.profiles.id)
         or (f.addressee_id = auth.uid() and f.requester_id = public.profiles.id)
    )
  );
