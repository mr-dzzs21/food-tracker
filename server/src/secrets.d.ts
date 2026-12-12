// Secrets are set with `npx wrangler secret put <NAME>` and are not in
// wrangler.jsonc, so `wrangler types` does not know them. Both are optional
// here: the code checks them and answers with an error when one is missing.
// The OFF_* values are only needed for "Foto hinzufügen".
interface Env {
  /** The Anthropic API key. Only on the server, never in the app. */
  ANTHROPIC_API_KEY?: string;
  /** Optional shared key the app sends as X-App-Key (see README.md). */
  APP_KEY?: string;
  /** "Foto hinzufügen": the app's own account at Open Food Facts (user name, not e-mail). */
  OFF_USER_ID?: string;
  OFF_PASSWORD?: string;
  /** Optional: an e-mail for the User-Agent Open Food Facts asks for. */
  OFF_CONTACT?: string;
  /** Optional: https://world.openfoodfacts.net to test on the staging server. */
  OFF_BASE_URL?: string;
}

declare namespace Cloudflare {
  interface Env {
    ANTHROPIC_API_KEY?: string;
    APP_KEY?: string;
    OFF_USER_ID?: string;
    OFF_PASSWORD?: string;
    OFF_CONTACT?: string;
    OFF_BASE_URL?: string;
  }
}
