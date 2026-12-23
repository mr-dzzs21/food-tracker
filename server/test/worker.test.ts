import { describe, expect, it, vi } from "vitest";

import { MODEL, SYSTEM_PROMPT } from "../src/claude";
import { TIMEOUT_COST_USD } from "../src/cost";
import { MAX_PHOTO_BYTES } from "../src/index";
import type { UsageLimiter } from "../src/limits";
import {
  apiError,
  body,
  burgerMeal,
  claudeMessage,
  fakeAnthropic,
  jpeg,
  neverAnswers,
  photoRequest,
  send,
  testEnv,
} from "./helpers";

/** 1 December 2026, 12:00 in Berlin. */
const noon = () => new Date("2026-12-01T11:00:00Z");

function limiter() {
  return (testEnv.LIMITS as DurableObjectNamespace<UsageLimiter>).getByName("global");
}

describe("requests that never reach Claude", () => {
  it("says hello on / for a check in the browser", async () => {
    const response = await send(new Request("https://meal-ai.example/"));
    expect(response.status).toBe(200);
    expect(await response.text()).toContain("läuft");
  });

  it("answers unknown addresses and other methods with the error JSON", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const notFound = await send(new Request("https://meal-ai.example/v1/other"), {
      anthropicFetch: claude.fetch,
    });
    expect(notFound.status).toBe(404);
    expect((await body(notFound)).error.code).toBe("not_found");

    const get = await send(photoRequest({ method: "GET", body: null }), {
      anthropicFetch: claude.fetch,
    });
    expect(get.status).toBe(405);
    expect(get.headers.get("Allow")).toBe("POST");
    expect(claude.sent).toHaveLength(0);
  });

  it.each([
    ["a missing install id", { "X-Install-Id": "" }],
    ["an install id that is no UUID", { "X-Install-Id": "not-a-uuid" }],
    ["another content type", { "Content-Type": "image/png" }],
  ])("rejects %s with 400 bad_request", async (_, headers) => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const response = await send(photoRequest({ headers }), { anthropicFetch: claude.fetch });
    expect(response.status).toBe(400);
    expect((await body(response)).error.code).toBe("bad_request");
    expect(claude.sent).toHaveLength(0);
  });

  it("rejects a body that is not a JPEG, and an empty body", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    for (const photo of [png, new Uint8Array()]) {
      const response = await send(photoRequest({ body: photo }), { anthropicFetch: claude.fetch });
      expect(response.status).toBe(400);
      expect((await body(response)).error).toMatchObject({ code: "bad_request" });
    }
    expect(claude.sent).toHaveLength(0);
  });

  it("rejects photos over 1 MB with 413 too_large", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const big = await send(photoRequest({ body: jpeg(MAX_PHOTO_BYTES + 1) }), {
      anthropicFetch: claude.fetch,
    });
    expect(big.status).toBe(413);
    expect((await body(big)).error.code).toBe("too_large");

    // Without a Content-Length the server stops reading at 1 MB.
    const stream = new ReadableStream<Uint8Array>({
      start(controller) {
        controller.enqueue(jpeg(MAX_PHOTO_BYTES));
        controller.enqueue(new Uint8Array(10));
        controller.close();
      },
    });
    const streamed = await send(photoRequest({ body: stream }), { anthropicFetch: claude.fetch });
    expect(streamed.status).toBe(413);

    // Exactly 1 MB is fine.
    const ok = await send(photoRequest({ body: jpeg(MAX_PHOTO_BYTES) }), {
      anthropicFetch: claude.fetch,
      now: noon,
    });
    expect(ok.status).toBe(200);
    expect(claude.sent).toHaveLength(1);
  });

  it("checks the app key when APP_KEY is set", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const options = { anthropicFetch: claude.fetch, now: noon, env: { APP_KEY: "app-key-1" } };
    const wrongKeys: Record<string, string>[] = [{}, { "X-App-Key": "wrong" }];
    for (const headers of wrongKeys) {
      const response = await send(photoRequest({ headers }), options);
      expect(response.status).toBe(401);
      expect((await body(response)).error.code).toBe("attestation_failed");
    }
    expect(claude.sent).toHaveLength(0);
    const ok = await send(photoRequest({ headers: { "X-App-Key": "app-key-1" } }), options);
    expect(ok.status).toBe(200);
  });

  it("does not call Claude without an API key or with a broken setting", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const noKey = await send(photoRequest(), {
      anthropicFetch: claude.fetch,
      env: { ANTHROPIC_API_KEY: "" },
    });
    expect(noKey.status).toBe(500);
    expect((await body(noKey)).error.code).toBe("server_error");
    const badEffort = await send(photoRequest(), {
      anthropicFetch: claude.fetch,
      env: { EFFORT: "max" as Env["EFFORT"] },
    });
    expect(badEffort.status).toBe(500);
    expect(claude.sent).toHaveLength(0);
  });
});

describe("a photo with food", () => {
  it("answers the items with kind and per_100, and the photos left today", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const response = await send(photoRequest(), { anthropicFetch: claude.fetch, now: noon });
    expect(response.status).toBe(200);
    expect(response.headers.get("Cache-Control")).toBe("no-store");
    const json = await body(response);
    expect(json).toEqual({ items: burgerMeal.items, remaining_today: 4, free_left: 999_999 });
  });

  it("sends Claude the photo, the fixed prompt and the structured-output schema", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const photo = jpeg(300);
    await send(photoRequest({ body: photo }), { anthropicFetch: claude.fetch, now: noon });

    const [sent] = claude.sent;
    expect(sent!.url).toBe("https://api.anthropic.com/v1/messages");
    // SDK 1.x sends the key as a bearer token.
    expect(sent!.headers.get("authorization")).toBe("Bearer test-key-not-real");
    // Claude Haiku 5.5 has no server-side refusal fallback: no beta header.
    expect(sent!.headers.get("anthropic-beta")).toBeNull();
    const request = sent!.body;
    expect(request.model).toBe(MODEL);
    expect(request.model).toBe("claude-haiku-5-5");
    expect(request).not.toHaveProperty("fallbacks");
    expect(request.system).toBe(SYSTEM_PROMPT);
    expect(request.output_config.effort).toBe("medium");
    expect(request.output_config.format.type).toBe("json_schema");
    expect(request.output_config.format.schema.required).toEqual(["is_food", "items"]);
    // Adaptive thinking is the default: no thinking field. Nothing the model
    // rejects: no forced tool, no sampling settings, no prefill.
    expect(request).not.toHaveProperty("thinking");
    expect(request).not.toHaveProperty("tool_choice");
    expect(request).not.toHaveProperty("temperature");
    expect(request.messages).toHaveLength(1);
    const [image, text] = request.messages[0].content;
    expect(image).toEqual({
      type: "image",
      source: { type: "base64", media_type: "image/jpeg", data: base64(photo) },
    });
    expect(text).toEqual({ type: "text", text: "Write the names in German." });
  });

  it("tells Claude the photo's size and answers with places from 0 to 1", async () => {
    const [item] = burgerMeal.items;
    const claude = fakeAnthropic(claudeMessage({ is_food: true, items: [{ ...item!, x: 512, y: 192 }] }));
    const photo = jpeg(300);
    // The frame header of a 1024 × 768 photo right behind the APP0 segment.
    photo.set([0xff, 0xd8, 0xff, 0xe0, 0, 4, 1, 1, 0xff, 0xc0, 0, 11, 8, 0x03, 0x00, 0x04, 0x00], 0);
    const response = await send(photoRequest({ body: photo }), { anthropicFetch: claude.fetch, now: noon });

    expect(claude.sent[0]!.body.messages[0].content[1].text).toBe(
      "The photo is 1024 pixels wide and 768 pixels high. Write the names in German.",
    );
    expect(((await body(response)) as { items: unknown[] }).items[0]).toMatchObject({ x: 0.5, y: 0.25 });
  });

  it("asks for English names when the app is in English", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    await send(photoRequest({ headers: { "Accept-Language": "en-GB,en;q=0.9" } }), {
      anthropicFetch: claude.fetch,
      now: noon,
    });
    expect(claude.sent[0]!.body.messages[0].content[1].text).toBe("Write the names in English.");
  });

  it("switches thinking off with THINKING=disabled", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    await send(photoRequest(), {
      anthropicFetch: claude.fetch,
      now: noon,
      env: { THINKING: "disabled" as Env["THINKING"], EFFORT: "medium" as Env["EFFORT"] },
    });
    expect(claude.sent[0]!.body.thinking).toEqual({ type: "disabled" });
    expect(claude.sent[0]!.body.output_config.effort).toBe("medium");
  });

  it("reads the text block even after thinking blocks", async () => {
    const claude = fakeAnthropic(
      claudeMessage(burgerMeal, {
        content: [
          { type: "thinking", thinking: "", signature: "sig" },
          { type: "text", text: JSON.stringify(burgerMeal) },
        ],
      }),
    );
    const response = await send(photoRequest(), { anthropicFetch: claude.fetch, now: noon });
    expect((await body(response)).items).toHaveLength(3);
  });

  it("books the real cost of the answer", async () => {
    const month = new Date("2027-01-15T10:00:00Z");
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    await send(photoRequest(), { anthropicFetch: claude.fetch, now: () => month });
    // 1,800 input tokens × $0.10 + 400 output tokens × $0.50, per million.
    expect((await limiter().summary("2027-01")).spentUsd).toBeCloseTo(0.00038, 8);
  });

  it("never logs the photo or the answer", async () => {
    const lines: string[] = [];
    const spy = vi.spyOn(console, "log").mockImplementation((line) => lines.push(String(line)));
    try {
      const claude = fakeAnthropic(claudeMessage(burgerMeal));
      await send(photoRequest(), { anthropicFetch: claude.fetch, now: noon });
    } finally {
      spy.mockRestore();
    }
    expect(lines).toHaveLength(1);
    const line = JSON.parse(lines[0]!);
    expect(line).toMatchObject({ status: 200, input_tokens: 1800, output_tokens: 400 });
    expect(lines[0]).not.toMatch(/Burger|Pommes|Eistee/);
    expect(lines[0]).not.toContain(base64(jpeg()).slice(0, 12));
  });
});

describe("answers of Claude that are no list of food", () => {
  it.each([
    ["no food on the photo", claudeMessage({ is_food: false, items: [] }), 422, "not_food"],
    ["only items without an amount", claudeMessage({ is_food: true, items: [{ ...burgerMeal.items[0], grams: 0 }] }), 422, "not_food"],
    ["a refusal", claudeMessage("", { content: [], stop_reason: "refusal", stop_details: { type: "refusal", category: "general_harms", explanation: null } }), 422, "refused"],
    ["a cut-off answer", claudeMessage('{"is_food": true, "items": [', { stop_reason: "max_tokens" }), 502, "server_error"],
    ["text that is not JSON", claudeMessage("Here is your meal: a burger."), 502, "server_error"],
    ["JSON of another shape", claudeMessage({ food: ["burger"] }), 502, "server_error"],
  ])("%s → %i %s, and the photo counts", async (_, message, status, code) => {
    const install = crypto.randomUUID();
    const claude = fakeAnthropic(message, claudeMessage(burgerMeal));
    const options = { anthropicFetch: claude.fetch, now: noon };
    const response = await send(photoRequest({ headers: { "X-Install-Id": install } }), options);
    expect(response.status).toBe(status);
    expect((await body(response)).error.code).toBe(code);
    // Claude answered, so it cost money: the next photo is the third of five.
    const next = await send(photoRequest({ headers: { "X-Install-Id": install } }), options);
    expect((await body(next)).remaining_today).toBe(3);
  });
});

describe("errors on the way to Claude", () => {
  it.each([
    ["overloaded (529)", apiError(529, "overloaded_error"), 503, "unavailable"],
    ["a server error (500)", apiError(500, "api_error"), 503, "unavailable"],
    ["a rate limit (429)", apiError(429, "rate_limit_error"), 503, "unavailable"],
    ["the Anthropic spend limit", apiError(429, "rate_limit_error", { error_code: "enforced_spend_limit_reached" }), 402, "budget_exhausted"],
    ["no credit left (402)", apiError(402, "billing_error"), 402, "budget_exhausted"],
    // Texts as in the Anthropic docs (rate limits → "Setting your own spend limit").
    ["the own spend limit (400)", apiError(400, "invalid_request_error", undefined, "You have reached your specified API usage limits. You will regain access on 2027-01-01 at 00:00 UTC."), 402, "budget_exhausted"],
    ["the own workspace limit (400)", apiError(400, "invalid_request_error", undefined, "You have reached your specified workspace API usage limits. You will regain access on 2027-01-01 at 00:00 UTC."), 402, "budget_exhausted"],
    ["an empty credit balance (400)", apiError(400, "invalid_request_error", undefined, "Your credit balance is too low to access the Anthropic API."), 402, "budget_exhausted"],
    ["a wrong API key (401)", apiError(401, "authentication_error"), 500, "server_error"],
    ["a request Claude rejects (400)", apiError(400, "invalid_request_error"), 500, "server_error"],
  ])("%s → %i %s, and the photo does not count", async (_, reply, status, code) => {
    const install = crypto.randomUUID();
    const failing = fakeAnthropic(reply);
    const response = await send(photoRequest({ headers: { "X-Install-Id": install } }), {
      anthropicFetch: failing.fetch,
      now: noon,
    });
    expect(response.status).toBe(status);
    expect((await body(response)).error.code).toBe(code);

    const ok = fakeAnthropic(claudeMessage(burgerMeal));
    const next = await send(photoRequest({ headers: { "X-Install-Id": install } }), {
      anthropicFetch: ok.fetch,
      now: noon,
    });
    expect((await body(next)).remaining_today).toBe(4);
  });

  it("tries once more when Anthropic is overloaded, not more", async () => {
    const claude = fakeAnthropic(apiError(529, "overloaded_error"), claudeMessage(burgerMeal));
    const response = await send(photoRequest(), { anthropicFetch: claude.fetch, now: noon });
    expect(response.status).toBe(200);
    expect(claude.sent).toHaveLength(2);

    const always = fakeAnthropic(apiError(529, "overloaded_error"));
    await send(photoRequest(), { anthropicFetch: always.fetch, now: noon });
    expect(always.sent).toHaveLength(2);
  });

  it("answers 503 when Anthropic cannot be reached", async () => {
    const offline = fakeAnthropic(() => Promise.reject(new TypeError("Network connection lost.")));
    const response = await send(photoRequest(), { anthropicFetch: offline.fetch, now: noon });
    expect(response.status).toBe(503);
    expect((await body(response)).error.code).toBe("unavailable");
  });

  it("gives up after the time limit with 504 and books the worst-case cost", async () => {
    const month = new Date("2027-02-10T10:00:00Z");
    const install = crypto.randomUUID();
    const slow = fakeAnthropic(neverAnswers);
    const response = await send(photoRequest({ headers: { "X-Install-Id": install } }), {
      anthropicFetch: slow.fetch,
      now: () => month,
      anthropicTimeoutMs: 50,
    });
    expect(response.status).toBe(504);
    expect((await body(response)).error.code).toBe("upstream_timeout");
    expect((await limiter().summary("2027-02")).spentUsd).toBeCloseTo(TIMEOUT_COST_USD, 6);

    const ok = fakeAnthropic(claudeMessage(burgerMeal));
    const next = await send(photoRequest({ headers: { "X-Install-Id": install } }), {
      anthropicFetch: ok.fetch,
      now: () => month,
    });
    expect((await body(next)).remaining_today).toBe(4);
  });
});

describe("limits and budget", () => {
  it("allows 5 photos per installation and day, then 429 daily_limit", async () => {
    const install = crypto.randomUUID();
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const options = { anthropicFetch: claude.fetch, now: noon };
    const remaining: number[] = [];
    for (let i = 0; i < 5; i++) {
      const response = await send(photoRequest({ headers: { "X-Install-Id": install } }), options);
      remaining.push((await body(response)).remaining_today);
    }
    expect(remaining).toEqual([4, 3, 2, 1, 0]);

    const sixth = await send(photoRequest({ headers: { "X-Install-Id": install } }), options);
    expect(sixth.status).toBe(429);
    expect((await body(sixth)).error).toMatchObject({ code: "daily_limit", limit: 5 });
    expect(claude.sent).toHaveLength(5);

    // Another installation is not affected.
    const other = await send(photoRequest(), options);
    expect(other.status).toBe(200);
  });

  it("counts the same id in upper case as the same installation", async () => {
    const install = crypto.randomUUID();
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const options = { anthropicFetch: claude.fetch, now: noon };
    await send(photoRequest({ headers: { "X-Install-Id": install } }), options);
    const upper = await send(photoRequest({ headers: { "X-Install-Id": install.toUpperCase() } }), options);
    expect((await body(upper)).remaining_today).toBe(3);
  });

  it("gives five new photos at midnight in Berlin", async () => {
    const install = crypto.randomUUID();
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const evening = { anthropicFetch: claude.fetch, now: () => new Date("2026-12-03T22:59:00Z") };
    for (let i = 0; i < 5; i++) {
      await send(photoRequest({ headers: { "X-Install-Id": install } }), evening);
    }
    const lateEvening = await send(photoRequest({ headers: { "X-Install-Id": install } }), evening);
    expect(lateEvening.status).toBe(429);
    // 23:00 UTC = 00:00 in Berlin (winter time).
    const midnight = { anthropicFetch: claude.fetch, now: () => new Date("2026-12-03T23:00:00Z") };
    const nextDay = await send(photoRequest({ headers: { "X-Install-Id": install } }), midnight);
    expect((await body(nextDay)).remaining_today).toBe(4);
  });

  it("caps photos per IP address (an IPv6 /64 counts as one)", async () => {
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const options = {
      anthropicFetch: claude.fetch,
      now: noon,
      env: { DAILY_LIMIT_PER_IP: "2" as Env["DAILY_LIMIT_PER_IP"] },
    };
    const ips = ["2001:db8:1:2::1", "2001:db8:1:2:aaaa::9", "2001:0db8:0001:0002:ffff::1"];
    const statuses: number[] = [];
    for (const ip of ips) {
      const response = await send(photoRequest({ headers: { "CF-Connecting-IP": ip } }), options);
      statuses.push(response.status);
      if (response.status === 429) {
        expect((await body(response)).error.code).toBe("ip_limit");
      }
    }
    expect(statuses).toEqual([200, 200, 429]);
    // Another network is fine.
    const other = await send(photoRequest({ headers: { "CF-Connecting-IP": "2001:db8:1:3::1" } }), options);
    expect(other.status).toBe(200);
  });

  it("refuses with 402 when the month's budget is spent, without calling Claude", async () => {
    const now = new Date("2027-03-05T10:00:00Z");
    await limiter().settle({
      day: "2027-03-05",
      month: "2027-03",
      counterKey: "install:test",
      ipKey: null,
      deviceKey: "test",
      freeTaken: false,
      counted: true,
      costUsd: 21,
    });
    const claude = fakeAnthropic(claudeMessage(burgerMeal));
    const response = await send(photoRequest(), { anthropicFetch: claude.fetch, now: () => now });
    expect(response.status).toBe(402);
    expect((await body(response)).error.code).toBe("budget_exhausted");
    expect(claude.sent).toHaveLength(0);

    // A higher budget lets it through again; next month starts at 0.
    const higher = await send(photoRequest(), {
      anthropicFetch: claude.fetch,
      now: () => now,
      env: { MONTHLY_BUDGET_USD: "30" as Env["MONTHLY_BUDGET_USD"] },
    });
    expect(higher.status).toBe(200);
    const april = await send(photoRequest(), {
      anthropicFetch: claude.fetch,
      now: () => new Date("2027-04-01T10:00:00Z"),
    });
    expect(april.status).toBe(200);
  });

  it("counts every attempt of a refusal fallback in the cost", async () => {
    const month = new Date("2027-05-02T10:00:00Z");
    const claude = fakeAnthropic(
      claudeMessage(burgerMeal, {
        model: "claude-sonnet-5",
        content: [
          { type: "fallback", from: { model: "claude-sonnet-5-5" }, to: { model: "claude-sonnet-5" } },
          { type: "text", text: JSON.stringify(burgerMeal) },
        ],
        usage: {
          input_tokens: 1800,
          output_tokens: 500,
          cache_creation_input_tokens: 0,
          cache_read_input_tokens: 0,
          iterations: [
            { type: "message", model: "claude-sonnet-5-5", input_tokens: 1800, output_tokens: 100, cache_creation_input_tokens: 0, cache_read_input_tokens: 0, cache_creation: null },
            { type: "fallback_message", model: "claude-sonnet-5", input_tokens: 1800, output_tokens: 500, cache_creation_input_tokens: 0, cache_read_input_tokens: 0, cache_creation: null },
          ],
        },
      }),
    );
    const response = await send(photoRequest(), { anthropicFetch: claude.fetch, now: () => month });
    expect(response.status).toBe(200);
    // (1,800 + 1,800) × $0.10 + (100 + 500) × $0.50, per million.
    expect((await limiter().summary("2027-05")).spentUsd).toBeCloseTo(0.00066, 8);
  });
});

function base64(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes));
}
