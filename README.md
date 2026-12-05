# virtus_app

A local-first Flutter workout app.

## Local Supabase development

The app runs fully offline when Supabase is not configured. To enable Account/Auth and online sync locally:

1. Install Docker Desktop and start it.
2. Install the Supabase CLI.
3. From the repo root, run:
   ```powershell
   supabase start
   supabase migration up
   supabase status
   ```
   `supabase migration up` creates the workout sync/profile tables, the exercise-library and routine sync tables, the avatar storage bucket, friendships, shared profile records, workout likes and comments, in-app notifications, and RLS policies. Run it once after starting a fresh local stack.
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

### Online sync

Sync runs only for signed-in users. It includes completed workouts with their exercises/sets, routines, the saved exercise library (muscle group and PR rep setting), and manual PR entries. Drafts, settings and weekly goals stay local to the current account.

- On sign-in, the app syncs automatically.
- Use **Settings -> Online sync -> Sync now** for a manual sync.
- Conflicts use last-updated-wins.
- Deleted workouts, routines, exercises and manual PR entries are synced as tombstones so they stay deleted on other devices.
- Exercise templates are matched by normalized exercise name, so the same exercise created offline on two devices merges instead of duplicating. Routines store exercise names and reconnect to the local exercise library when pulled.
- Routines sync with their per-routine sharing setting. A routine is private unless you choose Friends or Everyone.
- Signed-out and unconfigured apps remain fully offline.

#### Local account isolation

Local SQLite rows are tagged with their owner, so multiple accounts can share one device without seeing each other's workouts, routines, templates, PRs, profile, goals, or sync timestamp.

- Data created while signed out belongs to a device-local bucket.
- The first account to sign in claims that local bucket.
- Later accounts get their own bucket; signing out returns to a fresh local bucket instead of exposing the previous account's data.
- Sync only uploads rows from the current account's bucket.

### User profile

Tap the avatar button in the top bar to edit your profile.

- New accounts go straight to profile setup after signing up.
- On a configured build, tapping the profile button while signed out asks you to sign in or create an account.
- Display name, bio, and avatar photo are stored locally first.
- When signed in, profile changes sync to the `profiles` table and avatar photos upload to the public `avatars` Storage bucket.
- Profile sync uses last-updated-wins, so the newest edit across devices wins.
- In fully offline/unconfigured mode, you can still set a display name, bio, and initials avatar locally.
- Avatar photos require sign-in because they are uploaded to Supabase Storage.

### Usernames, friends, and sharing

Social features need Supabase plus a signed-in account. Without either, the app stays local-only.

- A username is 3-20 letters, numbers, or underscores, starts with a letter, and is unique ignoring case (`Lauris` and `lauris` are the same name).
- Signed-in users can search by username or display name and send friend requests. Open **Friends** from your profile or **Settings -> Friends**. Friendships are mutual: a request must be accepted before either person sees friend-only content.
- Personal records and recent workouts each have their own visibility: **Private** (default), **Friends**, or **Everyone**.
- Recent workouts show a summary (date, exercise/set counts, volume). Exercise details are a separate switch per workout, so a friend can see that you trained without seeing every set.
- Use the share icon on a workout's history detail screen to change its visibility or hide details.
- Routines have their own visibility: **Only me** (default), **Friends**, or **Everyone**, chosen in the routine editor.
- Shared routines appear on your profile. Friends can expand one to see the planned exercises and sets, then copy it into their own routines as a private copy.
- Turning off **Discoverable** keeps your profile out of search results.
- Verify the flow with two local Supabase accounts: sign in as A, send a request to B, accept it as B, then open B's profile from A's friends list.

Workout details are protected by RLS as well as the UI. A workout appears on a profile only when both the profile section visibility and the workout's own visibility allow it, and exercise rows are only readable when **Show exercise details** is enabled.

Shared routine exercise rows are also protected by RLS. A private routine's exercises are never returned to a friend, and only the owner can edit or delete a routine.

### Friend activity, likes, and comments

Open **Settings -> Activity** to see recent shared workouts and personal records from accepted friends.

- The feed follows the same visibility rules as profiles, so private content is never returned by the server.
- Each workout can be liked once per account. Tap the heart to like or unlike it.
- Tap the comment button on a workout to read comments and join the conversation. Comments are stored on the server and visible to anyone who can see that workout.
- You can delete your own comments. Workout owners can also remove comments left on their workouts.
- Likes and comments are online-only, like friends and shared profiles. Signed-out users see a sign-in prompt in the activity feed.
- A workout's summary is shown even when details are hidden. Tapping a workout with details turned off explains that the details are private.

### Notification center

The bell in the top bar shows how many unread social notifications you have.

- Friend requests, accepted requests, workout likes, and workout comments appear in the notification center.
- The badge updates while the app is open through Supabase Realtime, and refreshes when the app resumes.
- Tapping a notification marks it read. Like and comment notifications open the workout; friend notifications open the Friends or member profile screen.
- Use **Mark all read** to clear the badge.
- Notifications are stored per recipient and protected by RLS, so only the recipient can read them.
- Self-actions do not create notifications. Repeated like/unlike toggles are deduplicated within five minutes.
- Accepting a friend request clears the original request notification automatically.

### Statistics and progression

The Statistics tab focuses on progression health rather than raw weekly volume.

- **Strength** is the best RIR-adjusted set in a session: Weight × (1 + (Reps + min(RIR, 5)) / 30). Higher is better across weight and rep changes.
- **Volume / effort** sums all working sets, weighted by proximity to failure: Weight × Reps × max(0.5, 1 - RIR × 0.05). Easier sets contribute less.
- **Status** compares the latest session with the previous session for the same exercise. A ±1.5% strength buffer avoids false alerts, while average RIR and average reps per set detect improvement or decline when strength is close.
- Statuses are **Progressing**, **Holding**, **Falling**, and **New**.
- RIR is required for every logged set. 0 means 0 reps in reserve.
- Bodyweight exercises use Bodyweight + Added Weight. Assisted exercises use Bodyweight - Assistance. The bodyweight value is snapshotted onto each completed workout so later bodyweight changes do not rewrite historical statistics.
- The Statistics overview shows weekly goals, workouts and working sets this week, overall status counts, Regression Watch, and muscle group cards.
- Tap a muscle group to see its exercises sorted Progressing, Holding, Falling, then New.
- Tap an exercise to open its progression chart. Timeframes include 1M, 3M, 6M, 1Y, 2Y, and ALL, with Strength, Volume, and Both views.

