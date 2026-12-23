# Architecture

A short map of how the app is built. For a beginner-friendly German tour see [RUNDGANG.md](RUNDGANG.md).

## Stack

| Concern | Choice | Why |
|---|---|---|
| UI | Flutter 3.47 with `material_ui` (the Material library that moved out of the SDK in 3.47) | iOS + Android from one code base |
| State | Riverpod 3 without code generation | testable (overrides), no build step for state |
| Navigation | go_router, `StatefulShellRoute.indexedStack` for up to 4 tabs (Heute, Rezepte, Statistik, Profil; "Essen hinzufügen" and recipe pages open above them) | every screen has an address (`Routes` helpers in `lib/router.dart`) |
| Database | drift (SQLite) | typed queries, watched streams, migrations, in-memory tests |
| Small settings | shared_preferences (`SharedPreferencesAsync`) | theme, language, a dismissed hint |
| Texts | gen-l10n, ARB files for German (du) and English | |
| Product data | own thin client for Open Food Facts on `package:http` | small, readable, easy to fake in tests |
| Barcode scanning | mobile_scanner | camera runs only while the scanner page ("+" → "Barcode scannen") is open |
| Reminders | flutter_local_notifications + timezone + flutter_timezone | local notifications only (no push server); planned with wall-clock times in the phone's time zone |
| Live Activity (iOS) | ActivityKit + WidgetKit, own method channel (no plugin, no App Group) | the app sends ready-made texts; a small SwiftUI extension only draws them |
| Meal photo (AI) | image_picker + `image` | system camera/photo picker; the photo is re-encoded without metadata (GPS) before it is sent – see [KI-FOTO.md](KI-FOTO.md) |

## Layers and folders

```
lib/
  core/       no dependency on features: clock, number formatting, AppFailure, theme, shared widgets
  data/       database (tables, migrations) and settings
  features/   one folder per feature; repositories (data access + providers), pages, widgets, pure logic
```

Rules: `core` imports nothing from `features`. Features may use `core`, `data` and the models/repositories
of other features, never another feature's private widgets. Screens never touch drift tables directly –
only repositories do.

## Data flow

- **Foods** live in one table (`Foods`): products cached from Open Food Facts, the user's own foods and
  every simple/BLS food the user opened (stored on first open, so favourites, recents and the product page
  work the same for all of them).
- **Diary entries** keep a *copy* of the name and of the nutrients per 100 g at logging time, so past days
  never change when product data changes. Values of an entry are computed at read time
  (`per 100 g × amount / 100`).
- **Days** are text keys `yyyy-MM-dd` in local time (`core/clock.dart`); "now" always comes from
  `clockProvider`, so tests can fix the date.
- **Unknown values are `null`, never 0.** Sums show "mind." (at least) when an entry lacks a value.

## Search

`features/products/widgets/food_search_results.dart` shows these sections:

1. **Lebensmittel** – the curated simple-foods list (`simple_foods*.dart`, bundled TSV files), ranked by
   word-start matches, found while typing, offline.
2. Foods on the device (own foods, recently used).
3. **Markenprodukte (Deutschland)** – Open Food Facts search (`search.openfoodfacts.org`, filtered with
   `countries:"en:germany"`), loaded only when submitted. Typing remains local and stale requests are dropped.
   When page 1 has fewer than 5 products (and no more pages), `OpenFoodFactsClient.search` runs **one**
   broader query – every word of ≥ 4 letters as Lucene fuzzy + prefix, `(nutela~ OR nutela*)`, still with
   the Germany filter – and appends its new products (deduped by barcode). Same spacing and cancellation as
   any search; later pages never do this; a failed extra query is ignored.
4. **Mit KI schätzen** (`widgets/ai_estimate_results.dart`) – only in builds with the AI server, once the
   online search started: a card with a button; nothing is sent before the tap. The search term goes to the
   KI-Foto server (`POST /v1/food-estimate`, `features/estimate/`), Claude answers 1–6 typical variants with
   a portion and estimated nutrients, shown as **KI-Schätzung**. Results are kept per term and language
   (`foodEstimateProvider`); tapping one stores it as `FoodSource.aiEstimate` (with its portion) and opens
   the product page, so next time "Auf deinem Gerät" finds it without a new request.

Rows (`FoodResultRow`) mark where values come from: a small check (`verified_rounded`, "geprüfte Werte")
for the bundled lists (`FoodSource.isBundled`: BLS, simple foods, OFF averages), the "KI-Schätzung" pill for
AI estimates, nothing for brand products and own foods.

The technical BLS list (`basic_foods*.dart`, 7,140 foods) appears only when no simple food matches.
Barcode lookups use the Open Food Facts product API v3.4 and work worldwide.

## Health rating

`features/products/health_rating.dart` is pure Dart: UK front-of-pack thresholds per 100 g (foods) or
100 ml (drinks), plus points for fibre and protein from Regulation (EC) 1924/2006, a list of product kinds
that are not rated (water, coffee, spices, alcohol …) and sanity checks for implausible data. It is covered by
the test vectors in `test/features/products/health_rating_test.dart`.

## Errors

The data layer throws `AppFailure` subtypes (`core/errors.dart`: not found, offline, timeout, rate limited
…); screens turn them into friendly texts with `failureMessage`. The Open Food Facts client retries once on
timeouts/network errors and pauses all requests to a server (search or product API) for 60 s after a 429 or
503 from that server.

## Tests

- `test/` mirrors `lib/`: unit tests for the logic, widget tests for every screen (German and English,
  text scale 2.0, screen reader on for the search).
- `test/helpers/pump_app.dart` starts the app with an in-memory database, a fixed clock and no network.
- `test/data/migration_test.dart` upgrades a real version-1 database.
- `integration_test/app_screenshots_test.dart` runs the real app on a simulator and saves screenshots.
- CI (`.github/workflows/ci.yaml`) checks generated code, formatting, `flutter analyze`, all tests and an
  Android build plus offline simulator flows on iPhone SE. See [the release checklist](RELEASE-CHECK.md).

## Data lifetime

Schema 8 adds indexes for date ranges and the latest portion of a food. The preview of the last
30 days shares one date-range subscription across visible meal slots. Copying validates the source
and the empty destination in one transaction. Historical names and nutrients stay attached to
each portion, even after the underlying product has been deleted. Undo deletes only the new IDs
and recomputes recent usage. The latest amount also listens for changes of unit.

Reset and import increment a database session counter so delayed lookups and undo actions cannot
refill the old session. The versioned AI notice records an explicit choice. Age restrictions are
stored as booleans independently of the optional goal and are included in encrypted backups.
The local privacy and legal screens consume `assets/data/notices.json`, generated from the main
content of the HTML drafts by `tool/check_release.py --platform ios --draft --refresh-notices`.
Checks without the refresh flag reject stale copies.

`data/diary_backup.dart` exports a consistent snapshot of diary tables. The binary format uses a
versioned header, random 16-byte salt, PBKDF2-HMAC-SHA256 with 600,000 iterations and
[AES-GCM](https://pub.dev/documentation/cryptography/latest/cryptography/AesGcm-class.html)
with a 256-bit key. Export checks that the snapshot can be read back. After authentication and
validation, the app compares the incoming data with the destination and offers to back up the
current diary. An import checks SQLite's write count and data version on the current connection
before replacing the data. A change during the preview aborts the import. The old format without
age flags is still supported.
The optional [Health integration](https://pub.dev/packages/health) reads only today's summary after
a tap. These transient values are excluded from the diary and the backup.

## AI meal photo (KI-Foto)

A build without AI hides the photo action and the recipe tab, unless there are saved recipes to read.
The demo recognizer runs only outside release mode. In an iOS build with `MEAL_AI=server` and a
valid HTTPS origin, `ServerMealRecognizer` calls the app's own
server (`server/`, a Cloudflare Worker that holds the Anthropic API key, counts the daily limit and the monthly
budget in a Durable Object, and asks `claude-haiku-5-5` with structured outputs). Connection, headers and
install id are shared with "Mit KI schätzen" (`photo/meal_ai_server.dart`, `mealAiServerProvider`). The AI suggests names,
amounts and an estimate of the nutrients. The app checks units, complete names, curated equivalents,
preparation and energy plausibility. Unresolved rows require a choice or a labelled estimate, and
low-confidence selections need a separate confirmation. The user confirms
before anything is logged. Consent is stored with a version in the settings. Details and the server contract:
[KI-FOTO.md](KI-FOTO.md).

## Mealtrack AI Pro (subscription)

The AI features need the server, and the server counts: 10 free AI actions per installation, then
`402 pro_required`. `features/pro/` sells „Mealtrack AI Pro“ with StoreKit 2 (`in_app_purchase`, no third-party
service): `ProStore` (`AppStoreProStore` on iOS, nothing elsewhere) turns Apple's purchase stream into
events and finishes every transaction; `proStatusProvider` sends Apple's signed transactions (JWS) to
`POST /v1/pro`, where the Worker verifies them against Apple Root CA – G3 (`server/src/storekit.ts`) and keeps
subscription, devices (max. 5) and free counter in the `UsageLimiter` Durable Object. The server is the only
judge; the app shows the paywall (`paywall_page.dart`, opened from Profil and from every `*ProRequired`
failure) and the status. Contract: [KI-FOTO.md](KI-FOTO.md#mealtrack-pro-abo); App Store Connect set-up:
[APP-STORE.md](APP-STORE.md).

## Reminders (local notifications)

`features/reminders/` talks to the phone only through `NotificationService` (`notificationServiceProvider`;
tests use `FakeNotificationService` from `test/helpers/fake_notifications.dart`). The rules are pure Dart in
`reminder_plan.dart`: `planReminders` returns one-shot notifications for a rolling window (today + 6 days, at
most 40 – iOS keeps only 64): a reminder per visible meal with a time unless that meal already has an entry
that day, the evening reminder, the next Sunday's weekly review. Ids are stable per day and kind
(`notificationId`), so planning again replaces instead of duplicating. `Reminders` (`remindersProvider`, kept
alive by `FoodTrackerApp`) plans again on start, on resume, on every diary change (`reminderWindowEntriesProvider`)
and on every settings change; it shows "Ziel erreicht" when an entry brings today's kcal or protein total to a
real goal (once per day each, remembered in the settings) and opens the right page when a notification is
tapped (also on a cold start). Settings: `ReminderSettings` in shared_preferences (master switch off by
default; per-meal times default to 10:00 / 14:00 / 20:00, none for snacks and own meals). The system
permission is asked only when the user turns reminders on (Profile → Erinnerungen or the card on "Heute").
Android: inexact alarms (no exact-alarm permission), boot receiver, monochrome `@drawable/ic_notification`.

## Live Activity (iOS)

The Live Activity "Heute" shows kcal left (or eaten, against the EU reference without a goal), "1.150 von
2.000 kcal" and the three macro bars on the Lock Screen and in the Dynamic Island. Only iPhones with iOS 16.2
or newer; the app's minimum stays iOS 15.

- **Dart** (`features/live_activity/`): `buildLiveActivityContent` (pure) formats and translates everything –
  the widget gets finished strings and numbers, so German/English and "1.150" vs "1,150" are decided in one
  place and tested. `decideLiveActivity` (pure) holds the rules: start only when the app opens or comes back,
  when the profile switch is turned on or on the first entry of the day; update on every diary, goal or
  language change (equal content is skipped); end when switched off and on "Alle Daten löschen"; an activity
  from another day (after midnight) is ended and replaced. Apple ends an activity after 8 hours at the
  latest – the next app open simply starts a new one. `LiveActivities` (`liveActivitiesProvider`, kept alive
  by `FoodTrackerApp`) applies them through `LiveActivityService`; tests use `FakeLiveActivityService` from
  `test/helpers/fake_live_activity.dart`. The setting `live_activity_enabled` defaults to off. Explicit choices survive upgrades.
- **Channel** `food_tracker/live_activity` (`ios/Runner/LiveActivityChannel.swift`, registered in
  `AppDelegate.didInitializeImplicitFlutterEngine`): `availability`, `current`, `start`, `update`, `end`. The
  state travels as JSON and is decoded into `FoodActivityAttributes.ContentState`
  (`ios/Shared/FoodActivityAttributes.swift`, a member of both targets). `staleDate` is the next local
  midnight; then the widget hides yesterday's numbers behind "Öffne die App für heute".
- **Extension** `FoodLiveActivity` (`ios/FoodLiveActivity/`, bundle id
  `com.diyarkaymaz.foodTracker.LiveActivity`, iOS 16.2, embedded via "Embed Foundation Extensions" before
  Flutter's "Thin Binary" phase – the other order makes Xcode report a dependency cycle). Garden colours light
  and dark (the Dynamic Island always dark), system text styles for Dynamic Type, never red above the goal.
- **Tap** opens `foodtracker:///today/now` (URL scheme `foodtracker`, `FlutterDeepLinkingEnabled`): go_router
  redirects `/today/now` to `/today` and switches the Today page back to today.
