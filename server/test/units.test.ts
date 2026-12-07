import { describe, expect, it } from "vitest";

import { cleanItem, readAnswer, toBase64 } from "../src/claude";
import { costUsd } from "../src/cost";
import { berlinDay, ipv6Prefix64, languageOf, readSettings } from "../src/index";
import { burgerMeal, claudeMessage, testEnv } from "./helpers";

describe("cleanItem", () => {
  const burger = burgerMeal.items[0]!;

  it("keeps a valid item as it is", () => {
    expect(cleanItem(burger)).toEqual(burger);
  });

  it("drops items without a name or an amount", () => {
    expect(cleanItem({ ...burger, name: "  " })).toBeNull();
    expect(cleanItem({ ...burger, grams: 0 })).toBeNull();
    expect(cleanItem({ ...burger, grams: -5 })).toBeNull();
    expect(cleanItem({ ...burger, grams: "200" })).toBeNull();
    expect(cleanItem("Burger")).toBeNull();
  });

  it("puts numbers into sensible bounds", () => {
    const item = cleanItem({
      ...burger,
      name: "  Chicken-\n Burger ",
      grams: 220.4,
      min_grams: 250,
      max_grams: 9000,
      per_100: { kcal: 1200, protein: -3, carbs: 130, sugar: 4.44, fat: 11.06, salt: 1.234 },
    })!;
    expect(item.name).toBe("Chicken- Burger");
    expect(item.grams).toBe(220);
    expect(item.min_grams).toBe(220);
    expect(item.max_grams).toBe(5000);
    expect(item.per_100).toEqual({ kcal: 900, protein: 0, carbs: 100, sugar: 4.4, fat: 11.1, salt: 1.23 });
  });

  it("uses safe defaults for unexpected values", () => {
    const item = cleanItem({ name: "Apfel", grams: 150, kind: "fruit", confidence: "sure" })!;
    expect(item).toMatchObject({
      kind: "food",
      confidence: "low",
      is_liquid: false,
      min_grams: 150,
      max_grams: 150,
      per_100: { kcal: 0, protein: 0, carbs: 0, sugar: 0, fat: 0, salt: 0 },
    });
  });
});

describe("readAnswer", () => {
  it("keeps at most 15 items", () => {
    const items = Array.from({ length: 20 }, (_, i) => ({ ...burgerMeal.items[1]!, name: `Item ${i}` }));
    const outcome = readAnswer(claudeMessage({ is_food: true, items }) as never);
    expect(outcome.type === "items" && outcome.items.length).toBe(15);
  });
});

describe("costUsd", () => {
  it("prices input, output and cache tokens", () => {
    const cost = costUsd({
      input_tokens: 1_000_000,
      output_tokens: 1_000_000,
      cache_creation_input_tokens: 1_000_000,
      cache_read_input_tokens: 1_000_000,
    } as never);
    expect(cost).toBeCloseTo(2 + 10 + 2.5 + 0.1, 9);
  });
});

describe("helpers", () => {
  it("encodes base64 like btoa, also for large photos", () => {
    const bytes = new Uint8Array(100_000).map((_, i) => i % 256);
    let binary = "";
    for (const byte of bytes) binary += String.fromCharCode(byte);
    expect(toBase64(bytes)).toBe(btoa(binary));
  });

  it("reads the language of the app", () => {
    expect(languageOf("en")).toBe("en");
    expect(languageOf("en-US,de;q=0.8")).toBe("en");
    expect(languageOf("de")).toBe("de");
    expect(languageOf("fr")).toBe("de");
    expect(languageOf(null)).toBe("de");
  });

  it("knows the day in Berlin, also in summer time", () => {
    expect(berlinDay(new Date("2026-12-01T22:59:59Z"))).toBe("2026-12-01");
    expect(berlinDay(new Date("2026-12-01T23:00:00Z"))).toBe("2026-12-02");
    expect(berlinDay(new Date("2027-07-01T21:59:59Z"))).toBe("2027-07-01");
    expect(berlinDay(new Date("2027-07-01T22:00:00Z"))).toBe("2027-07-02");
  });

  it("reduces IPv6 addresses to their /64 network", () => {
    expect(ipv6Prefix64("2001:db8:1:2::1")).toBe("2001:0db8:0001:0002");
    expect(ipv6Prefix64("2001:DB8:1:2:3:4:5:6")).toBe("2001:0db8:0001:0002");
    expect(ipv6Prefix64("2001:db8::1")).toBe("2001:0db8:0000:0000");
    expect(ipv6Prefix64("::1")).toBe("0000:0000:0000:0000");
  });

  it("reads the settings of wrangler.jsonc and rejects wrong ones", () => {
    expect(readSettings(testEnv)).toEqual({
      effort: "low",
      thinking: "adaptive",
      installLimit: 5,
      ipLimit: 30,
      budgetUsd: 21,
    });
    for (const wrong of [
      { EFFORT: "xhigh" },
      { THINKING: "disabled" },
      { DAILY_LIMIT_PER_INSTALL: "0" },
      { DAILY_LIMIT_PER_IP: "-1" },
      { MONTHLY_BUDGET_USD: "twenty" },
    ]) {
      expect(readSettings({ ...testEnv, ...wrong } as Env)).toBeNull();
    }
  });
});
