# Test suite

Tests are organised by **feature/screen** so the folder tells you what is being tested.

```
test/
  account/        account section, sign-in screen, auth repository, account scoping
  activity/       friend activity feed
  app/            cross-screen flows, navigation and layout
  database/       schema migrations and owner data deletion
  friends/        friends list and member profiles
  history/        history screen and date grouping
  home/           home screen, workout logging and exercise library
  notifications/  notification centre and badge
  onboarding/     first-run onboarding
  profile/        profile screen and profile repository
  routines/       routine editor/list and routine repository
  settings/       settings screen, settings repository, sync UI and data export
  statistics/     statistics screen, stats repository, personal records
  sync/           sync protocol and tombstones
  workout/        workout controller/repository, hints and repeat-last
  support/        harness, keys, fixtures, fakes (no actual tests)
```

## Naming

- `<subject>_screen_test.dart` — widget test for a screen
- `<subject>_repository_test.dart` — unit test for a repository
- `<subject>_controller_test.dart` — unit test for a controller
- `<feature>_test.dart` — anything else in that feature

## Running

```powershell
flutter test                    # everything
flutter test test/profile       # one feature
flutter test test/app/app_flow_test.dart
```

## Conventions

- Put a test in the folder of the feature it exercises. Cross-screen journeys go in `test/app/`.
- Seed data through repositories when the test is not about logging. Drive the UI only for the behaviour under test.
- Keep one behaviour per test; avoid asserting both UI state and raw database rows in the same test.
- Name the behaviour in the test title, not the implementation.
- Keep shared setup in `test/support/`:
  - `test_app.dart` — pumps the app and provides `openSection`, `finishWorkout`, etc.
  - `test_repos.dart` — in-memory database plus repositories for unit tests
  - `fakes/` — test doubles shared across features
- Prefer `addTearDown` for fakes and databases so failures do not leak state.
