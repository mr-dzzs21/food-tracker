import { describe, expect, it } from "vitest";

import {
  cleanFood,
  cleanItem,
  estimateUserText,
  readAnswer,
  readEstimate,
  toBase64,
} from "../src/claude";
import { costUsd } from "../src/cost";
import {
  berlinDay,
  nextBerlinMidnight,
  ipKey,
  ipv6Prefix64,
  languageOf,
  normalizeQuery,
  readQuery,
  readSettings,
} from "../src/index";
import { boerekFoods, burgerMeal, claudeMessage, testEnv } from "./helpers";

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

  it("keeps where the food is on the photo, within 0 to 1", () => {
    expect(cleanItem({ ...burger, x: 0.42, y: 0.618 })).toMatchObject({ x: 0.42, y: 0.618 });
    expect(cleanItem({ ...burger, x: 1.4, y: -0.2 })).toMatchObject({ x: 1, y: 0 });
    expect(cleanItem({ ...burger, x: 0.33333, y: 0.5 })).toMatchObject({ x: 0.333 });
  });

  it("leaves the position out unless both numbers are there", () => {
    expect(cleanItem({ ...burger, x: 0.5 })).not.toHaveProperty("x");
    expect(cleanItem({ ...burger, x: 0.5, y: "oben" })).not.toHaveProperty("y");
    expect(cleanItem(burger)).not.toHaveProperty("x");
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

describe("cleanFood", () => {
  const boerek = boerekFoods.foods[0]!;

  it("keeps a valid food as it is", () => {
    expect(cleanFood(boerek, "de")).toEqual(boerek);
  });

  it("drops foods without a name or without kcal", () => {
    expect(cleanFood({ ...boerek, name: " \n " }, "de")).toBeNull();
    expect(cleanFood({ ...boerek, per_100: { ...boerek.per_100, kcal: "280" } }, "de")).toBeNull();
    expect(cleanFood({ ...boerek, per_100: { ...boerek.per_100, kcal: -1 } }, "de")).toBeNull();
    expect(cleanFood({ ...boerek, per_100: { ...boerek.per_100, kcal: Number.NaN } }, "de")).toBeNull();
    expect(cleanFood({ ...boerek, per_100: null }, "de")).toBeNull();
    expect(cleanFood("Börekstange", "de")).toBeNull();
  });

  it("keeps 0 kcal, for water or tea", () => {
    const water = { name: "Mineralwasser", portion_name: "1 Glas", grams: 250, is_liquid: true, per_100: { kcal: 0, protein: 0, carbs: 0, sugar: 0, fat: 0, salt: 0.01 } };
    expect(cleanFood(water, "de")).toEqual(water);
  });

  it("puts numbers into sensible bounds, and the sugar into the carbs", () => {
    const food = cleanFood(
      {
        ...boerek,
        name: "  Börek-\n stange ",
        portion_name: " 1\tStück ",
        grams: 90.6,
        per_100: { kcal: 1200.4, protein: -2, carbs: 20.04, sugar: 35, fat: 15.06, salt: 1.234 },
      },
      "de",
    )!;
    expect(food.name).toBe("Börek- stange");
    expect(food.portion_name).toBe("1 Stück");
    expect(food.grams).toBe(91);
    expect(food.per_100).toEqual({ kcal: 900, protein: 0, carbs: 20, sugar: 20, fat: 15.1, salt: 1.23 });
    expect(cleanFood({ ...boerek, grams: 0.2 }, "de")!.grams).toBe(1);
    expect(cleanFood({ ...boerek, grams: 99_999 }, "de")!.grams).toBe(5000);
  });

  it("falls back to a default portion, or to 100 g / 100 ml without a size", () => {
    expect(cleanFood({ ...boerek, portion_name: "  " }, "de")).toMatchObject({ portion_name: "1 Portion", grams: 90 });
    expect(cleanFood({ ...boerek, portion_name: 3 }, "en")).toMatchObject({ portion_name: "1 serving", grams: 90 });
    expect(cleanFood({ ...boerek, grams: 0 }, "de")).toMatchObject({ portion_name: "100 g", grams: 100 });
    expect(cleanFood({ ...boerek, grams: null, is_liquid: true }, "de")).toMatchObject({
      portion_name: "100 ml",
      grams: 100,
      is_liquid: true,
    });
  });
});

describe("readEstimate", () => {
  const boerek = boerekFoods.foods[0]!;

  it("keeps at most 6 foods and no name twice", () => {
    const variants = Array.from({ length: 10 }, (_, i) => ({ ...boerek, name: `Variante ${i}` }));
    const message = claudeMessage({ is_food: true, foods: [boerek, { ...boerek, name: "börekstange MIT käse" }, ...variants] });
    const outcome = readEstimate(message as never, "de");
    expect(outcome.type === "foods" && outcome.foods.map((food) => food.name)).toEqual([
      "Börekstange mit Käse",
      "Variante 0",
      "Variante 1",
      "Variante 2",
      "Variante 3",
      "Variante 4",
    ]);
  });

  it("is unusable without a usable food, and not_food only when Claude says so", () => {
    const empty = readEstimate(claudeMessage({ is_food: true, foods: [{ name: "" }] }) as never, "de");
    expect(empty).toMatchObject({ type: "bad_output", reason: "no usable food" });
    const notFood = readEstimate(claudeMessage({ is_food: false, foods: [boerek] }) as never, "de");
    expect(notFood.type).toBe("not_food");
  });

  it("puts the search term into the user turn as one JSON string", () => {
    expect(estimateUserText('Pizza" und \\', "de")).toBe(
      'Search term: "Pizza\\" und \\\\"\n\nWrite the names and portion names in German.',
    );
  });
});

describe("search terms", () => {
  it("are normalized: NFC, trimmed, one space", () => {
    expect(normalizeQuery("  Bo\u0308rek \t\n  stange ")).toBe("B\u00f6rek stange");
    expect(normalizeQuery("Ei")).toBe("Ei");
  });

  it("have 2 to 60 characters, counted as characters", () => {
    expect(normalizeQuery("E")).toBeNull();
    expect(normalizeQuery("  E  ")).toBeNull();
    expect(normalizeQuery("a".repeat(60))).toBe("a".repeat(60));
    expect(normalizeQuery("a".repeat(61))).toBeNull();
    // 60 × "ö" written as o + combining diaeresis: 120 before NFC, 60 after.
    expect(normalizeQuery("o\u0308".repeat(60))).toBe("\u00f6".repeat(60));
  });

  it("have no control characters and no broken Unicode", () => {
    for (const bad of ["Börek\u0000", "Bö\u0007rek", "Börek\u007f", "Börek\u009b", "Börek\ud800"]) {
      expect(normalizeQuery(bad)).toBeNull();
    }
  });

  it("come only as {\"query\": \"…\"}", () => {
    const utf8 = (text: string) => new TextEncoder().encode(text);
    expect(readQuery(utf8('{"query": " Börekstange "}'))).toBe("Börekstange");
    expect(readQuery(utf8('{"query": "Brezel", "other": 1}'))).toBe("Brezel");
    for (const bad of ["", "Brezel", '"Brezel"', '["Brezel"]', "null", '{"query": 5}', '{"q": "Brezel"}']) {
      expect(readQuery(utf8(bad))).toBeNull();
    }
    expect(readQuery(new Uint8Array([0x7b, 0x22, 0xff, 0x22, 0x7d]))).toBeNull();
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
    // Claude Haiku 5.5 prices per million tokens.
    expect(cost).toBeCloseTo(0.1 + 0.5 + 0.125 + 0.01, 9);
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

  it("resets Berlin quotas after the short and long daylight-saving days", () => {
    expect(nextBerlinMidnight(new Date("2026-03-28T23:00:00Z"))).toBe("2026-03-29T22:00:00.000Z");
    expect(nextBerlinMidnight(new Date("2026-10-24T22:00:00Z"))).toBe("2026-10-25T23:00:00.000Z");
  });

  it("reduces IPv6 addresses to their /64 network", () => {
    expect(ipv6Prefix64("2001:db8:1:2::1")).toBe("2001:0db8:0001:0002");
    expect(ipv6Prefix64("2001:DB8:1:2:3:4:5:6")).toBe("2001:0db8:0001:0002");
    expect(ipv6Prefix64("2001:db8::1")).toBe("2001:0db8:0000:0000");
    expect(ipv6Prefix64("::1")).toBe("0000:0000:0000:0000");
  });

  it("hashes IP addresses with a secret, so they cannot be computed back", async () => {
    const key = await ipKey("203.0.113.7", "2026-12-12", "", "secret-a");
    expect(key).toMatch(/^[0-9a-f]{64}$/);
    // Same address, day and secret: same counter.
    expect(await ipKey("203.0.113.7", "2026-12-12", "", "secret-a")).toBe(key);
    // Without the secret the old plain hash would match; it must not.
    const plain = [...new Uint8Array(await crypto.subtle.digest(
      "SHA-256", new TextEncoder().encode("ip:2026-12-12:203.0.113.7"),
    ))].map((byte) => byte.toString(16).padStart(2, "0")).join("");
    expect(key).not.toBe(plain);
    expect(await ipKey("203.0.113.7", "2026-12-12", "", "secret-b")).not.toBe(key);
    expect(await ipKey("203.0.113.7", "2026-12-13", "", "secret-a")).not.toBe(key);
    expect(await ipKey("203.0.113.7", "2026-12-12", "estimate-", "secret-a")).not.toBe(key);
    // IPv6: one counter per /64 network.
    expect(await ipKey("2001:db8:1:2::1", "2026-12-12", "", "s")).toBe(
      await ipKey("2001:db8:1:2:aaaa::9", "2026-12-12", "", "s"),
    );
    // No address or no secret: nothing is counted per network.
    expect(await ipKey(null, "2026-12-12", "", "s")).toBeNull();
    expect(await ipKey("203.0.113.7", "2026-12-12", "", undefined)).toBeNull();
  });

  it("reads the settings of wrangler.jsonc and rejects wrong ones", () => {
    expect(readSettings(testEnv)).toEqual({
      effort: "medium",
      thinking: "adaptive",
      installLimit: 5,
      ipLimit: 30,
      estimateInstallLimit: 20,
      estimateIpLimit: 60,
      recipeInstallLimit: 5,
      recipeIpLimit: 20,
      budgetUsd: 21,
      bundleId: "com.diyarkaymaz.foodTracker",
      productIds: new Set(["mealtrack.pro.yearly", "mealtrack.pro.monthly"]),
      // wrangler.jsonc says 10; the tests run with more (vitest.config.ts).
      freeActions: 1_000_000,
      proPhotoLimit: 10,
      proEstimateLimit: 10,
      proRecipeLimit: 3,
    });
    expect(readSettings({ ...testEnv, FREE_AI_ACTIONS: "10" } as unknown as Env)?.freeActions).toBe(10);
    expect(readSettings({ ...testEnv, FREE_AI_ACTIONS: "0" } as unknown as Env)?.freeActions).toBe(0);
    for (const wrong of [
      { EFFORT: "xhigh" },
      { THINKING: "between_tools" },
      { DAILY_LIMIT_PER_INSTALL: "0" },
      { DAILY_LIMIT_PER_IP: "-1" },
      { DAILY_ESTIMATES_PER_INSTALL: "0" },
      { DAILY_ESTIMATES_PER_INSTALL: "2.5" },
      { DAILY_ESTIMATES_PER_IP: "-1" },
      { DAILY_ESTIMATES_PER_IP: "many" },
      { DAILY_RECIPES_PER_INSTALL: "0" },
      { DAILY_RECIPES_PER_IP: "-1" },
      { MONTHLY_BUDGET_USD: "twenty" },
      { BUNDLE_ID: "" },
      { BUNDLE_ID: "com.example/../x" },
      { PRO_PRODUCT_IDS: "" },
      { PRO_PRODUCT_IDS: " , " },
      { FREE_AI_ACTIONS: "-1" },
      { FREE_AI_ACTIONS: "ten" },
      { PRO_DAILY_PHOTOS: "0" },
      { PRO_DAILY_ESTIMATES: "1.5" },
      { PRO_DAILY_RECIPES: "" },
    ]) {
      expect(readSettings({ ...testEnv, ...wrong } as Env)).toBeNull();
    }
  });
});
