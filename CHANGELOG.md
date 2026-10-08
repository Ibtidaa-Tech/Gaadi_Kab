# Changelog

## 1.1.1+11 — name correction (2026-10-01)
- **The company is "Ibtidaa Tech", two words** — the registered name. Changed
  in all 34 places it appeared: both languages of the Terms and the Privacy
  Policy (where it names the party to the contract and the data fiduciary),
  the credit line, the blocked-account message, the "Added by" label on
  seeded routes, the About screen, the README, the website pages, and the two
  build scripts. `legal/web/` regenerated.
- The email **ibtidaatech@gmail.com** and the domain **ibtidaatech.com** are
  unchanged — they are addresses, not the name, and there is a test asserting
  they survived.
- The round 9 test that insisted on the one-word spelling now insists on the
  two-word one, and additionally fails if the one-word form is left anywhere
  in the documents, the strings or the README. A half-done rename would be
  worse than either spelling.
- Earlier entries in this file still say the old spelling. It is a log of what
  was done at the time, so it has been left alone.

## 1.1.0+10 — round 9 (2026-10-01)
Khurram's three requests.

### Vehicles in your district on the home screen
- Asked once after the documents are accepted: **state and district**, with a
  **Skip** option. Saved on the phone only — it never reaches us, and nobody
  is asked for a location permission. A chip on the home screen shows it and
  changes it, and skipping is remembered so the question is asked once.
- The home screen now lists every vehicle running in that district, below the
  search box. Search was deliberately left on top: somebody who came to look
  up one journey should not scroll past thirty routes to reach it. The list
  is hidden while search results are showing — two lists of trips at once is
  confusing.
- Empty district → the "add a route you know" button, so the first person in
  a district has somewhere to start.
- **New field `districtKeys`** on every trip: the state and district of
  *every* stop, not just the first. A route from the next district that
  passes through yours has to appear when you browse yours, and matching only
  the first stop would have missed most routes. Needs the new composite index.
- **Your existing trips will not appear in browse until each is opened and
  saved again.** `districtKeys` is written on save, and array-contains cannot
  match a field that is not there. Search is unaffected.
- **This is the first thing that costs database reads without being asked
  for.** Opening the home screen used to be free; with a district chosen it is
  up to 30 reads. Capped at 30 and cached for the session, so coming back to
  the screen costs nothing. About 1,600 app opens a day stays inside the free
  tier.

### Passenger and driver mode
- A switch in About: **which home screen opens**. Passenger opens search and
  the district list; Driver opens My trips. Loaded before the first frame, so
  nobody sees the wrong screen first.
- Not a role, and not a restriction — a driver rides other people's vehicles
  on their days off. Both sides stay one tap apart: the passenger home keeps
  its "For drivers" button, and the driver screen gains a search button that
  switches back. The About screen says so in one line.
- Stored on the phone, like the language.

### The credit line
- **"Designed and developed by IbtidaaTech"** at the foot of the home screen
  and in About. One widget, used in both places, so the name cannot end up
  spelled two ways.
- Khurram wrote it as two words. It is one word everywhere else — the Terms,
  the Privacy Policy, the Play listing — so one word it is. There is a test
  that fails if the two-word spelling appears in any of the four legal
  documents or in either language of the credit line.

### Caught while building
- `AreaGate` was about to ship with `setState(() => _asked = Future.value(…))`
  — an arrow body returning the Future it assigns, which is **exactly** the
  bug that stopped the consent screen working in 0.4.1. Found before it left
  here, fixed with a block body, with the reason written above the method and
  a widget test that drives the real flow. I also re-grepped all 62 arrow-body
  setState sites: none of the others assigns a Future.

## 1.0.0+9 — rounds 7 and 8 (2026-10-01)
Two features in one round, against the smaller-rounds rule we agreed. You
asked for the rest in one zip; round 6 was verified first, so this builds on
solid ground rather than stacking on something unchecked.

### The admin area (round 7)
- **A queue of reports**, newest first, reached from About → Admin. The row
  appears only for an account with a document at `admins/{uid}`, and the
  screen checks again itself — a hidden menu item is not a permission, so the
  real check is in `firestore.rules`, which refuses the read to anybody else.
- Each report shows the reason, the note, the route, whether the listing was
  a driver's own or unverified, and the date. A complaint about somebody's
  **private information** is flagged in red, because that is the one the IT
  Rules give the least time for.
- Actions on each report: open the listing, hide it, show it again, delete it,
  block or unblock the account, mark the report done.
- **Each admin power is a separate narrow rule.** An admin may change only
  `active` on a listing, only `status` on a driver, only `status` on a
  complaint. So an admin can take a listing down but cannot rewrite its
  timings or put somebody's name on it. There are tests that read
  `firestore.rules` and fail if any of those rules is widened.
- **Blocking hides every listing that account posted**, in one batched write.
  Unblocking does not bring them back: by then some are probably out of date,
  so the driver resumes each one themselves. The screen says so.
- A complaint now carries `fromPlace` and `toPlace`, copied in when it is
  filed, so a queue of fifty costs no trip reads at all. Complaints filed in
  round 6 have no places and fall back to showing the trip id.

### A driver claiming an unverified route (round 8)
- **"This is my vehicle"** on any unverified route. It opens the normal trip
  form pre-filled from the route, with a banner saying every field is
  somebody else's guess until they correct it. Saving posts the driver's own
  verified trip and hides the route.
- Nothing is taken over: the driver creates their own document. Nothing is
  read to decide whether to show the button either — that would be a document
  read every time anybody opened any unverified route. Whether they are
  really an active driver is checked when they tap.
- **The rule is deliberately narrow.** This is the one place a driver writes
  to a trip they do not own, so they may only hide it, and only by naming a
  trip of their own, with source `'driver'`, that starts and ends in the same
  two places. A driver cannot hide a rival's listing without already running
  between those places — which is the case the feature exists for.
- Because that rule reads the new trip with `get()`, the claim runs only after
  the server confirms it, never while it is queued offline. If it fails, the
  driver keeps their trip and is told the old listing is still there.
- New reason when reporting: **"The same vehicle is listed twice"**, for the
  leftover when a claim could not hide the old listing.

### Fixed while building
- `AdminScreen` and the Admin row created their `Future` inside `build`, so
  every rebuild restarted the admin check. Both now hold it in state.
- `TripRepository.create` returned only a bool; the claim needs the new trip's
  id, so it now returns `(confirmed:, id:)`. Both call sites updated.
- Round 6's tests asserted the exact complaint field list and the exact list
  of reasons. Adding `fromPlace`, `toPlace` and `duplicate` broke all three,
  which is the sweep I should have run in round 5 and did run this time.
- `firestore.indexes.json` gains the `complaints` status + at index the queue
  needs.

### Deliberately not built
Phone verification for drivers (your cost decision), notifying somebody when
their listing is hidden, and an audit log of admin actions. All four remaining
gaps are listed in LAUNCH_CHECKLIST.md section G.

## 0.6.0+8 — round 6 (2026-09-30)
- **Report a problem, from inside the app.** Every trip now has a "Report a
  problem" button. Eight reasons — wrong timing, no longer runs, no such
  vehicle, wrong fare, unsafe or rude driver, shows somebody's personal
  information, spam, something else — plus an optional note, and a line
  telling anybody in danger to call 112 rather than fill in a form.
- Google Play requires an in-app way to report content in any app where
  users post things, and the IT Rules 2021 require a grievance route. The
  Terms and the Privacy Policy now point at the button as well as the email
  address.
- **A report is private, and anonymous to the person reported.** Only the
  reporter and an admin can read it (`firestore.rules`). The driver is never
  told who reported them. A report stores the reason, the note, which listing,
  who posted it, and the reporter's account id — nothing else about them.
- **No duplicates, no rate limiting needed.** A complaint's id is
  `{uid}__{tripId}`, so reporting the same listing twice overwrites your own
  entry. The rules check the id matches the signed-in uid and the trip id in
  the document.
- **Filing a report costs one write and no reads.** Whether you already
  reported a listing is deliberately not looked up when a trip opens; that
  would be a read every time anybody opened any trip.
- Account deletion now also removes the complaints you filed. Complaints
  other people filed about your listings are not yours to delete and stay.
- `analysis_options.yaml` now lists the build and platform directories that
  `flutter analyze` was adding itself, so it stops printing "Upgrading
  analysis_options.yaml".
- 28 new tests in `test/round6_test.dart`, including a cross-check that the
  eight reason strings, the field list and the required fields match
  `firestore.rules` exactly.

**Not built yet:** a screen to read the reports. Until round 7 they are read
in the Firebase console under `complaints`.

## 0.5.1+7 — fix (2026-09-30)
- **Fixed: round 5 did not compile.** Two mistakes of mine, both caught by
  your analyzer and neither by me:
  - `test/round2_test.dart` line 157 still called `draft.toFields(driver)`
    with a `DriverProfile`. Round 5 changed that parameter to `TripAuthor`
    and I never grepped the tests for the call. Now
    `toFields(TripAuthor.driver(driver))`. One failing file took the whole
    test run down with it.
  - `lib/services/trip_repository.dart` imported `models/trip_source.dart`
    and no longer used it, because splitting out `rankResults` replaced
    `t.source == TripSource.driver` with `t.isVerified`. Import removed.
- Added a project-wide unused-import check and a call-site sweep to my own
  pre-zip checks, so both of these classes of mistake are caught here rather
  than on your machine.

## 0.5.0+6 — round 5 (2026-09-30)
- **Travellers can add a route they know.** A new, deliberately simpler form
  (`screens/traveller/add_route_screen.dart`): two stops with districts, a
  fixed departure time or a "leaves when full" window, days or a single date,
  vehicle type, the bus service or owner's name if known, fare and a note.
  Reached from the empty search result, pre-filled with what was searched for.
- **Nothing identifying the adder is stored on the route.** No name, no email,
  no photo, and the app shows no author. Only the account id, so the person
  can delete their own route and so an abuser's routes can be removed.
- **Unverified label.** Anything not posted by the driver themselves carries
  it: a chip on the search result and a notice at the top of the trip. Those
  routes never show a day's status, because only a driver can give one.
- **A driver's own postings sort above unverified routes**, but a trip
  cancelled today still sinks below a route that is actually running.
- **You can delete a route you added**, from the route's own screen, for as
  long as no driver has claimed it. Account deletion takes added routes too.
- Firestore rules now branch on `source`: a community route may not carry
  `driverName`, `vehicleNumber`, `seats` or `live` at all, and only an admin
  may write `source: 'admin'`.
- New `models/trip_source.dart` and `models/trip_author.dart`. `TripAuthor`
  is what `TripDraft.toFields` takes, so one form's worth of code serves both
  a driver and somebody adding a route.
- `TripRepository.rankResults` split out of `search`, so the ordering can be
  tested without Firestore.
- **Privacy Policy and Terms amended** (both languages) to cover routes added
  by travellers: what is published, that the adder's name is not, that added
  routes carry no promise from anybody, and what must never be put in them.
  Amended in place rather than versioned, because version 1 has never been
  published — nobody has accepted a copy without these paragraphs.
- 30 new tests in `test/round5_test.dart`.

## 0.4.1+5 — fix (2026-09-30)
- **Fixed: ticking the box and tapping Continue on the welcome screen did
  nothing.** `_onAccepted` used `setState(() => _accepted = …)`. An arrow body
  returns the value it assigns, so the callback returned a `Future`, which
  `setState` rejects — the state never changed and the gate never opened.
  Now a block body. My mistake, in `consent_gate.dart` line 26.
- Four widget tests now drive the whole welcome flow, so this cannot come
  back unnoticed.
- Recording consent against a signed-in account can no longer block entry to
  the app if it fails.

## 0.4.0+4 — round 4 (2026-09-29)
- **Logo.** Original mark for the app: a bus seen head-on with a clock in
  place of its destination board. Replaces Flutter's default icon everywhere
  — Android legacy and adaptive icons, web icons, favicon, PWA manifest.
  Master at `brand/logo.svg`; every size regenerates from
  `tools/build_icons.py`.
- **Privacy Policy and Terms and Conditions**, English and Hindi, in
  `assets/legal/`. Written against India's DPDP Act 2023, the IT Rules 2021
  (intermediary status, Grievance Officer, 24-hour and 15-day timelines) and
  Google Play's policies.
- **Consent gate.** The app cannot be used until the documents are accepted.
  Plain-language summary with the safety warnings up front, a tick box, and
  both full documents readable in either language. Everyone is asked again
  when `kLegalVersion` goes up.
- **Account deletion**, as Google Play requires: removes the driver profile,
  the private mobile number, every trip posted, the activity under those
  trips, and the person's own reports, joins and fares on other people's
  trips. Reached from the ⋮ menu on the home screen.
- **Settings screen**: terms, privacy, signed-in account, sign out, delete,
  app version (read at run time, never typed in).
- **Website pages** in `legal/web/`, generated from the same markdown by
  `tools/build_legal_html.py`, including the public account-deletion page
  Play requires.
- `LAUNCH_CHECKLIST.md` — every blank to fill and every step before
  publishing.
- Firestore: new `consents` collection; trip owners may clear activity under
  their own trips; collection-group indexes so deletion can find a person's
  entries on other people's trips.
- New dependency: package_info_plus 10.2.1.

## 0.3.0+3 — round 3 (2026-09-29)
- Traveller reports on today's trip: "I'm waiting", "It came", "It didn't
  come", at a chosen stop. Trip details show them grouped ("2 waiting at
  Pupri · latest 8:10 AM").
- "I'll join with N people" (1–10, interest only, free) with boarding stop.
  Trip details show the total and people per stop. Optional "show the
  driver how many women and men" — OFF by default; when off, gender is not
  saved at all (Firestore can't hide a field from readers).
- Fare reports: traveller picks from/to stop and amount; trip details show
  range and usual fare per stretch.
- Google sign-in is asked only when a traveller reports, joins or adds a
  fare; searching still needs no sign-in.
- Drivers: "Travellers today" button on today's trips opens the same view.
- Fixed: Save buttons no longer spin forever with no signal — after 6 s the
  app says "Saved on the phone — will upload when back online".
- Fixed: Hindi/English choice is remembered on the phone.
- New dependency: shared_preferences 2.5.5.

## 0.2.0+2 — round 2 (2026-09-28)
- Place suggestions while typing (search and trip form): places drivers have
  used (bus icon) + built-in list of 7,421 towns and district names, each
  with its district and state.
- State and district: dropdowns with "Other (type it)". Asked in the driver
  profile; each stop of a trip has its own district (pre-filled from the
  profile, or from the suggestion picked). Existing drivers see a banner and
  must add it before posting.
- Live status: driver sets today's status for a trip — on time, late by
  10–120 min, cancelled today, new time, different route — with an optional
  note. Shown on search results and on a live-updating trip details screen.
  Cancelled trips sort last. Old statuses never show on a later day.
- Built-in data: LGD (Govt of India) snapshot 23 Sep 2026 — 36 states/UTs,
  784 districts (`assets/india_places.json`, `tools/build_india_places.py`).
- Firestore: new `places` collection; `state`, `district`, `live` on trips;
  `state`, `district` on drivers. Rules updated.
- Fixed: error screen on the driver side had no padding and no sign-out.
- Android: README troubleshooting for the Windows cross-drive Kotlin error.

## 0.1.0+1 — round 1 (2026-09-26)
- Traveller: search From → To without signing in; results show time at your
  starting place, vehicle, days, fare; trip details screen.
- Driver: Google sign-in; registration (name, private mobile, vehicle type +
  local name, vehicle number, seats, permit confirmation).
- Driver: post / edit trips — regular (chosen weekdays) or one-off (date);
  fixed time or "leaves when full" window; up to 12 stops with exact spot and
  optional times; fare; notes. Pause / resume a trip.
- Hindi / English toggle.
- Firestore security rules + search index; Crashlytics on Android.
