// POST /v1/label-reading ("Foto vom Etikett"): the nutrition table on a
// photo of a package. It shares checks, limits and budget with meal photos.

import { describe, expect, it } from "vitest";

import {
  cleanLabel,
  LABEL_MAX_TOKENS,
  LABEL_SCHEMA,
  LABEL_SYSTEM_PROMPT,
  MODEL,
} from "../src/claude";
import {
  barLabel,
  body,
  burgerMeal,
  claudeMessage,
  fakeAnthropic,
  jpeg,
  labelRequest,
  photoRequest,
  send,
} from "./helpers";

/** 1 December 2026, 12:00 in Berlin. */
const noon = () => new Date("2026-12-01T11:00:00Z");

describe("a photo of a nutrition table", () => {
  it("answers the values as read, null where nothing is printed, and the photos left", async () => {
    const claude = fakeAnthropic(claudeMessage(barLabel));
    const response = await send(labelRequest(), { anthropicFetch: claude.fetch, now: noon });
    expect(response.status).toBe(200);
    expect(response.headers.get("Cache-Control")).toBe("no-store");
    const { is_label: _, ...label } = barLabel;
    expect(await body(response)).toEqual({ label, remaining_today: 4, free_left: 999_999 });
  });

  it("sends Claude the photo, the label prompt and its schema", async () => {
    const claude = fakeAnthropic(claudeMessage(barLabel));
    const photo = jpeg(200);
    await send(labelRequest({ body: photo, headers: { "Accept-Language": "en" } }), {
      anthropicFetch: claude.fetch,
      now: noon,
    });

    const [sent] = claude.sent;
    // Claude Haiku 5.5 has no server-side refusal fallback: no beta header.
    expect(sent!.headers.get("anthropic-beta")).toBeNull();
    const request = sent!.body;
    expect(request.model).toBe(MODEL);
    expect(request.max_tokens).toBe(LABEL_MAX_TOKENS);
    expect(request).not.toHaveProperty("fallbacks");
    expect(request.system).toBe(LABEL_SYSTEM_PROMPT);
    expect(request.output_config.format).toEqual({ type: "json_schema", schema: LABEL_SCHEMA });
    expect(request).not.toHaveProperty("tool_choice");
    const [image, text] = request.messages[0].content;
    expect(image.source.media_type).toBe("image/jpeg");
    expect(image.source.data).toBe(btoa(String.fromCharCode(...photo)));
    expect(text).toEqual({ type: "text", text: "Write the portion name in English." });
  });

  it("checks the request like a meal photo", async () => {
    const claude = fakeAnthropic(claudeMessage(barLabel));
    const options = { anthropicFetch: claude.fetch, now: noon };
    const notJpeg = await send(labelRequest({ body: "hello" }), options);
    expect(notJpeg.status).toBe(400);
    const json = await send(labelRequest({ headers: { "Content-Type": "application/json" } }), options);
    expect(json.status).toBe(400);
    const get = await send(labelRequest({ method: "GET", body: null }), options);
    expect(get.status).toBe(405);
    expect(claude.sent).toHaveLength(0);
  });
});

describe("answers of Claude that are no usable table", () => {
  it.each([
    ["no table on the photo", claudeMessage({ ...barLabel, is_label: false }), 422, "not_food"],
    ["a table without energy", claudeMessage({ ...barLabel, per_100: { ...barLabel.per_100, kcal: null } }), 422, "not_food"],
    ["a refusal", claudeMessage("", { content: [], stop_reason: "refusal", stop_details: { type: "refusal", category: "general_harms", explanation: null } }), 422, "refused"],
    ["a cut-off answer", claudeMessage('{"is_label": true, "name": "', { stop_reason: "max_tokens" }), 502, "server_error"],
    ["JSON of another shape", claudeMessage({ table: [] }), 502, "server_error"],
  ])("%s → %i %s, and the photo counts", async (_, message, status, code) => {
    const install = crypto.randomUUID();
    const claude = fakeAnthropic(message, claudeMessage(barLabel));
    const options = { anthropicFetch: claude.fetch, now: noon };
    const response = await send(labelRequest({ headers: { "X-Install-Id": install } }), options);
    expect(response.status).toBe(status);
    expect((await body(response)).error.code).toBe(code);
    const next = await send(labelRequest({ headers: { "X-Install-Id": install } }), options);
    expect((await body(next)).remaining_today).toBe(3);
  });
});

describe("limits", () => {
  it("label and meal photos share the 5 photos per day", async () => {
    const install = crypto.randomUUID();
    const headers = { "X-Install-Id": install };
    const meal = fakeAnthropic(claudeMessage(burgerMeal));
    const label = fakeAnthropic(claudeMessage(barLabel));
    const remaining: number[] = [];
    for (let i = 0; i < 5; i++) {
      const response =
        i % 2 === 0
          ? await send(photoRequest({ headers }), { anthropicFetch: meal.fetch, now: noon })
          : await send(labelRequest({ headers }), { anthropicFetch: label.fetch, now: noon });
      remaining.push((await body(response)).remaining_today);
    }
    expect(remaining).toEqual([4, 3, 2, 1, 0]);

    const sixth = await send(labelRequest({ headers }), { anthropicFetch: label.fetch, now: noon });
    expect(sixth.status).toBe(429);
    expect((await body(sixth)).error).toMatchObject({ code: "daily_limit", limit: 5 });
  });
});

describe("cleanLabel", () => {
  it("keeps printed values and null for missing ones", () => {
    const { is_label: _, ...label } = barLabel;
    expect(cleanLabel(barLabel)).toEqual(label);
  });

  it("puts numbers into bounds: sugar within carbs, saturates within fat", () => {
    const label = cleanLabel({
      ...barLabel,
      name: "  Riegel \n Schoko ",
      per_100: { ...barLabel.per_100, kcal: 1234.4, sugar: 70, saturated_fat: 20, salt: 0.4567, protein: -1 },
    })!;
    expect(label.name).toBe("Riegel Schoko");
    expect(label.per_100).toMatchObject({ kcal: 900, sugar: 58, saturated_fat: 17, salt: 0.46, protein: null });
  });

  it("drops a portion without a size; null without energy", () => {
    expect(cleanLabel({ ...barLabel, portion_grams: null })).toMatchObject({ portion_grams: null, portion_name: "" });
    expect(cleanLabel({ ...barLabel, portion_grams: 0 })).toMatchObject({ portion_grams: null, portion_name: "" });
    expect(cleanLabel({ ...barLabel, per_100: { ...barLabel.per_100, kcal: -5 } })).toBeNull();
    expect(cleanLabel({ ...barLabel, per_100: "432 kcal" })).toBeNull();
  });
});
