import { describe, expect, it } from "vitest";

import { PRO_DEVICE_ACTIVE_DAYS, PRO_DEVICE_LIMIT, type ReserveRequest, type UsageLimiter } from "../src/limits";
import { testEnv } from "./helpers";

const DAY_MS = 24 * 60 * 60 * 1000;
/** 2 May 2028, 12:00 in Berlin (other days than the other tests). */
const nowMs = new Date("2028-05-02T10:00:00Z").getTime();
const day = "2028-05-02";

function limiter() {
  return (testEnv.LIMITS as DurableObjectNamespace<UsageLimiter>).getByName("global");
}

let unique = 0;
/** Keys no other test uses (all tests share one limiter). */
function fresh(name: string): string {
  unique += 1;
  return `${name}-${unique}-${crypto.randomUUID()}`;
}

function link(deviceKey: string, originalTransactionId: string, expiresMs: number, at = nowMs) {
  return limiter().linkSubscription({
    deviceKey,
    originalTransactionId,
    productId: "mealtrack.pro.yearly",
    expiresMs,
    environment: "Sandbox",
    nowMs: at,
  });
}

function request(deviceKey: string, more: Partial<ReserveRequest> = {}): ReserveRequest {
  return {
    day,
    month: day.slice(0, 7),
    installKey: `install-of-${deviceKey}`,
    ipKey: null,
    installLimit: 100,
    ipLimit: 0,
    budgetUsd: 1_000_000,
    deviceKey,
    nowMs,
    freeActions: 10,
    kind: "",
    proLimit: 6,
    ...more,
  };
}

/** Reserves and settles one request that Claude answered. */
async function use(deviceKey: string, more: Partial<ReserveRequest> = {}) {
  const r = request(deviceKey, more);
  const reserved = await limiter().reserve(r);
  if (reserved.ok) {
    await limiter().settle({
      day: r.day,
      month: r.month,
      counterKey: reserved.counterKey,
      ipKey: r.ipKey,
      deviceKey,
      freeTaken: reserved.freeLeft !== null,
      counted: true,
      costUsd: 0,
    });
  }
  return reserved;
}

describe("Pro", () => {
  it("links a device and reports Pro until expiry", async () => {
    const device = fresh("device");
    const expiresMs = nowMs + 30 * DAY_MS;
    expect(await link(device, fresh("tx"), expiresMs)).toEqual({ ok: true });
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toEqual({
      pro: true,
      expiresMs,
      freeLeft: 10,
    });
    expect(await limiter().proStatus({ deviceKey: device, nowMs: expiresMs, freeActions: 10 })).toEqual({
      pro: false,
      expiresMs: null,
      freeLeft: 10,
    });
  });

  it("keeps the later expiry", async () => {
    const device = fresh("device");
    const tx = fresh("tx");
    const later = nowMs + 365 * DAY_MS;
    await link(device, tx, later);
    // An old JWS of the same subscription arrives after the renewal.
    expect(await link(device, tx, nowMs + 3 * DAY_MS)).toEqual({ ok: true });
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toMatchObject({
      pro: true,
      expiresMs: later,
    });
    // A renewal moves it forward.
    await link(device, tx, later + 365 * DAY_MS);
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toMatchObject({
      expiresMs: later + 365 * DAY_MS,
    });
  });

  it("refuses a sixth active device", async () => {
    expect(PRO_DEVICE_LIMIT).toBe(5);
    expect(PRO_DEVICE_ACTIVE_DAYS).toBe(30);
    const tx = fresh("tx");
    const expiresMs = nowMs + 365 * DAY_MS;
    const devices = Array.from({ length: 5 }, () => fresh("device"));
    // The first device was last used 31 days ago, the others today.
    expect(await link(devices[0]!, tx, expiresMs, nowMs - 31 * DAY_MS)).toEqual({ ok: true });
    for (const device of devices.slice(1)) expect(await link(device, tx, expiresMs)).toEqual({ ok: true });

    // Re-linking a linked device is always fine.
    expect(await link(devices[1]!, tx, expiresMs)).toEqual({ ok: true });

    // The stale first device frees its slot for a new one …
    const sixth = fresh("device");
    expect(await link(sixth, tx, expiresMs)).toEqual({ ok: true });
    // … and now all five are active: the next one is refused.
    const seventh = fresh("device");
    expect(await link(seventh, tx, expiresMs)).toEqual({ ok: false, code: "too_many_devices" });
    expect(await limiter().proStatus({ deviceKey: seventh, nowMs, freeActions: 10 })).toMatchObject({ pro: false });
    // The stale device lost its place and must link again (refused while five are active).
    expect(await limiter().proStatus({ deviceKey: devices[0]!, nowMs, freeActions: 10 })).toMatchObject({
      pro: false,
    });
    expect(await link(devices[0]!, tx, expiresMs)).toEqual({ ok: false, code: "too_many_devices" });
  });

  it("free users get 10 AI actions", async () => {
    const device = fresh("device");
    const left: (number | null)[] = [];
    for (let n = 0; n < 10; n++) {
      const reserved = await use(device);
      expect(reserved).toMatchObject({ ok: true, pro: false });
      if (reserved.ok) left.push(reserved.freeLeft);
    }
    expect(left).toEqual([9, 8, 7, 6, 5, 4, 3, 2, 1, 0]);
    expect(await use(device)).toEqual({ ok: false, code: "pro_required" });
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toEqual({
      pro: false,
      expiresMs: null,
      freeLeft: 0,
    });
    // Another device has its own ten.
    expect(await use(fresh("device"))).toMatchObject({ ok: true, freeLeft: 9 });
  });

  it("a product photo never needs Pro or a free action", async () => {
    const device = fresh("device");
    for (let n = 0; n < 10; n++) await use(device);
    expect(await use(device)).toEqual({ ok: false, code: "pro_required" });
    expect(await use(device, { freeActions: null })).toMatchObject({ ok: true, pro: false, freeLeft: null });
  });

  it("a failed request gives the free action back", async () => {
    const device = fresh("device");
    const r = request(device);
    const reserved = await limiter().reserve(r);
    expect(reserved).toMatchObject({ ok: true, freeLeft: 9 });
    if (!reserved.ok) throw new Error("not reserved");
    await limiter().settle({
      day: r.day,
      month: r.month,
      counterKey: reserved.counterKey,
      ipKey: r.ipKey,
      deviceKey: device,
      freeTaken: true,
      counted: false,
      costUsd: 0,
    });
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toMatchObject({ freeLeft: 10 });
  });

  it("Pro uses the Pro daily limit and no free actions", async () => {
    const device = fresh("device");
    await link(device, fresh("tx"), nowMs + 30 * DAY_MS);
    for (let n = 0; n < 6; n++) {
      expect(await use(device, { installLimit: 2 })).toMatchObject({ ok: true, pro: true, freeLeft: null });
    }
    expect(await use(device, { installLimit: 2 })).toEqual({ ok: false, code: "daily_limit", limit: 6 });
    expect(await limiter().proStatus({ deviceKey: device, nowMs, freeActions: 10 })).toMatchObject({ freeLeft: 10 });
  });

  it("Pro counts the daily limit per subscription, on all its devices together", async () => {
    const tx = fresh("tx");
    const phone = fresh("device");
    const tablet = fresh("device");
    await link(phone, tx, nowMs + 30 * DAY_MS);
    await link(tablet, tx, nowMs + 30 * DAY_MS);
    for (let n = 0; n < 4; n++) expect(await use(phone)).toMatchObject({ ok: true, pro: true });
    expect(await use(tablet)).toMatchObject({ ok: true, remainingToday: 1 });
    expect(await use(tablet)).toMatchObject({ ok: true, remainingToday: 0 });
    expect(await use(tablet)).toEqual({ ok: false, code: "daily_limit", limit: 6 });
    expect(await use(phone)).toEqual({ ok: false, code: "daily_limit", limit: 6 });
    // Each kind of request (photos, estimates, recipes) has its own counter.
    expect(await use(tablet, { kind: "estimate-" })).toMatchObject({ ok: true, remainingToday: 5 });
    // Another subscription is not touched.
    const other = fresh("device");
    await link(other, fresh("tx"), nowMs + 30 * DAY_MS);
    expect(await use(other)).toMatchObject({ ok: true, remainingToday: 5 });
  });

  it("a failed Pro request gives the subscription's slot back", async () => {
    const device = fresh("device");
    await link(device, fresh("tx"), nowMs + 30 * DAY_MS);
    const r = request(device);
    const reserved = await limiter().reserve(r);
    expect(reserved).toMatchObject({ ok: true, remainingToday: 5 });
    if (!reserved.ok) throw new Error("not reserved");
    await limiter().settle({
      day: r.day,
      month: r.month,
      counterKey: reserved.counterKey,
      ipKey: r.ipKey,
      deviceKey: device,
      freeTaken: false,
      counted: false,
      costUsd: 0,
    });
    expect(await use(device)).toMatchObject({ ok: true, remainingToday: 5 });
  });

  it("the budget and IP limits still apply to Pro", async () => {
    const device = fresh("device");
    await link(device, fresh("tx"), nowMs + 30 * DAY_MS);
    const ipKey = fresh("ip");
    expect(await use(device, { ipKey, ipLimit: 2 })).toMatchObject({ ok: true });
    expect(await use(device, { ipKey, ipLimit: 2 })).toMatchObject({ ok: true });
    expect(await use(device, { ipKey, ipLimit: 2 })).toEqual({ ok: false, code: "ip_limit" });

    // A month of its own, so the spend does not touch other tests.
    const month = "2041-07";
    await limiter().settle({
      day,
      month,
      counterKey: "install:budget",
      ipKey: null,
      deviceKey: "budget",
      freeTaken: false,
      counted: true,
      costUsd: 50,
    });
    expect(await use(device, { month, budgetUsd: 20 })).toEqual({ ok: false, code: "budget_exhausted" });
  });
});

it("reserves estimated cost for concurrent calls and protects the Pro reserve", async () => {
  const month = "2043-02";
  const device = fresh("device");
  const opts = { month, budgetUsd: 1, reserveUsd: 0.45 };
  const results = await Promise.all([0,1].map(() => limiter().reserve(request(device,opts))));
  expect(results.filter(x => x.ok)).toHaveLength(1);
  expect(results.find(x => !x.ok)).toEqual({ ok: false, code: "budget_exhausted" });
  await link(device, fresh("tx"), nowMs + DAY_MS);
  const held = await limiter().reserve(request(device,opts));
  expect(held.ok).toBe(true);
  if (!held.ok) throw new Error("expected Pro slot");
  expect(await limiter().reserve(request(device,opts))).toEqual({ok:false,code:"budget_exhausted"});
  await limiter().settle({month,day,deviceKey:device,ipKey:null,freeTaken:false,
    counted:false,counterKey:held.counterKey,reserveUsd:0.45,costUsd:0});
  expect((await limiter().summary(month)).spentUsd).toBeCloseTo(0.45);
});
