# Data model (Firestore)

Region: create the database in **asia-south1 (Mumbai)**. It cannot be moved later.

```
drivers/{uid}                 public driver profile          (round 1; state/district round 2)
  private/contact             phone - driver + admins only   (round 1)
trips/{tripId}                a posted route + timing        (round 1)
                              live = today's status map      (round 2)
  reports/{uid}_{yyyy-mm-dd}  waiting / came / notCame        (round 3)
  joins/{uid}_{yyyy-mm-dd}    "I'll join with N people"       (round 3)
  fares/{uid}                 fare a traveller actually paid  (round 3)
places/{key|state|district}   places used in trips, for suggestions (round 2)
consents/{uid}                which legal version the person accepted (round 4)
admins/{uid}                  exists = admin (created by hand in console)
```

Round 2 fields are all optional in the rules, so round-1 documents stay valid.

## trips/{tripId}.live (round 2)
| Field | Type | Notes |
| --- | --- | --- |
| date | 'YYYY-MM-DD' | shown only on this date |
| state | 'onTime' \| 'delayed' \| 'cancelled' \| 'rescheduled' \| 'diverted' | |
| delayMin | int 0–720 | only when delayed |
| newTime | 'HH:mm' | only when rescheduled |
| note | string 0–120 | e.g. "via Riga" |
| at | server timestamp | "updated 7:45 AM" |

## Traveller activity (round 3)
All three are public to read, writable only by the signed-in person who
owns the entry (uid in the document), deletable by that person or an admin.

| Collection | Fields |
| --- | --- |
| reports | uid, date, kind ('waiting' \| 'came' \| 'notCame'), stopIndex, place, at, v |
| joins | uid, date, people 1–10, stopIndex, place, showGender, male?, female?, at, v |
| fares | uid, amount ₹1–20000, fromIndex, toIndex, fromPlace, toPlace, date, at, v |

Privacy rule for joins: `male` / `female` exist only when `showGender` is
true; the rules reject them otherwise. The app never writes them when the
passenger leaves the switch off.

Cost: only the trip details screen reads these (today's reports and joins,
latest 30 fares) — never search results.

## consents/{uid} (round 4)
| Field | Type | Notes |
| --- | --- | --- |
| version | int | the `kLegalVersion` the person accepted |
| acceptedAt | server timestamp | |
| v | 1 | |

Readable only by that person and admins. Acceptance is also stored on the
phone, so browsing works before anyone signs in.

## complaints/{uid}__{tripId} (round 6)
Somebody reporting a **listing** — not to be confused with
`trips/{tripId}/reports/{...}`, which is a traveller saying what is happening
at a stop today and is public. A complaint is private.

| Field | Type | Notes |
| --- | --- | --- |
| uid | string | who filed it. Equals the first half of the document id |
| tripId | string 1–40 | the listing complained about |
| driverId | string 0–128 | who owns that listing, so an admin can group by account without reading every trip |
| source | 'driver' \| 'traveller' \| 'admin' | of the reported listing, so an admin sees at once whether it was an unverified route |
| reason | one of `wrongTiming`, `notRunning`, `doesNotExist`, `wrongFare`, `unsafe`, `personalInfo`, `spam`, `other` | must match `complaintReasons()` in firestore.rules **and** `ComplaintReason` in `models/complaint.dart` |
| details | string 1–300 | absent when the box was left empty — the rules reject a blank string |
| fromPlace, toPlace | string 1–60, optional | the route, copied in when the report is filed, so the admin queue shows fifty complaints without reading fifty trips. Absent on complaints filed before round 7 |
| status | 'open' \| 'done' | filed as 'open'; only an admin can mark it 'done', and only that field may change |
| at, v | server timestamp, 1 | |

**Who can read one:** only the person who filed it and an admin. The driver
is never told who reported them, and the app shows a complaint to nobody.

**The document id is `{uid}__{tripId}`.** One complaint per person per
listing, for ever: tapping Report twice, or reporting the same listing again
months later, overwrites the earlier entry. No duplicates, no counting, no
cleanup, and no rate limit needed.

Cost: filing a report is **one write and no reads**. Whether you already
reported a listing is deliberately *not* looked up when a trip opens — that
would be a document read every time anybody opened any trip. The button
changes only after you report in the same session.

## Deleting an account (round 4)
`AccountDeletionService` removes, in this order:

1. the traveller activity under each of the person's own trips
   (`reports`, `joins`, `fares`) — the rule `ownsTrip()` allows this;
2. those trips;
3. the person's own `reports`, `joins` and `fares` on **other** people's
   trips, found with collection-group queries on `uid`, which is why
   `firestore.indexes.json` declares `COLLECTION_GROUP` indexes for those
   three fields, and why `firestore.rules` has `match /{path=**}/…` read
   rules (a collection-group query is refused without one);
4. the complaints they **filed** (`complaints where uid == theirs`).
   Complaints other people filed about their listings are not theirs to
   delete and stay (round 6);
5. `drivers/{uid}/private/contact`, `drivers/{uid}`, `consents/{uid}`;
6. sign-out.

It needs a live connection: it reads before it writes, so an offline delete
would stop half-done. The app says so rather than pretending it worked.

## What an administrator can do (round 7)
An admin is any account with a document at `admins/{uid}`. Each power is a
separate rule, and each limits which fields may change — so an admin can take
a listing down but **cannot** rewrite its timings or put a name on it.

| Action | What changes | Rule |
| --- | --- | --- |
| Hide or restore any listing | `active`, `updatedAt` on `trips/{id}` | `affectedKeys().hasOnly(['active','updatedAt'])` |
| Delete any listing | the document | `allow delete: if isAdmin()` |
| Block or unblock an account | `status`, `updatedAt` on `drivers/{uid}` | `affectedKeys().hasOnly(['status','updatedAt'])` |
| Mark a complaint done | `status` on `complaints/{id}` | `affectedKeys().hasOnly(['status'])` |
| Read the complaints queue | — | `allow read: if isAdmin()` |

Blocking also hides every listing that account posted, in one batched write
(`AdminActions.blockDriver`). Unblocking does **not** bring them back: by then
some are probably out of date, so the driver resumes each one themselves.

## A driver claiming an unverified route (round 8)
The driver posts their **own** trip, pre-filled from the route so they only
have to correct it, and that route is then hidden. Nobody takes over somebody
else's document.

The claim is the one place a driver writes to a trip they do not own, so the
rule is narrow. They may only set `active: false` plus `claimedBy` and
`claimedByTripId`, on a trip whose `source` is not `'driver'` and that is
still active, and only when `claimedByTripId` names a trip that **they** own,
whose `source` is `'driver'`, and whose first and last `stopKeys` are the same
as the claimed route's. So a driver cannot hide a rival's listing: they would
have to own a trip between the same two places, which is the case the feature
exists for.

Because the rule reads that trip with `get()`, the claim runs only after the
new trip is confirmed by the server — never while it is queued offline. If it
fails anyway (usually because the driver changed the first or last place), the
driver keeps their trip and is told the old listing is still there.

## places/{key|state|district} (round 2)
| Field | Type | Notes |
| --- | --- | --- |
| name | string 1–60 | as the driver typed it |
| key | normalised name | prefix-searched while typing |
| state, district | string 0–60 | |
| updatedAt, v | | |

Suggestion cost: one prefix query (≤ 8 reads) after typing pauses 300 ms,
2+ letters, cached per session. Built-in towns/districts cost nothing
(bundled in `assets/india_places.json`).

## drivers/{uid}
| Field | Type | Notes |
| --- | --- | --- |
| name | string 2–60 | |
| state, district | string 0–60 | home area (round 2) |
| vehicleType | 'bus' \| 'jeep' \| 'van' \| 'auto' \| 'erickshaw' \| 'other' | |
| vehicleLocalName | string 0–40 | "tempo", "magic", "toto" |
| vehicleNumber | string, `^[A-Z0-9]{6,12}$` | stored without spaces |
| seats | int 1–80 | |
| permitConfirmed | true | driver declares a passenger permit (yellow plate) |
| status | 'active' \| 'blocked' | only admins change it |
| createdAt, updatedAt | server timestamp | |
| v | 1 | schema version |

## trips/{tripId}
| Field | Type | Notes |
| --- | --- | --- |
| driverId | uid of whoever created the entry: the driver, or the traveller who added it | ownership, and what account deletion looks for |
| source | 'driver' \| 'traveller' \| 'admin' | only 'driver' is verified; a missing or unknown value reads as 'traveller' |
| vehicleType, vehicleLocalName | | always present |
| driverName, vehicleNumber, seats | copied from the driver at save time | **only when source == 'driver'.** Absent entirely on a route somebody else added — the rules reject them |
| operatorName | string 0–60 | the bus service or owner, when the adder knows it. Usually only on unverified routes |
| live | map, see below | **only when source == 'driver'** — nobody else can say what a vehicle is doing today |
| claimedBy, claimedByTripId | string, optional | set when a driver claims an unverified route: who claimed it, and the trip of theirs that replaced it (round 8) |
| stops | list of `{place, spot, time?, state?, district?}`, 2–12 | place = town/village, spot = exact point |
| state, district | string | district of the first stop (round 2) |
| stopKeys | normalised `place` of each stop | |
| districtKeys | `state\|district` of **every** stop, normalised and deduplicated, e.g. `bihar\|sitamarhi` (round 9) | what the district browse queries. Every district the route touches, not only the first, so a route from the next district that passes through yours still appears. Trips saved before round 9 lack it and do not appear in browse until saved again |
| pairKeys | every "earlier>later" pair of stopKeys, ≤ 66 | what search queries |
| scheduleKind | 'daily' \| 'once' | |
| days | ints 1–7 (Mon=1) | only when daily |
| date | 'YYYY-MM-DD' | only when once |
| timing | 'fixed' \| 'whenFull' | |
| departTime | 'HH:mm' | only when fixed |
| windowStart, windowEnd | 'HH:mm' | only when whenFull |
| fare | int ₹ or null | first to last stop |
| notes | string 0–200 | |
| active | bool | paused trips are hidden from search |
| createdAt, updatedAt, v | | |

## Browsing a district (round 9)
`trips where districtKeys array-contains "bihar|sitamarhi" and active == true,
limit 30`. One query, at most 30 document reads.

This is the first thing in the app that costs reads **without the person
asking for anything**: opening the home screen used to be free. At the free
tier's 50,000 reads a day that is about 1,600 app opens; past that it is
roughly $0.06 per 100,000 reads. The list is cached for the session and
re-read only when the district changes, so returning to the home screen
costs nothing.

The chosen district lives in `SharedPreferences` on the phone, never in
Firestore. Nobody is asked for a location permission, and the question is
skippable — searching From → To has never needed an account or a location and
still does not.

## How search works (and what it costs)
A search for "Pupri → Sitamarhi" runs one query:
`trips where pairKeys array-contains "pupri>sitamarhi" and active == true, limit 50`.
It reads only matching trips, at most 50 → at most 50 document reads per search.
Free tier: 50,000 reads/day ≈ 1,000+ searches a day before any cost.

Known limit: place names match only after normalising case, spaces and
punctuation. "Pupri" and "पुपरी" (different scripts) do not match yet.
