# Pawfolio

A health record for pets, on Android: vaccinations, treatments, vet visits, and
weight, with a reminder when something is due. The app speaks French.

**[Installer l'application](#installer-lapplication)** · [Features](#features) ·
[Getting started](#getting-started) for developers

<table>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/accueil_sombre.png"><img src="test/golden/goldens/accueil_clair.png" width="220" alt="Home screen: what is due today, then the pets"></picture><br><sub>What is due, and the pets</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/fiche_sombre.png"><img src="test/golden/goldens/fiche_clair.png" width="220" alt="A pet's page: its health, then what comes back every day"></picture><br><sub>A pet at a glance</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/rappels_sombre.png"><img src="test/golden/goldens/rappels_clair.png" width="220" alt="Reminders, late ones first"></picture><br><sub>Reminders: done, or later</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/poids_sombre.png"><img src="test/golden/goldens/poids_clair.png" width="220" alt="Weight chart with the target range"></picture><br><sub>Weight against a target</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/garde_sombre.png"><img src="test/golden/goldens/garde_clair.png" width="220" alt="What the link opens for the pet-sitter: the doses, meals and walks of the day, to tick"></picture><br><sub>What the pet-sitter opens</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/invitation_sombre.png"><img src="test/golden/goldens/invitation_clair.png" width="220" alt="Code to invite someone to the household"></picture><br><sub>Sharing with the household</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/vetos_sombre.png"><img src="test/golden/goldens/vetos_clair.png" width="220" alt="Search for vets, and favorite ones"></picture><br><sub>Vets nearby, and favorites</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/conseils_sombre.png"><img src="test/golden/goldens/conseils_clair.png" width="220" alt="Tips about travel, food and well-being"></picture><br><sub>Tips</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/journal_sombre.png"><img src="test/golden/goldens/journal_clair.png" width="220" alt="Journal: symptoms noted between two visits, with a photo and a video"></picture><br><sub>Symptoms, for the vet</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/urgence_sombre.png"><img src="test/golden/goldens/urgence_clair.png" width="220" alt="Emergency page: the number to call now, in red, then what to say"></picture><br><sub>Emergency: whom to call</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/aliments_sombre.png"><img src="test/golden/goldens/aliments_clair.png" width="220" alt="List of foods, each with an answer for dogs"></picture><br><sub>May they eat it?</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/traitements_sombre.png"><img src="test/golden/goldens/traitements_clair.png" width="220" alt="Treatments, with those under way first"></picture><br><sub>Treatments</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/depenses_sombre.png"><img src="test/golden/goldens/depenses_clair.png" width="220" alt="Expenses of the year, by kind, then one by one"></picture><br><sub>What it costs</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/formulaire_cure_sombre.png"><img src="test/golden/goldens/formulaire_cure_clair.png" width="220" alt="A treatment given on some days of the week, with what is left of it"></picture><br><sub>Some days, and what is left</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/chaleurs_sombre.png"><img src="test/golden/goldens/chaleurs_clair.png" width="220" alt="Heats of a dog: when the next ones are due, what to watch for"></picture><br><sub>Heats</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/ration_sombre.png"><img src="test/golden/goldens/ration_clair.png" width="220" alt="How much dry food to give a dog each day and at each meal"></picture><br><sub>How much to feed</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/voyage_sombre.png"><img src="test/golden/goldens/voyage_clair.png" width="220" alt="What a dog lacks to travel to each destination"></picture><br><sub>Ready to travel?</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/perdu_sombre.png"><img src="test/golden/goldens/perdu_clair.png" width="220" alt="Form that prepares a poster for a lost pet"></picture><br><sub>A poster when it is lost</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/sac_de_croquettes_sombre.png"><img src="test/golden/goldens/sac_de_croquettes_clair.png" width="220" alt="What a bag of dry food weighs and what is left of it, with how long it lasts"></picture><br><sub>How long the bag lasts</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/medaille_sombre.png"><img src="test/golden/goldens/medaille_clair.png" width="220" alt="Both sides of a tag: a name and a number, then a QR code to call it"></picture><br><sub>A tag that calls you</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/premiere_annee_sombre.png"><img src="test/golden/goldens/premiere_annee_clair.png" width="220" alt="The first year of a puppy: its next vaccine, what to do now, what comes later"></picture><br><sub>A puppy's first year</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/geste_fait_sombre.png"><img src="test/golden/goldens/geste_fait_clair.png" width="220" alt="A late reminder slid to the right, with Done behind it"></picture><br><sub>Slid: done</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/geste_animal_sombre.png"><img src="test/golden/goldens/geste_animal_clair.png" width="220" alt="A pet held down: its next reminder, its weight, and what can be done"></picture><br><sub>Held down: more about it</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/geste_supprimer_sombre.png"><img src="test/golden/goldens/geste_supprimer_clair.png" width="220" alt="A vaccine slid to the left, with Delete behind it"></picture><br><sub>Slid the other way: deleted</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/accueil_repas_sombre.png"><img src="test/golden/goldens/accueil_repas_clair.png" width="220" alt="Home screen with the last meal and walk of each pet, and who took care of them"></picture><br><sub>Has it eaten?</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/repas_sombre.png"><img src="test/golden/goldens/repas_clair.png" width="220" alt="Meals and walks of a dog, day by day"></picture><br><sub>Meals and walks</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/soins_sombre.png"><img src="test/golden/goldens/soins_clair.png" width="220" alt="Everyday care: brushing, teeth, nails, each with its next day"></picture><br><sub>Everyday care</sub></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/album_sombre.png"><img src="test/golden/goldens/album_clair.png" width="220" alt="A dog's album: its first photo next to its last, then month by month"></picture><br><sub>Growing up</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/son_annee_sombre.png"><img src="test/golden/goldens/son_annee_clair.png" width="220" alt="The picture of a year: four photos, how much it grew, its appointments"></picture><br><sub>Its year, to share</sub></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="test/golden/goldens/silhouette_sombre.png"><img src="test/golden/goldens/silhouette_clair.png" width="220" alt="Three drawings of a dog from above: too thin, well, too round"></picture><br><sub>Too thin, or too round?</sub></td>
  </tr>
</table>

The pictures are those the tests compare the app with, so they are always up to
date. They follow GitHub's light or dark theme, as the app follows the phone's.

## Installer l'application

*In French, as the app is.*

### Sur Android

Il faut Android 7 ou plus récent. L'application n'est pas sur le Play Store : elle
s'installe avec un fichier, une seule fois.

1. Sur le téléphone, télécharge
   **[pawfolio.apk](https://github.com/St4r4x/pawfolio/releases/latest/download/pawfolio.apk)**
   (environ 42 Mo). Ce lien donne toujours la dernière version.
2. Ouvre le fichier, depuis la notification ou le dossier Téléchargements.
3. Android demande l'accord d'installer depuis ton navigateur : touche **Paramètres**,
   puis **Autoriser cette source**, et reviens en arrière.
4. Touche **Installer**, puis ouvre Pawfolio et crée ton compte.

Accepte les notifications quand l'application les demande : ce sont les rappels.

**Mises à jour.** L'accueil affiche « Nouvelle version disponible ». Touche la carte pour
l'installer. Tes données restent en place.

**L'installation est bloquée ?**

- *Sur un Samsung*, le bloqueur automatique refuse les applications hors du Play Store.
  Coupe-le le temps de l'installation, dans Paramètres › Sécurité et confidentialité ›
  Bloqueur automatique, puis remets-le. Même chose pour une mise à jour.
- *Play Protect* peut avertir, ou proposer d'analyser l'application : il ne la connaît pas.
  Tu peux accepter l'analyse, puis installer.

### Sur iPhone

Il faut un iPhone à jour et un compte Google. Rien à télécharger : Pawfolio s'ouvre dans
Safari, puis s'ajoute à l'écran d'accueil.

1. Ouvre **[st4r4x.github.io/pawfolio](https://st4r4x.github.io/pawfolio/)** dans Safari. Si
   le lien s'ouvre à l'intérieur d'une messagerie, choisis « Ouvrir dans Safari ».
2. Touche **Partager**, puis **Sur l'écran d'accueil**, puis **Ajouter**.
3. Ouvre Pawfolio depuis sa nouvelle icône, et touche **Continuer avec Google**.
4. Ajoute ton animal et ses premiers rappels, puis touche **Recevoir les rappels** sur
   l'accueil, et **Autoriser**. L'iPhone te prévient alors, même Pawfolio fermé.

Avant iOS 16.4, les rappels arrivent dans le calendrier de l'iPhone, avec une alerte.

**Mises à jour.** Il n'y a rien à faire : c'est toujours la dernière version qui s'ouvre.

**Ce qui change par rapport à Android :**

- les rappels ont besoin de réseau pour arriver, à cinq minutes près ;
- ce qu'un proche ajoute n'est annoncé qu'une fois Pawfolio rouvert sur ton iPhone. Ce qu'il a
  coché, lui, ne l'est plus ;
- pas de widget ni de lecteur de code-barres ;
- sans réseau, un PDF s'ouvre en le partageant avec une autre app.

## Features

- **Record**: vaccinations, treatments (once, or for as long as needed: several times a
  day, one day out of two, some days of the week; with a barcode scanner), vet visits, weight, and documents such as
  prescriptions, for as many pets as you like: dogs, cats, rabbits, rodents, birds
- **Reminders**: a notification on the day, and the evening before a visit, at the
  times you choose, and at the exact time of a dose, then once more if it wasn't ticked; one
  tap to say it is done and plan the next one; a calendar of the month; when to weigh a pet again; and a widget for the
  phone's home screen, where a treatment is ticked without opening the app. What someone else
  in the household has done isn't announced any more, even with the app closed
- **At your fingertips**: a reminder slides to the right once done and to the left for later,
  any record slides away to be deleted, and holding one down tells more about it. Screen
  readers offer the same actions, and nothing needs a gesture. On Android, the app's icon,
  held down, leads to the emergency page, a weighing, or a new record
- **Stock**: what is left of a treatment, and a reminder before it runs out
- **Expenses**: what a pet costs each year, what for, and what is left to pay once the
  insurance has given some of it back
- **Body shape**: too thin, well or too round, for a dog, a cat or a rabbit, from drawings and
  what to feel under the hands
- **First year**: what a puppy or a kitten needs and when, from its vaccines to its adult teeth,
  and when its next dose is due, to be confirmed by the vet
- **Album**: a photo from time to time, on the day it was taken, the first one next to the last;
  and a picture of the year to share
- **Everyday care**: nails, brushing, teeth, ears, a bath, the litter box, as often as you
  choose; one tap says it is done, and none of it is ever shown as late
- **Has it eaten?**: one tap notes a meal or a walk, and everyone in the household sees when it
  was and who took care of it; a second meal too soon asks first
- **Food**: how much to give a dog or a cat each day, from its age, its weight and what the bag
  says, then adjusted as the scales tell; how long the bag will last, even shared, and a
  reminder to buy another one
- **Heats**: when they were, when a dog's next ones are due, and what to watch for after
- **History**: everything done for a pet, by kind or by searching for a word
- **Journal**: symptoms and observations between two visits, with photos and short
  videos that can be slowed down, to send to the vet
- **Household**: people who live with the same pets share their records, with a
  one-time code, and see who gave each dose
- **At the vet's**: what to ask, written beforehand and shown on the day, then a reminder
  to note the advice and the price
- **Tips**: one a day, about the species and the age of your pets
- **Pet-sitter**: a link that opens in any browser, without an account: meals, habits, what is
  due during the stay and whom to call. They tick the meals, walks and doses, and the household
  sees who did; it stops working once the stay is over. Or the same as a PDF
- **Offline**: the record and its documents stay readable without a connection, and what is
  noted then is sent once it is back
- **Ready to travel?**: what a dog or a cat lacks to go abroad, from its microchip, its
  rabies vaccine, and its passport, for each destination
- **Vets**: search around you or an address, see who is open now, call, get directions,
  open their site, and keep favorites, along with their opening hours
- **Emergency**: whom to call, from the usual vet to the poison centers, and what to
  tell them about the pet, its allergies and chronic conditions first
- **Lost pet**: a poster with its photo to share as a picture, and whom to tell
- **Tag**: a QR code for its collar, to print at the right size: whoever finds it scans it and
  calls, without a connection nor the app
- **Help**: a word to whoever looks after the app, and crashes that report themselves
  unless turned off
- **May they eat it?**: common foods and plants, with an answer for each species and
  where it comes from
- **In memory**: the page of a pet that died stays, without its reminders
- **Backup**: everything in one file, photos and documents included, to keep wherever you
  like, and to put back later: only what is missing is added
- **Yours**: export a pet as PDF, CSV, or JSON, or everything at once, and delete
  the account from the app

<p align="center">
  <img src="docs/images/widget.png" width="480" alt="The home screen widget, in light and dark: the next reminders">
</p>

## Stack

- Flutter + Riverpod + go_router
- Supabase (auth, Postgres) via `supabase_flutter`
- Local notifications (`flutter_local_notifications`) for upcoming reminders
- On an iPhone, the same app built for the web. A browser can't plan a notification: the app
  leaves what to announce in the database, which has an Edge Function (`supabase/functions/push`)
  send it in time, encrypted (Web Push). Older iPhones subscribe to a calendar instead
- A home screen widget in Kotlin, without a package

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

The function that sends the notifications of the web version has a test of its own:

```bash
deno test -A supabase/functions/push
```

CI runs `flutter analyze` and both tests on every push. When `main` has a new
`version` in `pubspec.yaml`, it then builds the app, signs it, and publishes it as
a GitHub release, which the installed app offers to download. Changes merged in
between wait for the next version. The web version goes online along with it, on GitHub
Pages. See `docs/publication/mises-a-jour.md` (in French) for the steps, and the key it
needs.

## Deploying the backend

After pulling new files in `supabase/migrations/`, apply them **before**
shipping the matching app version:

```bash
supabase db push
supabase functions deploy push    # sends the notifications of the web version
```

The function makes its own key pair the first time the app asks for the public one, and keeps it
in the database, which then calls it every five minutes when something is due.

For the links in emails to reopen the Android app, add
`com.pawfolio.pawfolio://reset-password` and
`com.pawfolio.pawfolio://confirm-email` to the hosted project's redirect URLs
(Supabase dashboard, Authentication → URL Configuration). A link whose address
is missing there opens the project's site URL instead, which is
`http://localhost:3000` by default. The web version needs its own address there too:
`https://st4r4x.github.io/pawfolio/**`.

## Problem reports

"Signaler un problème" and crashes fill the `problem_reports` table, which the app can write
to but not read. Read it in the Supabase dashboard, Table Editor → `problem_reports`, the most
recent `created_at` first: `message` is what the user wrote, `details` the errors the app
noted. In a debug build, errors only go to the log.

## Publishing

`docs/publication/` holds the steps to publish on Google Play, and drafts of the
privacy policy and the store listing (in French). Without `android/key.properties`,
release builds are signed with the debug key, which the store refuses.

Optional build settings, passed with `--dart-define` (see `lib/app_config.dart`):

| Name | Effect |
|---|---|
| `PRIVACY_POLICY_URL` | Shows the privacy policy in Profil |
| `GOOGLE_CLIENT_ID` | Shows "Continuer avec Google": see `docs/publication/connexion-google.md` |
| `UPDATES_REPO` | The GitHub repository whose releases the app offers as updates |
| `MAP_TILES_URL`, `MAP_CREDIT` | Another map provider, and whom to credit |

## Project layout

- `lib/screens/` — one folder per part of the app
- `lib/repositories/` + `lib/providers/` — Supabase-backed data access via Riverpod
- `lib/models/` — pet, vaccination, weight entry, treatment, vet visit, journal
  entry, document, favorite vet
- `lib/data/` — breeds, predispositions, and tips that ship with the app
- `lib/reminders.dart` — upcoming-reminder sorting and urgency classification
- `lib/doses.dart` — treatments over several days: which dose to give now, and next
- `lib/notices.dart` + `lib/notifications/` — when reminders are announced, and
  handing them over to the phone
- `lib/problems.dart` — how an error is described, without what the user wrote
- `lib/browser.dart` + `lib/calendar_feed.dart` — what differs in the web version, and the
  calendar it writes for the phone
- `lib/repositories/offline_copies.dart` + `kept_files.dart` — copy of the record, and of its
  documents, kept on the phone
- `lib/repositories/outbox.dart` + `change.dart` — what is noted without a connection, until it
  is sent; `pending_rows.dart` shows it in the meantime
- `lib/travel.dart` — what each destination asks for, with its official sources
- `lib/first_year.dart` — what a puppy or a kitten needs, at what age, with its sources
- `lib/album.dart` + `lib/pet_year.dart` — the photos in order, and what the picture of a year
  tells
- `lib/body_shape.dart` — what to look at and feel, with its sources
- `lib/feeding.dart` — how much a dog or a cat should eat, with the sources of its figures
- `lib/care_sheet.dart` + `lib/export/` — the pet-sitter's sheet, and exports
- `lib/sittings.dart` + `lib/screens/sitter/` — the link for a pet-sitter, and the page it opens;
  what it lets through is decided in the database, by the functions named `sitter_…`
- `lib/backup/` + `Backups.kt` — the backup of an account: what is in the file, what of it is
  missing from an account, and where the user keeps it
- `lib/reminders_widget.dart` + `RemindersWidget.kt` — the home screen widget
- `lib/providers/closed_app_provider.dart` + `ClosedApp.kt` — the app without a screen while it is
  closed, for the widget's buttons and for `Checks.kt`, which looks at what the household did
  before a notification, and sends what was noted without a connection
- `web/service_worker.js` + `tool/service_worker.dart` — opens the web version without a
  connection; the tool lists the files of each build in it
- `config/release.json` — build settings of the published versions
- `lib/widgets/swipe_actions.dart` + `peek.dart` — lines that slide, and what holding something
  down shows; `lib/insights.dart` is what it says
- `lib/shortcuts.dart` + `res/xml-v26/shortcuts.xml` — what holding the app's icon down offers
- `lib/theme.dart` — brand colors and typography
- `supabase/migrations/` — database schema
