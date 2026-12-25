# GaadiTime

From e-rickshaw to train, know when it leaves. Metro, local train and city bus timetables that work
without internet, and shared autos, e-rickshaws, jeeps and village buses added and checked by people.
In English, Hindi and Urdu. Designed and developed by Ibtidaa Tech.

Main goal: SDG 11 (Sustainable Cities and Communities).

- Package: `com.ibtidaatech.gaaditime`
- Version: `1.0.0+1`
- Android and web, Flutter and Firebase

GaadiTime is not a government app and is not linked to Indian Railways, any metro, bus company or
transport department. It shows planned timings, not live ones.

## What it does

| | |
| --- | --- |
| Search | Any place typed or spoken in English, Hindi or Urdu. "Pupri", "पुपरी" and "پوپری" find the same town. Direct vehicles and ways with a change, with fares where they are known |
| Offline | 18 metros, the Mumbai and Chennai local trains and 5 city bus services in 20 cities are inside the app |
| Nearby | Stops around you and what leaves them next. The location stays on the phone |
| Every day | Saved routes with the next timing, reminders to leave, sharing on WhatsApp, reading aloud |
| Added by people | Routes with fixed times, "every 10 minutes" or "leaves when full". Others confirm or correct them, and old ones are marked |
| Safety | 112 and other helplines, a trip message for family with a map link, people you trust in one tap |
| Long-distance trains | Opens the official railway sites |

Drivers posting their own vehicles is built but switched off. The switch is on the Admin page.

## Run it

Needs Flutter 3.47 or newer, Android Studio, Node.js and the Firebase CLI (`npm install -g firebase-tools`,
then `firebase login`).

```
setup.bat
phone.bat
```

`setup.bat` is needed once. It adds the Android app to the Firebase project `gaadi-kab`, tells Firebase about
your signing keys, writes `lib/firebase_options.dart` and `android/app/google-services.json` (both stay out of
GitHub), and sends the database rules and indexes. Running it again is safe.

To make yourself admin: sign in to the app, copy your User UID from Firebase Console > Authentication, and
in Firestore make an empty document `admins/<your UID>`.

## Make the Play Store file

```
release.bat
```

Uses the Ibtidaa Tech key in `C:\Users\<you>\IbtidaaKeys`, runs the tests, and puts the signed file in `out`.
After the first upload, copy the SHA-1 from Play Console > App integrity > App signing and run
`setup.bat -PlaySha <that SHA-1>`, or Google sign-in will not work in the Play version.

## Tests

```
flutter test
python tools/check_rules.py
```

## How it is built

| Part | Where |
| --- | --- |
| Timetable engine: names by sound, route planner, file opener. Plain Dart | `lib/engine` |
| City timetables, inside the app and on this page | `assets/packs`, `data` |
| Pages | `lib/screens` |
| Routes people add, confirmations, corrections | `lib/services`, `lib/models`, `firestore.rules` |
| Texts in three languages | `lib/l10n/strings.dart`, and `tr(...)` beside each page |
| Shared Ibtidaa Tech design | `lib/kit` |

### New timetables without a new app version

```
git clone --depth 1 https://github.com/reclaimchennai/India_GTFS
python tools/build_packs.py India_GTFS
```

Commit `data` and `assets/packs`. Phones look at `data/manifest.json` once a day and fetch what changed in
their city. Add a feed to `tools/build_packs.py` only if its open licence is stated.

## Licences

© 2026 Ibtidaa Tech. All rights reserved. The code is here to read. To use, copy or change it, ask
ibtidaatech@gmail.com first. See [LICENSE](LICENSE).

The timetable files in `data` and `assets/packs` are different: they are open data that anyone may reuse.
See [data/LICENSE.md](data/LICENSE.md). Other people's work is listed in [THIRD_PARTY.md](THIRD_PARTY.md).
