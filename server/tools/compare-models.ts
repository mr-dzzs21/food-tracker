// Compares Claude models on meal photos with known calories (docs/KI-FOTO.md,
// "Modell-Test"). Not part of the Worker: run it on the Mac with Node 24.
//
//   ANTHROPIC_AUTH_TOKEN=… node tools/compare-models.ts <image dir> <truth.json>
//
// truth.json: [{ "dish": "dish_123", "kcal": 300, "grams": 250 }, …]; the
// photo of each dish is <image dir>/<dish>.jpg. Every photo goes to every
// arm below with the Worker's own prompt and schema; the script prints the
// error of each arm against the measured kcal and grams, and what it cost.

import { readFile } from "node:fs/promises";
import { join } from "node:path";

import Anthropic from "@anthropic-ai/sdk";

import { jpegSize, MAX_TOKENS, mealUserText, OUTPUT_SCHEMA, readAnswer, SYSTEM_PROMPT } from "../src/claude.ts";

interface Arm {
  label: string;
  model: string;
  effort: "low" | "medium" | "high";
  /** US dollars per million tokens (Anthropic price list, December 2026). */
  input: number;
  output: number;
  /** Sonnet 5.5 has a server-side refusal fallback; Haiku 5.5 has none. */
  fallback: boolean;
}

const ARMS: Arm[] = [
  { label: "sonnet-5.5 low", model: "claude-sonnet-5-5", effort: "low", input: 2, output: 10, fallback: true },
  { label: "haiku-5.5 low", model: "claude-haiku-5-5", effort: "low", input: 0.1, output: 0.5, fallback: false },
  { label: "haiku-5.5 medium", model: "claude-haiku-5-5", effort: "medium", input: 0.1, output: 0.5, fallback: false },
];

interface Truth {
  dish: string;
  kcal: number;
  grams: number;
}

interface Result {
  kcal: number;
  grams: number;
  costUsd: number;
  seconds: number;
  error?: string;
}

const [imageDir, truthPath] = process.argv.slice(2);
if (!imageDir || !truthPath) {
  console.error("usage: node tools/compare-models.ts <image dir> <truth.json>");
  process.exit(2);
}

const truths = JSON.parse(await readFile(truthPath, "utf8")) as Truth[];
const client = new Anthropic({ maxRetries: 2, timeout: 60_000 });

async function ask(arm: Arm, jpeg: Buffer): Promise<Result> {
  const started = Date.now();
  const response = await client.beta.messages.create({
    model: arm.model,
    max_tokens: MAX_TOKENS,
    ...(arm.fallback ? { betas: ["server-side-fallback-2026-07-01"], fallbacks: "default" as const } : {}),
    system: SYSTEM_PROMPT,
    output_config: { effort: arm.effort, format: { type: "json_schema", schema: OUTPUT_SCHEMA } },
    messages: [
      {
        role: "user",
        content: [
          { type: "image", source: { type: "base64", media_type: "image/jpeg", data: jpeg.toString("base64") } },
          { type: "text", text: mealUserText(jpegSize(jpeg), "de") },
        ],
      },
    ],
  });
  const seconds = (Date.now() - started) / 1000;
  const usage = response.usage;
  const costUsd = (usage.input_tokens * arm.input + usage.output_tokens * arm.output) / 1_000_000;
  const outcome = readAnswer(response, jpegSize(jpeg));
  if (outcome.type !== "items") return { kcal: 0, grams: 0, costUsd, seconds, error: outcome.type };
  let kcal = 0;
  let grams = 0;
  for (const item of outcome.items) {
    grams += item.grams;
    kcal += (item.grams * item.per_100.kcal) / 100;
  }
  return { kcal, grams, costUsd, seconds };
}

const results = new Map<string, Result[]>(ARMS.map((arm) => [arm.label, []]));
for (const [index, truth] of truths.entries()) {
  const jpeg = await readFile(join(imageDir, `${truth.dish}.jpg`));
  const answers = await Promise.all(
    ARMS.map((arm) =>
      ask(arm, jpeg).catch((error: unknown) => ({
        kcal: 0,
        grams: 0,
        costUsd: 0,
        seconds: 0,
        error: error instanceof Error ? error.message.slice(0, 80) : String(error),
      })),
    ),
  );
  const line = answers
    .map((answer, i) => {
      results.get(ARMS[i]!.label)!.push(answer);
      return answer.error ? `${ARMS[i]!.label}: ${answer.error}` : `${Math.round(answer.kcal)} kcal/${Math.round(answer.grams)} g`;
    })
    .join(" | ");
  console.log(`${index + 1}/${truths.length} ${truth.dish} real ${truth.kcal} kcal/${truth.grams} g | ${line}`);
}

const percentError = (estimate: number, real: number) => (Math.abs(estimate - real) / real) * 100;
console.log("\narm | kcal error (mean %) | grams error (mean %) | cost per photo | seconds | failed");
for (const arm of ARMS) {
  const all = results.get(arm.label)!;
  const ok = all.map((result, i) => ({ result, truth: truths[i]! })).filter(({ result }) => !result.error);
  const mean = (values: number[]) => values.reduce((a, b) => a + b, 0) / Math.max(values.length, 1);
  console.log(
    [
      arm.label,
      mean(ok.map(({ result, truth }) => percentError(result.kcal, truth.kcal))).toFixed(1),
      mean(ok.map(({ result, truth }) => percentError(result.grams, truth.grams))).toFixed(1),
      `${(mean(all.map((r) => r.costUsd)) * 100).toFixed(3)} ct`,
      mean(ok.map(({ result }) => result.seconds)).toFixed(1),
      all.length - ok.length,
    ].join(" | "),
  );
}
