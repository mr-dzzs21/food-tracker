// Daily limits and the monthly budget, counted in one Durable Object.
//
// There is exactly one instance ("global"). A Durable Object handles one
// request at a time, and its methods below never wait (SQLite calls are
// synchronous), so "check, then count" cannot be interleaved by a second
// request: five photos sent at the same moment still only get five slots.
//
// Stored (in the object's own SQLite database):
// - daily_counts: per day, a count per hashed installation id and per
//   hashed IP address. Rows of earlier days are deleted.
// - monthly_spend: US dollars spent per month.
// Never stored: photos, AI answers, raw ids or IP addresses.

import { DurableObject } from "cloudflare:workers";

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
   * True when Claude answered (the photo cost money): the reserved slot is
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
  }

  /**
   * Checks budget and limits and, if all is fine, takes one photo slot for
   * the installation (and the IP address) right away.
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

  /** Books the cost and gives the slot back if the photo does not count. */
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
