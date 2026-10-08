# Gaadi Kab? (गाड़ी कब?)

Timings, delays and fares for local shared vehicles — buses, jeeps, tempos,
e-rickshaws — posted by the drivers themselves. An Ibtidaa Tech app.
Android + web, Flutter + Firebase.

Round 1 (0.1.0+1): traveller search From → To, driver sign-in, driver
profile, post/edit/pause trips. See `CHANGELOG.md`.

## Applying a new round's zip
Round zips (from round 2 on) never contain `lib/firebase_options.dart` or
`firebase.json`, so your Firebase connection is safe. Extract the zip **into
the project folder** and choose **Replace** for existing files. Then:
```bash
flutter pub get
flutter analyze
flutter test
firebase deploy --only firestore --project gaadi-kab
flutter run
```

## One-time setup

You need: Flutter **3.47.x stable** (`flutter --version`; `flutter upgrade` if
older), Node.js, and:

```bash
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login
```

### 1. Generate the Android and web folders
The zip has no `android/` or `web/` folders; Flutter generates them. Existing
files (lib, test, pubspec, README) are **not** overwritten.

```bash
cd gaadi_kab
flutter create --platforms=android,web --org com.ibtidaatech --project-name gaadi_kab .
flutter pub get
```

### 2. Check the code (paste me the output of both)
```bash
flutter analyze
flutter test
```

### 3. Firebase project (console.firebase.google.com)
1. **Add project** → name it e.g. `gaadi-kab` (a new project, separate from
   `ibtidaa-tech`). Free Spark plan is enough for round 1 — no card needed.
2. **Firestore Database** → Create database → Standard edition →
   location **asia-south1 (Mumbai)** → start in **production mode**.
   The location can never be changed later.
3. **Authentication** → Get started → Sign-in method → **Google** → Enable →
   choose your support email → Save.

Then in the project folder:
```bash
flutterfire configure --project=<your-project-id> --platforms=android,web
```
This replaces `lib/firebase_options.dart`, adds
`android/app/google-services.json`, and adds the Google-services and
Crashlytics Gradle plugins.

Afterwards open `firebase.json` and check it still has the `"firestore"` block
(flutterfire adds a `"flutter"` block beside it). If `"firestore"` is gone,
add it back:
```json
"firestore": { "rules": "firestore.rules", "indexes": "firestore.indexes.json" }
```

### 4. Google sign-in on Android (SHA-1)
```bash
cd android
./gradlew signingReport        # Windows: gradlew.bat signingReport
cd ..
```
Copy the **SHA1** of the `debug` variant → Firebase console → Project settings
→ Your apps → the Android app → **Add fingerprint**. Then run
`flutterfire configure` (same command as above) once more so
`google-services.json` picks up the sign-in client.

### 5. Security rules + search index
```bash
firebase deploy --only firestore --project <your-project-id>
```
The search index takes a few minutes to build. Until it's ready, search shows
"Search index is not set up yet".

### 6. Run
```bash
flutter run -d chrome     # web
flutter run               # Android phone or emulator
```

### 7. (Optional now) make yourself admin
Firestore console → Start collection `admins` → Document ID = your user UID
(Authentication → Users) → add any field, e.g. `name: "Laiq"`.
Admins can block drivers and delete trips (admin screens come later).

## What to try
1. Search `Pupri` → `Sitamarhi` → "No vehicles posted" message.
2. For drivers → Sign in with Google → register (tick the permit box).
3. Post a trip: Pupri (7:00 AM) → stop Riga → Sitamarhi, regular route.
4. Back → search `pupri` → `SITAMARHI` → found. `Riga` → `Sitamarhi` → found.
   `Sitamarhi` → `Pupri` → not found (wrong direction).
5. My trips → switch the trip off → search again → gone.
6. Tap हिंदी / English in the top bar.

## Troubleshooting
- **Windows, Android build fails with "Could not close incremental caches" /
  "this and base files have different roots":** the project and the pub
  cache are on different drives (e.g. project on D:, cache on C:). Add
  `kotlin.incremental=false` as a new line at the end of
  `android/gradle.properties`, then run `android\gradlew.bat --stop`,
  `flutter clean`, `flutter pub get`, `flutter run`.

## Before publishing
Read **`LAUNCH_CHECKLIST.md`**. It lists every blank still to fill in the
legal documents, the Play Console settings, and the two things that need a
lawyer. None of it is needed while you are testing on your own phone.

## Logo and legal documents
Both are generated, so nothing has to be kept in sync by hand:

```bash
python tools/build_icons.py        # every app icon, from one drawing
python tools/build_legal_html.py   # website pages, from assets/legal/*.md
```

The icons replace Flutter's default logo. After changing them run
`flutter clean` before rebuilding, or Android may keep the old icon cached.

## Files
- `firestore.rules` — who can read/write what. `DATA_MODEL.md` — every field.
- `VERSIONING.md` — the version lives only in `pubspec.yaml`; also covers how
  to publish a new version of the legal documents and the icons.
- `assets/legal/` — Privacy Policy and Terms, English and Hindi. Shown in the
  app and turned into `legal/web/` for the website.
- `brand/` — master logo SVG and the Play Store icon.
- Crash reports: Android → Firebase console → Crashlytics (release builds
  only; debug builds don't send). Web has no Crashlytics.
