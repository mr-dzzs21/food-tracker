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
// - pro_subscriptions: per App Store subscription (its original
//   transaction id) the product, until when it runs and the environment.
//   Deleted 30 days after it ran out, with its devices.
// - pro_devices: per hashed device id the subscription it uses and when it
//   last used it (at most 5 devices used in the last 30 days).
// - free_uses: per hashed device id how many of the free AI actions it used.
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

/** One subscription works on this many devices … */
export const PRO_DEVICE_LIMIT = 5;
/** … counting those that used it within this many days. */
export const PRO_DEVICE_ACTIVE_DAYS = 30;

const PRO_DEVICE_ACTIVE_MS = PRO_DEVICE_ACTIVE_DAYS * 24 * 60 * 60 * 1000;
/** A subscription that ran out is kept this long (a late renewal links again). */
const PRO_KEEP_EXPIRED_MS = 30 * 24 * 60 * 60 * 1000;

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
  /** Conservative estimate booked until settlement, including concurrent calls. */
  reserveUsd?: number;
  /** The hashed device id: Pro and the free actions belong to it. */
  deviceKey: string;
  nowMs: number;
  /**
   * Free AI actions per device, for its whole life. `null` for a request
   * that is no Pro feature (a product photo): it never needs Pro and never
   * uses a free action.
   */
  freeActions: number | null;
  /**
   * Keeps the counters of a subscription apart: "" for photos, "estimate-"
   * for estimates, "recipe-" for recipes.
   */
  kind: string;
  /** The daily limit per subscription, for all its devices together. */
  proLimit: number;
}

export type ReserveResult =
  | {
      ok: true;
      remainingToday: number;
      pro: boolean;
      /** The daily counter this request took a slot from: give it to settle. */
      counterKey: string;
      /** Free actions left after this one; `null` when none was taken (Pro, or no Pro feature). */
      freeLeft: number | null;
    }
  | { ok: false; code: "daily_limit"; limit: number }
  | { ok: false; code: "ip_limit" | "budget_exhausted" | "pro_required" };

export interface LinkRequest {
  deviceKey: string;
  originalTransactionId: string;
  productId: string;
  expiresMs: number;
  environment: string;
  nowMs: number;
}

export interface ProStatus {
  pro: boolean;
  /** When Pro ends; `null` without Pro. */
  expiresMs: number | null;
  freeLeft: number;
}

export interface SettleRequest {
  day: string;
  month: string;
  /** The counterKey that reserve returned. */
  counterKey: string;
  ipKey: string | null;
  deviceKey: string;
  /** Whether reserve took a free action (its freeLeft was not null): it is given back too. */
  freeTaken: boolean;
  /**
   * True when Claude answered (the request cost money): the reserved slot is
   * kept. False gives it back – failed requests do not count.
   */
  counted: boolean;
  budgetUsd?: number;
  reserveUsd?: number;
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
    sql.exec(`CREATE TABLE IF NOT EXISTS pro_subscriptions (
      original_transaction_id TEXT PRIMARY KEY,
      product_id TEXT NOT NULL,
      expires_ms INTEGER NOT NULL,
      environment TEXT NOT NULL
    )`);
    sql.exec(`CREATE TABLE IF NOT EXISTS pro_devices (
      device_key TEXT PRIMARY KEY,
      original_transaction_id TEXT NOT NULL,
      last_used_ms INTEGER NOT NULL
    )`);
    sql.exec("CREATE INDEX IF NOT EXISTS pro_devices_subscription ON pro_devices (original_transaction_id)");
    sql.exec(`CREATE TABLE IF NOT EXISTS free_uses (
      device_key TEXT PRIMARY KEY,
      count INTEGER NOT NULL
    )`);
  }

  /**
   * Keeps a verified subscription and links [request.deviceKey] to it. The
   * later expiry wins, so an old transaction never shortens a renewal.
   * Devices not used for 30 days lose their place; a new device beyond
   * five active ones is refused.
   */
  linkSubscription(request: LinkRequest): { ok: true } | { ok: false; code: "too_many_devices" } {
    const sql = this.ctx.storage.sql;
    sql.exec(
      `INSERT INTO pro_subscriptions (original_transaction_id, product_id, expires_ms, environment)
       VALUES (?, ?, ?, ?)
       ON CONFLICT (original_transaction_id) DO UPDATE SET
         product_id = excluded.product_id,
         expires_ms = excluded.expires_ms,
         environment = excluded.environment
       WHERE excluded.expires_ms > pro_subscriptions.expires_ms`,
      request.originalTransactionId,
      request.productId,
      request.expiresMs,
      request.environment,
    );
    const current = sql
      .exec<{ original_transaction_id: string }>(
        "SELECT original_transaction_id FROM pro_devices WHERE device_key = ?",
        request.deviceKey,
      )
      .toArray()[0];
    if (current?.original_transaction_id !== request.originalTransactionId) {
      sql.exec(
        "DELETE FROM pro_devices WHERE original_transaction_id = ? AND last_used_ms <= ?",
        request.originalTransactionId,
        request.nowMs - PRO_DEVICE_ACTIVE_MS,
      );
      const others = sql
        .exec<{ n: number }>(
          "SELECT COUNT(*) AS n FROM pro_devices WHERE original_transaction_id = ? AND device_key <> ?",
          request.originalTransactionId,
          request.deviceKey,
        )
        .one().n;
      if (others >= PRO_DEVICE_LIMIT) return { ok: false, code: "too_many_devices" };
    }
    sql.exec(
      `INSERT INTO pro_devices (device_key, original_transaction_id, last_used_ms) VALUES (?, ?, ?)
       ON CONFLICT (device_key) DO UPDATE SET
         original_transaction_id = excluded.original_transaction_id,
         last_used_ms = MAX(last_used_ms, excluded.last_used_ms)`,
      request.deviceKey,
      request.originalTransactionId,
      request.nowMs,
    );
    return { ok: true };
  }

  /** Whether [deviceKey] has Pro now, until when, and its free actions left. */
  proStatus(request: { deviceKey: string; nowMs: number; freeActions: number }): ProStatus {
    const expiresMs = this.proUntil(request.deviceKey, request.nowMs);
    return {
      pro: expiresMs !== null,
      expiresMs,
      freeLeft: Math.max(0, request.freeActions - this.freeUsed(request.deviceKey)),
    };
  }

  /**
   * Keeps a new App Attest challenge for [request.installKey], unless this
   * installation or IP address asked for too many today.
   */
  createChallenge(request: ChallengeRequest): { ok: true } | { ok: false; code: "daily_limit" | "ip_limit" } {
    this.deleteOldDays(request.day, request.nowMs);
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
   * installation (and the IP address) right away. With Pro the slot belongs
   * to the subscription instead, so all its devices share one daily limit.
   * Photos, estimates and recipes come with different keys, so each has its
   * own counters.
   */
  reserve(request: ReserveRequest): ReserveResult {
    this.deleteOldDays(request.day, request.nowMs);
    const subscription = this.proSubscription(request.deviceKey, request.nowMs);
    const pro = subscription !== null;
    // Keep the final fifth available to active subscriptions. Never raise
    // the configured monthly cap, even for Pro. The estimate is booked
    // synchronously, before another request can observe the balance.
    const cap = request.budgetUsd * (pro ? 1 : 0.8);
    const spent = this.spent(request.month);
    const reserve = request.reserveUsd ?? 0;
    if (spent >= cap || spent + reserve > cap) {
      return { ok: false, code: "budget_exhausted" };
    }
    const takesFree = !pro && request.freeActions !== null;
    const freeUsed = takesFree ? this.freeUsed(request.deviceKey) : 0;
    if (takesFree && freeUsed >= request.freeActions!) return { ok: false, code: "pro_required" };
    const limit = pro ? request.proLimit : request.installLimit;
    const counterKey = pro
      ? `pro:${request.kind}${subscription.originalTransactionId}`
      : `install:${request.installKey}`;
    const used = this.count(request.day, counterKey);
    if (used >= limit) return { ok: false, code: "daily_limit", limit };
    const ipKey = request.ipKey === null ? null : `ip:${request.ipKey}`;
    if (ipKey !== null && request.ipLimit > 0) {
      if (this.count(request.day, ipKey) >= request.ipLimit) {
        return { ok: false, code: "ip_limit" };
      }
    }
    if (reserve > 0) this.adjustSpend(request.month, reserve);
    this.add(request.day, counterKey, 1);
    if (ipKey !== null) this.add(request.day, ipKey, 1);
    if (pro) {
      this.ctx.storage.sql.exec(
        "UPDATE pro_devices SET last_used_ms = MAX(last_used_ms, ?) WHERE device_key = ?",
        request.nowMs,
        request.deviceKey,
      );
    } else if (takesFree) {
      this.addFreeUse(request.deviceKey, 1);
    }
    return {
      ok: true,
      remainingToday: limit - used - 1,
      pro,
      counterKey,
      freeLeft: takesFree ? request.freeActions! - freeUsed - 1 : null,
    };
  }

  /** Books the cost and gives the slot back if the request does not count. */
  settle(request: SettleRequest): void {
    if (!request.counted) {
      this.add(request.day, request.counterKey, -1);
      if (request.ipKey !== null) this.add(request.day, `ip:${request.ipKey}`, -1);
      if (request.freeTaken) this.addFreeUse(request.deviceKey, -1);
    }
    const hold = request.reserveUsd ?? 0;
    const before = this.spent(request.month) - hold;
    this.adjustSpend(request.month, request.costUsd - hold);
    if (request.budgetUsd && before < request.budgetUsd * 0.75 &&
        before + request.costUsd >= request.budgetUsd * 0.75) {
      console.warn("Mealtrack monthly AI budget reached 75%", request.month);
    }
  }

  private adjustSpend(month: string, delta: number): void {
    if (delta === 0) return;
    this.ctx.storage.sql.exec(
      `INSERT INTO monthly_spend (month, usd) VALUES (?, ?)
       ON CONFLICT (month) DO UPDATE SET usd = MAX(0, usd + excluded.usd)`,
      month, delta,
    );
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

  /** When the subscription of [deviceKey] ends, or `null` without Pro now. */
  private proUntil(deviceKey: string, nowMs: number): number | null {
    return this.proSubscription(deviceKey, nowMs)?.expiresMs ?? null;
  }

  /** The valid subscription [deviceKey] is linked to, or `null` without Pro now. */
  private proSubscription(
    deviceKey: string,
    nowMs: number,
  ): { originalTransactionId: string; expiresMs: number } | null {
    const row = this.ctx.storage.sql
      .exec<{ original_transaction_id: string; expires_ms: number }>(
        `SELECT s.original_transaction_id, s.expires_ms FROM pro_devices d
         JOIN pro_subscriptions s ON s.original_transaction_id = d.original_transaction_id
         WHERE d.device_key = ? AND s.expires_ms > ?`,
        deviceKey,
        nowMs,
      )
      .toArray()[0];
    return row ? { originalTransactionId: row.original_transaction_id, expiresMs: row.expires_ms } : null;
  }

  private freeUsed(deviceKey: string): number {
    const row = this.ctx.storage.sql
      .exec<{ count: number }>("SELECT count FROM free_uses WHERE device_key = ?", deviceKey)
      .toArray()[0];
    return row?.count ?? 0;
  }

  private addFreeUse(deviceKey: string, delta: number): void {
    this.ctx.storage.sql.exec(
      `INSERT INTO free_uses (device_key, count) VALUES (?, MAX(?, 0))
       ON CONFLICT (device_key) DO UPDATE SET count = MAX(count + ?, 0)`,
      deviceKey,
      delta,
      delta,
    );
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

  /**
   * Yesterday's counts are no longer needed: delete them once per day,
   * with subscriptions that ran out more than 30 days ago (and their devices).
   */
  private deleteOldDays(day: string, nowMs: number): void {
    if (this.cleanedDay === day) return;
    const sql = this.ctx.storage.sql;
    sql.exec("DELETE FROM daily_counts WHERE day <> ?", day);
    const cutoff = nowMs - PRO_KEEP_EXPIRED_MS;
    sql.exec(
      `DELETE FROM pro_devices WHERE original_transaction_id IN
         (SELECT original_transaction_id FROM pro_subscriptions WHERE expires_ms <= ?)`,
      cutoff,
    );
    sql.exec("DELETE FROM pro_subscriptions WHERE expires_ms <= ?", cutoff);
    this.cleanedDay = day;
  }
}
