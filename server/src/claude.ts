// Asking Claude what is on a meal photo, and checking its answer.
//
// One Messages API request per photo: the photo as an image block, a fixed
// system prompt and structured outputs (a JSON schema the answer must
// follow). Nothing here is stored or logged – only the token counts leave
// this file (see cost.ts).

import type Anthropic from "@anthropic-ai/sdk";

/** The model the owner chose (docs/KI-FOTO.md). */
export const MODEL = "claude-sonnet-5-5";

/**
 * Upper limit for thinking plus the JSON answer. The answer for a full
 * table is about 1,000 tokens; the rest leaves room for short thinking. It
 * also caps the cost of one photo (4,096 × $10 per million ≈ 4 cents).
 */
export const MAX_TOKENS = 4096;

/** Server → Anthropic: at most 25 s in total, including one retry. */
export const ANTHROPIC_TIMEOUT_MS = 25_000;

/**
 * Server-side refusal fallback: if Claude's safety classifiers decline a
 * photo, Anthropic re-runs it on its recommended fallback model within the
 * same request ("default" routes by refusal category). Food photos should
 * practically never trigger this; without it a decline simply ends as 422.
 */
export const FALLBACK_BETA = "server-side-fallback-2026-07-01";

/** How much the model may think. `between_tools` = no thinking at all. */
export type Effort = "low" | "medium" | "high";
export type Thinking = "adaptive" | "between_tools";

/** The languages the app is translated into. */
export type Language = "de" | "en";

/**
 * Never changes between requests (the language goes into the user turn), so
 * prompt caching could be switched on later without touching it.
 */
export const SYSTEM_PROMPT = `You estimate what is on a meal photo for a calorie-tracking app. People photograph their own food or drink; they check and correct every suggestion before anything is logged.

List everything to eat or drink that is visible. If the photo shows several plates or portions, include all of them; identical things become one item with the total amount.

For each item:
- name: the short everyday name a German food database would use, in the language the request asks for, for example "Pommes frites", "Gewürzgurke", "Eistee", "Apfel". Name the kind of food, never a brand or a restaurant.
- kind: "dish" for a composed item a person logs as one thing (burger, pizza, lasagne, döner, sandwich, filled wrap); "food" for a single food or drink, including plain sides such as fries, rice, bread or a sauce served separately.
- grams: the edible amount in grams, without bones, peel, packaging or plate; for drinks the volume in ml with is_liquid true. min_grams and max_grams give a realistic range around it.
- confidence: how sure you are about both what it is and how much there is.
- per_100: your estimate of kcal, and of protein, carbs, sugar, fat and salt in grams, per 100 g (per 100 ml for drinks) of the item as served.

Judge sizes from plates, cutlery, hands and packages. Leave out garnish too small to matter. If there is nothing to eat or drink on the photo, set is_food to false and return no items.`;

const LANGUAGE_NAMES: Record<Language, string> = {
  de: "German",
  en: "English",
};

const NUMBER = { type: "number" } as const;

/**
 * The answer's shape. Structured outputs guarantee it, but number limits
 * (`minimum`, …) are not supported there, so [cleanItem] checks them.
 */
export const OUTPUT_SCHEMA = {
  type: "object",
  properties: {
    is_food: { type: "boolean" },
    items: {
      type: "array",
      items: {
        type: "object",
        properties: {
          name: { type: "string" },
          kind: { type: "string", enum: ["food", "dish"] },
          is_liquid: { type: "boolean" },
          grams: NUMBER,
          min_grams: NUMBER,
          max_grams: NUMBER,
          confidence: { type: "string", enum: ["low", "medium", "high"] },
          per_100: {
            type: "object",
            properties: {
              kcal: NUMBER,
              protein: NUMBER,
              carbs: NUMBER,
              sugar: NUMBER,
              fat: NUMBER,
              salt: NUMBER,
            },
            required: ["kcal", "protein", "carbs", "sugar", "fat", "salt"],
            additionalProperties: false,
          },
        },
        required: [
          "name",
          "kind",
          "is_liquid",
          "grams",
          "min_grams",
          "max_grams",
          "confidence",
          "per_100",
        ],
        additionalProperties: false,
      },
    },
  },
  required: ["is_food", "items"],
  additionalProperties: false,
} as const;

/** Per 100 g (or 100 ml): the AI's estimate, used for dishes. */
export interface Per100 {
  kcal: number;
  protein: number;
  carbs: number;
  sugar: number;
  fat: number;
  salt: number;
}

/** One item of the answer the app gets (docs/KI-FOTO.md, "Antwort 200"). */
export interface MealItem {
  name: string;
  kind: "food" | "dish";
  grams: number;
  min_grams: number;
  max_grams: number;
  confidence: "low" | "medium" | "high";
  is_liquid: boolean;
  per_100: Per100;
}

/** What Claude's answer means for the app. `usage` is what it cost. */
export type ClaudeOutcome =
  | { type: "items"; items: MealItem[]; usage: Anthropic.Beta.BetaUsage }
  | { type: "not_food"; usage: Anthropic.Beta.BetaUsage }
  | { type: "refused"; usage: Anthropic.Beta.BetaUsage }
  /** Cut off (`max_tokens`) or not the agreed JSON: a server error. */
  | { type: "bad_output"; reason: string; usage: Anthropic.Beta.BetaUsage };

export interface RecognizeOptions {
  language: Language;
  effort: Effort;
  thinking: Thinking;
  /** Aborts the request (the 25 s limit over both tries). */
  signal: AbortSignal;
  /** Time limit of one try in ms (tests use a short one). */
  timeoutMs?: number;
}

/**
 * Sends the photo to Claude. Errors of the API (rate limits, overload,
 * timeouts, …) are thrown as the SDK's error classes; index.ts turns them
 * into answers for the app.
 */
export async function recognizeMeal(
  client: Anthropic,
  jpeg: Uint8Array,
  options: RecognizeOptions,
): Promise<ClaudeOutcome> {
  const response = await client.beta.messages.create(
    {
      model: MODEL,
      max_tokens: MAX_TOKENS,
      betas: [FALLBACK_BETA],
      fallbacks: "default",
      system: SYSTEM_PROMPT,
      // Adaptive thinking is the model's default (no `thinking` field);
      // `between_tools` switches thinking off (allowed up to effort high).
      ...(options.thinking === "between_tools"
        ? { thinking: { type: "between_tools" as const } }
        : {}),
      output_config: {
        effort: options.effort,
        format: { type: "json_schema", schema: OUTPUT_SCHEMA },
      },
      messages: [
        {
          role: "user",
          content: [
            {
              type: "image",
              source: {
                type: "base64",
                media_type: "image/jpeg",
                data: toBase64(jpeg),
              },
            },
            {
              type: "text",
              text: `Write the names in ${LANGUAGE_NAMES[options.language]}.`,
            },
          ],
        },
      ],
    },
    {
      signal: options.signal,
      timeout: options.timeoutMs ?? ANTHROPIC_TIMEOUT_MS,
      // One retry for overload or a dropped connection; the signal keeps
      // both tries together within 25 s.
      maxRetries: 1,
    },
  );
  return readAnswer(response);
}

/** Turns a finished response into an outcome. Never throws. */
export function readAnswer(response: Anthropic.Beta.BetaMessage): ClaudeOutcome {
  const usage = response.usage;
  // The stop reason first: a refused or cut-off answer is not valid JSON.
  switch (response.stop_reason) {
    case "refusal":
      return { type: "refused", usage };
    case "end_turn":
      break;
    default:
      return {
        type: "bad_output",
        reason: `stop_reason ${response.stop_reason}`,
        usage,
      };
  }
  // Read blocks by type: thinking (or fallback) blocks can come first.
  const text = response.content
    .flatMap((block) => (block.type === "text" ? [block.text] : []))
    .join("");
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch {
    return { type: "bad_output", reason: "invalid JSON", usage };
  }
  if (!isRecord(data) || typeof data.is_food !== "boolean" || !Array.isArray(data.items)) {
    return { type: "bad_output", reason: "unexpected JSON", usage };
  }
  if (!data.is_food) return { type: "not_food", usage };
  const items = data.items
    .slice(0, MAX_ITEMS)
    .map(cleanItem)
    .filter((item): item is MealItem => item !== null);
  if (items.length === 0) return { type: "not_food", usage };
  return { type: "items", items, usage };
}

/** More rows than this would not fit one plate (or one review screen). */
const MAX_ITEMS = 15;

/** Nobody eats more than this from one plate (g) or drinks it from one glass (ml). */
const MAX_GRAMS = 5000;

/**
 * Checks one item and puts its numbers into sensible bounds, because the
 * JSON schema cannot (no `minimum`/`maximum` in structured outputs).
 * `null` for an item without a name or without an amount.
 */
export function cleanItem(raw: unknown): MealItem | null {
  if (!isRecord(raw)) return null;
  const name =
    typeof raw.name === "string" ? raw.name.replace(/\s+/g, " ").trim().slice(0, 60) : "";
  const grams = finite(raw.grams);
  if (name === "" || grams === null || grams <= 0) return null;
  const amount = Math.max(1, Math.round(Math.min(grams, MAX_GRAMS)));
  const min = finite(raw.min_grams);
  const max = finite(raw.max_grams);
  const per100 = isRecord(raw.per_100) ? raw.per_100 : {};
  return {
    name,
    kind: raw.kind === "dish" ? "dish" : "food",
    grams: amount,
    min_grams: min === null ? amount : Math.round(clamp(min, 0, amount)),
    max_grams: max === null ? amount : Math.round(clamp(max, amount, MAX_GRAMS)),
    confidence:
      raw.confidence === "high" || raw.confidence === "medium" ? raw.confidence : "low",
    is_liquid: raw.is_liquid === true,
    per_100: {
      kcal: Math.round(clamp(finite(per100.kcal) ?? 0, 0, 900)),
      protein: round(clamp(finite(per100.protein) ?? 0, 0, 100), 1),
      carbs: round(clamp(finite(per100.carbs) ?? 0, 0, 100), 1),
      sugar: round(clamp(finite(per100.sugar) ?? 0, 0, 100), 1),
      fat: round(clamp(finite(per100.fat) ?? 0, 0, 100), 1),
      salt: round(clamp(finite(per100.salt) ?? 0, 0, 100), 2),
    },
  };
}

/** The image as base64, in pieces (a long argument list would overflow). */
export function toBase64(bytes: Uint8Array): string {
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function finite(value: unknown): number | null {
  return typeof value === "number" && Number.isFinite(value) ? value : null;
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

function round(value: number, digits: number): number {
  const factor = 10 ** digits;
  return Math.round(value * factor) / factor;
}
