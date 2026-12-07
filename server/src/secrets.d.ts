// Secrets are set with `npx wrangler secret put <NAME>` and are not in
// wrangler.jsonc, so `wrangler types` does not know them. Both are optional
// here: the code checks them and answers with an error when one is missing.
interface Env {
  /** The Anthropic API key. Only on the server, never in the app. */
  ANTHROPIC_API_KEY?: string;
  /** Optional shared key the app sends as X-App-Key (see README.md). */
  APP_KEY?: string;
}

declare namespace Cloudflare {
  interface Env {
    ANTHROPIC_API_KEY?: string;
    APP_KEY?: string;
  }
}
