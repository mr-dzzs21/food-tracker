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
// Never stored: photos, answers to photos, raw ids or IP addresses.

import { DurableObject } from "cloudflare:workers";

/** How long an estimate for a search term is reused. */
export const ESTIMATE_CACHE_DAYS = 30;

const ESTIMATE_CACHE_MS = ESTIMATE_CACHE_DAYS * 24 * 60 * 60 * 1000;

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
