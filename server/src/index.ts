// The KI server of the app. Four addresses, all asking Claude:
// - POST /v1/meal-recognition with a JPEG: what is on the meal photo.
// - POST /v1/food-estimate with a search term: typical foods with estimated
//   nutrients ("Mit KI schätzen" when the food search finds too little).
// - POST /v1/label-reading with a JPEG: the nutrition table of a package
//   ("Foto vom Etikett"). It counts like a meal photo (the same limits).
// - POST /v1/recipe-ideas with a meal, targets and wishes: three recipes
//   that fit the rest of the user's day ("Rezepte"), with own limits.
// - POST /v1/attest/challenge and /v1/attest/register: App Attest. The app
//   registers a key of the iPhone's Secure Enclave once and then signs every
//   AI request with it (attest.ts). ATTEST_MODE says what happens to a
//   request without a valid signature: "off" nothing, "report" only the log
//   line notes it, "require" it is refused (401 attestation_failed).
// - POST /v1/product-photo with a JPEG and a barcode: the photo of a
//   product's package that has no photo yet ("Foto hinzufügen"). Claude
//   checks that it shows exactly this product; only then it goes to Open
//   Food Facts as the product's front photo (public, CC BY-SA). Counts like
//   a meal photo.
// - POST /v1/pro with the App Store transactions of the app (StoreKit 2,
//   signed by Apple): links the device to its Mealtrack AI Pro subscription
//   and answers the status. Without Pro a device has 10 free AI actions
//   (photo, label, estimate, recipes; never a cached estimate or a product
//   photo), then the AI addresses answer 402 pro_required. With Pro the
//   daily limits PRO_DAILY_* apply.
// The contract with the app is in docs/KI-FOTO.md.
//
// Order of the checks: cheap ones first (address, app key, headers, body),
// then (estimates only) the cache, then the daily limits and the budget,
// and only then the paid request to Claude.
//
// Privacy: a photo is only held in memory for its request (a product photo
// that passes the check is the one exception: the user agreed that it goes
// to Open Food Facts, where it is public). Neither the
// photo nor Claude's answer to it is stored or logged. Estimates are cached
// for 30 days under the search term (no id, no IP address; see limits.ts).
// Recipe requests and recipes are never stored. The log line has the
// status, the time and token counts only – never the search term, the
// note of a recipe request or an answer.

import Anthropic from "@anthropic-ai/sdk";

import {
  ANTHROPIC_TIMEOUT_MS,
  estimateFood,
  readLabel,
  RECIPE_TIMEOUT_MS,
  recognizeMeal,
  suggestRecipes,
  type CallOptions,
  type EstimatedFood,
  type Effort,
  type Language,
  type RecipeGoal,
  type RecipeMeal,
  type RecipeRequest,
  type RecipeWish,
  type Thinking,
  checkProductPhoto,
} from "./claude";
import {
  costUsd,
  ESTIMATE_TIMEOUT_COST_USD,
  RECIPE_TIMEOUT_COST_USD,
  TIMEOUT_COST_USD,
} from "./cost";
import {
  assertionClientData,
  base64Bytes,
  base64Url,
  verifyAssertion,
  verifyAttestation,
} from "./attest";
import type { UsageLimiter } from "./limits";
import { APPLE_ROOT_CA_G3, verifyTransaction } from "./storekit";
import {
  fetchOffProduct,
  offAccountOf,
  offAppUuid,
  selectOffFront,
  uploadOffFront,
} from "./off";

export { UsageLimiter } from "./limits";

/** The photo address (the name stays for the tests and the app). */
export const ENDPOINT = "/v1/meal-recognition";

/** "Mit KI schätzen": typical foods for a search term. */
export const ESTIMATE_ENDPOINT = "/v1/food-estimate";

/** "Foto vom Etikett": the nutrition table on a photo of a package. */
export const LABEL_ENDPOINT = "/v1/label-reading";

/** "Rezepte": three recipes for a meal, targets and wishes. */
export const RECIPE_ENDPOINT = "/v1/recipe-ideas";

/** "Foto hinzufügen": a product photo for Open Food Facts. */
export const PRODUCT_PHOTO_ENDPOINT = "/v1/product-photo";

/** Mealtrack AI Pro: the App Store transactions → the device's Pro status. */
export const PRO_ENDPOINT = "/v1/pro";

/** Transactions per /v1/pro request (the app sends its current entitlements). */
export const MAX_PRO_TRANSACTIONS = 10;

/** A StoreKit transaction JWS is about 4 KB; ten of them fit well. */
export const MAX_PRO_BYTES = 64 * 1024;

/** App Attest: a one-time value for registering a key. */
export const ATTEST_CHALLENGE_ENDPOINT = "/v1/attest/challenge";

/** App Attest: the key id and Apple's attestation of the key. */
export const ATTEST_REGISTER_ENDPOINT = "/v1/attest/register";

/** An attestation object is about 5 KB; as base64 in JSON well below this. */
export const MAX_ATTEST_BYTES = 16 * 1024;

/** An assertion is about 200 bytes. */
const MAX_ASSERTION_LENGTH = 1024;

/** EAN-8, UPC-A, EAN-13 or GTIN-14, digits only. */
const BARCODE = /^\d{8,14}$/;

/** The app sends at most 1024 px at JPEG quality 80 – far below this. */
export const MAX_PHOTO_BYTES = 1024 * 1024;

/** `{"query": "…"}` with at most 60 characters needs far less than this. */
export const MAX_ESTIMATE_BYTES = 2 * 1024;

/** Allowed length of a search term, in characters (Unicode code points). */
export const MIN_QUERY_LENGTH = 2;
export const MAX_QUERY_LENGTH = 60;

/** A recipe request with the longest note needs far less than this. */
export const MAX_RECIPE_BYTES = 2 * 1024;

/** The note of a recipe request ("Ich hab noch Reis und Eier"), in characters. */
export const MAX_NOTE_LENGTH = 120;

/** Allowed targets for one portion. */
export const MIN_RECIPE_KCAL = 100;
export const MAX_RECIPE_KCAL = 1500;
export const MAX_RECIPE_PROTEIN = 200;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Error codes of the contract (docs/KI-FOTO.md, "Fehler"). */
export type ErrorCode =
  | "bad_request"
  | "attestation_failed"
  | "budget_exhausted"
  | "too_large"
  | "not_food"
  | "refused"
  | "daily_limit"
  | "ip_limit"
  | "unavailable"
  | "upstream_timeout"
  | "server_error"
  | "not_found"
  | "method_not_allowed"
  // Mealtrack AI Pro:
  | "pro_required"
  | "invalid_transaction"
  | "too_many_devices"
  // "Foto hinzufügen":
  | "product_not_found"
  | "has_photo"
  | "wrong_product"
  | "not_package"
  | "face"
  | "upload_failed";

export interface WorkerOptions {
  /** Replaces `fetch` for the requests to Anthropic (tests). */
  anthropicFetch?: typeof fetch;
  /** Replaces the clock (tests). */
  now?: () => Date;
  /** Replaces the time limits for Claude (25 s; 55 s for recipes) in tests. */
  anthropicTimeoutMs?: number;
  /** Replaces `fetch` for the requests to Open Food Facts (tests). */
  offFetch?: typeof fetch;
  /** Replaces Apple's App Attest root certificate (DER) in tests. */
  attestRoot?: Uint8Array;
  /** Replaces Apple Root CA – G3 for StoreKit transactions (DER) in tests. */
  storeKitRoots?: Uint8Array[];
}

/** The Worker; tests create one with a fake Anthropic and a fixed clock. */
export function createWorker(options: WorkerOptions = {}): ExportedHandler<Env> {
  return {
    async fetch(request, env) {
      const started = Date.now();
      const result = await handle(request, env, options);
      log(result, endpointOf(new URL(request.url).pathname), Date.now() - started);
      return result.response;
    },
  };
}

export default createWorker();

type Endpoint =
  | "photo"
  | "estimate"
  | "label"
  | "recipe"
  | "product_photo"
  | "pro"
  | "attest_challenge"
  | "attest_register";

function endpointOf(pathname: string): Endpoint | null {
  if (pathname === ENDPOINT) return "photo";
  if (pathname === ESTIMATE_ENDPOINT) return "estimate";
  if (pathname === LABEL_ENDPOINT) return "label";
  if (pathname === RECIPE_ENDPOINT) return "recipe";
  if (pathname === PRODUCT_PHOTO_ENDPOINT) return "product_photo";
  if (pathname === PRO_ENDPOINT) return "pro";
  if (pathname === ATTEST_CHALLENGE_ENDPOINT) return "attest_challenge";
  if (pathname === ATTEST_REGISTER_ENDPOINT) return "attest_register";
  return null;
}

/** A response plus what goes into the log line. */
interface Handled {
  response: Response;
  code?: ErrorCode;
  usage?: Anthropic.Beta.BetaUsage;
  costUsd?: number;
  /** An estimate served from the cache. */
  cached?: boolean;
  /** The App Attest check of an AI request ("ok", "missing", …); not with ATTEST_MODE off. */
  attest?: AttestCheck;
  /** Why StoreKit transactions were refused (never the transactions). */
  reasons?: string[];
}

async function handle(request: Request, env: Env, options: WorkerOptions): Promise<Handled> {
  const url = new URL(request.url);
  if (url.pathname === "/" && (request.method === "GET" || request.method === "HEAD")) {
    // For a quick check in the browser after deploying.
    return { response: new Response("KI-Foto-Server läuft.\n", { headers: textHeaders }) };
  }
  const endpoint = endpointOf(url.pathname);
  if (endpoint === null) return fail(404, "not_found", "Unknown address.");
  if (request.method !== "POST") {
    return fail(405, "method_not_allowed", "Use POST.", undefined, { Allow: "POST" });
  }

  // Stopgap until App Attest / Play Integrity: a shared key in the app. It
  // can be extracted from the app, so it only stops casual misuse.
  if (env.APP_KEY && !sameText(request.headers.get("X-App-Key") ?? "", env.APP_KEY)) {
    return fail(401, "attestation_failed", "Missing or wrong app key.");
  }

  const installId = request.headers.get("X-Install-Id") ?? "";
  if (!UUID.test(installId)) return fail(400, "bad_request", "X-Install-Id must be a UUID.");
  if (endpoint === "attest_challenge") return handleAttestChallenge(request, env, options, installId);
  if (endpoint === "attest_register") return handleAttestRegister(request, env, options, installId);

  const attest = readAttestSettings(env);
  if (attest === null) return fail(500, "server_error", "ATTEST_MODE or ATTEST_APP_ID is invalid.");
  if (attest.mode === "off") return handleAi(endpoint, request, env, options, installId);
  // The signature covers the body, so it is read here (with the endpoint's
  // limit) and handed on in a new request.
  const body = await readBody(request, maxBodyOf(endpoint));
  if (body === "too_large") return fail(413, "too_large", "The body is too large.");
  const check = await checkAssertion(request, env, options, attest.appId, installId, body);
  if (attest.mode === "require" && check !== "ok") {
    return { ...fail(401, "attestation_failed", "App Attest failed.", { reason: check }), attest: check };
  }
  const again = new Request(request.url, { method: request.method, headers: request.headers, body });
  const handled = await handleAi(endpoint, again, env, options, installId);
  return { ...handled, attest: check };
}

/** The addresses that ask Claude (and /v1/pro, signed like them). */
type AiEndpoint = Exclude<Endpoint, "attest_challenge" | "attest_register">;

function maxBodyOf(endpoint: AiEndpoint): number {
  switch (endpoint) {
    case "estimate":
      return MAX_ESTIMATE_BYTES;
    case "recipe":
      return MAX_RECIPE_BYTES;
    case "pro":
      return MAX_PRO_BYTES;
    case "photo":
    case "label":
    case "product_photo":
      return MAX_PHOTO_BYTES;
  }
}

function handleAi(
  endpoint: AiEndpoint,
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  switch (endpoint) {
    case "photo":
      return handlePhoto(request, env, options, installId);
    case "estimate":
      return handleEstimate(request, env, options, installId);
    case "label":
      return handleLabel(request, env, options, installId);
    case "recipe":
      return handleRecipes(request, env, options, installId);
    case "product_photo":
      return handleProductPhoto(request, env, options, installId);
    case "pro":
      return handlePro(request, env, options, installId);
  }
}

// ---------------------------------------------------------------------------
// POST /v1/pro

/**
 * `{"transactions": ["<JWS>", …]}`: every transaction Apple signed for a
 * live subscription of this app links the device to it. Answers the status
 * `{"pro", "expires_at", "free_left"}`; an empty list only asks for it.
 * Transactions that ran out are no error (the answer says pro: false); 400
 * only when every one is broken or not from Apple, 403 when the
 * subscription is already used on five other devices.
 */
async function handlePro(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  if (!(request.headers.get("Content-Type") ?? "").toLowerCase().startsWith("application/json")) {
    return fail(400, "bad_request", "Content-Type must be application/json.");
  }
  const body = await readBody(request, MAX_PRO_BYTES);
  if (body === "too_large") return fail(413, "too_large", "The body is too large.");
  const transactions = readTransactions(body);
  if (transactions === null) {
    return fail(400, "bad_request", `The body must be {"transactions": [0–${MAX_PRO_TRANSACTIONS} strings]}.`);
  }
  const settings = readSettings(env);
  if (settings === null) return fail(500, "server_error", "A setting in wrangler.jsonc is invalid.");

  const nowMs = (options.now?.() ?? new Date()).getTime();
  const deviceKey = await proDeviceKey(installId);
  const limiter = limiterOf(env);
  const reasons: string[] = [];
  let linked = false;
  let tooManyDevices = false;
  for (const jws of transactions) {
    const result = await verifyTransaction(jws, {
      roots: options.storeKitRoots ?? [APPLE_ROOT_CA_G3],
      bundleId: settings.bundleId,
      productIds: settings.productIds,
      nowMs,
    });
    if (!result.ok) {
      reasons.push(result.reason);
      continue;
    }
    const link = await limiter.linkSubscription({
      deviceKey,
      originalTransactionId: result.originalTransactionId,
      productId: result.productId,
      expiresMs: result.expiresMs,
      environment: result.environment,
      nowMs,
    });
    if (link.ok) linked = true;
    else tooManyDevices = true;
  }
  if (tooManyDevices && !linked) {
    return { ...fail(403, "too_many_devices", "This subscription is used on too many devices."), reasons };
  }
  const broken = reasons.filter((reason) => reason !== "expired");
  if (transactions.length > 0 && broken.length === transactions.length) {
    return { ...fail(400, "invalid_transaction", "No valid App Store transaction."), reasons };
  }
  const status = await limiter.proStatus({ deviceKey, nowMs, freeActions: settings.freeActions });
  return {
    response: Response.json(
      {
        pro: status.pro,
        expires_at: status.expiresMs === null ? null : new Date(status.expiresMs).toISOString(),
        free_left: status.freeLeft,
      },
      { headers: noStore },
    ),
    ...(reasons.length > 0 ? { reasons } : {}),
  };
}

/** The JWS strings of a body like `{"transactions": ["…"]}`, or `null`. */
function readTransactions(body: Uint8Array): string[] | null {
  let data: unknown;
  try {
    data = JSON.parse(new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }).decode(body));
  } catch {
    return null;
  }
  if (typeof data !== "object" || data === null || Array.isArray(data)) return null;
  const transactions: unknown = (data as Record<string, unknown>).transactions;
  if (!Array.isArray(transactions) || transactions.length > MAX_PRO_TRANSACTIONS) return null;
  if (!transactions.every((jws) => typeof jws === "string" && jws.length > 0)) return null;
  return transactions as string[];
}

/** The hashed device id that Pro and the free actions belong to. */
function proDeviceKey(installId: string): Promise<string> {
  return sha256(`pro-device:${installId.toLowerCase()}`);
}

// ---------------------------------------------------------------------------
// POST /v1/meal-recognition

async function handlePhoto(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  const photo = await readPhoto(request);
  if (!(photo instanceof Uint8Array)) return photo;
  const settings = serverSettings(env);
  if ("response" in settings) return settings;
  const paid = await askClaude(
    request,
    env,
    options,
    photoContext(request, installId, settings, options),
    (client, call) => recognizeMeal(client, photo, call),
  );
  if (!paid.ok) return paid.handled;

  // Claude answered, so the photo cost money and counts – also when the
  // answer is "no food".
  const { outcome, billed } = paid;
  switch (outcome.type) {
    case "items":
      return {
        response: Response.json(
          { items: outcome.items, remaining_today: paid.remainingToday, free_left: paid.freeLeft },
          { headers: noStore },
        ),
        ...billed,
      };
    case "not_food":
      return { ...fail(422, "not_food", "No food on the photo."), ...billed };
    case "refused":
      return { ...fail(422, "refused", "Claude declined the photo."), ...billed };
    case "bad_output":
      return { ...fail(502, "server_error", `Unusable answer (${outcome.reason}).`), ...billed };
  }
}

/** The JPEG of a photo request, or the error answer. */
async function readPhoto(request: Request): Promise<Uint8Array | Handled> {
  if (!(request.headers.get("Content-Type") ?? "").toLowerCase().startsWith("image/jpeg")) {
    return fail(400, "bad_request", "Content-Type must be image/jpeg.");
  }
  const photo = await readBody(request, MAX_PHOTO_BYTES);
  if (photo === "too_large") return fail(413, "too_large", "The photo is larger than 1 MB.");
  if (!isJpeg(photo)) return fail(400, "bad_request", "The body is not a JPEG.");
  return photo;
}

/** Meal and label photos share one set of counters and limits. */
function photoContext(
  request: Request,
  installId: string,
  settings: Settings,
  options: WorkerOptions,
) {
  return {
    installId,
    settings,
    now: options.now?.() ?? new Date(),
    language: languageOf(request.headers.get("Accept-Language")),
    quota: {
      keyPrefix: "",
      installLimit: settings.installLimit,
      proLimit: settings.proPhotoLimit,
      freeActions: settings.freeActions as number | null,
      ipLimit: settings.ipLimit,
      timeoutMs: ANTHROPIC_TIMEOUT_MS,
      timeoutCostUsd: TIMEOUT_COST_USD,
    },
  };
}

// ---------------------------------------------------------------------------
// POST /v1/product-photo

/**
 * Order: the cheap checks, then Open Food Facts (does it know the barcode,
 * has the product still no front photo?), then the limits and Claude's check
 * (paid), and only for "match" the upload. The product's name and brand come
 * from Open Food Facts, not from the app, so nobody can label a photo with
 * another product's data.
 */
async function handleProductPhoto(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  const photo = await readPhoto(request);
  if (!(photo instanceof Uint8Array)) return photo;
  const barcode = (request.headers.get("X-Barcode") ?? "").trim();
  if (!BARCODE.test(barcode)) return fail(400, "bad_request", "X-Barcode must have 8 to 14 digits.");
  const settings = serverSettings(env);
  if ("response" in settings) return settings;
  const version = request.headers.get("X-App-Version") ?? "";
  const account = offAccountOf(env, /^[0-9][0-9.]{0,19}$/.test(version) ? version : "1");
  if (account === null) {
    return fail(503, "unavailable", "OFF_USER_ID or OFF_PASSWORD is not set (wrangler secret put).");
  }
  const offFetch = options.offFetch ?? fetch;

  const product = await fetchOffProduct(offFetch, account, barcode);
  if (product === "error") return fail(503, "unavailable", "Open Food Facts did not answer.");
  if (product === null) return fail(404, "product_not_found", "Open Food Facts does not know this barcode.");
  if (product.frontImageUrl !== null) {
    return fail(409, "has_photo", "The product already has a front photo.", {
      image_url: product.frontImageUrl,
    });
  }

  // Shares the photo counters, but is no Pro feature: never needs Pro and
  // never uses a free action.
  const context = photoContext(request, installId, settings, options);
  const paid = await askClaude(
    request,
    env,
    options,
    { ...context, quota: { ...context.quota, freeActions: null } },
    (client, call) => checkProductPhoto(client, photo, { barcode, ...product }, call),
  );
  if (!paid.ok) return paid.handled;
  const { outcome, billed } = paid;
  switch (outcome.type) {
    case "other_product":
      return {
        ...fail(422, "wrong_product", "The photo shows another product.", { seen: outcome.seen }),
        ...billed,
      };
    case "no_package":
      return { ...fail(422, "not_package", "No readable package front on the photo."), ...billed };
    case "face":
      return { ...fail(422, "face", "A face is visible on the photo."), ...billed };
    case "refused":
      return { ...fail(422, "refused", "Claude declined the photo."), ...billed };
    case "bad_output":
      return { ...fail(502, "server_error", `Unusable answer (${outcome.reason}).`), ...billed };
    case "match":
      break;
  }

  const appUuid = await offAppUuid(installId, account);
  const imgid = await uploadOffFront(offFetch, account, barcode, product.lang, photo, appUuid);
  if (imgid === null) {
    return { ...fail(502, "upload_failed", "Open Food Facts did not take the photo."), ...billed };
  }
  // The first photo of a product becomes its front photo by itself; if it
  // did not (other photos were there), select it.
  let after = await fetchOffProduct(offFetch, account, barcode);
  if (after !== "error" && after !== null && after.frontImageUrl === null) {
    await selectOffFront(offFetch, account, barcode, product.lang, imgid, appUuid);
    after = await fetchOffProduct(offFetch, account, barcode);
  }
  const imageUrl = after !== "error" && after !== null ? after.frontImageUrl : null;
  return {
    response: Response.json(
      { image_url: imageUrl, remaining_today: paid.remainingToday },
      { headers: noStore },
    ),
    ...billed,
  };
}

// ---------------------------------------------------------------------------
// POST /v1/label-reading

async function handleLabel(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  const photo = await readPhoto(request);
  if (!(photo instanceof Uint8Array)) return photo;
  const settings = serverSettings(env);
  if ("response" in settings) return settings;
  const paid = await askClaude(
    request,
    env,
    options,
    photoContext(request, installId, settings, options),
    (client, call) => readLabel(client, photo, call),
  );
  if (!paid.ok) return paid.handled;

  // Claude answered: the photo counts, also without a table on it.
  const { outcome, billed } = paid;
  switch (outcome.type) {
    case "label":
      return {
        response: Response.json(
          { label: outcome.label, remaining_today: paid.remainingToday, free_left: paid.freeLeft },
          { headers: noStore },
        ),
        ...billed,
      };
    case "not_label":
      return { ...fail(422, "not_food", "No nutrition table on the photo."), ...billed };
    case "refused":
      return { ...fail(422, "refused", "Claude declined the photo."), ...billed };
    case "bad_output":
      return { ...fail(502, "server_error", `Unusable answer (${outcome.reason}).`), ...billed };
  }
}

// ---------------------------------------------------------------------------
// POST /v1/food-estimate

async function handleEstimate(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  if (!(request.headers.get("Content-Type") ?? "").toLowerCase().startsWith("application/json")) {
    return fail(400, "bad_request", "Content-Type must be application/json.");
  }
  const body = await readBody(request, MAX_ESTIMATE_BYTES);
  if (body === "too_large") return fail(413, "too_large", "The body is larger than 2 KB.");
  const query = readQuery(body);
  if (query === null) {
    return fail(
      400,
      "bad_request",
      `The body must be {"query": "<${MIN_QUERY_LENGTH}–${MAX_QUERY_LENGTH} characters>"}.`,
    );
  }

  const settings = serverSettings(env);
  if ("response" in settings) return settings;
  const language = languageOf(request.headers.get("Accept-Language"));
  const now = options.now?.() ?? new Date();
  const limiter = limiterOf(env);

  // The same search (any case) in the same language: the earlier answer,
  // free and without counting – also when today's limit is reached.
  const cacheKey = `${language}:${query.toLowerCase()}`;
  const cached = cachedFoods(await limiter.cachedEstimate(cacheKey, now.getTime()));
  if (cached !== null) {
    return {
      response: Response.json({ foods: cached, cached: true }, { headers: noStore }),
      cached: true,
    };
  }

  const paid = await askClaude(
    request,
    env,
    options,
    {
      installId,
      settings,
      now,
      language,
      quota: {
        keyPrefix: "estimate-",
        installLimit: settings.estimateInstallLimit,
        proLimit: settings.proEstimateLimit,
        freeActions: settings.freeActions,
        ipLimit: settings.estimateIpLimit,
        timeoutMs: ANTHROPIC_TIMEOUT_MS,
        timeoutCostUsd: ESTIMATE_TIMEOUT_COST_USD,
      },
    },
    (client, call) => estimateFood(client, query, call),
  );
  if (!paid.ok) return paid.handled;

  // Claude answered: the estimate cost money and counts, also for "no food".
  // Only a usable list of foods goes into the cache.
  const { outcome, billed } = paid;
  switch (outcome.type) {
    case "foods":
      await limiter.storeEstimate(cacheKey, JSON.stringify(outcome.foods), now.getTime());
      return {
        response: Response.json(
          {
            foods: outcome.foods,
            cached: false,
            remaining_today: paid.remainingToday,
            free_left: paid.freeLeft,
          },
          { headers: noStore },
        ),
        ...billed,
      };
    case "not_food":
      return { ...fail(422, "not_food", "The search term is no food or drink."), ...billed };
    case "refused":
      return { ...fail(422, "refused", "Claude declined the search term."), ...billed };
    case "bad_output":
      return { ...fail(502, "server_error", `Unusable answer (${outcome.reason}).`), ...billed };
  }
}

/**
 * The search term of a body like `{"query": "Börekstange"}`, normalized;
 * `null` when the body is not such JSON or the term is not allowed.
 */
export function readQuery(body: Uint8Array): string | null {
  let data: unknown;
  try {
    data = JSON.parse(new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }).decode(body));
  } catch {
    return null;
  }
  if (typeof data !== "object" || data === null || Array.isArray(data)) return null;
  const query: unknown = (data as Record<string, unknown>).query;
  return typeof query === "string" ? normalizeQuery(query) : null;
}

/**
 * NFC, no whitespace at the ends, inner whitespace (also tabs and line
 * breaks) as one space. `null` with control characters, broken Unicode or
 * fewer than 2 / more than 60 characters.
 */
export function normalizeQuery(raw: string): string | null {
  if (!raw.isWellFormed()) return null;
  const query = raw.normalize("NFC").replace(/\s+/g, " ").trim();
  if (/\p{Cc}/u.test(query)) return null;
  const length = [...query].length;
  return length >= MIN_QUERY_LENGTH && length <= MAX_QUERY_LENGTH ? query : null;
}

/** The foods of a cache row; `null` for no row (or one that cannot be read). */
function cachedFoods(json: string | null): EstimatedFood[] | null {
  if (json === null) return null;
  try {
    const foods: unknown = JSON.parse(json);
    return Array.isArray(foods) && foods.length > 0 ? (foods as EstimatedFood[]) : null;
  } catch {
    return null;
  }
}

// ---------------------------------------------------------------------------
// POST /v1/recipe-ideas

async function handleRecipes(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  if (!(request.headers.get("Content-Type") ?? "").toLowerCase().startsWith("application/json")) {
    return fail(400, "bad_request", "Content-Type must be application/json.");
  }
  const body = await readBody(request, MAX_RECIPE_BYTES);
  if (body === "too_large") return fail(413, "too_large", "The body is larger than 2 KB.");
  const recipeRequest = readRecipeRequest(body);
  if (recipeRequest === null) {
    return fail(
      400,
      "bad_request",
      `The body must be {"meal", "kcal" (${MIN_RECIPE_KCAL}–${MAX_RECIPE_KCAL}), "protein" (0–${MAX_RECIPE_PROTEIN}), "goal", "wishes", "note" (at most ${MAX_NOTE_LENGTH} characters)}.`,
    );
  }

  const settings = serverSettings(env);
  if ("response" in settings) return settings;
  const paid = await askClaude(
    request,
    env,
    options,
    {
      installId,
      settings,
      now: options.now?.() ?? new Date(),
      language: languageOf(request.headers.get("Accept-Language")),
      quota: {
        keyPrefix: "recipe-",
        installLimit: settings.recipeInstallLimit,
        proLimit: settings.proRecipeLimit,
        freeActions: settings.freeActions,
        ipLimit: settings.recipeIpLimit,
        timeoutMs: RECIPE_TIMEOUT_MS,
        timeoutCostUsd: RECIPE_TIMEOUT_COST_USD,
      },
    },
    (client, call) => suggestRecipes(client, recipeRequest, call),
  );
  if (!paid.ok) return paid.handled;

  // Claude answered: the request cost money and counts, also without recipes.
  const { outcome, billed } = paid;
  switch (outcome.type) {
    case "recipes":
      return {
        response: Response.json(
          {
            recipes: outcome.recipes, remaining_today: paid.remainingToday,
            limit_today: paid.limitToday, reset_at: paid.resetAt,
            free_left: paid.freeLeft,
          },
          { headers: noStore },
        ),
        ...billed,
      };
    case "not_possible":
      return { ...fail(422, "not_food", "No recipe fits the request."), ...billed };
    case "refused":
      return { ...fail(422, "refused", "Claude declined the request."), ...billed };
    case "bad_output":
      return { ...fail(502, "server_error", `Unusable answer (${outcome.reason}).`), ...billed };
  }
}

const RECIPE_MEALS: readonly RecipeMeal[] = ["breakfast", "lunch", "dinner", "snack"];
const RECIPE_GOALS: readonly RecipeGoal[] = ["lose", "maintain", "gain"];
const RECIPE_WISHES: readonly RecipeWish[] = ["vegetarian", "quick", "high_protein"];

/**
 * A recipe request like `{"meal": "dinner", "kcal": 650, "protein": 40,
 * "goal": "lose", "wishes": ["quick"], "note": "Reis und Eier"}`, checked
 * and normalized; `null` when anything is missing or not allowed. "note"
 * may be left out; the note is normalized like a search term (no control
 * characters, inner whitespace as one space). Wishes are kept once each,
 * in the order of the app's chips.
 */
export function readRecipeRequest(body: Uint8Array): RecipeRequest | null {
  let data: unknown;
  try {
    data = JSON.parse(new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }).decode(body));
  } catch {
    return null;
  }
  if (typeof data !== "object" || data === null || Array.isArray(data)) return null;
  const fields = data as Record<string, unknown>;
  const { meal, kcal, protein, goal, wishes } = fields;
  if (!RECIPE_MEALS.includes(meal as RecipeMeal)) return null;
  if (!RECIPE_GOALS.includes(goal as RecipeGoal)) return null;
  if (typeof kcal !== "number" || !Number.isInteger(kcal)) return null;
  if (kcal < MIN_RECIPE_KCAL || kcal > MAX_RECIPE_KCAL) return null;
  if (typeof protein !== "number" || !Number.isInteger(protein)) return null;
  if (protein < 0 || protein > MAX_RECIPE_PROTEIN) return null;
  if (!Array.isArray(wishes) || !wishes.every((wish) => RECIPE_WISHES.includes(wish))) return null;
  const rawNote = fields.note ?? "";
  if (typeof rawNote !== "string" || !rawNote.isWellFormed()) return null;
  const note = rawNote.normalize("NFC").replace(/\s+/g, " ").trim();
  if (/\p{Cc}/u.test(note) || [...note].length > MAX_NOTE_LENGTH) return null;
  return {
    meal: meal as RecipeMeal,
    kcal,
    protein,
    goal: goal as RecipeGoal,
    wishes: RECIPE_WISHES.filter((wish) => wishes.includes(wish)),
    note,
  };
}

// ---------------------------------------------------------------------------
// App Attest (attest.ts)

type AttestMode = "off" | "report" | "require";

/**
 * The result of checking an AI request: "ok", or why not – "missing" (no
 * signature sent), "unknown_key" (the app has to register a new key),
 * "invalid" (a wrong signature, a key of another installation, or a
 * counter that did not go up). The app sees it as `reason` in a 401.
 */
type AttestCheck = "ok" | "missing" | "unknown_key" | "invalid";

/** `null` when ATTEST_MODE is not off/report/require or report/require lack ATTEST_APP_ID. */
function readAttestSettings(env: Env): { mode: AttestMode; appId: string } | null {
  const mode = String(env.ATTEST_MODE ?? "off");
  const appId = String(env.ATTEST_APP_ID ?? "");
  if (mode !== "off" && mode !== "report" && mode !== "require") return null;
  if (mode !== "off" && !/^[A-Z0-9]{10}\.[A-Za-z0-9.-]+$/.test(appId)) return null;
  return { mode, appId };
}

/** The hashed installation id under which App Attest keys and challenges are kept. */
function attestInstallKey(installId: string): Promise<string> {
  return sha256(`attest:install:${installId.toLowerCase()}`);
}

// POST /v1/attest/challenge – `{"challenge": "…"}`, valid for 5 minutes.
async function handleAttestChallenge(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  const now = options.now?.() ?? new Date();
  const day = berlinDay(now);
  const challenge = base64Url(crypto.getRandomValues(new Uint8Array(32)));
  const created = await limiterOf(env).createChallenge({
    day,
    challenge,
    installKey: await attestInstallKey(installId),
    ipKey: await ipKey(request.headers.get("CF-Connecting-IP"), day, "attest-", env.ANTHROPIC_API_KEY),
    nowMs: now.getTime(),
  });
  if (!created.ok) {
    return created.code === "daily_limit"
      ? fail(429, "daily_limit", "Too many challenges today.")
      : fail(429, "ip_limit", "Too many challenges for this network today.");
  }
  return { response: Response.json({ challenge }, { headers: noStore }) };
}

// POST /v1/attest/register – `{"keyId", "attestation", "challenge"}` (base64).
async function handleAttestRegister(
  request: Request,
  env: Env,
  options: WorkerOptions,
  installId: string,
): Promise<Handled> {
  const settings = readAttestSettings(env);
  if (settings === null || settings.appId === "") {
    return fail(500, "server_error", "ATTEST_APP_ID is not set.");
  }
  const body = await readBody(request, MAX_ATTEST_BYTES);
  if (body === "too_large") return fail(413, "too_large", "The body is larger than 16 KB.");
  let json: unknown;
  try {
    json = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return fail(400, "bad_request", "The body is not JSON.");
  }
  const fields = json as { keyId?: unknown; attestation?: unknown; challenge?: unknown } | null;
  const keyIdText = typeof fields?.keyId === "string" ? fields.keyId : "";
  const keyId = base64Bytes(keyIdText);
  const attestation =
    typeof fields?.attestation === "string" ? base64Bytes(fields.attestation) : null;
  const challenge = typeof fields?.challenge === "string" ? fields.challenge : "";
  if (keyId === null || keyId.length !== 32 || attestation === null || challenge === "") {
    return fail(400, "bad_request", "keyId, attestation and challenge are required.");
  }

  const now = options.now?.() ?? new Date();
  const installKey = await attestInstallKey(installId);
  const limiter = limiterOf(env);
  if (!(await limiter.takeChallenge(challenge, installKey, now.getTime()))) {
    return fail(401, "attestation_failed", "Unknown or expired challenge.", { reason: "challenge" });
  }
  const result = await verifyAttestation({
    attestation,
    keyId,
    challenge,
    appId: settings.appId,
    now,
    ...(options.attestRoot ? { root: options.attestRoot } : {}),
  });
  if (!result.ok) {
    return fail(401, "attestation_failed", "The attestation is not valid.", { reason: result.reason });
  }
  const registered = await limiter.registerKey({
    keyId: keyIdText,
    installKey,
    publicKey: result.publicKey,
    environment: result.environment,
    nowMs: now.getTime(),
  });
  if (!registered) {
    return fail(401, "attestation_failed", "The key is already registered.", { reason: "key_taken" });
  }
  return { response: Response.json({ ok: true }, { headers: noStore }) };
}

/**
 * Checks the App Attest signature of an AI request: headers X-Attest-Key
 * (the key id) and X-Attest-Assertion (base64). The app signs
 * `<path>\n<installation id>\n<body>` (assertionClientData).
 */
async function checkAssertion(
  request: Request,
  env: Env,
  options: WorkerOptions,
  appId: string,
  installId: string,
  body: Uint8Array,
): Promise<AttestCheck> {
  const keyId = request.headers.get("X-Attest-Key") ?? "";
  const assertionText = request.headers.get("X-Attest-Assertion") ?? "";
  if (keyId === "" || assertionText === "") return "missing";
  if (assertionText.length > MAX_ASSERTION_LENGTH || keyId.length > 64) return "invalid";
  const assertion = base64Bytes(assertionText);
  if (assertion === null) return "invalid";
  const limiter = limiterOf(env);
  const key = await limiter.attestKey(keyId);
  if (key === null) return "unknown_key";
  if (key.installKey !== (await attestInstallKey(installId))) return "invalid";
  const result = await verifyAssertion({
    assertion,
    clientData: assertionClientData(new URL(request.url).pathname, installId, body),
    publicKey: key.publicKey,
    appId,
    lastCounter: key.counter,
  });
  if (!result.ok) return "invalid";
  const now = options.now?.() ?? new Date();
  return (await limiter.advanceCounter(keyId, result.counter, now.getTime())) ? "ok" : "invalid";
}

// ---------------------------------------------------------------------------
// Limits, budget and the paid request (all addresses)

/** Which counters and limits a request uses, and its cost on a timeout. */
interface Quota {
  /**
   * Keeps the counters apart: "" for photos, "estimate-" for estimates,
   * "recipe-" for recipes.
   */
  keyPrefix: string;
  installLimit: number;
  /** The daily limit per subscription with Pro (all its devices together). */
  proLimit: number;
  /** Free AI actions per device; `null` for a request that is no Pro feature. */
  freeActions: number | null;
  /** 0 = no limit per IP address. */
  ipLimit: number;
  /** How long Claude may take, over both tries (tests may set less). */
  timeoutMs: number;
  /** Booked when Claude does not answer in time (see cost.ts). */
  timeoutCostUsd: number;
}

type Billed = { usage: Anthropic.Beta.BetaUsage; costUsd: number };

type Paid<T> =
  | {
      ok: true;
      outcome: T;
      remainingToday: number;
      limitToday: number;
      resetAt: string;
      /** Free AI actions left; `null` with Pro (and for product photos). */
      freeLeft: number | null;
      billed: Billed;
    }
  | { ok: false; handled: Handled };

/**
 * Takes a slot (daily limits, budget), asks Claude with [ask] and books
 * the cost. Without an answer from Claude the slot is given back.
 */
async function askClaude<T extends { usage: Anthropic.Beta.BetaUsage }>(
  request: Request,
  env: Env,
  options: WorkerOptions,
  context: { installId: string; settings: Settings; now: Date; language: Language; quota: Quota },
  ask: (client: Anthropic, call: CallOptions) => Promise<T>,
): Promise<Paid<T>> {
  const { settings, quota } = context;
  const day = berlinDay(context.now);
  const keys = {
    day,
    month: day.slice(0, 7),
    installKey: await sha256(`${quota.keyPrefix}install:${context.installId.toLowerCase()}`),
    ipKey: await ipKey(request.headers.get("CF-Connecting-IP"), day, quota.keyPrefix, env.ANTHROPIC_API_KEY),
  };
  const deviceKey = await proDeviceKey(context.installId);
  const limiter = limiterOf(env);
  const reserved = await limiter.reserve({
    ...keys,
    installLimit: quota.installLimit,
    ipLimit: quota.ipLimit,
    budgetUsd: settings.budgetUsd,
    reserveUsd: quota.timeoutCostUsd,
    deviceKey,
    nowMs: context.now.getTime(),
    freeActions: quota.freeActions,
    kind: quota.keyPrefix,
    proLimit: quota.proLimit,
  });
  if (!reserved.ok) {
    switch (reserved.code) {
      case "budget_exhausted":
        return { ok: false, handled: fail(402, "budget_exhausted", "The monthly budget is used up.") };
      case "daily_limit":
        return {
          ok: false,
          handled: fail(429, "daily_limit", "Daily limit reached.", {
            limit: reserved.limit,
            reset_at: nextBerlinMidnight(context.now),
          }),
        };
      case "ip_limit":
        return { ok: false, handled: fail(429, "ip_limit", "Daily limit for this network reached.") };
      case "pro_required":
        return { ok: false, handled: fail(402, "pro_required", "The free AI actions are used up.") };
    }
  }
  const slot = {
    deviceKey, freeTaken: reserved.freeLeft !== null, counterKey: reserved.counterKey,
    reserveUsd: quota.timeoutCostUsd, budgetUsd: settings.budgetUsd,
  };

  const client = new Anthropic({
    apiKey: env.ANTHROPIC_API_KEY,
    ...(options.anthropicFetch ? { fetch: options.anthropicFetch } : {}),
  });
  const timeoutMs = options.anthropicTimeoutMs ?? quota.timeoutMs;
  let outcome: T;
  try {
    outcome = await ask(client, {
      language: context.language,
      effort: settings.effort,
      thinking: settings.thinking,
      signal: AbortSignal.timeout(timeoutMs),
      timeoutMs,
    });
  } catch (error) {
    // No answer from Claude: the request does not count for the user. Only
    // a request cut off by the time limit may still have cost something.
    const failure = anthropicFailure(error);
    const cost = failure.code === "upstream_timeout" ? quota.timeoutCostUsd : 0;
    await limiter.settle({ ...keys, ...slot, counted: false, costUsd: cost });
    return { ok: false, handled: { ...fail(failure.status, failure.code, failure.message), costUsd: cost } };
  }

  // Claude answered, so the request cost money and counts.
  const cost = costUsd(outcome.usage);
  await limiter.settle({ ...keys, ...slot, counted: true, costUsd: cost });
  return {
    ok: true,
    outcome,
    remainingToday: reserved.remainingToday,
    resetAt: nextBerlinMidnight(context.now),
    limitToday: reserved.pro ? quota.proLimit : quota.installLimit,
    freeLeft: reserved.freeLeft,
    billed: { usage: outcome.usage, costUsd: cost },
  };
}

function limiterOf(env: Env): DurableObjectStub<UsageLimiter> {
  return (env.LIMITS as DurableObjectNamespace<UsageLimiter>).getByName("global");
}

/** The app's answer for an error of the Anthropic API or the network. */
function anthropicFailure(error: unknown): { status: number; code: ErrorCode; message: string } {
  // Subclasses before their parent classes: both timeouts are APIErrors.
  if (
    error instanceof Anthropic.APIUserAbortError ||
    error instanceof Anthropic.APIConnectionTimeoutError
  ) {
    return { status: 504, code: "upstream_timeout", message: "Claude did not answer in time." };
  }
  if (error instanceof Anthropic.APIConnectionError) {
    return { status: 503, code: "unavailable", message: "No connection to Anthropic." };
  }
  if (error instanceof Anthropic.APIError) {
    // The tier's spend cap, the spend limit set in the Anthropic console, or
    // no credit left: for the app the same as our own budget. The console
    // limit and an empty credit come as a plain 400 (invalid_request_error);
    // only the message tells them apart from a bad request.
    const billingLimit =
      error.status === 400 &&
      /specified (workspace )?API usage limits|credit balance is too low/i.test(error.message);
    if (
      error.status === 402 ||
      error.errorCode === "enforced_spend_limit_reached" ||
      billingLimit
    ) {
      return {
        status: 402,
        code: "budget_exhausted",
        message: `Anthropic billing (${error.status}).`,
      };
    }
    if (error.status === 429 || (error.status !== undefined && error.status >= 500)) {
      return { status: 503, code: "unavailable", message: `Anthropic busy (${error.status}).` };
    }
    // 400, 401, 403, 404, …: a problem with our key or request – our fault.
    return {
      status: 500,
      code: "server_error",
      message: `Anthropic error ${error.status} ${error.type ?? ""}`.trim(),
    };
  }
  return { status: 500, code: "server_error", message: "Unexpected error." };
}

// ---------------------------------------------------------------------------
// Settings from wrangler.jsonc ("vars")

interface Settings {
  effort: Effort;
  thinking: Thinking;
  installLimit: number;
  ipLimit: number;
  estimateInstallLimit: number;
  estimateIpLimit: number;
  recipeInstallLimit: number;
  recipeIpLimit: number;
  budgetUsd: number;
  bundleId: string;
  productIds: ReadonlySet<string>;
  freeActions: number;
  proPhotoLimit: number;
  proEstimateLimit: number;
  proRecipeLimit: number;
}

/** `null` when a value is not allowed (then nothing is sent to Claude). */
export function readSettings(env: Env): Settings | null {
  const effort = String(env.EFFORT);
  const thinking = String(env.THINKING);
  const installLimit = Number(env.DAILY_LIMIT_PER_INSTALL);
  const ipLimit = Number(env.DAILY_LIMIT_PER_IP);
  const estimateInstallLimit = Number(env.DAILY_ESTIMATES_PER_INSTALL);
  const estimateIpLimit = Number(env.DAILY_ESTIMATES_PER_IP);
  const recipeInstallLimit = Number(env.DAILY_RECIPES_PER_INSTALL);
  const recipeIpLimit = Number(env.DAILY_RECIPES_PER_IP);
  const budgetUsd = Number(env.MONTHLY_BUDGET_USD);
  const bundleId = String(env.BUNDLE_ID ?? "");
  const productIds = new Set(
    String(env.PRO_PRODUCT_IDS ?? "")
      .split(",")
      .map((id) => id.trim())
      .filter((id) => id !== ""),
  );
  const freeActions = Number(env.FREE_AI_ACTIONS);
  const proPhotoLimit = Number(env.PRO_DAILY_PHOTOS);
  const proEstimateLimit = Number(env.PRO_DAILY_ESTIMATES);
  const proRecipeLimit = Number(env.PRO_DAILY_RECIPES);
  if (effort !== "low" && effort !== "medium" && effort !== "high") return null;
  if (thinking !== "adaptive" && thinking !== "disabled") return null;
  if (!Number.isInteger(installLimit) || installLimit < 1) return null;
  if (!Number.isInteger(ipLimit) || ipLimit < 0) return null;
  if (!Number.isInteger(estimateInstallLimit) || estimateInstallLimit < 1) return null;
  if (!Number.isInteger(estimateIpLimit) || estimateIpLimit < 0) return null;
  if (!Number.isInteger(recipeInstallLimit) || recipeInstallLimit < 1) return null;
  if (!Number.isInteger(recipeIpLimit) || recipeIpLimit < 0) return null;
  if (!Number.isFinite(budgetUsd) || budgetUsd < 0) return null;
  if (!/^[A-Za-z0-9.-]+$/.test(bundleId) || productIds.size === 0) return null;
  if (!Number.isInteger(freeActions) || freeActions < 0) return null;
  for (const limit of [proPhotoLimit, proEstimateLimit, proRecipeLimit]) {
    if (!Number.isInteger(limit) || limit < 1) return null;
  }
  return {
    effort,
    thinking,
    installLimit,
    ipLimit,
    estimateInstallLimit,
    estimateIpLimit,
    recipeInstallLimit,
    recipeIpLimit,
    budgetUsd,
    bundleId,
    productIds,
    freeActions,
    proPhotoLimit,
    proEstimateLimit,
    proRecipeLimit,
  };
}

/** The settings, or the error when the API key is missing or a setting is wrong. */
function serverSettings(env: Env): Settings | Handled {
  if (!env.ANTHROPIC_API_KEY) {
    return fail(500, "server_error", "ANTHROPIC_API_KEY is not set (wrangler secret put).");
  }
  const settings = readSettings(env);
  if (settings === null) return fail(500, "server_error", "A setting in wrangler.jsonc is invalid.");
  return settings;
}

// ---------------------------------------------------------------------------
// Helpers

const noStore = { "Cache-Control": "no-store" };
const textHeaders = { "Content-Type": "text/plain; charset=utf-8", ...noStore };

/** The error body of the contract: `{"error": {"code", "message", …}}`. */
function fail(
  status: number,
  code: ErrorCode,
  message: string,
  extra?: Record<string, unknown>,
  headers?: Record<string, string>,
): Handled {
  return {
    response: Response.json(
      { error: { code, message, ...extra } },
      { status, headers: { ...noStore, ...headers } },
    ),
    code,
  };
}

/**
 * The body, read piece by piece so a huge upload is stopped at [maxBytes]
 * instead of filling the memory.
 */
async function readBody(request: Request, maxBytes: number): Promise<Uint8Array | "too_large"> {
  const declared = Number(request.headers.get("Content-Length"));
  if (declared > maxBytes) return "too_large";
  if (!request.body) return new Uint8Array();
  const parts: Uint8Array[] = [];
  let size = 0;
  const reader = request.body.getReader();
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > maxBytes) {
      await reader.cancel();
      return "too_large";
    }
    parts.push(value);
  }
  const body = new Uint8Array(size);
  let offset = 0;
  for (const part of parts) {
    body.set(part, offset);
    offset += part.byteLength;
  }
  return body;
}

/** Every JPEG starts with FF D8 FF. */
function isJpeg(bytes: Uint8Array): boolean {
  return bytes.length > 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
}

/** "en" for English, German for everything else (the app sends de or en). */
export function languageOf(header: string | null): Language {
  const first = (header ?? "").split(",")[0]?.trim().toLowerCase() ?? "";
  return first === "en" || first.startsWith("en-") ? "en" : "de";
}

/** The date in Germany (the daily limit starts at midnight there). */
export function berlinDay(now: Date): string {
  // en-CA writes dates as yyyy-mm-dd.
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/Berlin",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(now);
}

/**
 * The IP address as a keyed hash (HMAC) that changes every day. IPv6
 * counts per /64 network (one connection usually has a whole /64, so a
 * phone could otherwise get a new address for every photo). [prefix]
 * keeps the counters of photos, estimates and recipes apart.
 *
 * The key matters: there are only about 4 billion IPv4 addresses and this
 * code is public, so a plain hash could be computed back in minutes.
 * [secret] is the Anthropic API key (only on the server); a new key only
 * resets today's counters. Without it nothing is counted per network.
 */
export async function ipKey(
  ip: string | null,
  day: string,
  prefix: string,
  secret: string | undefined,
): Promise<string | null> {
  if (!ip || !secret) return null;
  const network = ip.includes(":") ? ipv6Prefix64(ip) : ip;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(`ip-hash:${secret}`),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${prefix}ip:${day}:${network}`));
  return [...new Uint8Array(mac)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

/** The first four groups of an IPv6 address, written out in full. */
export function ipv6Prefix64(ip: string): string {
  const [head = "", tail = ""] = ip.toLowerCase().split("::");
  const headGroups = head === "" ? [] : head.split(":");
  const tailGroups = tail === "" ? [] : tail.split(":");
  const zeros = Array<string>(Math.max(0, 8 - headGroups.length - tailGroups.length)).fill("0");
  const groups = ip.includes("::") ? [...headGroups, ...zeros, ...tailGroups] : headGroups;
  return groups.slice(0, 4).map((group) => group.padStart(4, "0")).join(":");
}

async function sha256(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

/** Compares in constant time, so the answer time tells nothing about the key. */
function sameText(a: string, b: string): boolean {
  const left = new TextEncoder().encode(a);
  const right = new TextEncoder().encode(b);
  if (left.byteLength !== right.byteLength) return false;
  return crypto.subtle.timingSafeEqual(left, right);
}

/**
 * One line per request: address, status, code, time and tokens – nothing
 * personal, never the photo, the search term, a recipe request or an answer.
 */
function log(result: Handled, endpoint: Endpoint | null, ms: number): void {
  const usage = result.usage;
  console.log(
    JSON.stringify({
      endpoint: endpoint ?? undefined,
      status: result.response.status,
      code: result.code,
      cached: result.cached,
      ms,
      input_tokens: usage?.input_tokens,
      output_tokens: usage?.output_tokens,
      cache_read_tokens: usage?.cache_read_input_tokens ?? undefined,
      fallback: usage?.iterations?.some((entry) => entry.type === "fallback_message") || undefined,
      cost_usd: result.costUsd === undefined ? undefined : Number(result.costUsd.toFixed(5)),
      attest: result.attest,
      reasons: result.reasons,
    }),
  );
}

// Berlin midnight is 22:00 or 23:00 UTC on the preceding calendar day.
// Check the actual date at the boundary, including the two DST changes.
export function nextBerlinMidnight(now: Date): string {
  const day = berlinDay(now);
  const early = new Date(day + "T22:00:00.000Z");
  return berlinDay(early) !== day ? early.toISOString() : day + "T23:00:00.000Z";
}
