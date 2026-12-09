// What one request to Claude cost, from the token counts in its answer.

import type Anthropic from "@anthropic-ai/sdk";

import { ESTIMATE_MAX_TOKENS, MAX_TOKENS, RECIPE_MAX_TOKENS } from "./claude";

/**
 * Claude Sonnet 5.5 prices in US dollars per million tokens (Anthropic price
 * list, November 2026). The fallback model (Claude Sonnet 5) costs the same,
 * except cache reads – which this server does not use.
 */
export const PRICES_PER_MILLION = {
  input: 2,
  output: 10,
  /** Writing the 5-minute prompt cache: 1.25 × input. */
  cacheWrite: 2.5,
  cacheRead: 0.1,
} as const;

type TokenCounts = {
  input_tokens: number;
  output_tokens: number;
  cache_creation_input_tokens?: number | null;
  cache_read_input_tokens?: number | null;
};

/**
 * The cost of one answer in US dollars.
 *
 * With a refusal fallback, `usage.iterations` lists every attempt (the
 * declined one and the fallback model's), while the top-level numbers only
 * cover the attempt that answered – so the attempts are added up when they
 * are there. Thinking tokens are part of `output_tokens`.
 */
export function costUsd(usage: Anthropic.Beta.BetaUsage): number {
  const attempts: TokenCounts[] =
    usage.iterations && usage.iterations.length > 0 ? usage.iterations : [usage];
  return attempts.reduce((sum, attempt) => sum + attemptCost(attempt), 0);
}

function attemptCost(tokens: TokenCounts): number {
  return (
    (tokens.input_tokens * PRICES_PER_MILLION.input +
      tokens.output_tokens * PRICES_PER_MILLION.output +
      (tokens.cache_creation_input_tokens ?? 0) * PRICES_PER_MILLION.cacheWrite +
      (tokens.cache_read_input_tokens ?? 0) * PRICES_PER_MILLION.cacheRead) /
    1_000_000
  );
}

/**
 * Counted against the budget when a request to Claude was cut off after
 * 25 s: there is no answer with token counts then, but Anthropic may still
 * bill what was generated. The worst case: a large photo (about 2,500 input
 * tokens with the prompt) and the full MAX_TOKENS output – about 4.6 cents.
 */
export const TIMEOUT_COST_USD =
  (2_500 * PRICES_PER_MILLION.input + MAX_TOKENS * PRICES_PER_MILLION.output) / 1_000_000;

/**
 * The same for an estimate (POST /v1/food-estimate): a short text prompt
 * (the fixed instructions, the schema and the search term – well under
 * 1,500 input tokens) and the full ESTIMATE_MAX_TOKENS output – about
 * 2.3 cents.
 */
export const ESTIMATE_TIMEOUT_COST_USD =
  (1_500 * PRICES_PER_MILLION.input + ESTIMATE_MAX_TOKENS * PRICES_PER_MILLION.output) / 1_000_000;

/**
 * The same for recipes (POST /v1/recipe-ideas), cut off after 55 s: a short
 * text prompt (the fixed instructions, the schema and the request – well
 * under 2,000 input tokens) and the full RECIPE_MAX_TOKENS output – about
 * 6.5 cents.
 */
export const RECIPE_TIMEOUT_COST_USD =
  (2_000 * PRICES_PER_MILLION.input + RECIPE_MAX_TOKENS * PRICES_PER_MILLION.output) / 1_000_000;
