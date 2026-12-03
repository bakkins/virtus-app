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
   `supabase migration up` creates the workout sync/profile tables, the avatar storage bucket, and RLS policies. Run it once after starting a fresh local stack.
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

Sync runs only for signed-in users and only includes completed workouts plus their exercises/sets. Drafts, settings, goals, and routines stay local.

- On sign-in, the app syncs automatically.
- Use **Settings -> Workout sync -> Sync now** for a manual sync.
- Conflicts use last-updated-wins.
- Deleted workouts are synced as tombstones so they stay deleted on other devices.
- Signed-out and unconfigured apps remain fully offline.

### User profile

Tap the avatar button in the top bar to edit your profile.

- Display name, bio, and avatar photo are stored locally first.
- When signed in, profile changes sync to the `profiles` table and avatar photos upload to the public `avatars` Storage bucket.
- Profile sync uses last-updated-wins, so the newest edit across devices wins.
- Signed-out users can still set a display name, bio, and initials avatar locally.
- Avatar photos require sign-in because they are uploaded to Supabase Storage.
