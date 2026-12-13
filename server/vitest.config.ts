import { cloudflareTest } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

// The tests run inside the Workers runtime (workerd) with the bindings of
// wrangler.jsonc. Claude is never called: every test passes a fake fetch.
export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: "./wrangler.jsonc" },
      miniflare: {
        // A placeholder, not a key: the fake fetch never checks it.
        // App Attest is off for the feature tests; attest.test.ts sets
        // each mode itself. The feature tests send many requests per
        // installation, so they get plenty of free AI actions; pro.test.ts
        // sets the real 10.
        bindings: { ANTHROPIC_API_KEY: "test-key-not-real", ATTEST_MODE: "off", FREE_AI_ACTIONS: "1000000" },
      },
    }),
  ],
});
