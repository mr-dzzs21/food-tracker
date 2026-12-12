// Daily limits and the monthly budget, counted in one Durable Object.
//
// There is exactly one instance ("global"). A Durable Object handles one
// request at a time, and its methods below never wait (SQLite calls are
// synchronous), so "check, then count" cannot be interleaved by a second
// request: five photos sent at the same moment still only get five slots.
//
// Stored (in the object's own SQLite database):
// - daily_counts: per day, a count per hashed installation id and per
//   hashed IP address – photos and estimates under different hashes, so
//   their limits are independent. Rows of earlier days are deleted.
// - monthly_spend: US dollars spent per month (photos and estimates).
// - estimate_cache: Claude's foods for a search term (language + search
//   term in lower case), kept 30 days so the same search costs only once.
//   Nothing in it points to a user: no id, no IP address, no time of day
//   beyond when the row was written.
// - attest_challenges: one-time values for App Attest, 5 minutes, with the
//   hashed installation id they were given to.
// - attest_keys: per App Attest key (its id is a hash of the key) the
//   public key, the counter of its last signature and the hashed
//   installation id. Deleted 180 days after the key was last used.
// Never stored: photos, answers to photos, raw ids or IP addresses.

import { DurableObject } from "cloudflare:workers";

/** How long an estimate for a search term is reused. */
export const ESTIMATE_CACHE_DAYS = 30;

const ESTIMATE_CACHE_MS = ESTIMATE_CACHE_DAYS * 24 * 60 * 60 * 1000;

/** How long an App Attest challenge can be used. */
export const ATTEST_CHALLENGE_MS = 5 * 60 * 1000;

/** An App Attest key not used for this long is deleted (the app makes a new one). */
export const ATTEST_KEY_DAYS = 180;

/** Challenges a day: per installation and per IP address (a real app needs one). */
export const ATTEST_CHALLENGES_PER_INSTALL = 10;
export const ATTEST_CHALLENGES_PER_IP = 50;

export interface ChallengeRequest {
  day: string;
  challenge: string;
  installKey: string;
  ipKey: string | null;
  nowMs: number;
}

/** A registered App Attest key. */
export interface AttestKey {
  installKey: string;
  /** X9.62 uncompressed (65 bytes). */
  publicKey: Uint8Array;
  counter: number;
}

export interface ReserveRequest {
  /** Today in Europe/Berlin, `yyyy-mm-dd`. */
  day: string;
  /** This month in Europe/Berlin, `yyyy-mm`. */
  month: string;
  installKey: string;
  /** `null` when the request has no IP address (only in tests). */
  ipKey: string | null;
  installLimit: number;
  /** 0 = no limit per IP address. */
  ipLimit: number;
  budgetUsd: number;
}

export type ReserveResult =
  | { ok: true; remainingToday: number }
  | { ok: false; code: "daily_limit" | "ip_limit" | "budget_exhausted" };

export interface SettleRequest {
  day: string;
  month: string;
  installKey: string;
  ipKey: string | null;
  /**
   * True when Claude answered (the request cost money): the reserved slot is
   * kept. False gives it back – failed requests do not count.
   */
  counted: boolean;
  costUsd: number;
}

export interface UsageSummary {
  month: string;
  spentUsd: number;
}

export class UsageLimiter extends DurableObject<Env> {
  /** The day whose old rows were already deleted by this instance. */
  private cleanedDay: string | null = null;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    const sql = ctx.storage.sql;
    sql.exec(`CREATE TABLE IF NOT EXISTS daily_counts (
      day TEXT NOT NULL,
      key TEXT NOT NULL,
      count INTEGER NOT NULL,
      PRIMARY KEY (day, key)
    )`);
    sql.exec(`CREATE TABLE IF NOT EXISTS monthly_spend (
      month TEXT PRIMARY KEY,
      usd REAL NOT NULL
    )`);
    sql.exec(`CREATE TABLE IF NOT EXISTS estimate_cache (
      key TEXT PRIMARY KEY,
      foods TEXT NOT NULL,
      created_ms INTEGER NOT NULL
    )`);
    // For deleting expired rows without reading the whole table.
    sql.exec("CREATE INDEX IF NOT EXISTS estimate_cache_created ON estimate_cache (created_ms)");
    sql.exec(`CREATE TABLE IF NOT EXISTS attest_challenges (
      challenge TEXT PRIMARY KEY,
      install_key TEXT NOT NULL,
      expires_ms INTEGER NOT NULL
    )`);
    sql.exec(`CREATE TABLE IF NOT EXISTS attest_keys (
      key_id TEXT PRIMARY KEY,
      install_key TEXT NOT NULL,
      public_key BLOB NOT NULL,
      counter INTEGER NOT NULL,
      environment TEXT NOT NULL,
      last_used_ms INTEGER NOT NULL
    )`);
  }

  /**
   * Keeps a new App Attest challenge for [request.installKey], unless this
   * installation or IP address asked for too many today.
   */
  createChallenge(request: ChallengeRequest): { ok: true } | { ok: false; code: "daily_limit" | "ip_limit" } {
    this.deleteOldDays(request.day);
    const sql = this.ctx.storage.sql;
    const installKey = `attest:install:${request.installKey}`;
    if (this.count(request.day, installKey) >= ATTEST_CHALLENGES_PER_INSTALL) {
      return { ok: false, code: "daily_limit" };
    }
    const ipKey = request.ipKey === null ? null : `attest:ip:${request.ipKey}`;
    if (ipKey !== null && this.count(request.day, ipKey) >= ATTEST_CHALLENGES_PER_IP) {
      return { ok: false, code: "ip_limit" };
    }
    this.add(request.day, installKey, 1);
    if (ipKey !== null) this.add(request.day, ipKey, 1);
    sql.exec("DELETE FROM attest_challenges WHERE expires_ms <= ?", request.nowMs);
    sql.exec(
      "DELETE FROM attest_keys WHERE last_used_ms <= ?",
      request.nowMs - ATTEST_KEY_DAYS * 24 * 60 * 60 * 1000,
    );
    sql.exec(
      "INSERT INTO attest_challenges (challenge, install_key, expires_ms) VALUES (?, ?, ?)",
      request.challenge,
      request.installKey,
      request.nowMs + ATTEST_CHALLENGE_MS,
    );
    return { ok: true };
  }

  /** Uses up [challenge]: true when it was given to [installKey] and is still valid. */
  takeChallenge(challenge: string, installKey: string, nowMs: number): boolean {
    const sql = this.ctx.storage.sql;
    const row = sql
      .exec<{ install_key: string; expires_ms: number }>(
        "SELECT install_key, expires_ms FROM attest_challenges WHERE challenge = ?",
        challenge,
      )
      .toArray()[0];
    if (row === undefined) return false;
    sql.exec("DELETE FROM attest_challenges WHERE challenge = ?", challenge);
    return row.install_key === installKey && row.expires_ms > nowMs;
  }

  /**
   * Keeps an attested key. False when the key id is already registered for
   * another installation (Apple: one key, one user).
   */
  registerKey(request: {
    keyId: string;
    installKey: string;
    publicKey: Uint8Array;
    environment: string;
    nowMs: number;
  }): boolean {
    const sql = this.ctx.storage.sql;
    const row = sql
      .exec<{ install_key: string }>("SELECT install_key FROM attest_keys WHERE key_id = ?", request.keyId)
      .toArray()[0];
    if (row !== undefined) return false;
    sql.exec(
      `INSERT INTO attest_keys (key_id, install_key, public_key, counter, environment, last_used_ms)
       VALUES (?, ?, ?, 0, ?, ?)`,
      request.keyId,
      request.installKey,
      request.publicKey,
      request.environment,
      request.nowMs,
    );
    return true;
  }

  /** The registered key [keyId], or `null`. */
  attestKey(keyId: string): AttestKey | null {
    const row = this.ctx.storage.sql
      .exec<{ install_key: string; public_key: ArrayBuffer; counter: number }>(
        "SELECT install_key, public_key, counter FROM attest_keys WHERE key_id = ?",
        keyId,
      )
      .toArray()[0];
    if (row === undefined) return null;
    return { installKey: row.install_key, publicKey: new Uint8Array(row.public_key), counter: row.counter };
  }

  /**
   * Stores the counter of a valid signature. False when it is not higher
   * than the stored one (the same signature sent twice, or two requests
   * that crossed): then the request does not count as signed.
   */
  advanceCounter(keyId: string, counter: number, nowMs: number): boolean {
    const sql = this.ctx.storage.sql;
    const row = sql
      .exec<{ counter: number }>("SELECT counter FROM attest_keys WHERE key_id = ?", keyId)
      .toArray()[0];
    if (row === undefined || counter <= row.counter) return false;
    sql.exec(
      "UPDATE attest_keys SET counter = ?, last_used_ms = ? WHERE key_id = ?",
      counter,
      nowMs,
      keyId,
    );
    return true;
  }

  /**
   * Checks budget and limits and, if all is fine, takes one slot for the
   * installation (and the IP address) right away. Photos and estimates
   * come with different keys, so each has its own counters.
   */
  reserve(request: ReserveRequest): ReserveResult {
    this.deleteOldDays(request.day);
    if (this.spent(request.month) >= request.budgetUsd) {
      return { ok: false, code: "budget_exhausted" };
    }
    const installKey = `install:${request.installKey}`;
    const used = this.count(request.day, installKey);
    if (used >= request.installLimit) return { ok: false, code: "daily_limit" };
    const ipKey = request.ipKey === null ? null : `ip:${request.ipKey}`;
    if (ipKey !== null && request.ipLimit > 0) {
      if (this.count(request.day, ipKey) >= request.ipLimit) {
        return { ok: false, code: "ip_limit" };
      }
    }
    this.add(request.day, installKey, 1);
    if (ipKey !== null) this.add(request.day, ipKey, 1);
    return { ok: true, remainingToday: request.installLimit - used - 1 };
  }

  /** Books the cost and gives the slot back if the request does not count. */
  settle(request: SettleRequest): void {
    if (!request.counted) {
      this.add(request.day, `install:${request.installKey}`, -1);
      if (request.ipKey !== null) this.add(request.day, `ip:${request.ipKey}`, -1);
    }
    if (request.costUsd > 0) {
      this.ctx.storage.sql.exec(
        `INSERT INTO monthly_spend (month, usd) VALUES (?, ?)
         ON CONFLICT (month) DO UPDATE SET usd = usd + excluded.usd`,
        request.month,
        request.costUsd,
      );
    }
  }

  /**
   * The cached foods (JSON) for [key], or `null` when there are none or
   * they are older than 30 days. Reading never counts as a request.
   */
  cachedEstimate(key: string, nowMs: number): string | null {
    const row = this.ctx.storage.sql
      .exec<{ foods: string }>(
        "SELECT foods FROM estimate_cache WHERE key = ? AND created_ms > ?",
        key,
        nowMs - ESTIMATE_CACHE_MS,
      )
      .toArray()[0];
    return row?.foods ?? null;
  }

  /**
   * Keeps a successful answer for 30 days. Expired rows are deleted here,
   * so the table holds at most 30 days of answers – and every row was one
   * paid request, so the monthly budget limits it too.
   */
  storeEstimate(key: string, foods: string, nowMs: number): void {
    const sql = this.ctx.storage.sql;
    sql.exec("DELETE FROM estimate_cache WHERE created_ms <= ?", nowMs - ESTIMATE_CACHE_MS);
    sql.exec(
      `INSERT INTO estimate_cache (key, foods, created_ms) VALUES (?, ?, ?)
       ON CONFLICT (key) DO UPDATE SET foods = excluded.foods, created_ms = excluded.created_ms`,
      key,
      foods,
      nowMs,
    );
  }

  /** For tests and a quick look: what this month cost so far. */
  summary(month: string): UsageSummary {
    return { month, spentUsd: this.spent(month) };
  }

  private spent(month: string): number {
    const row = this.ctx.storage.sql
      .exec<{ usd: number }>("SELECT usd FROM monthly_spend WHERE month = ?", month)
      .toArray()[0];
    return row?.usd ?? 0;
  }

  private count(day: string, key: string): number {
    const row = this.ctx.storage.sql
      .exec<{ count: number }>(
        "SELECT count FROM daily_counts WHERE day = ? AND key = ?",
        day,
        key,
      )
      .toArray()[0];
    return row?.count ?? 0;
  }

  private add(day: string, key: string, delta: number): void {
    this.ctx.storage.sql.exec(
      `INSERT INTO daily_counts (day, key, count) VALUES (?, ?, MAX(?, 0))
       ON CONFLICT (day, key) DO UPDATE SET count = MAX(count + ?, 0)`,
      day,
      key,
      delta,
      delta,
    );
  }

  /** Yesterday's counts are no longer needed: delete them once per day. */
  private deleteOldDays(day: string): void {
    if (this.cleanedDay === day) return;
    this.ctx.storage.sql.exec("DELETE FROM daily_counts WHERE day <> ?", day);
    this.cleanedDay = day;
  }
}
