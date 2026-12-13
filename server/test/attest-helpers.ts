// A fake App Attest for the tests: its own root and intermediate CA, a key
// like the one in the iPhone's Secure Enclave, and attestation and
// assertion objects built exactly as Apple's guide describes them. Keys are
// made fresh for every test run; nothing here is a real key.

import { concat, sha256Bytes } from "../src/attest";

export const TEST_APP_ID = "ABCDE12345.com.example.foodTracker";

// ---------------------------------------------------------------------------
// DER

function der(tag: number, ...content: Uint8Array[]): Uint8Array {
  const body = concat(...content);
  const length = body.length;
  const header =
    length < 0x80
      ? [tag, length]
      : length < 0x100
        ? [tag, 0x81, length]
        : [tag, 0x82, length >> 8, length & 0xff];
  return concat(new Uint8Array(header), body);
}

const sequence = (...items: Uint8Array[]) => der(0x30, ...items);
const octets = (bytes: Uint8Array) => der(0x04, bytes);
const bits = (bytes: Uint8Array) => der(0x03, new Uint8Array([0]), bytes);

function integer(bytes: Uint8Array): Uint8Array {
  let start = 0;
  while (start < bytes.length - 1 && bytes[start] === 0) start++;
  const trimmed = bytes.slice(start);
  return der(0x02, trimmed[0]! >= 0x80 ? concat(new Uint8Array([0]), trimmed) : trimmed);
}

function oid(text: string): Uint8Array {
  const arcs = text.split(".").map(Number);
  const out = [arcs[0]! * 40 + arcs[1]!];
  for (const arc of arcs.slice(2)) {
    const chunk = [arc & 0x7f];
    for (let rest = Math.floor(arc / 128); rest > 0; rest = Math.floor(rest / 128)) {
      chunk.unshift((rest & 0x7f) | 0x80);
    }
    out.push(...chunk);
  }
  return der(0x06, new Uint8Array(out));
}

function utcTime(date: Date): Uint8Array {
  const text = date.toISOString().replace(/[-:T]/g, "").slice(2, 14) + "Z";
  return der(0x17, new TextEncoder().encode(text));
}

function name(commonName: string): Uint8Array {
  return sequence(der(0x31, sequence(oid("2.5.4.3"), der(0x0c, new TextEncoder().encode(commonName)))));
}

/** WebCrypto's r ‖ s as the DER the certificates and Apple use. */
function derSignature(raw: Uint8Array): Uint8Array {
  const half = raw.length / 2;
  return sequence(integer(raw.slice(0, half)), integer(raw.slice(half)));
}

// ---------------------------------------------------------------------------
// Certificates

export type Curve = "P-256" | "P-384";

export interface TestCa {
  der: Uint8Array;
  keys: CryptoKeyPair;
  curve: Curve;
  name: string;
}

export async function newKeys(curve: Curve): Promise<CryptoKeyPair> {
  return (await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: curve }, true, [
    "sign",
    "verify",
  ])) as CryptoKeyPair;
}

export async function certificate(options: {
  subject: string;
  publicKey: CryptoKey;
  issuer: { name: string; keys: CryptoKeyPair; curve: Curve };
  notBefore: Date;
  notAfter: Date;
  extensions?: { oid: string; value: Uint8Array }[];
}): Promise<Uint8Array> {
  const hash = options.issuer.curve === "P-256" ? "SHA-256" : "SHA-384";
  const algorithm = sequence(oid(hash === "SHA-256" ? "1.2.840.10045.4.3.2" : "1.2.840.10045.4.3.3"));
  const spki = new Uint8Array((await crypto.subtle.exportKey("spki", options.publicKey)) as ArrayBuffer);
  const extensions = options.extensions?.length
    ? [der(0xa3, sequence(...options.extensions.map((e) => sequence(oid(e.oid), octets(e.value)))))]
    : [];
  const tbs = sequence(
    der(0xa0, integer(new Uint8Array([2]))),
    integer(crypto.getRandomValues(new Uint8Array(8))),
    algorithm,
    name(options.issuer.name),
    sequence(utcTime(options.notBefore), utcTime(options.notAfter)),
    name(options.subject),
    spki,
    ...extensions,
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign({ name: "ECDSA", hash }, options.issuer.keys.privateKey, tbs),
  );
  return sequence(tbs, algorithm, bits(derSignature(signature)));
}

const YEAR_MS = 365 * 24 * 60 * 60 * 1000;

/** A root and an intermediate CA like Apple's (P-384), valid around [now]. */
export async function testCas(now: Date): Promise<{ root: TestCa; intermediate: TestCa }> {
  const from = new Date(now.getTime() - YEAR_MS);
  const to = new Date(now.getTime() + YEAR_MS);
  const rootKeys = await newKeys("P-384");
  const root: TestCa = { keys: rootKeys, curve: "P-384", name: "Test Attestation Root", der: new Uint8Array() };
  root.der = await certificate({ subject: root.name, publicKey: rootKeys.publicKey, issuer: root, notBefore: from, notAfter: to });
  const intermediateKeys = await newKeys("P-384");
  const intermediate: TestCa = { keys: intermediateKeys, curve: "P-384", name: "Test Attestation CA 1", der: new Uint8Array() };
  intermediate.der = await certificate({
    subject: intermediate.name,
    publicKey: intermediateKeys.publicKey,
    issuer: root,
    notBefore: from,
    notAfter: to,
  });
  return { root, intermediate };
}

// ---------------------------------------------------------------------------
// CBOR

function cborHead(major: number, value: number): Uint8Array {
  if (value < 24) return new Uint8Array([(major << 5) | value]);
  if (value < 0x100) return new Uint8Array([(major << 5) | 24, value]);
  if (value < 0x10000) return new Uint8Array([(major << 5) | 25, value >> 8, value & 0xff]);
  return new Uint8Array([(major << 5) | 26, value >>> 24, (value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff]);
}

type CborIn = number | string | Uint8Array | CborIn[] | Map<CborIn, CborIn>;

export function cbor(value: CborIn): Uint8Array {
  if (typeof value === "number") return value >= 0 ? cborHead(0, value) : cborHead(1, -1 - value);
  if (typeof value === "string") {
    const text = new TextEncoder().encode(value);
    return concat(cborHead(3, text.length), text);
  }
  if (value instanceof Uint8Array) return concat(cborHead(2, value.length), value);
  if (Array.isArray(value)) return concat(cborHead(4, value.length), ...value.map(cbor));
  return concat(cborHead(5, value.size), ...[...value].flatMap(([k, v]) => [cbor(k), cbor(v)]));
}

// ---------------------------------------------------------------------------
// The device

/** A key like the one App Attest makes in the Secure Enclave. */
export interface TestDevice {
  keys: CryptoKeyPair;
  /** X9.62 uncompressed (65 bytes). */
  publicKey: Uint8Array;
  /** SHA-256 of the public key, as base64 – what DCAppAttestService returns. */
  keyId: string;
  keyIdBytes: Uint8Array;
  counter: number;
}

export async function testDevice(): Promise<TestDevice> {
  const keys = await newKeys("P-256");
  const publicKey = new Uint8Array((await crypto.subtle.exportKey("raw", keys.publicKey)) as ArrayBuffer);
  const keyIdBytes = await sha256Bytes(publicKey);
  return { keys, publicKey, keyId: btoa(String.fromCharCode(...keyIdBytes)), keyIdBytes, counter: 0 };
}

const DEVELOP = new TextEncoder().encode("appattestdevelop");
const PRODUCTION = concat(new TextEncoder().encode("appattest"), new Uint8Array(7));

export interface AttestationOptions {
  challenge: string;
  appId?: string;
  environment?: "development" | "production";
  counter?: number;
  /** apple_validation_category_01; leave out for no extensions. */
  category?: number;
  /** Puts this nonce into the certificate instead of the right one. */
  nonce?: Uint8Array;
  /** Uses this key id in the authenticator data instead of the device's. */
  credentialId?: Uint8Array;
  notAfter?: Date;
}

/** Apple's attestation object for [device]'s key over [options.challenge]. */
export async function attestationFor(
  device: TestDevice,
  cas: { intermediate: TestCa },
  now: Date,
  options: AttestationOptions,
): Promise<Uint8Array> {
  const x = device.publicKey.slice(1, 33);
  const y = device.publicKey.slice(33, 65);
  const coseKey = cbor(new Map<CborIn, CborIn>([[1, 2], [3, -7], [-1, 1], [-2, x], [-3, y]]));
  const credentialId = options.credentialId ?? device.keyIdBytes;
  const withExtensions = options.category !== undefined;
  const authData = concat(
    await sha256Bytes(new TextEncoder().encode(options.appId ?? TEST_APP_ID)),
    new Uint8Array([0x40 | (withExtensions ? 0x80 : 0)]),
    new Uint8Array([0, 0, 0, options.counter ?? 0]),
    options.environment === "production" ? PRODUCTION : DEVELOP,
    new Uint8Array([credentialId.length >> 8, credentialId.length & 0xff]),
    credentialId,
    coseKey,
    withExtensions
      ? cbor(new Map<CborIn, CborIn>([["apple_validation_category_01", options.category!], ["apple_bundle_version_01", "1"]]))
      : new Uint8Array(),
  );
  const clientDataHash = await sha256Bytes(new TextEncoder().encode(options.challenge));
  const nonce = options.nonce ?? (await sha256Bytes(concat(authData, clientDataHash)));
  const leaf = await certificate({
    subject: "test key",
    publicKey: device.keys.publicKey,
    issuer: cas.intermediate,
    notBefore: new Date(now.getTime() - 24 * 60 * 60 * 1000),
    notAfter: options.notAfter ?? new Date(now.getTime() + 3 * 24 * 60 * 60 * 1000),
    extensions: [{ oid: "1.2.840.113635.100.8.2", value: sequence(der(0xa1, octets(nonce))) }],
  });
  return cbor(
    new Map<CborIn, CborIn>([
      ["fmt", "apple-appattest"],
      ["attStmt", new Map<CborIn, CborIn>([["x5c", [leaf, cas.intermediate.der]], ["receipt", new Uint8Array([1, 2, 3])]])],
      ["authData", authData],
    ]),
  );
}

/**
 * An assertion of [device] over [clientData], with the next counter
 * (or [options.counter]).
 */
export async function assertionFor(
  device: TestDevice,
  clientData: Uint8Array,
  options: { appId?: string; counter?: number; category?: number } = {},
): Promise<Uint8Array> {
  const counter = options.counter ?? ++device.counter;
  const authData = concat(
    await sha256Bytes(new TextEncoder().encode(options.appId ?? TEST_APP_ID)),
    new Uint8Array([options.category === undefined ? 0 : 0x80]),
    new Uint8Array([counter >>> 24, (counter >> 16) & 0xff, (counter >> 8) & 0xff, counter & 0xff]),
    options.category === undefined
      ? new Uint8Array()
      : cbor(new Map<CborIn, CborIn>([["apple_validation_category_01", options.category]])),
  );
  const nonce = await sha256Bytes(concat(authData, await sha256Bytes(clientData)));
  const signature = new Uint8Array(
    await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, device.keys.privateKey, nonce),
  );
  return cbor(new Map<CborIn, CborIn>([["signature", derSignature(signature)], ["authenticatorData", authData]]));
}

export function toBase64(bytes: Uint8Array): string {
  let text = "";
  for (const byte of bytes) text += String.fromCharCode(byte);
  return btoa(text);
}

// ---------------------------------------------------------------------------
// StoreKit 2: Apple-signed transactions (JWS with the chain in x5c)

/** The intermediate CA's marker (Apple Worldwide Developer Relations). */
export const STOREKIT_INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";
/** The signing certificate's marker (App Store receipt signing). */
export const STOREKIT_LEAF_OID = "1.2.840.113635.100.6.11.1";

export interface StoreKitChain {
  root: TestCa;
  intermediate: TestCa;
  leaf: TestCa;
}

/**
 * A chain like Apple's for StoreKit: root and intermediate P-384, the
 * signing certificate P-256. Valid from [validFrom] to [validTo] (a year
 * around [now] by default).
 */
export async function storeKitChain(
  now: Date,
  options: { leafOid?: boolean; intermediateOid?: boolean; validFrom?: Date; validTo?: Date } = {},
): Promise<StoreKitChain> {
  const from = options.validFrom ?? new Date(now.getTime() - YEAR_MS);
  const to = options.validTo ?? new Date(now.getTime() + YEAR_MS);
  const nullValue = new Uint8Array([0x05, 0x00]);
  const root: TestCa = { keys: await newKeys("P-384"), curve: "P-384", name: "Test Root CA - G3", der: new Uint8Array() };
  root.der = await certificate({ subject: root.name, publicKey: root.keys.publicKey, issuer: root, notBefore: from, notAfter: to });
  const intermediate: TestCa = { keys: await newKeys("P-384"), curve: "P-384", name: "Test WWDR CA - G6", der: new Uint8Array() };
  intermediate.der = await certificate({
    subject: intermediate.name,
    publicKey: intermediate.keys.publicKey,
    issuer: root,
    notBefore: from,
    notAfter: to,
    extensions: options.intermediateOid === false ? [] : [{ oid: STOREKIT_INTERMEDIATE_OID, value: nullValue }],
  });
  const leaf: TestCa = { keys: await newKeys("P-256"), curve: "P-256", name: "Test Receipt Signing", der: new Uint8Array() };
  leaf.der = await certificate({
    subject: leaf.name,
    publicKey: leaf.keys.publicKey,
    issuer: intermediate,
    notBefore: from,
    notAfter: to,
    extensions: options.leafOid === false ? [] : [{ oid: STOREKIT_LEAF_OID, value: nullValue }],
  });
  return { root, intermediate, leaf };
}

function base64UrlText(text: string): string {
  return toBase64(new TextEncoder().encode(text)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/**
 * [payload] signed like App Store's JWSTransaction: header ES256 with the
 * chain in x5c (leaf, intermediate, root), signature r ‖ s over
 * "header.payload". [header] replaces fields of the header.
 */
export async function signedTransaction(
  payload: Record<string, unknown>,
  chain: StoreKitChain,
  header: Record<string, unknown> = {},
): Promise<string> {
  const head = base64UrlText(
    JSON.stringify({ alg: "ES256", x5c: [chain.leaf.der, chain.intermediate.der, chain.root.der].map(toBase64), ...header }),
  );
  const body = base64UrlText(JSON.stringify(payload));
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      chain.leaf.keys.privateKey,
      new TextEncoder().encode(`${head}.${body}`),
    ),
  );
  const signatureText = toBase64(signature).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${head}.${body}.${signatureText}`;
}
