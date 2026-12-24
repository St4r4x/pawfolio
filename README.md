# Pawfolio

A Flutter app for tracking your pets' health: profiles, vaccinations, weight,
treatments, and vet visits, with upcoming-reminder notifications.

## Stack

- Flutter + Riverpod + go_router
- Supabase (auth, Postgres) via `supabase_flutter`
- Local notifications (`flutter_local_notifications`) for upcoming reminders

## Getting started

Start the local Supabase stack, then run the app against it:

```bash
supabase start
./scripts/run_local.sh            # defaults to emulator-5554
```

`scripts/run_local.sh` reads the local stack's anon key from `supabase status`
and passes it to `flutter run` via `--dart-define`.

## Testing

```bash
flutter test
```

The key screens are compared with the reference pictures in
`test/golden/goldens` (on Linux only, like CI). After an intended visual
change, redraw them and look at the result:

```bash
flutter test --update-goldens test/golden
```

CI runs `flutter analyze` and `flutter test` on every push. On `main`, it then
builds the app, signs it, and publishes it as a GitHub release, which the
installed app offers to download. See `docs/publication/mises-a-jour.md` (in
French) for the key it needs.

## Deploying the backend

After pulling new files in `supabase/migrations/`, apply them **before**
shipping the matching app version:

```bash
supabase db push
```

For the links in emails to reopen the Android app, add
`com.pawfolio.pawfolio://reset-password` and
`com.pawfolio.pawfolio://confirm-email` to the hosted project's redirect URLs
(Supabase dashboard, Authentication → URL Configuration). A link whose address
is missing there opens the project's site URL instead, which is
`http://localhost:3000` by default.

## Publishing

`docs/publication/` holds the steps to publish on Google Play, and drafts of the
privacy policy and the store listing (in French). Without `android/key.properties`,
release builds are signed with the debug key, which the store refuses.

Optional build settings, passed with `--dart-define` (see `lib/app_config.dart`):

| Name | Effect |
|---|---|
| `PRIVACY_POLICY_URL` | Shows the privacy policy in Profil |
| `UPDATES_REPO` | The GitHub repository whose releases the app offers as updates |
| `MAP_TILES_URL`, `MAP_CREDIT` | Another map provider, and whom to credit |

## Project layout

- `lib/screens/` — auth (login/signup), home, and pet detail screens
- `lib/repositories/` + `lib/providers/` — Supabase-backed data access via Riverpod
- `lib/models/` — pet, vaccination, weight entry, treatment, vet visit, document,
  favorite vet
- `lib/data/` — breeds, predispositions, and tips that ship with the app
- `lib/reminders.dart` — upcoming-reminder sorting and urgency classification
- `lib/notifications/` — local notification scheduling for reminders
- `config/release.json` — build settings of the published versions
- `lib/theme.dart` — brand colors and typography
- `supabase/migrations/` — database schema
