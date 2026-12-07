// The KI-Foto server: POST /v1/meal-recognition with a JPEG, answer with
// what Claude sees on it. The contract with the app is in docs/KI-FOTO.md.
//
// Order of the checks: cheap ones first (address, app key, headers, photo),
// then the daily limits and the budget, and only then the paid request to
// Claude.
//
// Privacy: the photo is only held in memory for this request. Neither the
// photo nor Claude's answer is stored or logged – the log line has the
// status, the time and token counts only.

import Anthropic from "@anthropic-ai/sdk";

import {
  ANTHROPIC_TIMEOUT_MS,
  recognizeMeal,
  type ClaudeOutcome,
  type Effort,
  type Language,
  type Thinking,
} from "./claude";
import { costUsd, TIMEOUT_COST_USD } from "./cost";
import type { ReserveResult, UsageLimiter } from "./limits";

export { UsageLimiter } from "./limits";

export const ENDPOINT = "/v1/meal-recognition";

/** The app sends at most 1024 px at JPEG quality 80 – far below this. */
export const MAX_PHOTO_BYTES = 1024 * 1024;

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
  | "method_not_allowed";

export interface WorkerOptions {
  /** Replaces `fetch` for the requests to Anthropic (tests). */
  anthropicFetch?: typeof fetch;
  /** Replaces the clock (tests). */
  now?: () => Date;
  /** Replaces the 25 s limit for Claude (tests). */
  anthropicTimeoutMs?: number;
}

/** The Worker; tests create one with a fake Anthropic and a fixed clock. */
export function createWorker(options: WorkerOptions = {}): ExportedHandler<Env> {
  return {
    async fetch(request, env) {
      const started = Date.now();
      const result = await handle(request, env, options);
      log(result, Date.now() - started);
      return result.response;
    },
  };
}

export default createWorker();

/** A response plus what goes into the log line. */
interface Handled {
  response: Response;
  code?: ErrorCode;
  usage?: Anthropic.Beta.BetaUsage;
  costUsd?: number;
}

async function handle(request: Request, env: Env, options: WorkerOptions): Promise<Handled> {
  const url = new URL(request.url);
  if (url.pathname === "/" && (request.method === "GET" || request.method === "HEAD")) {
    // For a quick check in the browser after deploying.
    return { response: new Response("KI-Foto-Server läuft.\n", { headers: textHeaders }) };
  }
  if (url.pathname !== ENDPOINT) return fail(404, "not_found", "Unknown address.");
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
  if (!(request.headers.get("Content-Type") ?? "").toLowerCase().startsWith("image/jpeg")) {
    return fail(400, "bad_request", "Content-Type must be image/jpeg.");
  }
  const photo = await readPhoto(request);
  if (photo === "too_large") return fail(413, "too_large", "The photo is larger than 1 MB.");
  if (!isJpeg(photo)) return fail(400, "bad_request", "The body is not a JPEG.");

  if (!env.ANTHROPIC_API_KEY) {
    return fail(500, "server_error", "ANTHROPIC_API_KEY is not set (wrangler secret put).");
  }
  const settings = readSettings(env);
  if (settings === null) return fail(500, "server_error", "A setting in wrangler.jsonc is invalid.");

  const now = options.now?.() ?? new Date();
  const day = berlinDay(now);
  const keys = {
    day,
    month: day.slice(0, 7),
    installKey: await sha256(`install:${installId.toLowerCase()}`),
    ipKey: await ipKey(request.headers.get("CF-Connecting-IP"), day),
  };
  const limiter = (env.LIMITS as DurableObjectNamespace<UsageLimiter>).getByName("global");
  const reserved: ReserveResult = await limiter.reserve({
    ...keys,
    installLimit: settings.installLimit,
    ipLimit: settings.ipLimit,
    budgetUsd: settings.budgetUsd,
  });
  if (!reserved.ok) {
    switch (reserved.code) {
      case "budget_exhausted":
        return fail(402, "budget_exhausted", "The monthly budget is used up.");
      case "daily_limit":
        return fail(429, "daily_limit", "Daily limit reached.", { limit: settings.installLimit });
      case "ip_limit":
        return fail(429, "ip_limit", "Daily limit for this network reached.");
    }
  }

  const client = new Anthropic({
    apiKey: env.ANTHROPIC_API_KEY,
    ...(options.anthropicFetch ? { fetch: options.anthropicFetch } : {}),
  });
  const timeoutMs = options.anthropicTimeoutMs ?? ANTHROPIC_TIMEOUT_MS;
  let outcome: ClaudeOutcome;
  try {
    outcome = await recognizeMeal(client, photo, {
      language: languageOf(request.headers.get("Accept-Language")),
      effort: settings.effort,
      thinking: settings.thinking,
      signal: AbortSignal.timeout(timeoutMs),
      timeoutMs,
    });
  } catch (error) {
    // No answer from Claude: the photo does not count for the user. Only a
    // request cut off by the time limit may still have cost something.
    const failure = anthropicFailure(error);
    const cost = failure.code === "upstream_timeout" ? TIMEOUT_COST_USD : 0;
    await limiter.settle({ ...keys, counted: false, costUsd: cost });
    return { ...fail(failure.status, failure.code, failure.message), costUsd: cost };
  }

  // Claude answered, so the photo cost money and counts – also when the
  // answer is "no food".
  const cost = costUsd(outcome.usage);
  await limiter.settle({ ...keys, counted: true, costUsd: cost });
  const billed = { usage: outcome.usage, costUsd: cost };
  switch (outcome.type) {
    case "items":
      return {
        response: Response.json(
          { items: outcome.items, remaining_today: reserved.remainingToday },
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
  budgetUsd: number;
}

/** `null` when a value is not allowed (then nothing is sent to Claude). */
export function readSettings(env: Env): Settings | null {
  const effort = String(env.EFFORT);
  const thinking = String(env.THINKING);
  const installLimit = Number(env.DAILY_LIMIT_PER_INSTALL);
  const ipLimit = Number(env.DAILY_LIMIT_PER_IP);
  const budgetUsd = Number(env.MONTHLY_BUDGET_USD);
  if (effort !== "low" && effort !== "medium" && effort !== "high") return null;
  if (thinking !== "adaptive" && thinking !== "between_tools") return null;
  if (!Number.isInteger(installLimit) || installLimit < 1) return null;
  if (!Number.isInteger(ipLimit) || ipLimit < 0) return null;
  if (!Number.isFinite(budgetUsd) || budgetUsd < 0) return null;
  return { effort, thinking, installLimit, ipLimit, budgetUsd };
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
 * The body, read piece by piece so a huge upload is stopped at 1 MB instead
 * of filling the memory.
 */
async function readPhoto(request: Request): Promise<Uint8Array | "too_large"> {
  const declared = Number(request.headers.get("Content-Length"));
  if (declared > MAX_PHOTO_BYTES) return "too_large";
  if (!request.body) return new Uint8Array();
  const parts: Uint8Array[] = [];
  let size = 0;
  const reader = request.body.getReader();
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > MAX_PHOTO_BYTES) {
      await reader.cancel();
      return "too_large";
    }
    parts.push(value);
  }
  const photo = new Uint8Array(size);
  let offset = 0;
  for (const part of parts) {
    photo.set(part, offset);
    offset += part.byteLength;
  }
  return photo;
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
 * The IP address as a hash that changes every day. IPv6 counts per /64
 * network (one connection usually has a whole /64, so a phone could
 * otherwise get a new address for every photo).
 */
async function ipKey(ip: string | null, day: string): Promise<string | null> {
  if (!ip) return null;
  const network = ip.includes(":") ? ipv6Prefix64(ip) : ip;
  return sha256(`ip:${day}:${network}`);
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

/** One line per request: status, code, time and tokens – nothing personal. */
function log(result: Handled, ms: number): void {
  const usage = result.usage;
  console.log(
    JSON.stringify({
      status: result.response.status,
      code: result.code,
      ms,
      input_tokens: usage?.input_tokens,
      output_tokens: usage?.output_tokens,
      cache_read_tokens: usage?.cache_read_input_tokens ?? undefined,
      fallback: usage?.iterations?.some((entry) => entry.type === "fallback_message") || undefined,
      cost_usd: result.costUsd === undefined ? undefined : Number(result.costUsd.toFixed(5)),
    }),
  );
}
