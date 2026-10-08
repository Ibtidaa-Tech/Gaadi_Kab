# Versioning

## App version — one place only

`pubspec.yaml` → `version: MAJOR.MINOR.PATCH+BUILD` (now `0.1.0+1`).

Nothing else holds the version by hand:

| Where it shows up | How it gets there |
| --- | --- |
| Android `versionName` / `versionCode` | Generated from pubspec (`flutter.versionName`, `flutter.versionCode` in `android/app/build.gradle.kts`) |
| Web `version.json` | Generated from pubspec by `flutter build web` |
| In-app "About" (later) | Will read it at runtime with `package_info_plus`, never a hard-coded string |

Rules:
- `+BUILD` goes up by 1 for **every** build you give to anyone (Play Store rejects a repeated versionCode).
- `PATCH` for fixes, `MINOR` for each feature round, `1.0.0` at public launch.
- Each bump gets a line in `CHANGELOG.md`.

## Data schema version

Every Firestore document written by the app carries `v: 1`.
`firestore.rules` accepts only `v == 1`. If a field's meaning ever changes,
bump to `v: 2`, update the rules to accept both during migration, and note it
in `DATA_MODEL.md`.

## Legal text

The Privacy Policy and Terms live in `assets/legal/` as
`privacy-v1-en.md`, `privacy-v1-hi.md`, `terms-v1-en.md`, `terms-v1-hi.md`.
They are bundled into the app, and `tools/build_legal_html.py` turns the same
files into the website pages in `legal/web/` — one source, so the app and the
site can never say different things.

`kLegalVersion` in `lib/services/legal_service.dart` says which version is
current. To publish a change:

1. Copy the four files to `-v2-` and edit the copies. **Never edit a published
   version**; old ones stay for ever as proof of what people agreed to.
2. Set `kLegalVersion = 2`.
3. Run `python tools/build_legal_html.py` and upload `legal/web/` again.
4. Everyone is asked to accept again the next time they open the app.

Each person's acceptance is stored on their phone and, once they sign in, in
`consents/{uid}` with the version number and a server timestamp.

**Before the first release, version 1 is still being written.** Nothing has
been published and nobody has accepted a copy, so the `-v1-` files were edited
in place in round 5 (the paragraphs about routes travellers add) and
`kLegalVersion` stayed at 1. The "never edit a published version" rule starts
the moment the first APK leaves this machine — after that, every change goes
to `-v2-`, however small.

## Icons

Everything is generated from one drawing:

```
python tools/build_icons.py
```

It writes the Android launcher icons (legacy and adaptive), the web icons and
favicon, the in-app logo and the 512 px Play Store icon. `brand/logo.svg` is
the same artwork by hand for print; if you change one, change both — the test
in `tools/build_icons.py`'s comments and the geometry in the SVG must agree.
