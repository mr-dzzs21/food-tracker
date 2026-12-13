// Apple App Attest: proof that a request comes from this app, unchanged, on
// a real iPhone. Following Apple's "Validating apps that connect to your
// server" (developer.apple.com/documentation/devicecheck).
//
// 1. Once per installation the app makes a key in the iPhone's Secure
//    Enclave and asks Apple to vouch for it (attestation). The server checks
//    that statement here (verifyAttestation) and keeps the public key.
// 2. Every AI request is then signed with that key (assertion). The server
//    checks the signature and that the counter went up (verifyAssertion), so
//    an old signature cannot be sent again.
//
// Everything is parsed by hand (CBOR, DER): a Worker has no X.509 library,
// and App Attest uses only a small part of both formats.

/** Apple App Attestation Root CA, from apple.com/certificateauthority (valid until 2045). */
export const APPLE_APP_ATTEST_ROOT = base64Bytes(
  "MIICITCCAaegAwIBAgIQC/O+DvHN0uD7jG5yH2IXmDAKBggqhkjOPQQDAzBSMSYw" +
    "JAYDVQQDDB1BcHBsZSBBcHAgQXR0ZXN0YXRpb24gUm9vdCBDQTETMBEGA1UECgwK" +
    "QXBwbGUgSW5jLjETMBEGA1UECAwKQ2FsaWZvcm5pYTAeFw0yMDAzMTgxODMyNTNa" +
    "Fw00NTAzMTUwMDAwMDBaMFIxJjAkBgNVBAMMHUFwcGxlIEFwcCBBdHRlc3RhdGlv" +
    "biBSb290IENBMRMwEQYDVQQKDApBcHBsZSBJbmMuMRMwEQYDVQQIDApDYWxpZm9y" +
    "bmlhMHYwEAYHKoZIzj0CAQYFK4EEACIDYgAERTHhmLW07ATaFQIEVwTtT4dyctdh" +
    "NbJhFs/Ii2FdCgAHGbpphY3+d8qjuDngIN3WVhQUBHAoMeQ/cLiP1sOUtgjqK9au" +
    "Yen1mMEvRq9Sk3Jm5X8U62H+xTD3FE9TgS41o0IwQDAPBgNVHRMBAf8EBTADAQH/" +
    "MB0GA1UdDgQWBBSskRBTM72+aEH/pwyp5frq5eWKoTAOBgNVHQ8BAf8EBAMCAQYw" +
    "CgYIKoZIzj0EAwMDaAAwZQIwQgFGnByvsiVbpTKwSga0kP0e8EeDS4+sQmTvb7vn" +
    "53O5+FRXgeLhpJ06ysC5PrOyAjEAp5U4xDgEgllF7En3VcE3iexZZtKeYnpqtijV" +
    "oyFraWVIyd/dganmrduC1bmTBGwD",
)!;

/** The extension of the key's certificate that holds the nonce. */
const NONCE_EXTENSION = "1.2.840.113635.100.8.2";

/**
 * Launch categories Apple reports (apple_validation_category_01) that are
 * fine: 2 TestFlight, 3 development signing, 4 App Store. Only this team
 * can sign the app (the App ID is checked too), so development is safe.
 */
const ALLOWED_CATEGORIES = new Set([2, 3, 4]);

export type AttestEnvironment = "development" | "production";

export type AttestationResult =
  | {
      ok: true;
      /** The key in X9.62 uncompressed form (65 bytes), for the assertions. */
      publicKey: Uint8Array;
      environment: AttestEnvironment;
      /** apple_validation_category_01, `null` on systems that do not send it. */
      category: number | null;
    }
  | { ok: false; reason: string };

export type AssertionResult = { ok: true; counter: number } | { ok: false; reason: string };

/**
 * Checks an attestation object as Apple's guide lists it. [keyId] is the
 * key id the app sent (SHA-256 of the public key), [challenge] the one-time
 * value the server gave out: the app attests over SHA-256 of its UTF-8 text.
 */
export async function verifyAttestation(input: {
  attestation: Uint8Array;
  keyId: Uint8Array;
  challenge: string;
  appId: string;
  now: Date;
  /** Tests pass their own root; the server uses Apple's. */
  root?: Uint8Array;
}): Promise<AttestationResult> {
  try {
    const object = decodeCbor(input.attestation);
    if (!(object instanceof Map) || object.get("fmt") !== "apple-appattest") {
      return { ok: false, reason: "format" };
    }
    const statement = object.get("attStmt");
    const authData = object.get("authData");
    if (!(statement instanceof Map) || !(authData instanceof Uint8Array)) {
      return { ok: false, reason: "format" };
    }
    const x5c = statement.get("x5c");
    if (!Array.isArray(x5c) || x5c.length < 2 || !x5c.every((cert) => cert instanceof Uint8Array)) {
      return { ok: false, reason: "format" };
    }

    // 1. The certificates: key certificate ← Apple's intermediate ← root.
    const leaf = parseCertificate(x5c[0] as Uint8Array);
    const intermediate = parseCertificate(x5c[1] as Uint8Array);
    const root = parseCertificate(input.root ?? APPLE_APP_ATTEST_ROOT);
    const nowMs = input.now.getTime();
    for (const cert of [leaf, intermediate, root]) {
      if (nowMs < cert.notBefore || nowMs > cert.notAfter) return { ok: false, reason: "expired" };
    }
    if (!sameBytes(leaf.issuer, intermediate.subject) || !sameBytes(intermediate.issuer, root.subject)) {
      return { ok: false, reason: "chain" };
    }
    if (!(await signedBy(leaf, intermediate)) || !(await signedBy(intermediate, root))) {
      return { ok: false, reason: "chain" };
    }

    // 2.–4. The nonce in the key certificate: SHA-256(authData ‖ SHA-256(challenge)).
    const clientDataHash = await sha256Bytes(new TextEncoder().encode(input.challenge));
    const nonce = await sha256Bytes(concat(authData, clientDataHash));
    const extension = leaf.extensions.get(NONCE_EXTENSION);
    if (extension === undefined || !sameBytes(nonceOf(extension), nonce)) {
      return { ok: false, reason: "nonce" };
    }

    // 5. The key id is the hash of the certified public key.
    if (leaf.curve !== "P-256" || leaf.publicKey.length !== 65 || leaf.publicKey[0] !== 0x04) {
      return { ok: false, reason: "key" };
    }
    if (!sameBytes(await sha256Bytes(leaf.publicKey), input.keyId)) {
      return { ok: false, reason: "key_id" };
    }

    // 6.–9. The authenticator data.
    const auth = parseAuthData(authData, true);
    if (!sameBytes(auth.rpIdHash, await sha256Bytes(new TextEncoder().encode(input.appId)))) {
      return { ok: false, reason: "app_id" };
    }
    if (auth.counter !== 0) return { ok: false, reason: "counter" };
    const environment = environmentOf(auth.aaguid!);
    if (environment === null) return { ok: false, reason: "aaguid" };
    if (!sameBytes(auth.credentialId!, input.keyId)) return { ok: false, reason: "key_id" };
    if (auth.category !== null && !ALLOWED_CATEGORIES.has(auth.category)) {
      return { ok: false, reason: "category" };
    }

    return { ok: true, publicKey: leaf.publicKey, environment, category: auth.category };
  } catch (error) {
    if (error instanceof AttestFormatError) return { ok: false, reason: "format" };
    throw error;
  }
}

/**
 * Checks an assertion: the app signed SHA-256(authenticatorData ‖
 * SHA-256(clientData)) with the attested key. The counter must be higher
 * than [lastCounter], the one of the key's previous assertion (0 at first).
 */
export async function verifyAssertion(input: {
  assertion: Uint8Array;
  clientData: Uint8Array;
  publicKey: Uint8Array;
  appId: string;
  lastCounter: number;
}): Promise<AssertionResult> {
  try {
    const object = decodeCbor(input.assertion);
    if (!(object instanceof Map)) return { ok: false, reason: "format" };
    const signature = object.get("signature");
    const authData = object.get("authenticatorData");
    if (!(signature instanceof Uint8Array) || !(authData instanceof Uint8Array)) {
      return { ok: false, reason: "format" };
    }
    const clientDataHash = await sha256Bytes(input.clientData);
    const nonce = await sha256Bytes(concat(authData, clientDataHash));
    const key = await crypto.subtle.importKey(
      "raw",
      input.publicKey,
      { name: "ECDSA", namedCurve: "P-256" },
      false,
      ["verify"],
    );
    // The signature is ECDSA with SHA-256 over the nonce (WebCrypto hashes it).
    const valid = await crypto.subtle.verify(
      { name: "ECDSA", hash: "SHA-256" },
      key,
      rawSignature(signature, 32),
      nonce,
    );
    if (!valid) return { ok: false, reason: "signature" };
    const auth = parseAuthData(authData, false);
    if (!sameBytes(auth.rpIdHash, await sha256Bytes(new TextEncoder().encode(input.appId)))) {
      return { ok: false, reason: "app_id" };
    }
    if (auth.counter <= input.lastCounter) return { ok: false, reason: "counter" };
    if (auth.category !== null && !ALLOWED_CATEGORIES.has(auth.category)) {
      return { ok: false, reason: "category" };
    }
    return { ok: true, counter: auth.counter };
  } catch (error) {
    if (error instanceof AttestFormatError) return { ok: false, reason: "format" };
    throw error;
  }
}

/** The data the app signs for an AI request: path, installation id and body. */
export function assertionClientData(path: string, installId: string, body: Uint8Array): Uint8Array {
  return concat(new TextEncoder().encode(`${path}\n${installId.toLowerCase()}\n`), body);
}

// ---------------------------------------------------------------------------
// Authenticator data (the WebAuthn layout Apple uses)

interface AuthData {
  rpIdHash: Uint8Array;
  flags: number;
  counter: number;
  aaguid: Uint8Array | null;
  credentialId: Uint8Array | null;
  category: number | null;
}

const FLAG_ATTESTED = 0x40;
const FLAG_EXTENSIONS = 0x80;

function parseAuthData(data: Uint8Array, attested: boolean): AuthData {
  if (data.length < 37) throw new AttestFormatError();
  const rpIdHash = data.slice(0, 32);
  const flags = data[32]!;
  const counter = readUint(data, 33, 4);
  let pos = 37;
  let aaguid: Uint8Array | null = null;
  let credentialId: Uint8Array | null = null;
  if (attested) {
    if ((flags & FLAG_ATTESTED) === 0 || data.length < 55) throw new AttestFormatError();
    aaguid = data.slice(37, 53);
    const idLength = readUint(data, 53, 2);
    pos = 55 + idLength;
    if (pos > data.length) throw new AttestFormatError();
    credentialId = data.slice(55, pos);
    pos = readCbor(data, pos, 0).end; // the public key as COSE key
  }
  let category: number | null = null;
  if ((flags & FLAG_EXTENSIONS) !== 0) {
    const extensions = readCbor(data, pos, 0).value;
    const value = findKey(extensions, "apple_validation_category_01");
    if (value !== undefined) {
      if (typeof value !== "number") throw new AttestFormatError();
      category = value;
    }
  }
  return { rpIdHash, flags, counter, aaguid, credentialId, category };
}

/** A value under [key] in a CBOR map, also one level deeper. */
function findKey(value: Cbor, key: string): Cbor | undefined {
  if (!(value instanceof Map)) return undefined;
  if (value.has(key)) return value.get(key);
  for (const inner of value.values()) {
    if (inner instanceof Map && inner.has(key)) return inner.get(key);
  }
  return undefined;
}

function environmentOf(aaguid: Uint8Array): AttestEnvironment | null {
  const development = new TextEncoder().encode("appattestdevelop");
  const production = concat(new TextEncoder().encode("appattest"), new Uint8Array(7));
  if (sameBytes(aaguid, development)) return "development";
  if (sameBytes(aaguid, production)) return "production";
  return null;
}

/** The nonce extension: a SEQUENCE with one OCTET STRING, usually in [1]. */
function nonceOf(extension: Uint8Array): Uint8Array {
  const sequence = readTlv(extension, 0, extension.length);
  if (sequence.tag !== 0x30) throw new AttestFormatError();
  for (const child of childrenOf(extension, sequence)) {
    if (child.tag === 0x04) return extension.slice(child.start, child.end);
    if (child.tag === 0xa1) {
      const inner = readTlv(extension, child.start, child.end);
      if (inner.tag === 0x04) return extension.slice(inner.start, inner.end);
    }
  }
  throw new AttestFormatError();
}

// ---------------------------------------------------------------------------
// X.509 certificates (only what App Attest needs: EC keys, ECDSA)

export interface Certificate {
  /** The signed part, as DER. */
  tbs: Uint8Array;
  hash: "SHA-256" | "SHA-384";
  /** The signature as DER (SEQUENCE of r and s). */
  signature: Uint8Array;
  issuer: Uint8Array;
  subject: Uint8Array;
  notBefore: number;
  notAfter: number;
  /** SubjectPublicKeyInfo as DER, for importing the key. */
  spki: Uint8Array;
  curve: "P-256" | "P-384";
  /** The key's point (X9.62). */
  publicKey: Uint8Array;
  /** Extension values (the content of extnValue) by OID. */
  extensions: Map<string, Uint8Array>;
}

const SIGNATURE_HASHES: Record<string, Certificate["hash"]> = {
  "1.2.840.10045.4.3.2": "SHA-256",
  "1.2.840.10045.4.3.3": "SHA-384",
};

const CURVES: Record<string, Certificate["curve"]> = {
  "1.2.840.10045.3.1.7": "P-256",
  "1.3.132.0.34": "P-384",
};

const EC_PUBLIC_KEY = "1.2.840.10045.2.1";

export function parseCertificate(der: Uint8Array): Certificate {
  const cert = readTlv(der, 0, der.length);
  if (cert.tag !== 0x30 || cert.end !== der.length) throw new AttestFormatError();
  const [tbs, algorithm, signatureValue] = expect(childrenOf(der, cert), 3);
  if (tbs!.tag !== 0x30 || algorithm!.tag !== 0x30 || signatureValue!.tag !== 0x03) {
    throw new AttestFormatError();
  }
  const hash = SIGNATURE_HASHES[oidOf(der, childrenOf(der, algorithm!)[0])];
  if (hash === undefined) throw new AttestFormatError();
  if (der[signatureValue!.start] !== 0) throw new AttestFormatError(); // unused bits

  const fields = childrenOf(der, tbs!);
  let i = fields[0]?.tag === 0xa0 ? 1 : 0; // version
  i += 2; // serial number, signature algorithm
  const issuer = fields[i++];
  const validity = fields[i++];
  const subject = fields[i++];
  const spki = fields[i++];
  if (!issuer || !validity || !subject || !spki || spki.tag !== 0x30) throw new AttestFormatError();
  const [notBefore, notAfter] = expect(childrenOf(der, validity), 2);

  const [keyAlgorithm, keyBits] = expect(childrenOf(der, spki), 2);
  const [keyType, curveOid] = expect(childrenOf(der, keyAlgorithm!), 2);
  if (oidOf(der, keyType) !== EC_PUBLIC_KEY || keyBits!.tag !== 0x03) throw new AttestFormatError();
  const curve = CURVES[oidOf(der, curveOid)];
  if (curve === undefined || der[keyBits!.start] !== 0) throw new AttestFormatError();

  const extensions = new Map<string, Uint8Array>();
  for (const field of fields.slice(i)) {
    if (field.tag !== 0xa3) continue;
    const list = readTlv(der, field.start, field.end);
    for (const extension of childrenOf(der, list)) {
      const parts = childrenOf(der, extension);
      const value = parts[parts.length - 1];
      if (parts.length < 2 || value!.tag !== 0x04) throw new AttestFormatError();
      extensions.set(oidOf(der, parts[0]), der.slice(value!.start, value!.end));
    }
  }

  return {
    tbs: der.slice(tbs!.header, tbs!.end),
    hash,
    signature: der.slice(signatureValue!.start + 1, signatureValue!.end),
    issuer: der.slice(issuer.header, issuer.end),
    subject: der.slice(subject.header, subject.end),
    notBefore: timeOf(der, notBefore!),
    notAfter: timeOf(der, notAfter!),
    spki: der.slice(spki.header, spki.end),
    curve,
    publicKey: der.slice(keyBits!.start + 1, keyBits!.end),
    extensions,
  };
}

/** Whether [issuer]'s key signed [cert]. */
export async function signedBy(cert: Certificate, issuer: Certificate): Promise<boolean> {
  const key = await crypto.subtle.importKey(
    "spki",
    issuer.spki,
    { name: "ECDSA", namedCurve: issuer.curve },
    false,
    ["verify"],
  );
  const size = issuer.curve === "P-256" ? 32 : 48;
  return crypto.subtle.verify(
    { name: "ECDSA", hash: cert.hash },
    key,
    rawSignature(cert.signature, size),
    cert.tbs,
  );
}

/** A DER ECDSA signature (SEQUENCE of two INTEGERs) as r ‖ s for WebCrypto. */
function rawSignature(der: Uint8Array, size: number): Uint8Array {
  const sequence = readTlv(der, 0, der.length);
  if (sequence.tag !== 0x30 || sequence.end !== der.length) throw new AttestFormatError();
  const out = new Uint8Array(size * 2);
  expect(childrenOf(der, sequence), 2).forEach((integer, index) => {
    if (integer!.tag !== 0x02) throw new AttestFormatError();
    let start = integer!.start;
    while (start < integer!.end - 1 && der[start] === 0) start++;
    const length = integer!.end - start;
    if (length > size) throw new AttestFormatError();
    out.set(der.subarray(start, integer!.end), index * size + size - length);
  });
  return out;
}

// ---------------------------------------------------------------------------
// DER

interface Tlv {
  tag: number;
  /** Where the element starts (its tag). */
  header: number;
  /** Where its content starts and ends. */
  start: number;
  end: number;
}

function readTlv(bytes: Uint8Array, pos: number, limit: number): Tlv {
  if (pos + 2 > limit) throw new AttestFormatError();
  const tag = bytes[pos]!;
  if ((tag & 0x1f) === 0x1f) throw new AttestFormatError(); // long tags are not used
  let length = bytes[pos + 1]!;
  let start = pos + 2;
  if (length >= 0x80) {
    const count = length & 0x7f;
    if (count === 0 || count > 3 || start + count > limit) throw new AttestFormatError();
    length = readUint(bytes, start, count);
    start += count;
  }
  const end = start + length;
  if (end > limit) throw new AttestFormatError();
  return { tag, header: pos, start, end };
}

function childrenOf(bytes: Uint8Array, parent: Tlv): Tlv[] {
  const children: Tlv[] = [];
  for (let pos = parent.start; pos < parent.end; ) {
    const child = readTlv(bytes, pos, parent.end);
    children.push(child);
    pos = child.end;
  }
  return children;
}

function expect<T>(items: T[], count: number): T[] {
  if (items.length < count) throw new AttestFormatError();
  return items;
}

function oidOf(bytes: Uint8Array, tlv: Tlv | undefined): string {
  if (tlv === undefined || tlv.tag !== 0x06 || tlv.end === tlv.start) throw new AttestFormatError();
  const first = bytes[tlv.start]!;
  const arcs = [Math.min(2, Math.floor(first / 40)), first - Math.min(2, Math.floor(first / 40)) * 40];
  let value = 0;
  for (let pos = tlv.start + 1; pos < tlv.end; pos++) {
    value = value * 128 + (bytes[pos]! & 0x7f);
    if ((bytes[pos]! & 0x80) === 0) {
      arcs.push(value);
      value = 0;
    }
  }
  return arcs.join(".");
}

/** UTCTime (yymmddhhmmssZ) or GeneralizedTime (yyyymmddhhmmssZ) in ms. */
function timeOf(bytes: Uint8Array, tlv: Tlv): number {
  const text = new TextDecoder().decode(bytes.subarray(tlv.start, tlv.end));
  const match =
    tlv.tag === 0x17
      ? /^(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(text)
      : tlv.tag === 0x18
        ? /^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(text)
        : null;
  if (match === null) throw new AttestFormatError();
  const numbers = match.slice(1).map(Number);
  let year = numbers[0]!;
  if (tlv.tag === 0x17) year += year >= 50 ? 1900 : 2000;
  return Date.UTC(year, numbers[1]! - 1, numbers[2]!, numbers[3]!, numbers[4]!, numbers[5]!);
}

// ---------------------------------------------------------------------------
// CBOR (definite lengths only, as App Attest sends it)

export type Cbor = number | string | boolean | null | undefined | Uint8Array | Cbor[] | Map<Cbor, Cbor>;

/** Decodes one CBOR value that must fill [bytes] completely. */
export function decodeCbor(bytes: Uint8Array): Cbor {
  const { value, end } = readCbor(bytes, 0, 0);
  if (end !== bytes.length) throw new AttestFormatError();
  return value;
}

function readCbor(bytes: Uint8Array, pos: number, depth: number): { value: Cbor; end: number } {
  if (depth > 8 || pos >= bytes.length) throw new AttestFormatError();
  const initial = bytes[pos]!;
  const major = initial >> 5;
  const info = initial & 0x1f;
  let p = pos + 1;
  let argument: number;
  if (info < 24) {
    argument = info;
  } else if (info <= 27) {
    const size = 1 << (info - 24);
    if (p + size > bytes.length) throw new AttestFormatError();
    argument = readUint(bytes, p, size);
    p += size;
  } else {
    throw new AttestFormatError();
  }
  switch (major) {
    case 0:
      return { value: argument, end: p };
    case 1:
      return { value: -1 - argument, end: p };
    case 2:
    case 3: {
      if (p + argument > bytes.length) throw new AttestFormatError();
      const data = bytes.slice(p, p + argument);
      const value = major === 2 ? data : new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }).decode(data);
      return { value, end: p + argument };
    }
    case 4: {
      if (argument > bytes.length - p) throw new AttestFormatError();
      const items: Cbor[] = [];
      for (let n = 0; n < argument; n++) {
        const item = readCbor(bytes, p, depth + 1);
        items.push(item.value);
        p = item.end;
      }
      return { value: items, end: p };
    }
    case 5: {
      if (argument > bytes.length - p) throw new AttestFormatError();
      const map = new Map<Cbor, Cbor>();
      for (let n = 0; n < argument; n++) {
        const key = readCbor(bytes, p, depth + 1);
        const value = readCbor(bytes, key.end, depth + 1);
        map.set(key.value, value.value);
        p = value.end;
      }
      return { value: map, end: p };
    }
    case 6:
      return readCbor(bytes, p, depth + 1); // a tag: its value counts
    default:
      if (info === 20) return { value: false, end: p };
      if (info === 21) return { value: true, end: p };
      if (info === 22) return { value: null, end: p };
      throw new AttestFormatError();
  }
}

// ---------------------------------------------------------------------------
// Bytes

/** The input is not what App Attest sends (broken CBOR or DER, …). */
class AttestFormatError extends Error {}

/** A big-endian unsigned number of up to 8 bytes (beyond 2^53 is an error). */
function readUint(bytes: Uint8Array, pos: number, size: number): number {
  let value = 0;
  for (let n = 0; n < size; n++) value = value * 256 + bytes[pos + n]!;
  if (!Number.isSafeInteger(value)) throw new AttestFormatError();
  return value;
}

export async function sha256Bytes(data: Uint8Array): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", data));
}

export function concat(...parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
  let offset = 0;
  for (const part of parts) {
    out.set(part, offset);
    offset += part.length;
  }
  return out;
}

export function sameBytes(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  let difference = 0;
  for (let n = 0; n < a.length; n++) difference |= a[n]! ^ b[n]!;
  return difference === 0;
}

/** Standard or URL-safe base64 (padding optional), or `null` when it is not. */
export function base64Bytes(text: string): Uint8Array | null {
  if (!/^[A-Za-z0-9+/_-]*={0,2}$/.test(text)) return null;
  const normal = text.replace(/-/g, "+").replace(/_/g, "/").replace(/=+$/, "");
  if (normal.length % 4 === 1) return null;
  try {
    const binary = atob(normal.padEnd(Math.ceil(normal.length / 4) * 4, "="));
    return Uint8Array.from(binary, (char) => char.charCodeAt(0));
  } catch {
    return null;
  }
}

/** URL-safe base64 without padding (for challenges). */
export function base64Url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
