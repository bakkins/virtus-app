# virtus_app

A local-first Flutter workout app.

## Local Supabase development

The app runs fully offline when Supabase is not configured. To enable Account/Auth and workout sync locally:

1. Install Docker Desktop and start it.
2. Install the Supabase CLI.
3. From the repo root, run:
   ```powershell
   supabase start
   supabase migration up
   supabase status
   ```
   `supabase migration up` creates the workout sync/profile tables, the avatar storage bucket, friendships, shared profile records, and RLS policies. Run it once after starting a fresh local stack.
4. Copy `dart_defines.example.json` to a local file such as `dart_defines.local.json` and replace the anon key with the local anon key from `supabase status`. The local file is gitignored.
5. Run the app with:
   ```powershell
   flutter run --dart-define-from-file=dart_defines.local.json
   ```

Use `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` instead if you do not want a define file.

Never commit service-role keys. The Flutter app only needs the URL and anon key.

### Android emulator networking

The Android emulator cannot reach your PC at `127.0.0.1`. Use one of these approaches:

- Use `http://10.0.2.2:54321` in `dart_defines.local.json`, or
- Run `adb reverse tcp:54321 tcp:54321` and keep `http://127.0.0.1:54321`.

Re-run `adb reverse` after restarting the emulator.

### Workout sync

Sync runs only for signed-in users and only includes completed workouts plus their exercises/sets. Drafts, settings, goals, and routines stay local to the current account.

- On sign-in, the app syncs automatically.
- Use **Settings -> Workout sync -> Sync now** for a manual sync.
- Conflicts use last-updated-wins.
- Deleted workouts are synced as tombstones so they stay deleted on other devices.
- Signed-out and unconfigured apps remain fully offline.

#### Local account isolation

Local SQLite rows are tagged with their owner, so multiple accounts can share one device without seeing each other's workouts, routines, templates, PRs, profile, goals, or sync timestamp.

- Data created while signed out belongs to a device-local bucket.
- The first account to sign in claims that local bucket.
- Later accounts get their own bucket; signing out returns to a fresh local bucket instead of exposing the previous account's data.
- Sync only uploads workouts from the current account's bucket.

### User profile

Tap the avatar button in the top bar to edit your profile.

- Display name, bio, and avatar photo are stored locally first.
- When signed in, profile changes sync to the `profiles` table and avatar photos upload to the public `avatars` Storage bucket.
- Profile sync uses last-updated-wins, so the newest edit across devices wins.
- Signed-out users can still set a display name, bio, and initials avatar locally.
- Avatar photos require sign-in because they are uploaded to Supabase Storage.

### Usernames, friends, and sharing

Social features need Supabase plus a signed-in account. Without either, the app stays local-only.

- A username is 3-20 letters, numbers, or underscores, starts with a letter, and is unique ignoring case (`Lauris` and `lauris` are the same name).
- Signed-in users can search by username or display name and send friend requests. Open **Friends** from your profile or **Settings -> Friends**. Friendships are mutual: a request must be accepted before either person sees friend-only content.
- Personal records and recent workouts each have their own visibility: **Private** (default), **Friends**, or **Everyone**.
- Recent workouts show a summary (date, exercise/set counts, volume). Exercise details are a separate switch per workout, so a friend can see that you trained without seeing every set.
- Use the share icon on a workout's history detail screen to change its visibility or hide details.
- Turning off **Discoverable** keeps your profile out of search results.
- Verify the flow with two local Supabase accounts: sign in as A, send a request to B, accept it as B, then open B's profile from A's friends list.

Workout details are protected by RLS as well as the UI. A workout appears on a profile only when both the profile section visibility and the workout's own visibility allow it, and exercise rows are only readable when **Show exercise details** is enabled.

### Friend activity and likes

Open **Settings -> Activity** to see recent shared workouts and personal records from accepted friends.

- The feed follows the same visibility rules as profiles, so private content is never returned by the server.
- Each workout can be liked once per account. Tap the heart to like or unlike it.
- Likes are online-only, like friends and shared profiles. Signed-out users see a sign-in prompt in the activity feed.
- A workout's summary is shown even when details are hidden. Tapping a workout with details turned off explains that the details are private.
