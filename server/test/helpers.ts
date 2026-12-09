// Helpers for the server tests: a fake Anthropic API (no network, no
// costs), photo and estimate requests like the app sends them, and calling
// the Worker.

import { createExecutionContext } from "cloudflare:test";
import { env } from "cloudflare:workers";

import {
  createWorker,
  ENDPOINT,
  ESTIMATE_ENDPOINT,
  LABEL_ENDPOINT,
  RECIPE_ENDPOINT,
  type WorkerOptions,
} from "../src/index";

export const testEnv = env as Env;

/** A tiny "JPEG": the start and end markers are enough for the server. */
export function jpeg(size = 64): Uint8Array {
  const bytes = new Uint8Array(size).fill(0x42);
  bytes.set([0xff, 0xd8, 0xff, 0xe0], 0);
  bytes.set([0xff, 0xd9], size - 2);
  return bytes;
}

/** A request as ServerMealRecognizer sends it (docs/KI-FOTO.md). */
export function photoRequest(
  options: { body?: BodyInit | null; headers?: Record<string, string>; method?: string } = {},
): Request {
  const headers = new Headers({
    "Content-Type": "image/jpeg",
    "Accept-Language": "de",
    "X-App-Version": "0.2.0",
    "X-Platform": "ios",
    "X-Install-Id": crypto.randomUUID(),
  });
  for (const [name, value] of Object.entries(options.headers ?? {})) headers.set(name, value);
  return new Request(`https://meal-ai.example${ENDPOINT}`, {
    method: options.method ?? "POST",
    headers,
    body: options.body === undefined ? jpeg() : options.body,
  });
}

/** A label photo as the app's "Foto vom Etikett" sends it: like a meal photo. */
export function labelRequest(
  options: { body?: BodyInit | null; headers?: Record<string, string>; method?: string } = {},
): Request {
  const photo = photoRequest(options);
  return new Request(`https://meal-ai.example${LABEL_ENDPOINT}`, photo);
}

/**
 * A request as the app's "Mit KI schätzen" sends it (docs/KI-FOTO.md).
 * [body] is a search term (sent as `{"query": …}`) or the raw body.
 */
export function estimateRequest(
  options: {
    query?: string;
    body?: BodyInit | null;
    headers?: Record<string, string>;
    method?: string;
  } = {},
): Request {
  const headers = new Headers({
    "Content-Type": "application/json",
    "Accept-Language": "de",
    "X-App-Version": "0.2.0",
    "X-Platform": "ios",
    "X-Install-Id": crypto.randomUUID(),
  });
  for (const [name, value] of Object.entries(options.headers ?? {})) headers.set(name, value);
  const body =
    options.body !== undefined
      ? options.body
      : JSON.stringify({ query: options.query ?? "Börekstange" });
  return new Request(`https://meal-ai.example${ESTIMATE_ENDPOINT}`, {
    method: options.method ?? "POST",
    headers,
    body,
  });
}

/** What the app's "Rezepte" sends by default: dinner, 650 kcal, 40 g protein. */
export const dinnerRequest = {
  meal: "dinner",
  kcal: 650,
  protein: 40,
  goal: "lose",
  wishes: ["quick"],
  note: "Reis und Eier",
};

/**
 * A request as the app's "Rezepte" sends it (docs/KI-FOTO.md). [fields]
 * replace fields of [dinnerRequest]; [body] is the raw body instead.
 */
export function recipeRequest(
  options: {
    fields?: Record<string, unknown>;
    body?: BodyInit | null;
    headers?: Record<string, string>;
    method?: string;
  } = {},
): Request {
  const estimate = estimateRequest({
    body:
      options.body !== undefined
        ? options.body
        : JSON.stringify({ ...dinnerRequest, ...options.fields }),
    headers: options.headers,
    method: options.method,
  });
  return new Request(`https://meal-ai.example${RECIPE_ENDPOINT}`, estimate);
}

/**
 * A search term no other test uses, so the shared cache never answers
 * a test by surprise ("Börekstange 1a2b3c4d").
 */
export function uniqueQuery(base = "Börekstange"): string {
  return `${base} ${crypto.randomUUID().slice(0, 8)}`;
}

/** Sends [request] to a Worker with the given fakes. */
export async function send(
  request: Request,
  options: WorkerOptions & { env?: Partial<Env> } = {},
): Promise<Response> {
  const { env: overrides, ...workerOptions } = options;
  const worker = createWorker(workerOptions);
  return worker.fetch!(
    request as Request<unknown, IncomingRequestCfProperties>,
    { ...testEnv, ...overrides },
    createExecutionContext(),
  );
}

/** The JSON body of a response. */
export async function body(response: Response): Promise<any> {
  return response.json();
}

/** A usable answer of Claude: the agreed JSON as text. */
export function claudeMessage(
  output: unknown,
  overrides: Record<string, unknown> = {},
): Record<string, unknown> {
  return {
    id: "msg_test",
    type: "message",
    role: "assistant",
    model: "claude-sonnet-5-5",
    content: [{ type: "text", text: typeof output === "string" ? output : JSON.stringify(output) }],
    stop_reason: "end_turn",
    stop_sequence: null,
    stop_details: null,
    usage: {
      input_tokens: 1800,
      output_tokens: 400,
      cache_creation_input_tokens: 0,
      cache_read_input_tokens: 0,
    },
    ...overrides,
  };
}

/** A burger with fries and a drink, as the model would answer. */
export const burgerMeal = {
  is_food: true,
  items: [
    {
      name: "Chicken-Burger",
      kind: "dish",
      is_liquid: false,
      grams: 220,
      min_grams: 180,
      max_grams: 260,
      confidence: "medium",
      per_100: { kcal: 245, protein: 13, carbs: 22, sugar: 4, fat: 11, salt: 1.1 },
    },
    {
      name: "Pommes frites",
      kind: "food",
      is_liquid: false,
      grams: 150,
      min_grams: 120,
      max_grams: 180,
      confidence: "high",
      per_100: { kcal: 290, protein: 3.4, carbs: 36, sugar: 0.3, fat: 15, salt: 0.6 },
    },
    {
      name: "Eistee",
      kind: "food",
      is_liquid: true,
      grams: 330,
      min_grams: 300,
      max_grams: 400,
      confidence: "medium",
      per_100: { kcal: 27, protein: 0, carbs: 6.5, sugar: 6.4, fat: 0, salt: 0.01 },
    },
  ],
};

/** The table of a cereal bar, as the model would read it: no fibre printed. */
export const barLabel = {
  is_label: true,
  name: "Schoko-Hafer-Riegel",
  brand: "Beispielmarke",
  is_liquid: false,
  per_100: {
    kcal: 432,
    fat: 17,
    saturated_fat: 6.8,
    carbs: 58,
    sugar: 27,
    fibre: null,
    protein: 7.9,
    salt: 0.43,
  },
  portion_grams: 25,
  portion_name: "1 Riegel",
};

/** Claude's answer for "Börekstange", as the model would give it. */
export const boerekFoods = {
  is_food: true,
  foods: [
    {
      name: "Börekstange mit Käse",
      portion_name: "1 Stück",
      grams: 90,
      is_liquid: false,
      per_100: { kcal: 280, protein: 9, carbs: 27, sugar: 2, fat: 15, salt: 1.1 },
    },
    {
      name: "Börekstange mit Spinat und Feta",
      portion_name: "1 Stück",
      grams: 100,
      is_liquid: false,
      per_100: { kcal: 250, protein: 8, carbs: 25, sugar: 1.5, fat: 13, salt: 1 },
    },
    {
      name: "Börekstange mit Hackfleisch",
      portion_name: "1 Stück",
      grams: 100,
      is_liquid: false,
      per_100: { kcal: 300, protein: 11, carbs: 25, sugar: 1.5, fat: 17, salt: 1.2 },
    },
  ],
};

/** What the fake API received. */
export interface SentToAnthropic {
  url: string;
  headers: Headers;
  body: any;
}

/**
 * A fake for `fetch` towards api.anthropic.com. Each call takes the next
 * answer of [replies] (the last one repeats): a JSON body with status 200,
 * a `Response`, or a function (for errors and slow answers).
 */
export function fakeAnthropic(
  ...replies: Array<
    | Record<string, unknown>
    | Response
    | ((init: RequestInit | undefined) => Promise<Response> | Response)
  >
) {
  const sent: SentToAnthropic[] = [];
  const fetch = async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
    const request = new Request(input, init);
    sent.push({
      url: request.url,
      headers: request.headers,
      body: await request.clone().json(),
    });
    const reply = replies[Math.min(sent.length - 1, replies.length - 1)];
    if (typeof reply === "function") return reply(init);
    if (reply instanceof Response) return reply.clone();
    return Response.json(reply);
  };
  return { fetch: fetch as typeof globalThis.fetch, sent };
}

/** An error answer of the Anthropic API. */
export function apiError(
  status: number,
  type: string,
  details?: Record<string, unknown>,
  message = "test",
): Response {
  return Response.json(
    { type: "error", error: { type, message, ...(details ? { details } : {}) } },
    // Retry at once instead of after the SDK's back-off of ~1 s.
    { status, headers: { "retry-after-ms": "1" } },
  );
}

/** A fetch that waits until it is aborted (Claude takes too long). */
export function neverAnswers(init: RequestInit | undefined): Promise<Response> {
  return new Promise((_, reject) => {
    const signal = init?.signal;
    if (!signal) return;
    if (signal.aborted) reject(signal.reason);
    signal.addEventListener("abort", () => reject(signal.reason));
  });
}

/** Claude's answer for [dinnerRequest], as the model would give it. */
export const dinnerRecipes = {
  is_possible: true,
  recipes: [
    {
      name: "Gemüse-Eier-Reis",
      minutes: 20,
      ingredients: [
        { name: "Reis", grams: 70, measure: "", per_100: { kcal: 350, protein: 7, carbs: 77, fat: 0.6 } },
        { name: "Eier", grams: 120, measure: "2 Eier", per_100: { kcal: 155, protein: 13, carbs: 1.1, fat: 11 } },
        { name: "Paprika", grams: 150, measure: "1 Paprika", per_100: { kcal: 31, protein: 1, carbs: 6, fat: 0.3 } },
        { name: "Rapsöl", grams: 10, measure: "1 EL", per_100: { kcal: 884, protein: 0, carbs: 0, fat: 100 } },
      ],
      steps: ["Reis kochen.", "Paprika würfeln und im Öl anbraten.", "Eier dazugeben, stocken lassen, mit dem Reis mischen."],
    },
    {
      name: "Hähnchen-Gemüse-Pfanne",
      minutes: 25,
      ingredients: [
        { name: "Hähnchenbrust", grams: 150, measure: "", per_100: { kcal: 110, protein: 23, carbs: 0, fat: 1.5 } },
        { name: "Brokkoli", grams: 200, measure: "", per_100: { kcal: 35, protein: 3, carbs: 4, fat: 0.4 } },
      ],
      steps: ["Hähnchen anbraten.", "Brokkoli dazugeben und garen."],
    },
    {
      name: "Linsen-Bowl",
      minutes: 15,
      ingredients: [
        { name: "Rote Linsen", grams: 80, measure: "", per_100: { kcal: 340, protein: 24, carbs: 50, fat: 1.5 } },
      ],
      steps: ["Linsen kochen."],
    },
  ],
};
