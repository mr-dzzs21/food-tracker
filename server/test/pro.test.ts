// POST /v1/pro and Mealtrack AI Pro on the AI addresses: 10 free AI actions per
// device, then 402 pro_required; a device linked to a valid App Store
// subscription gets the Pro daily limits. StoreKit transactions are signed
// with a test chain (attest-helpers.ts), never by Apple.

import { describe, expect, it } from "vitest";

import { assertionClientData } from "../src/attest";
import { ATTEST_CHALLENGE_ENDPOINT, ATTEST_REGISTER_ENDPOINT, PRO_ENDPOINT, PRODUCT_PHOTO_ENDPOINT } from "../src/index";
import {
  assertionFor,
  attestationFor,
  signedTransaction,
  storeKitChain,
  TEST_APP_ID,
  testCas,
  testDevice,
  toBase64,
} from "./attest-helpers";
import {
  barLabel,
  body,
  boerekFoods,
  burgerMeal,
  claudeMessage,
  dinnerRecipes,
  estimateRequest,
  fakeAnthropic,
  jpeg,
  labelRequest,
  photoRequest,
  recipeRequest,
  send,
  uniqueQuery,
} from "./helpers";

/** 3 June 2028, 12:00 in Berlin (other days than the other tests). */
const now = new Date("2028-06-03T10:00:00Z");
const noon = () => now;
const DAY_MS = 24 * 60 * 60 * 1000;

const chain = await storeKitChain(now);
const BUNDLE_ID = "com.diyarkaymaz.foodTracker";

/** The settings of wrangler.jsonc for Pro (the feature tests run with more free actions). */
const proEnv = { FREE_AI_ACTIONS: "10" as Env["FREE_AI_ACTIONS"] };

function options(claude = fakeAnthropic(claudeMessage(burgerMeal))) {
  return { anthropicFetch: claude.fetch, now: noon, storeKitRoots: [chain.root.der], env: proEnv };
}

function proRequest(install: string, json: unknown, headers: Record<string, string> = {}): Request {
  return new Request(`https://meal-ai.example${PRO_ENDPOINT}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Install-Id": install, ...headers },
    body: JSON.stringify(json),
  });
}

function transaction(overrides: Record<string, unknown> = {}): Promise<string> {
  return signedTransaction(
    {
      transactionId: `tx-${crypto.randomUUID()}`,
      originalTransactionId: `orig-${crypto.randomUUID()}`,
      bundleId: BUNDLE_ID,
      productId: "mealtrack.pro.yearly",
      purchaseDate: now.getTime() - DAY_MS,
      expiresDate: now.getTime() + 364 * DAY_MS,
      type: "Auto-Renewable Subscription",
      signedDate: now.getTime() - 60_000,
      environment: "Sandbox",
      ...overrides,
    },
    chain,
  );
}

const photo = (install: string) => photoRequest({ headers: { "X-Install-Id": install } });
const label = (install: string) => labelRequest({ headers: { "X-Install-Id": install } });
const estimate = (install: string, query = uniqueQuery()) =>
  estimateRequest({ query, headers: { "X-Install-Id": install } });
const recipe = (install: string) => recipeRequest({ headers: { "X-Install-Id": install } });

describe("POST /v1/pro", () => {
  it("returns the free status without transactions", async () => {
    const response = await send(proRequest(crypto.randomUUID(), { transactions: [] }), options());
    expect(response.status).toBe(200);
    expect(response.headers.get("Cache-Control")).toBe("no-store");
    expect(await body(response)).toEqual({ pro: false, expires_at: null, free_left: 10 });
  });

  it("links a valid subscription", async () => {
    const install = crypto.randomUUID();
    const expires = now.getTime() + 364 * DAY_MS;
    const response = await send(proRequest(install, { transactions: [await transaction()] }), options());
    expect(response.status).toBe(200);
    expect(await body(response)).toEqual({ pro: true, expires_at: new Date(expires).toISOString(), free_left: 10 });

    // Photos now use the Pro limit (10 a day), not the free actions.
    const statuses: number[] = [];
    for (let n = 0; n < 11; n++) {
      const answer = await send(photo(install), options());
      statuses.push(answer.status);
      if (answer.status === 200) expect((await body(answer)).free_left).toBeNull();
      else expect((await body(answer)).error).toMatchObject({ code: "daily_limit", limit: 10 });
    }
    expect(statuses).toEqual([...Array<number>(10).fill(200), 429]);
    const status = await send(proRequest(install, { transactions: [] }), options());
    expect(await body(status)).toMatchObject({ pro: true, free_left: 10 });
  });

  it("shares the Pro daily limit among all devices of one subscription", async () => {
    const originalTransactionId = `orig-${crypto.randomUUID()}`;
    const phone = crypto.randomUUID();
    const tablet = crypto.randomUUID();
    for (const install of [phone, tablet]) {
      const linked = await send(proRequest(install, { transactions: [await transaction({ originalTransactionId })] }), options());
      expect(await body(linked)).toMatchObject({ pro: true });
    }

    const statuses: number[] = [];
    const turns = [...Array<string>(5).fill(phone), ...Array<string>(6).fill(tablet), phone];
    for (const install of turns) statuses.push((await send(photo(install), options())).status);
    expect(statuses).toEqual([...Array<number>(10).fill(200), 429, 429]);
    // Estimates have their own counter.
    expect((await send(estimate(tablet), options(fakeAnthropic(claudeMessage(boerekFoods))))).status).toBe(200);
  });

  it("answers pro_required after 10 free actions", async () => {
    const install = crypto.randomUUID();
    const photos = fakeAnthropic(claudeMessage(burgerMeal));
    const foods = fakeAnthropic(claudeMessage(boerekFoods));
    const recipes = fakeAnthropic(claudeMessage(dinnerRecipes));
    const query = uniqueQuery();
    const left: number[] = [];
    const requests: [() => Request, ReturnType<typeof fakeAnthropic>][] = [
      [() => photo(install), photos],
      [() => label(install), fakeAnthropic(claudeMessage(barLabel))],
      [() => photo(install), photos],
      [() => estimate(install, query), foods],
      [() => estimate(install), foods],
      [() => estimate(install), foods],
      [() => recipe(install), recipes],
      [() => recipe(install), recipes],
      [() => recipe(install), recipes],
      [() => photo(install), photos],
    ];
    for (const [request, claude] of requests) {
      const response = await send(request(), options(claude));
      expect(response.status).toBe(200);
      left.push((await body(response)).free_left);
    }
    expect(left).toEqual([9, 8, 7, 6, 5, 4, 3, 2, 1, 0]);

    // A search answered from the cache costs nothing and does not count.
    const cached = await send(estimate(install, query), options(foods));
    expect(cached.status).toBe(200);
    expect(await body(cached)).toMatchObject({ cached: true });

    for (const [request, claude] of [
      [photo(install), photos],
      [label(install), photos],
      [estimate(install), foods],
      [recipe(install), recipes],
    ] as const) {
      const sentBefore = claude.sent.length;
      const response = await send(request, options(claude));
      expect(response.status).toBe(402);
      expect((await body(response)).error.code).toBe("pro_required");
      expect(claude.sent).toHaveLength(sentBefore);
    }
    const status = await send(proRequest(install, { transactions: [] }), options());
    expect(await body(status)).toEqual({ pro: false, expires_at: null, free_left: 0 });

    // Buying Pro lets the device go on.
    await send(proRequest(install, { transactions: [await transaction()] }), options());
    expect((await send(photo(install), options(photos))).status).toBe(200);
  });

  it("refuses an invalid transaction", async () => {
    const install = crypto.randomUUID();
    const other = await storeKitChain(now);
    const foreign = await signedTransaction({ bundleId: BUNDLE_ID }, other);
    const invalid = await send(proRequest(install, { transactions: [foreign] }), options());
    expect(invalid.status).toBe(400);
    expect((await body(invalid)).error.code).toBe("invalid_transaction");
    // One valid among them is enough.
    const mixed = await send(proRequest(install, { transactions: [foreign, await transaction()] }), options());
    expect(await body(mixed)).toMatchObject({ pro: true });
  });

  it("answers an expired subscription with the free status, not an error", async () => {
    const expired = await transaction({ expiresDate: now.getTime() - DAY_MS });
    const response = await send(proRequest(crypto.randomUUID(), { transactions: [expired] }), options());
    expect(response.status).toBe(200);
    expect(await body(response)).toEqual({ pro: false, expires_at: null, free_left: 10 });
  });

  it("answers 400 for a wrong body", async () => {
    const install = crypto.randomUUID();
    const jws = await transaction();
    for (const json of [{}, { transactions: "x" }, { transactions: [1] }, { transactions: Array(11).fill(jws) }, []]) {
      const response = await send(proRequest(install, json), options());
      expect(response.status).toBe(400);
      expect((await body(response)).error.code).toBe("bad_request");
    }
  });

  it("refuses a sixth device", async () => {
    const jws = await transaction();
    for (let n = 0; n < 5; n++) {
      const response = await send(proRequest(crypto.randomUUID(), { transactions: [jws] }), options());
      expect(await body(response)).toMatchObject({ pro: true });
    }
    const sixth = await send(proRequest(crypto.randomUUID(), { transactions: [jws] }), options());
    expect(sixth.status).toBe(403);
    expect((await body(sixth)).error.code).toBe("too_many_devices");
  });

  it("requires App Attest like the AI endpoints", async () => {
    const cas = await testCas(now);
    const attest = {
      ...options(),
      attestRoot: cas.root.der,
      env: { ...proEnv, ATTEST_MODE: "require" as Env["ATTEST_MODE"], ATTEST_APP_ID: TEST_APP_ID as Env["ATTEST_APP_ID"] },
    };
    const install = crypto.randomUUID();
    const unsigned = await send(proRequest(install, { transactions: [] }), attest);
    expect(unsigned.status).toBe(401);
    expect((await body(unsigned)).error.code).toBe("attestation_failed");

    // Register a key as the app does, then sign the request.
    const post = (path: string, json?: unknown) =>
      new Request(`https://meal-ai.example${path}`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-Install-Id": install },
        body: json === undefined ? null : JSON.stringify(json),
      });
    const { challenge } = await body(await send(post(ATTEST_CHALLENGE_ENDPOINT), attest));
    const device = await testDevice();
    const attestation = toBase64(await attestationFor(device, cas, now, { challenge }));
    expect((await send(post(ATTEST_REGISTER_ENDPOINT, { keyId: device.keyId, attestation, challenge }), attest)).status).toBe(200);
    const json = JSON.stringify({ transactions: [] });
    const assertion = await assertionFor(device, assertionClientData(PRO_ENDPOINT, install, new TextEncoder().encode(json)));
    const signed = await send(
      proRequest(install, { transactions: [] }, { "X-Attest-Key": device.keyId, "X-Attest-Assertion": toBase64(assertion) }),
      attest,
    );
    expect(signed.status).toBe(200);
  });
});

describe("product photos and Pro", () => {
  it("never need Pro or a free action", async () => {
    const install = crypto.randomUUID();
    const none = { ...options(), env: { FREE_AI_ACTIONS: "0" as Env["FREE_AI_ACTIONS"] } };
    expect((await send(photo(install), none)).status).toBe(402);
    // The same device without free actions can still add a product photo.
    const request = new Request(
      `https://meal-ai.example${PRODUCT_PHOTO_ENDPOINT}`,
      photoRequest({ body: jpeg(300), headers: { "X-Install-Id": install, "X-Barcode": "4250519665566" } }),
    );
    const off = async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = new URL(new Request(input, init).url);
      if (url.pathname.startsWith("/api/v2/product/")) {
        return Response.json({ status: 1, product: { product_name: "Whey", brands: "ESN", lang: "de" } });
      }
      if (url.pathname === "/cgi/product_image_upload.pl") return Response.json({ status: "status ok", imgid: 7 });
      return Response.json({ status: "status ok" });
    };
    const response = await send(request, {
      ...none,
      anthropicFetch: fakeAnthropic(claudeMessage({ verdict: "match", seen: "" })).fetch,
      offFetch: off as typeof fetch,
      env: { ...none.env, OFF_USER_ID: "app", OFF_PASSWORD: "pw" } as Partial<Env>,
    });
    expect(response.status).toBe(200);
  });
});
