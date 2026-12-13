# Mealtrack Pro (Abo) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Free users get 10 AI actions per device, then a StoreKit 2 subscription „Mealtrack Pro“ (4,99 €/Monat, 29,99 €/Jahr mit 7 Tagen gratis) unlocks the AI features with fair daily limits, enforced by the server.

**Architecture:** The app buys with `in_app_purchase` (StoreKit 2) and sends each transaction's Apple-signed JWS to a new server endpoint `POST /v1/pro`. The Worker verifies the JWS chain up to Apple Root CA – G3, stores the subscription in the `UsageLimiter` Durable Object and links the device; every AI request then uses Pro limits or the free counter. The app shows a paywall when the server answers `402 pro_required` and from Profil → „Mealtrack Pro“.

**Tech Stack:** Flutter 3.47 + Riverpod 3 + go_router, `in_app_purchase` ^3.3.2 (StoreKit 2 default on iOS); Cloudflare Worker (TypeScript, vitest), Durable Object SQLite.

**Spec:** `docs/superpowers/specs/2026-12-13-mealtrack-pro-abo-design.md`

## Global Constraints

- Product IDs: `mealtrack.pro.yearly` (29,99 €, 7 Tage gratis), `mealtrack.pro.monthly` (4,99 €). Prices and trial text in the app always come from the store (`ProductDetails.price`), never hard-coded.
- Bundle ID: `com.diyarkaymaz.foodTracker`. Accept JWS environments `Production` and `Sandbox` (TestFlight).
- Free: `FREE_AI_ACTIONS = 10` per device, lifetime; estimate cache hits never count.
- Pro daily limits: 6 photos (meal + label share one counter, as today), 10 estimates, 3 recipes. Existing per-IP limits and the monthly budget stay.
- A subscription is active on at most 5 devices that used it in the last 30 days; a 6th gets `403 too_many_devices`.
- The product-photo check (`product_photo` endpoint) is unchanged.
- No RevenueCat or other third party; no keys and no server address in the public repo.
- All user-facing text in `lib/l10n/app_de.arb` and `app_en.arb` (run `flutter gen-l10n`). Code comments in English.
- Paywall must show (Apple 3.1.2): title and duration of each plan, price, trial and price after the trial, auto-renew notice („verlängert sich automatisch, kündbar in den Einstellungen“), „Kauf wiederherstellen“, links to Terms of Use (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) and the privacy policy (`privacyPolicyUri`).
- Checks before each commit: server `npm run -s typecheck && npx vitest run` in `server/`; app `flutter analyze` and the touched tests (`flutter test -j 2` for the whole suite at the end). Push after every commit, no `Co-Authored-By` line.

## Review Focus

1. A renewal sends a newer JWS for the same `originalTransactionId`: expiry must move forward, never back (an old JWS must not shorten it). → Task 2 test `keeps the later expiry`.
2. The 7-day trial transaction (`offerType` 1, price 0) counts as Pro until its `expiresDate`. → Task 1 test `accepts a free-trial transaction`.
3. The user cancels the purchase sheet or the purchase is pending (Ask to Buy): no Pro, buttons usable again, no error dialog for a cancel. → Task 5 test `cancel leaves the paywall usable`.
4. Apple charged but our server is unreachable: the purchase is still completed with Apple and the status syncs again on next launch/resume. → Task 4 test `retries the sync after a failure`.
5. Reinstall / new phone: „Kauf wiederherstellen“ links the device; the 6th active device sees a clear message. → Task 2 test `refuses a sixth active device`, Task 5 test `shows too many devices`.

---

### Task 1: Server – verify StoreKit 2 transactions (JWS)

**Files:**
- Create: `server/src/storekit.ts`
- Modify: `server/src/attest.ts` (export `signedBy` and `Certificate`)
- Modify: `server/test/attest-helpers.ts` (export `certificate`, `newKeys`; add StoreKit chain + JWS builders)
- Test: `server/test/storekit.test.ts`

**Interfaces:**
- Produces:
  - `export const APPLE_ROOT_CA_G3: Uint8Array` (DER of Apple Root CA – G3)
  - `export type StoreKitEnvironment = "Production" | "Sandbox"`
  - `export type TransactionResult = { ok: true; originalTransactionId: string; transactionId: string; productId: string; expiresMs: number; environment: StoreKitEnvironment } | { ok: false; reason: string }`
  - `export async function verifyTransaction(jws: string, options: { roots: Uint8Array[]; bundleId: string; productIds: ReadonlySet<string>; nowMs: number }): Promise<TransactionResult>`
  - test helpers: `storeKitChain(now: Date): Promise<StoreKitChain>` and `signedTransaction(payload: Record<string, unknown>, chain: StoreKitChain): Promise<string>`

- [ ] **Step 1: Get Apple Root CA – G3 and pin it**

Download `https://www.apple.com/certificateauthority/AppleRootCA-G3.cer`, check its SHA-256 fingerprint against the one Apple lists on `https://www.apple.com/certificateauthority/` (`63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79`), embed it base64 in `storekit.ts` like `APPLE_APP_ATTEST_ROOT`. A unit test asserts `sha256(APPLE_ROOT_CA_G3)` equals that fingerprint.

- [ ] **Step 2: Write the failing tests** (`storekit.test.ts`, chain from `storeKitChain(now)`: P-384 root, P-384 intermediate with extension `1.2.840.113635.100.6.2.1`, P-256 leaf with `1.2.840.113635.100.6.11.1`)

- `accepts a valid subscription` → `ok: true`, ids, `productId: "mealtrack.pro.yearly"`, `expiresMs`, `environment: "Sandbox"`.
- `accepts a free-trial transaction` (`offerType: 1`, `price: 0`).
- Rejected with `ok: false`: `a chain to another root`, `a leaf without the Apple OID`, `an intermediate without the Apple OID`, `a wrong signature` (payload changed after signing), `another bundle id`, `an unknown product`, `an expired subscription` (`expiresDate <= nowMs`), `a revoked transaction` (`revocationDate` set), `not an auto-renewable subscription` (`type` ≠ `"Auto-Renewable Subscription"`), `a malformed JWS` (not three parts, bad base64, `alg` ≠ `ES256`, `x5c` not 3 entries).
- `checks the chain at the signing date`: certificates valid at `signedDate` but expired at `nowMs` → still `ok: true`.

- [ ] **Step 3: Run** `cd server && npx vitest run test/storekit.test.ts` → FAIL (module missing).

- [ ] **Step 4: Implement `verifyTransaction`**

Split the compact JWS; header JSON must have `alg: "ES256"` and `x5c` (3 base64 DER certs: leaf, intermediate, root). The root must byte-equal one of `options.roots`; intermediate `signedBy` root, leaf `signedBy` intermediate; both validity windows must contain the payload's `signedDate`; required extension OIDs as above. Verify the JWS signature (raw r‖s, 64 bytes) over `header.payload` with the leaf key (ECDSA P-256, SHA-256). Then the payload checks from Step 2. Reuse `parseCertificate`, `signedBy`, `base64Bytes`, `sameBytes` from `attest.ts`.

- [ ] **Step 5: Run** the test file → PASS; `npm run -s typecheck` → no output.

- [ ] **Step 6: Commit** `git add server/src/storekit.ts server/src/attest.ts server/test/storekit.test.ts server/test/attest-helpers.ts && git commit -m "Server: StoreKit-2-Kaufnachweise prüfen"` and push.

---

### Task 2: Server – subscriptions, devices and the free counter in the limiter

**Files:**
- Modify: `server/src/limits.ts`
- Test: `server/test/limits.test.ts` (existing file; add a `describe("Pro")` block)

**Interfaces:**
- Consumes: nothing from Task 1 (the limiter stores already-verified data).
- Produces (methods on `UsageLimiter`, all RPC):
  - `linkSubscription(request: { deviceKey: string; originalTransactionId: string; productId: string; expiresMs: number; environment: string; nowMs: number }): Promise<{ ok: true } | { ok: false; code: "too_many_devices" }>`
  - `proStatus(request: { deviceKey: string; nowMs: number; freeActions: number }): Promise<{ pro: boolean; expiresMs: number | null; freeLeft: number }>`
  - `ReserveRequest` gains `deviceKey: string; nowMs: number; freeActions: number; proInstallLimit: number`
  - `ReserveResult` becomes `{ ok: true; remainingToday: number; pro: boolean; freeLeft: number | null } | { ok: false; code: "daily_limit" | "ip_limit" | "budget_exhausted" | "pro_required" }`
  - `SettleRequest` gains `deviceKey: string; pro: boolean`
  - `export const PRO_DEVICE_LIMIT = 5`, `export const PRO_DEVICE_ACTIVE_DAYS = 30`

- [ ] **Step 1: Write the failing tests**

- `links a device and reports Pro until expiry` → `proStatus` `pro: true`, `expiresMs`; after expiry `pro: false`.
- `keeps the later expiry` → linking an older JWS (smaller `expiresMs`) for the same `originalTransactionId` leaves the later expiry.
- `refuses a sixth active device` → 5 devices linked within 30 days OK, 6th `too_many_devices`; a device unused for more than 30 days frees its slot; re-linking an already linked device is always OK.
- `free users get 10 AI actions` → 10 counted reserves/settles OK, 11th `pro_required`; `freeLeft` counts down 9…0.
- `a failed request gives the free action back` (`counted: false`).
- `Pro uses the Pro daily limit and no free actions` → with `proInstallLimit: 6`: 6 OK, 7th `daily_limit`; free counter unchanged.
- `the budget and IP limits still apply to Pro`.

- [ ] **Step 2: Run** `npx vitest run test/limits.test.ts` → FAIL.

- [ ] **Step 3: Implement**

New tables in the constructor: `pro_subscriptions (original_transaction_id TEXT PRIMARY KEY, product_id TEXT, expires_ms INTEGER, environment TEXT)`, `pro_devices (device_key TEXT PRIMARY KEY, original_transaction_id TEXT NOT NULL, last_used_ms INTEGER NOT NULL)`, `free_uses (device_key TEXT PRIMARY KEY, count INTEGER NOT NULL)`. `reserve`: Pro = device row joined to a subscription with `expires_ms > nowMs` (then refresh `last_used_ms`); Pro uses `proInstallLimit`, otherwise the free counter must be `< freeActions` (taken on reserve, given back on `settle` with `counted: false`, like the daily counters) and the existing `installLimit` still applies. Delete subscriptions expired more than 30 days ago (and their devices) in the existing daily clean-up.

- [ ] **Step 4: Run** the tests → PASS; typecheck → clean.

- [ ] **Step 5: Commit** `"Server: Abo, Geräte und Gratis-Zähler im Limiter"` and push.

---

### Task 3: Server – `POST /v1/pro` and Pro/free on every AI request

**Files:**
- Modify: `server/src/index.ts` (route, `askClaude`, `Settings`), `server/wrangler.jsonc` (vars), `server/worker-configuration.d.ts` (`npx wrangler types`)
- Test: `server/test/pro.test.ts` (new), existing endpoint tests adjusted where `reserve` arguments changed

**Interfaces:**
- Consumes: `verifyTransaction` (Task 1); `linkSubscription`, `proStatus`, new `reserve`/`settle` fields (Task 2).
- Produces (HTTP contract the app relies on):
  - `POST /v1/pro`, same headers and App Attest assertion as the AI endpoints, body JSON `{"transactions": ["<jws>", …]}` (0–10 items). Response 200 `{"pro": true|false, "expires_at": "<ISO>"|null, "free_left": <int>}`; `403 {"error":{"code":"too_many_devices"}}`; `400 invalid_transaction` only when every given JWS fails (log the reasons, never the JWS).
  - Every AI endpoint: free users without actions left → `402 {"error":{"code":"pro_required"}}`; success bodies gain `"free_left": <int|null>` (null for Pro).
  - `wrangler.jsonc` vars: `PRO_PRODUCT_IDS: "mealtrack.pro.yearly,mealtrack.pro.monthly"`, `BUNDLE_ID: "com.diyarkaymaz.foodTracker"`, `FREE_AI_ACTIONS: "10"`, `PRO_DAILY_PHOTOS: "6"`, `PRO_DAILY_ESTIMATES: "10"`, `PRO_DAILY_RECIPES: "3"`.
  - `WorkerOptions.storeKitRoots?: Uint8Array[]` (tests inject the test root; default `[APPLE_ROOT_CA_G3]`).

- [ ] **Step 1: Write the failing tests** (`pro.test.ts`, using the existing attest test setup)

- `returns the free status without transactions` → `{pro:false, expires_at:null, free_left:10}`.
- `links a valid subscription` → `pro: true`, `expires_at`; a following photo request uses the Pro limit (7th → `daily_limit`).
- `answers pro_required after 10 free actions` across mixed endpoints (photo, estimate, recipe); an estimate cache hit does not count.
- `refuses an invalid transaction` → 400 `invalid_transaction`; `refuses a sixth device` → 403 `too_many_devices`.
- `requires App Attest like the AI endpoints`.

- [ ] **Step 2: Run** → FAIL.

- [ ] **Step 3: Implement** the route (dispatch next to the other endpoints, device key `sha256("pro-device:" + installId.toLowerCase())`), settings parsing with validation like `budgetUsd`, and pass `deviceKey`, `nowMs`, `freeActions`, `proInstallLimit` per quota through `askClaude`; map `pro_required` to 402 and add `free_left` to the success JSON of photo, label, estimate and recipe answers.

- [ ] **Step 4: Run** all server tests `npx vitest run` → PASS (count ≥ 218 + new); typecheck clean.

- [ ] **Step 5: Commit** `"Server: Endpunkt /v1/pro, Abo und Gratis-Aktionen bei allen KI-Aufrufen"` and push. Tell Diyar to run `cd ~/projects/food_tracker/server && npx wrangler deploy` (with the app update, not before).

---

### Task 4: App – store access and Pro status

**Files:**
- Modify: `pubspec.yaml` (`in_app_purchase: ^3.3.2`)
- Create: `lib/features/pro/pro_store.dart`, `lib/features/pro/pro_status.dart`
- Test: `test/features/pro/pro_status_test.dart`, `test/helpers/fake_pro_store.dart`

**Interfaces:**
- Consumes: `MealAiServer.post(...)` and `readMealAiError` from `lib/features/photo/meal_ai_server.dart`; `mealAiServerProvider` (or the existing provider that builds `MealAiServer`).
- Produces:
  - `enum ProPlan { yearly, monthly }`; `const proProductIds = {ProPlan.yearly: 'mealtrack.pro.yearly', ProPlan.monthly: 'mealtrack.pro.monthly'}`
  - `class ProOffer { ProPlan plan; String price; String? trial; }` (`trial` e.g. „7 Tage gratis“ from the store's introductory offer, `null` if none)
  - `sealed class ProPurchaseEvent` with `ProPurchased(String jws)`, `ProRestored(String jws)`, `ProPending()`, `ProCancelled()`, `ProPurchaseError(String message)`
  - `abstract class ProStore { Future<List<ProOffer>> offers(); Future<void> buy(ProPlan plan); Future<void> restore(); Future<List<String>> currentEntitlements(); Stream<ProPurchaseEvent> get events; }`; `class AppStoreProStore implements ProStore` (calls `completePurchase` for every purchased/restored transaction after handing it on); `final proStoreProvider = Provider<ProStore>(...)`
  - `class ProStatus { bool pro; DateTime? expiresAt; int freeLeft; }`; `sealed class ProSyncFailure` with `TooManyDevices`, `ProSyncOffline`
  - `final proStatusProvider = AsyncNotifierProvider<ProStatusNotifier, ProStatus>(...)` with `Future<void> sync()` (sends `currentEntitlements()` to `/v1/pro`), `void updateFreeLeft(int? freeLeft)`; listens to `ProStore.events` and syncs on `ProPurchased`/`ProRestored`; syncs on app start and resume.

- [ ] **Step 1: Write the failing tests** with `FakeProStore` and a fake HTTP client (existing test helpers for `MealAiServer`):

- `syncs the current entitlements on start` → posts the JWS list, state `pro: true`.
- `a purchase syncs and turns Pro on`.
- `retries the sync after a failure` → server error first, `ProSyncOffline` in state, next `sync()` (resume) succeeds.
- `too many devices becomes TooManyDevices`.
- `free users see free_left` and `updateFreeLeft` lowers it.

- [ ] **Step 2: Run** `flutter test test/features/pro/pro_status_test.dart` → FAIL.

- [ ] **Step 3: Implement** (StoreKit 2 is the default; JWS = `purchaseDetails.verificationData.serverVerificationData`; current entitlements via `SK2Transaction` from `in_app_purchase_storekit`; introductory offer text from the SK2 product's subscription info — if the plugin does not expose it, `trial` is `null` and the paywall uses the l10n text „7 Tage gratis, danach {price}/Jahr“ only for the yearly plan).

- [ ] **Step 4: Run** → PASS; `flutter analyze` → no issues.

- [ ] **Step 5: Commit** `"App: Abo-Zugang (StoreKit 2) und Pro-Status vom Server"` and push.

---

### Task 5: App – paywall, profile entry and `pro_required` everywhere

**Files:**
- Create: `lib/features/pro/paywall_page.dart`
- Modify: `lib/router.dart` (route `/pro`, full-screen dialog over every tab), `lib/features/profile/profile_page.dart` (entry „Mealtrack Pro“), `lib/features/photo/meal_recognition.dart` + `server_meal_recognizer.dart`, `lib/features/estimate/food_estimate.dart` + `food_estimator.dart`, `lib/features/recipes/recipe.dart` + `recipe_generator.dart` (new failure `ProRequired` per family, mapped from code `pro_required`; `free_left` from success bodies → `proStatusProvider.updateFreeLeft`), the three error views (button „Mealtrack Pro holen“ opens `/pro`), `lib/l10n/app_de.arb`, `app_en.arb`
- Test: `test/features/pro/paywall_page_test.dart`, additions in `profile_page_test.dart`, `meal_photo_page_test.dart`, `food_search_results_test.dart`, `recipes_page_test.dart`

**Interfaces:**
- Consumes: `proStoreProvider`, `proStatusProvider`, `ProOffer`, `ProPurchaseEvent`, `ProSyncFailure` (Task 4); HTTP contract (Task 3).
- Produces: route path `/pro`; `class MealAiProRequired extends MealPhotoFailure`, `class EstimateProRequired extends FoodEstimateFailure`, `class RecipeProRequired extends RecipeFailure`.

- [ ] **Step 1: Write the failing tests**

- Paywall: `shows both plans with store prices and the trial`, `shows renewal notice, restore and both links`, `buying calls the store`, `cancel leaves the paywall usable` (no error text, buttons enabled), `pending shows a waiting note`, `closes and thanks after Pro turns on`, `shows too many devices`.
- Profile: free → „Noch 7 von 10 KI-Aktionen gratis“ + opens `/pro`; Pro → „Pro bis 13.12.2027“.
- Each AI feature: server `402 pro_required` → error view with „Mealtrack Pro holen“, tapping opens the paywall.

- [ ] **Step 2: Run** these tests → FAIL.

- [ ] **Step 3: Implement** the page in the „Abend“ style (dark, green CTA `#4CC38A`, app icon on top, four ✓ benefits, yearly plan preselected), strings DE/EN, `flutter gen-l10n`.

- [ ] **Step 4: Run** the touched tests → PASS; `flutter analyze` → clean.

- [ ] **Step 5: Commit** `"App: Abo-Seite, Profil-Eintrag und Pro-Hinweis bei allen KI-Funktionen"` and push.

---

### Task 6: Privacy policy, docs and the App Store Connect guide

**Files:**
- Modify: `website/datenschutz.html`, `website/privacy.html` (section „Abo“: Apple handles payment; server stores transaction ID, product, expiry, hashed device IDs until 30 days after expiry; legal basis Art. 6(1)(b)), `docs/KI-FOTO.md` (limits, free actions), `docs/ARCHITECTURE.md` (pro feature)
- Create: `docs/APP-STORE.md` (Diyar's click-by-click: app record „Mealtrack AI“, bundle ID, subscription group „Mealtrack Pro“, both products with prices, 7-day free trial as introductory offer on the yearly plan, localizations DE/EN, review screenshot of the paywall, review note)

- [ ] **Step 1: Write the texts** (German and English pages must say the same).
- [ ] **Step 2: Verify** `grep -c "Abo" website/datenschutz.html` ≥ 1 and the whole app suite `flutter test -j 2` → all pass; server `npx vitest run` → all pass.
- [ ] **Step 3: Build and install** the iOS release as an update (`flutter build ios --release --dart-define=MEAL_AI=server --dart-define=MEAL_AI_URL=<from memory>` + `xcrun devicectl device install app …`), check the DB file is still there.
- [ ] **Step 4: Commit** `"Datenschutz und Anleitung für das Abo"` and push.
