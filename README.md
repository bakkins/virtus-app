# virtus_app

A local-first Flutter workout app.

## Local Supabase development

The app runs fully offline when Supabase is not configured. To enable Account/Auth locally:

1. Install Docker Desktop and start it.
2. Install the Supabase CLI.
3. From the repo root, run:
   ```powershell
   supabase start
   supabase status
   ```
4. Copy `dart_defines.example.json` to a local file such as `dart_defines.local.json` and replace the anon key with the local anon key from `supabase status`. The local file is gitignored.
5. Run the app with:
   ```powershell
   flutter run --dart-define-from-file=dart_defines.local.json
   ```

Use `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` instead if you do not want a define file.

Never commit service-role keys. The Flutter app only needs the URL and anon key.
