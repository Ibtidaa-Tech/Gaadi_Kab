# Launch checklist — Gaadi Kab?

Work top to bottom. Nothing here is optional if you want the app on Google
Play. Tick items as you go.

---

## A. Blanks you must fill in first

These appear in all four legal documents. Search for `FILL IN BEFORE
PUBLISHING` — the app and the website both show whatever is there, including
the blank, so it cannot be missed by accident.

| Placeholder | Where | What to put |
| --- | --- | --- |
| `[BUSINESS ADDRESS — FILL IN BEFORE PUBLISHING]` | both documents, both languages | The address on your Udyam certificate. Google Play shows it publicly, and Indian law requires it on the grievance notice |
| `[UDYAM NUMBER — FILL IN BEFORE PUBLISHING]` | Privacy Policy §1 | Your Udyam registration number |
| `[GRIEVANCE OFFICER NAME — FILL IN BEFORE PUBLISHING]` | Privacy §12, Terms §11 | A real person's name. It can be Khurram |
| `[https://ibtidaatech.com/gaadi-kab/delete-account — CONFIRM…]` | Privacy §9 | The real address once you have uploaded `legal/web/` |

Edit the four files in `assets/legal/`, then run:

```
python tools/build_legal_html.py
flutter test
```

The Hindi files carry the same blanks in Devanagari — fill both languages.

---

## B. Get a lawyer to read it

Two things need a real lawyer before the app is public. Both were flagged when
they came up; neither is solved by these documents.

1. **The aggregator licence.** The Motor Vehicles Aggregator Guidelines 2025
   require a state licence (₹5 lakh fee) for platforms that onboard drivers.
   The exemptions cover networks that do *not* onboard drivers. Gaadi Kab?
   does onboard drivers, so a lawyer needs to say whether you are caught.
2. **These documents.** They are carefully drafted, but I am not a lawyer.
   A one-hour review by someone who practises in this area is cheap next to
   the alternative.

Testing privately on your own phone, as you are doing now, does not need
either. Publishing does.

---

## C. Before you build the release APK

- [ ] `flutter analyze` — no issues
- [ ] `flutter test` — all pass
- [ ] Bump `version:` in `pubspec.yaml`. The build number after `+` must go up
      for **every** upload to Play; Play rejects a repeat. See `VERSIONING.md`
- [ ] Add a line to `CHANGELOG.md`
- [ ] Create a **release signing key** and keep it safe. If you lose it you can
      never update the app again:
      ```
      keytool -genkey -v -keystore gaadi-kab-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias gaadikab
      ```
      Put it **outside** the project folder. `.gitignore` already excludes
      `*.jks` and `android/key.properties`, but do not rely on that alone
- [ ] Add the **release** SHA-1 *and* SHA-256 to Firebase (Project settings →
      Your apps → Add fingerprint), then run `flutterfire configure` again.
      Without this, Google sign-in works in debug and fails in release
- [ ] Build and test the real thing:
      ```
      flutter build appbundle --release
      ```

---

## D. Upload the website pages

Upload everything in `legal/web/` to your site, so these addresses work:

- `…/privacy.html` — Play will not publish the app without a public policy URL
- `…/terms.html`
- `…/delete-account.html` — Play requires a deletion page that works for
  someone who has already uninstalled the app
- `…/index.html`

With Firebase Hosting on your existing site, copy `legal/web/` into that
project's `public/` folder and run `firebase deploy --only hosting`.

Then put the real address into Privacy §9 (see section A) and rebuild.

---

## E. Google Play Console

- [ ] **App icon**: upload `brand/play-store-icon-512.png`
- [ ] **Privacy policy URL**: your uploaded `privacy.html`
- [ ] **Data safety form.** It must match the Privacy Policy. Declare:
      - Collected: name, email address, user IDs, app interactions, crash logs
      - **Not** collected: location, contacts, photos, financial info
      - Data is encrypted in transit: **yes**
      - Users can request deletion: **yes**
      - **Account deletion URL**: your uploaded `delete-account.html`
- [ ] **Target audience**: 18 and over
- [ ] **Content rating** questionnaire — declare user-generated content
- [ ] **Ads**: no
- [ ] **Countries**: India only, to match what the documents say
- [ ] Screenshots, short and full description

---

## F. Before you let real drivers in

- [ ] Make yourself an admin: Firestore console → collection `admins` →
      document ID = your Firebase user UID → any field
- [ ] Check `firebase deploy --only firestore` has run against the live project
- [ ] Set a **budget alert** in the Google Cloud console, even on the free
      plan, so a mistake cannot become a bill
- [ ] Decide who answers `ibtidaatech@gmail.com`. You are promising a reply
      within 24 hours and a resolution within 15 days
- [ ] Run the field questionnaire from the research document with 20–30 real
      drivers and travellers
- [ ] Add one route yourself from the traveller side and check it shows the
      **Unverified** label in search and on the trip, shows no "today's
      status" section, and that you can delete it again
- [ ] Check that a route you added does **not** appear under "My trips" if you
      are also registered as a driver
- [ ] Open any trip, tap **Report a problem**, send a report, and check it
      lands in Firestore under `complaints` with your uid and the trip id in
      the document name. Report the same trip again and confirm it **replaces**
      that document rather than adding a second one
- [ ] Sign in as a different account and confirm you cannot read somebody
      else's complaint (the Firestore rules simulator is the quickest way)
- [ ] Open **About → Admin** as your admin account and check the report you
      just filed is in the queue. Hide the listing, search for it as a
      traveller and confirm it is gone, then show it again
- [ ] Check a **non-admin** account does not see the Admin row in About, and
      that the complaints read is refused in the rules simulator
- [ ] As a registered driver, open an unverified route, tap **This is my
      vehicle**, save, and confirm your trip appears verified while the old
      listing disappears from search
- [ ] Block a throwaway driver account and confirm all its listings vanish
      from search and it cannot post
- [ ] **Open each trip you already posted and save it again.** Round 9 added
      `districtKeys`, written on save, so older trips do not appear in the
      district list until you do. Search finds them either way
- [ ] Choose a district on first open, then check the home screen lists the
      vehicles running there — including one that only *passes through* that
      district rather than starting in it
- [ ] Skip the district question on a fresh install and confirm the app still
      opens and search still works
- [ ] Switch to Driver mode in About, close the app, reopen it: it should open
      on My trips. Tap the search button to come back

---

## G. Not built yet

These are known gaps, listed so nothing is a surprise later.

- **Phone number verification for drivers.** You chose Google-only to avoid
  the ~₹6 per SMS cost. A deliberate decision, not an oversight — revisit it
  only if you need to prove a driver is reachable
- **The web version of the consent screen has had far less testing than
  Android.** You are shipping an APK first, so it does not block you
- **Nobody is told when their listing is hidden or their account blocked.**
  An admin acts and the driver finds out by looking. An email or an in-app
  notice would be fairer, and would need a mail sender or a notifications
  collection
- **No audit log of admin actions.** Who hid what, and when, is not recorded
  anywhere. Fine with one admin; add it before there are several
