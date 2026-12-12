import { describe, expect, it, vi } from "vitest";

import {
  APPLE_APP_ATTEST_ROOT,
  assertionClientData,
  parseCertificate,
  verifyAssertion,
  verifyAttestation,
} from "../src/attest";
import { ATTEST_CHALLENGE_ENDPOINT, ATTEST_REGISTER_ENDPOINT, ESTIMATE_ENDPOINT } from "../src/index";
import { ATTEST_CHALLENGES_PER_INSTALL } from "../src/limits";
import {
  assertionFor,
  attestationFor,
  TEST_APP_ID,
  testCas,
  testDevice,
  toBase64,
  type TestCa,
  type TestDevice,
} from "./attest-helpers";
import { body, boerekFoods, claudeMessage, estimateRequest, fakeAnthropic, send, uniqueQuery } from "./helpers";

/** 1 March 2028, 12:00 in Berlin (other days than the other tests). */
const now = new Date("2028-03-01T11:00:00Z");
const noon = () => now;

const cas = await testCas(now);

describe("Apple's root certificate", () => {
  it("is the App Attestation root (P-384, valid until 2045)", () => {
    const root = parseCertificate(APPLE_APP_ATTEST_ROOT);
    expect(root.curve).toBe("P-384");
    expect(new Date(root.notAfter).toISOString()).toBe("2045-03-15T00:00:00.000Z");
    expect(new TextDecoder().decode(root.subject)).toContain("Apple App Attestation Root CA");
  });
});

describe("verifyAttestation", () => {
  async function check(device: TestDevice, options: Parameters<typeof attestationFor>[3], more: { keyId?: Uint8Array; root?: TestCa; at?: Date } = {}) {
    return verifyAttestation({
      attestation: await attestationFor(device, cas, now, options),
      keyId: more.keyId ?? device.keyIdBytes,
      challenge: "challenge-1",
      appId: TEST_APP_ID,
      now: more.at ?? now,
      root: (more.root ?? cas.root).der,
    });
  }

  it("accepts a valid attestation and returns the key", async () => {
    const device = await testDevice();
    const result = await check(device, { challenge: "challenge-1" });
    expect(result).toEqual({ ok: true, publicKey: device.publicKey, environment: "development", category: null });
  });

  it("knows production keys and the launch category", async () => {
    const device = await testDevice();
    const result = await check(device, { challenge: "challenge-1", environment: "production", category: 4 });
    expect(result).toMatchObject({ ok: true, environment: "production", category: 4 });
  });

  it.each([
    ["another challenge", { challenge: "challenge-2" }, "nonce"],
    ["another app", { challenge: "challenge-1", appId: "ABCDE12345.com.example.other" }, "app_id"],
    ["a used key (counter > 0)", { challenge: "challenge-1", counter: 1 }, "counter"],
    ["another credential id", { challenge: "challenge-1", credentialId: new Uint8Array(32) }, "key_id"],
    ["a wrong nonce in the certificate", { challenge: "challenge-1", nonce: new Uint8Array(32) }, "nonce"],
    ["an operating system executable (category 1)", { challenge: "challenge-1", category: 1 }, "category"],
    ["an expired key certificate", { challenge: "challenge-1", notAfter: new Date(now.getTime() - 1000) }, "expired"],
  ])("refuses %s", async (_, options, reason) => {
    const device = await testDevice();
    expect(await check(device, options)).toEqual({ ok: false, reason });
  });

  it("refuses a key id that is not the hash of the certified key", async () => {
    const device = await testDevice();
    const other = await testDevice();
    expect(await check(device, { challenge: "challenge-1" }, { keyId: other.keyIdBytes })).toEqual({
      ok: false,
      reason: "key_id",
    });
  });

  it("refuses certificates of another root", async () => {
    const device = await testDevice();
    const others = await testCas(now);
    expect(await check(device, { challenge: "challenge-1" }, { root: others.root })).toEqual({
      ok: false,
      reason: "chain",
    });
    // Apple's real root does not know the test CA either.
    const result = await verifyAttestation({
      attestation: await attestationFor(device, cas, now, { challenge: "challenge-1" }),
      keyId: device.keyIdBytes,
      challenge: "challenge-1",
      appId: TEST_APP_ID,
      now,
    });
    expect(result).toEqual({ ok: false, reason: "chain" });
  });

  it("refuses broken input without throwing", async () => {
    for (const bytes of [new Uint8Array(), new Uint8Array([0xa1]), new Uint8Array([0xff, 0, 1]), new TextEncoder().encode("hello")]) {
      const result = await verifyAttestation({
        attestation: bytes,
        keyId: new Uint8Array(32),
        challenge: "c",
        appId: TEST_APP_ID,
        now,
        root: cas.root.der,
      });
      expect(result).toEqual({ ok: false, reason: "format" });
    }
  });
});

describe("verifyAssertion", () => {
  const clientData = assertionClientData(ESTIMATE_ENDPOINT, "0f8fad5b-d9cb-469f-a165-70867728950e", new Uint8Array([1, 2, 3]));

  async function check(assertion: Uint8Array, device: TestDevice, more: { lastCounter?: number; data?: Uint8Array } = {}) {
    return verifyAssertion({
      assertion,
      clientData: more.data ?? clientData,
      publicKey: device.publicKey,
      appId: TEST_APP_ID,
      lastCounter: more.lastCounter ?? 0,
    });
  }

  it("accepts a signature over the client data and returns its counter", async () => {
    const device = await testDevice();
    expect(await check(await assertionFor(device, clientData), device)).toEqual({ ok: true, counter: 1 });
    expect(await check(await assertionFor(device, clientData, { category: 3 }), device, { lastCounter: 1 })).toEqual({
      ok: true,
      counter: 2,
    });
  });

  it("refuses an old counter, other data, another key and another app", async () => {
    const device = await testDevice();
    const assertion = await assertionFor(device, clientData, { counter: 5 });
    expect(await check(assertion, device, { lastCounter: 5 })).toEqual({ ok: false, reason: "counter" });
    const otherData = assertionClientData(ESTIMATE_ENDPOINT, "0f8fad5b-d9cb-469f-a165-70867728950e", new Uint8Array([1, 2, 4]));
    expect(await check(assertion, device, { data: otherData })).toEqual({ ok: false, reason: "signature" });
    expect(await check(assertion, await testDevice())).toEqual({ ok: false, reason: "signature" });
    const otherApp = await assertionFor(device, clientData, { appId: "ABCDE12345.com.example.other" });
    expect(await check(otherApp, device)).toEqual({ ok: false, reason: "app_id" });
    const badCategory = await assertionFor(device, clientData, { category: 0 });
    expect(await check(badCategory, device)).toEqual({ ok: false, reason: "category" });
  });

  it("refuses broken input without throwing", async () => {
    const device = await testDevice();
    expect(await check(new Uint8Array([0xa0]), device)).toEqual({ ok: false, reason: "format" });
    expect(await check(new Uint8Array([1, 2, 3]), device)).toEqual({ ok: false, reason: "format" });
  });
});

// ---------------------------------------------------------------------------
// The Worker

const attestEnv = (mode: string) => ({
  ATTEST_MODE: mode as Env["ATTEST_MODE"],
  ATTEST_APP_ID: TEST_APP_ID as Env["ATTEST_APP_ID"],
});

function options(mode = "require", claude = fakeAnthropic(claudeMessage(boerekFoods))) {
  return { anthropicFetch: claude.fetch, now: noon, attestRoot: cas.root.der, env: attestEnv(mode) };
}

function post(path: string, install: string, json?: unknown): Request {
  return new Request(`https://meal-ai.example${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Install-Id": install, "CF-Connecting-IP": "203.0.113.9" },
    body: json === undefined ? null : JSON.stringify(json),
  });
}

async function challengeFor(install: string, mode = "require"): Promise<string> {
  const response = await send(post(ATTEST_CHALLENGE_ENDPOINT, install), options(mode));
  expect(response.status).toBe(200);
  return (await body(response)).challenge;
}

/** Registers a new device key for [install], as the app does it. */
async function registered(install: string): Promise<TestDevice> {
  const device = await testDevice();
  const challenge = await challengeFor(install);
  const response = await send(
    post(ATTEST_REGISTER_ENDPOINT, install, {
      keyId: device.keyId,
      attestation: toBase64(await attestationFor(device, cas, now, { challenge })),
      challenge,
    }),
    options(),
  );
  expect(response.status).toBe(200);
  return device;
}

/** An estimate request signed by [device] (or with other headers). */
async function signedEstimate(
  install: string,
  device: TestDevice | null,
  more: { query?: string; signedQuery?: string; assertion?: Uint8Array } = {},
): Promise<Request> {
  const query = more.query ?? uniqueQuery();
  const bodyText = JSON.stringify({ query });
  const signedBody = JSON.stringify({ query: more.signedQuery ?? query });
  const headers: Record<string, string> = { "X-Install-Id": install };
  if (device !== null) {
    const assertion =
      more.assertion ??
      (await assertionFor(device, assertionClientData(ESTIMATE_ENDPOINT, install, new TextEncoder().encode(signedBody))));
    headers["X-Attest-Key"] = device.keyId;
    headers["X-Attest-Assertion"] = toBase64(assertion);
  }
  return estimateRequest({ body: bodyText, headers });
}

describe("App Attest in the Worker", () => {
  it("registers a key and then lets signed requests through", async () => {
    const install = crypto.randomUUID();
    const device = await registered(install);
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const claude = fakeAnthropic(claudeMessage(boerekFoods));
    const response = await send(await signedEstimate(install, device), options("require", claude));
    expect(response.status).toBe(200);
    expect(claude.sent).toHaveLength(1);
    expect(JSON.parse(log.mock.calls.at(-1)![0] as string).attest).toBe("ok");
    log.mockRestore();
  });

  it("refuses requests without a valid signature in require mode, before Claude", async () => {
    const install = crypto.randomUUID();
    const device = await registered(install);
    const claude = fakeAnthropic(claudeMessage(boerekFoods));
    const cases: [Request, string][] = [
      [await signedEstimate(install, null), "missing"],
      [await signedEstimate(install, await testDevice()), "unknown_key"],
      [await signedEstimate(install, device, { signedQuery: "etwas anderes" }), "invalid"],
      // The key of this install, sent with another install id.
      [await signedEstimate(crypto.randomUUID(), device), "invalid"],
    ];
    for (const [request, reason] of cases) {
      const response = await send(request, options("require", claude));
      expect(response.status).toBe(401);
      expect((await body(response)).error).toMatchObject({ code: "attestation_failed", reason });
    }
    expect(claude.sent).toHaveLength(0);
  });

  it("refuses the same signature twice (the counter must go up)", async () => {
    const install = crypto.randomUUID();
    const device = await registered(install);
    const query = uniqueQuery();
    const assertion = await assertionFor(
      device,
      assertionClientData(ESTIMATE_ENDPOINT, install, new TextEncoder().encode(JSON.stringify({ query }))),
    );
    const first = await send(await signedEstimate(install, device, { query, assertion }), options());
    expect(first.status).toBe(200);
    const again = await send(await signedEstimate(install, device, { query, assertion }), options());
    expect(again.status).toBe(401);
    expect((await body(again)).error.reason).toBe("invalid");
  });

  it("only logs a missing or wrong signature in report mode", async () => {
    const install = crypto.randomUUID();
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const response = await send(await signedEstimate(install, await testDevice()), options("report"));
    expect(response.status).toBe(200);
    expect(JSON.parse(log.mock.calls.at(-1)![0] as string).attest).toBe("unknown_key");
    log.mockRestore();
  });

  it("does not check anything when ATTEST_MODE is off", async () => {
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const response = await send(await signedEstimate(crypto.randomUUID(), null), options("off"));
    expect(response.status).toBe(200);
    expect(JSON.parse(log.mock.calls.at(-1)![0] as string).attest).toBeUndefined();
    log.mockRestore();
  });

  it("answers 500 for a wrong ATTEST_MODE", async () => {
    const response = await send(await signedEstimate(crypto.randomUUID(), null), options("requre"));
    expect(response.status).toBe(500);
    expect((await body(response)).error.code).toBe("server_error");
  });

  it("uses a challenge only once and only for its installation", async () => {
    const install = crypto.randomUUID();
    const device = await testDevice();
    const challenge = await challengeFor(install);
    const attestation = toBase64(await attestationFor(device, cas, now, { challenge }));
    const json = { keyId: device.keyId, attestation, challenge };
    const otherInstall = await send(post(ATTEST_REGISTER_ENDPOINT, crypto.randomUUID(), json), options());
    expect(otherInstall.status).toBe(401);
    expect((await body(otherInstall)).error.reason).toBe("challenge");
    // The wrong install used it up.
    const again = await send(post(ATTEST_REGISTER_ENDPOINT, install, json), options());
    expect((await body(again)).error.reason).toBe("challenge");
  });

  it("refuses a key that is already registered and a wrong attestation", async () => {
    const install = crypto.randomUUID();
    const device = await registered(install);
    const challenge = await challengeFor(install);
    // Apple attests a key only once; a second statement for it is refused too.
    const twice = await send(
      post(ATTEST_REGISTER_ENDPOINT, install, {
        keyId: device.keyId,
        attestation: toBase64(await attestationFor(device, cas, now, { challenge })),
        challenge,
      }),
      options(),
    );
    expect((await body(twice)).error.reason).toBe("key_taken");

    const other = await testDevice();
    const next = await challengeFor(install);
    const wrong = await send(
      post(ATTEST_REGISTER_ENDPOINT, install, {
        keyId: other.keyId,
        attestation: toBase64(await attestationFor(other, cas, now, { challenge: "not the one" })),
        challenge: next,
      }),
      options(),
    );
    expect(wrong.status).toBe(401);
    expect((await body(wrong)).error).toMatchObject({ code: "attestation_failed", reason: "nonce" });
  });

  it("answers 400 for a register request without its fields", async () => {
    for (const json of [{}, { keyId: "abc", attestation: "AAAA", challenge: "x" }, "text"]) {
      const response = await send(post(ATTEST_REGISTER_ENDPOINT, crypto.randomUUID(), json), options());
      expect(response.status).toBe(400);
    }
  });

  it("gives an installation a limited number of challenges a day", async () => {
    const install = crypto.randomUUID();
    for (let n = 0; n < ATTEST_CHALLENGES_PER_INSTALL; n++) await challengeFor(install);
    const response = await send(post(ATTEST_CHALLENGE_ENDPOINT, install), options());
    expect(response.status).toBe(429);
    expect((await body(response)).error.code).toBe("daily_limit");
  });
});
