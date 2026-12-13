import { describe, expect, it } from "vitest";

import { base64Bytes, parseCertificate, sha256Bytes, signedBy } from "../src/attest";
import { APPLE_ROOT_CA_G3, verifyTransaction } from "../src/storekit";
import { signedTransaction, storeKitChain, type StoreKitChain } from "./attest-helpers";

/** 1 April 2028, 12:00 in Berlin. */
const now = new Date("2028-04-01T10:00:00Z");
const nowMs = now.getTime();
const DAY_MS = 24 * 60 * 60 * 1000;

const BUNDLE_ID = "com.diyarkaymaz.foodTracker";
const PRODUCT_IDS = new Set(["mealtrack.pro.yearly", "mealtrack.pro.monthly"]);

const chain = await storeKitChain(now);

/** A yearly subscription bought yesterday, as App Store sends it (Sandbox). */
function payload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    transactionId: "2000000123456789",
    originalTransactionId: "2000000100000001",
    webOrderLineItemId: "2000000011111111",
    bundleId: BUNDLE_ID,
    productId: "mealtrack.pro.yearly",
    subscriptionGroupIdentifier: "21500000",
    purchaseDate: nowMs - DAY_MS,
    originalPurchaseDate: nowMs - DAY_MS,
    expiresDate: nowMs + 364 * DAY_MS,
    quantity: 1,
    type: "Auto-Renewable Subscription",
    inAppOwnershipType: "PURCHASED",
    signedDate: nowMs - 60_000,
    environment: "Sandbox",
    transactionReason: "PURCHASE",
    storefront: "DEU",
    storefrontId: "143443",
    price: 29990,
    currency: "EUR",
    ...overrides,
  };
}

async function check(jws: string, roots: Uint8Array[] = [chain.root.der], at = nowMs) {
  return verifyTransaction(jws, { roots, bundleId: BUNDLE_ID, productIds: PRODUCT_IDS, nowMs: at });
}

async function rejected(jws: string, reason: string, roots?: Uint8Array[]) {
  expect(await check(jws, roots)).toEqual({ ok: false, reason });
}

describe("Apple Root CA – G3", () => {
  it("is pinned with the fingerprint Apple publishes", async () => {
    const hex = [...(await sha256Bytes(APPLE_ROOT_CA_G3))].map((b) => b.toString(16).padStart(2, "0")).join("");
    expect(hex).toBe("63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179");
    const root = parseCertificate(APPLE_ROOT_CA_G3);
    expect(root.curve).toBe("P-384");
    expect(new TextDecoder().decode(root.subject)).toContain("Apple Root CA - G3");
  });

  it("signed Apple's real WWDR G6 intermediate, which carries the StoreKit marker", async () => {
    // AppleWWDRCAG6.cer from apple.com/certificateauthority: the intermediate
    // in StoreKit 2's x5c. Proves the parser reads Apple's real certificates.
    const g6 = parseCertificate(
      base64Bytes(
        "MIIDFjCCApygAwIBAgIUIsGhRwp0c2nvU4YSycafPTjzbNcwCgYIKoZIzj0EAwMw" +
          "ZzEbMBkGA1UEAwwSQXBwbGUgUm9vdCBDQSAtIEczMSYwJAYDVQQLDB1BcHBsZSBD" +
          "ZXJ0aWZpY2F0aW9uIEF1dGhvcml0eTETMBEGA1UECgwKQXBwbGUgSW5jLjELMAkG" +
          "A1UEBhMCVVMwHhcNMjEwMzE3MjAzNzEwWhcNMzYwMzE5MDAwMDAwWjB1MUQwQgYD" +
          "VQQDDDtBcHBsZSBXb3JsZHdpZGUgRGV2ZWxvcGVyIFJlbGF0aW9ucyBDZXJ0aWZp" +
          "Y2F0aW9uIEF1dGhvcml0eTELMAkGA1UECwwCRzYxEzARBgNVBAoMCkFwcGxlIElu" +
          "Yy4xCzAJBgNVBAYTAlVTMHYwEAYHKoZIzj0CAQYFK4EEACIDYgAEbsQKC94PrlWm" +
          "ZXnXgtxzdVJL8T0SGYngDRGpngn3N6PT8JMEb7FDi4bBmPhCnZ3/sq6PF/cGcKXW" +
          "sL5vOteRhyJ45x3ASP7cOB+aao90fcpxSv/EZFbniAbNgZGhIhpIo4H6MIH3MBIG" +
          "A1UdEwEB/wQIMAYBAf8CAQAwHwYDVR0jBBgwFoAUu7DeoVgziJqkipnevr3rr9rL" +
          "JKswRgYIKwYBBQUHAQEEOjA4MDYGCCsGAQUFBzABhipodHRwOi8vb2NzcC5hcHBs" +
          "ZS5jb20vb2NzcDAzLWFwcGxlcm9vdGNhZzMwNwYDVR0fBDAwLjAsoCqgKIYmaHR0" +
          "cDovL2NybC5hcHBsZS5jb20vYXBwbGVyb290Y2FnMy5jcmwwHQYDVR0OBBYEFD8v" +
          "lCNR01DJmig97bB85c+lkGKZMA4GA1UdDwEB/wQEAwIBBjAQBgoqhkiG92NkBgIB" +
          "BAIFADAKBggqhkjOPQQDAwNoADBlAjBAXhSq5IyKogMCPtw490BaB677CaEGJXuf" +
          "QB/EqZGd6CSjiCtOnuMTbXVXmxxcxfkCMQDTSPxarZXvNrkxU3TkUMI33yzvFVVR" +
          "T4wxWJC994OsdcZ4+RGNsYDyR5gmdr0nDGg=",
      )!,
    );
    expect(await signedBy(g6, parseCertificate(APPLE_ROOT_CA_G3))).toBe(true);
    expect(g6.extensions.has("1.2.840.113635.100.6.2.1")).toBe(true);
  });
});

describe("verifyTransaction", () => {
  it("accepts a valid subscription", async () => {
    expect(await check(await signedTransaction(payload(), chain))).toEqual({
      ok: true,
      originalTransactionId: "2000000100000001",
      transactionId: "2000000123456789",
      productId: "mealtrack.pro.yearly",
      expiresMs: nowMs + 364 * DAY_MS,
      environment: "Sandbox",
    });
  });

  it("accepts a free-trial transaction", async () => {
    const trial = payload({ offerType: 1, offerDiscountType: "FREE_TRIAL", price: 0, expiresDate: nowMs + 6 * DAY_MS });
    expect(await check(await signedTransaction(trial, chain))).toMatchObject({ ok: true, expiresMs: nowMs + 6 * DAY_MS });
  });

  it("accepts Production and the monthly plan", async () => {
    const monthly = payload({ environment: "Production", productId: "mealtrack.pro.monthly" });
    expect(await check(await signedTransaction(monthly, chain))).toMatchObject({
      ok: true,
      environment: "Production",
      productId: "mealtrack.pro.monthly",
    });
  });

  it("rejects a chain to another root", async () => {
    const other = await storeKitChain(now);
    await rejected(await signedTransaction(payload(), other), "root");
    // A trusted root in x5c that did not sign the intermediate.
    const mixed: StoreKitChain = { ...chain, root: other.root };
    await rejected(await signedTransaction(payload(), mixed), "chain", [other.root.der]);
  });

  it("rejects a leaf without the Apple OID", async () => {
    const noLeafOid = await storeKitChain(now, { leafOid: false });
    await rejected(await signedTransaction(payload(), noLeafOid), "oid", [noLeafOid.root.der]);
  });

  it("rejects an intermediate without the Apple OID", async () => {
    const noIntermediateOid = await storeKitChain(now, { intermediateOid: false });
    await rejected(await signedTransaction(payload(), noIntermediateOid), "oid", [noIntermediateOid.root.der]);
  });

  it("rejects a wrong signature", async () => {
    const jws = await signedTransaction(payload(), chain);
    const [head, , signature] = jws.split(".");
    const changed = btoa(JSON.stringify(payload({ expiresDate: nowMs + 999 * DAY_MS })))
      .replace(/\+/g, "-")
      .replace(/\//g, "_")
      .replace(/=+$/, "");
    await rejected(`${head}.${changed}.${signature}`, "signature");
  });

  it("rejects another bundle id", async () => {
    await rejected(await signedTransaction(payload({ bundleId: "com.example.other" }), chain), "bundle_id");
  });

  it("rejects an unknown product", async () => {
    await rejected(await signedTransaction(payload({ productId: "mealtrack.pro.lifetime" }), chain), "product");
  });

  it("rejects an expired subscription", async () => {
    await rejected(await signedTransaction(payload({ expiresDate: nowMs }), chain), "expired");
    await rejected(await signedTransaction(payload({ expiresDate: nowMs - DAY_MS }), chain), "expired");
    await rejected(await signedTransaction(payload({ expiresDate: undefined }), chain), "expired");
  });

  it("rejects a revoked transaction", async () => {
    await rejected(await signedTransaction(payload({ revocationDate: nowMs - 1000, revocationReason: 0 }), chain), "revoked");
  });

  it("rejects not an auto-renewable subscription", async () => {
    await rejected(await signedTransaction(payload({ type: "Non-Consumable" }), chain), "type");
  });

  it("rejects transactions from Xcode's local store", async () => {
    await rejected(await signedTransaction(payload({ environment: "Xcode" }), chain), "environment");
  });

  it("rejects a malformed JWS", async () => {
    const jws = await signedTransaction(payload(), chain);
    const [head, body, signature] = jws.split(".");
    await rejected("", "format");
    await rejected(`${head}.${body}`, "format");
    await rejected(`${jws}.extra`, "format");
    await rejected(`${head}.${body}.@@@`, "format");
    await rejected(`!!.${body}.${signature}`, "format");
    await rejected(`${head}.${btoa("not json")}.${signature}`, "format");
    await rejected(await signedTransaction(payload(), chain, { alg: "ES384" }), "alg");
    await rejected(await signedTransaction(payload(), chain, { alg: "none" }), "alg");
    await rejected(await signedTransaction(payload(), chain, { x5c: [] }), "format");
    // Garbage certificates, with a trusted "root" so parsing is reached.
    await rejected(await signedTransaction(payload(), chain, { x5c: ["AAAA", "AAAA", "AAAA"] }), "format", [
      new Uint8Array([0, 0, 0]),
    ]);
    const der = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes));
    await rejected(
      await signedTransaction(payload(), chain, { x5c: [der(chain.leaf.der), der(chain.intermediate.der)] }),
      "format",
    );
  });

  it("checks the chain at the signing date", async () => {
    // Certificates that ran out a week ago; Apple signed the renewal before.
    const old = await storeKitChain(now, {
      validFrom: new Date(nowMs - 400 * DAY_MS),
      validTo: new Date(nowMs - 7 * DAY_MS),
    });
    const signedEarlier = payload({ signedDate: nowMs - 10 * DAY_MS, expiresDate: nowMs + 20 * DAY_MS });
    expect(await check(await signedTransaction(signedEarlier, old), [old.root.der])).toMatchObject({ ok: true });
    // Signed after the certificates ran out: refused.
    const signedLater = payload({ signedDate: nowMs - DAY_MS, expiresDate: nowMs + 20 * DAY_MS });
    await rejected(await signedTransaction(signedLater, old), "expired_certificate", [old.root.der]);
  });
});
