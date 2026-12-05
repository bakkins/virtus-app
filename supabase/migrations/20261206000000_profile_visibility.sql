-- Keep profile rows visible only when the viewer is allowed to see them.
--
-- The old policy allowed any authenticated user to read every profile, which
-- made the "Discoverable" switch cosmetic: a client could query the whole table
-- directly and enumerate usernames, bios and visibility settings.
--
-- Own profile, discoverable profiles, accepted friends and users with a
-- pending friendship remain readable. Search still filters discoverable in the
-- client for the normal "find people" flow.

drop policy if exists profiles_select_authenticated on public.profiles;
drop policy if exists profiles_select_visible on public.profiles;

create policy profiles_select_visible on public.profiles
  for select to authenticated using (
    auth.uid() = id
    or discoverable = true
    or public.are_friends(auth.uid(), id)
    or exists (
      select 1
      from public.friendships f
      where (f.requester_id = auth.uid() and f.addressee_id = id)
         or (f.addressee_id = auth.uid() and f.requester_id = id)
    )
  );
