// StoreKit 2: proof that a subscription was bought, signed by Apple.
//
// After a purchase (and for every current entitlement) the app gets the
// transaction as a JWS: header.payload.signature, ES256, with the
// certificate chain in the header's x5c (signing certificate ← Apple
// Worldwide Developer Relations ← Apple Root CA – G3). The server checks
// the chain up to the pinned root, the signature and the payload, as
// Apple's "Verifying a signed transaction" describes. Nothing here asks
// Apple: the signature is the proof.

import { base64Bytes, parseCertificate, sameBytes, signedBy, type Certificate } from "./attest";

/**
 * Apple Root CA – G3, from apple.com/certificateauthority (valid until
 * 2039). SHA-256 63:34:3A:BF:…:3E:91:79, checked in the tests.
 */
export const APPLE_ROOT_CA_G3 = base64Bytes(
  "MIICQzCCAcmgAwIBAgIILcX8iNLFS5UwCgYIKoZIzj0EAwMwZzEbMBkGA1UEAwwS" +
    "QXBwbGUgUm9vdCBDQSAtIEczMSYwJAYDVQQLDB1BcHBsZSBDZXJ0aWZpY2F0aW9u" +
    "IEF1dGhvcml0eTETMBEGA1UECgwKQXBwbGUgSW5jLjELMAkGA1UEBhMCVVMwHhcN" +
    "MTQwNDMwMTgxOTA2WhcNMzkwNDMwMTgxOTA2WjBnMRswGQYDVQQDDBJBcHBsZSBS" +
    "b290IENBIC0gRzMxJjAkBgNVBAsMHUFwcGxlIENlcnRpZmljYXRpb24gQXV0aG9y" +
    "aXR5MRMwEQYDVQQKDApBcHBsZSBJbmMuMQswCQYDVQQGEwJVUzB2MBAGByqGSM49" +
    "AgEGBSuBBAAiA2IABJjpLz1AcqTtkyJygRMc3RCV8cWjTnHcFBbZDuWmBSp3ZHtf" +
    "TjjTuxxEtX/1H7YyYl3J6YRbTzBPEVoA/VhYDKX1DyxNB0cTddqXl5dvMVztK517" +
    "IDvYuVTZXpmkOlEKMaNCMEAwHQYDVR0OBBYEFLuw3qFYM4iapIqZ3r6966/ayySr" +
    "MA8GA1UdEwEB/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgEGMAoGCCqGSM49BAMDA2gA" +
    "MGUCMQCD6cHEFl4aXTQY2e3v9GwOAEZLuN+yRhHFD/3meoyhpmvOwgPUnPWTxnS4" +
    "at+qIxUCMG1mihDK1A3UT82NQz60imOlM27jbdoXt2QfyFMm+YhidDkLF1vLUagM" +
    "6BgD56KyKA==",
)!;

/** Marks Apple's Worldwide Developer Relations intermediate CA. */
const INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";
/** Marks the App Store's receipt signing certificate. */
const LEAF_OID = "1.2.840.113635.100.6.11.1";

const AUTO_RENEWABLE = "Auto-Renewable Subscription";

export type StoreKitEnvironment = "Production" | "Sandbox";

export type TransactionResult =
  | {
      ok: true;
      originalTransactionId: string;
      transactionId: string;
      productId: string;
      expiresMs: number;
      environment: StoreKitEnvironment;
    }
  | { ok: false; reason: string };

/**
 * Checks a StoreKit 2 transaction JWS: Apple's chain and signature, then
 * that it is a live auto-renewable subscription of this app. A free trial
 * counts like a paid period (it has an expiresDate too).
 */
export async function verifyTransaction(
  jws: string,
  options: { roots: Uint8Array[]; bundleId: string; productIds: ReadonlySet<string>; nowMs: number },
): Promise<TransactionResult> {
  try {
    const parts = jws.split(".");
    if (parts.length !== 3) return { ok: false, reason: "format" };
    const [headText, bodyText, signatureText] = parts as [string, string, string];
    const header = jsonOf(headText);
    const payload = jsonOf(bodyText);
    const signature = base64Bytes(signatureText);
    if (header === null || payload === null || signature === null || signature.length !== 64) {
      return { ok: false, reason: "format" };
    }
    if (header.alg !== "ES256") return { ok: false, reason: "alg" };
    const x5c = header.x5c;
    if (!Array.isArray(x5c) || x5c.length !== 3 || !x5c.every((cert) => typeof cert === "string")) {
      return { ok: false, reason: "format" };
    }
    const ders = x5c.map((cert) => base64Bytes(cert as string));
    if (ders.some((der) => der === null)) return { ok: false, reason: "format" };
    const [leafDer, intermediateDer, rootDer] = ders as [Uint8Array, Uint8Array, Uint8Array];

    // The chain: the root must be one we trust, byte for byte.
    if (!options.roots.some((root) => sameBytes(root, rootDer))) return { ok: false, reason: "root" };
    const leaf = parseCertificate(leafDer);
    const intermediate = parseCertificate(intermediateDer);
    const root = parseCertificate(rootDer);
    if (!sameBytes(leaf.issuer, intermediate.subject) || !sameBytes(intermediate.issuer, root.subject)) {
      return { ok: false, reason: "chain" };
    }
    if (!(await signedBy(leaf, intermediate)) || !(await signedBy(intermediate, root))) {
      return { ok: false, reason: "chain" };
    }
    if (!intermediate.extensions.has(INTERMEDIATE_OID) || !leaf.extensions.has(LEAF_OID)) {
      return { ok: false, reason: "oid" };
    }
    // Apple signs a transaction once; a renewal comes with a new signedDate.
    // The certificates must have been valid then, not necessarily now.
    const signedDate = payload.signedDate;
    if (typeof signedDate !== "number") return { ok: false, reason: "format" };
    if (![leaf, intermediate, root].every((cert) => validAt(cert, signedDate))) {
      return { ok: false, reason: "expired_certificate" };
    }

    // The signature over "header.payload" with the leaf's key.
    if (leaf.curve !== "P-256") return { ok: false, reason: "key" };
    const key = await crypto.subtle.importKey("spki", leaf.spki, { name: "ECDSA", namedCurve: "P-256" }, false, [
      "verify",
    ]);
    const signedPart = new TextEncoder().encode(`${headText}.${bodyText}`);
    if (!(await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, key, signature, signedPart))) {
      return { ok: false, reason: "signature" };
    }

    // The transaction itself.
    const { originalTransactionId, transactionId, productId, expiresDate, environment } = payload;
    if (typeof originalTransactionId !== "string" || typeof transactionId !== "string") {
      return { ok: false, reason: "format" };
    }
    if (payload.bundleId !== options.bundleId) return { ok: false, reason: "bundle_id" };
    if (typeof productId !== "string" || !options.productIds.has(productId)) return { ok: false, reason: "product" };
    if (payload.type !== AUTO_RENEWABLE) return { ok: false, reason: "type" };
    if (environment !== "Production" && environment !== "Sandbox") return { ok: false, reason: "environment" };
    if (payload.revocationDate !== undefined && payload.revocationDate !== null) {
      return { ok: false, reason: "revoked" };
    }
    if (typeof expiresDate !== "number" || expiresDate <= options.nowMs) return { ok: false, reason: "expired" };

    return { ok: true, originalTransactionId, transactionId, productId, expiresMs: expiresDate, environment };
  } catch {
    // Broken DER, a key WebCrypto refuses, …: not a transaction from Apple.
    return { ok: false, reason: "format" };
  }
}

function validAt(cert: Certificate, ms: number): boolean {
  return ms >= cert.notBefore && ms <= cert.notAfter;
}

/** A base64url segment holding a JSON object, or `null`. */
function jsonOf(segment: string): Record<string, unknown> | null {
  const bytes = base64Bytes(segment);
  if (bytes === null) return null;
  try {
    const value: unknown = JSON.parse(new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }).decode(bytes));
    return typeof value === "object" && value !== null && !Array.isArray(value)
      ? (value as Record<string, unknown>)
      : null;
  } catch {
    return null;
  }
}
