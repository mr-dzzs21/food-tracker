// POST /v1/product-photo ("Foto hinzufügen"): Claude checks that the photo
// shows exactly the product of the barcode; only then it goes to Open Food
// Facts. Neither Claude nor Open Food Facts is really called.

import { describe, expect, it } from "vitest";

import {
  PRODUCT_PHOTO_MAX_TOKENS,
  PRODUCT_PHOTO_SCHEMA,
  PRODUCT_PHOTO_SYSTEM_PROMPT,
  readProductPhotoAnswer,
} from "../src/claude";
import { PRODUCT_PHOTO_ENDPOINT } from "../src/index";
import { body, claudeMessage, fakeAnthropic, jpeg, photoRequest, send } from "./helpers";

/** 1 December 2026, 12:00 in Berlin. */
const noon = () => new Date("2026-12-01T11:00:00Z");

const barcode = "4250519665566";
const frontUrl =
  "https://images.openfoodfacts.org/images/products/425/051/966/5566/front_de.3.200.jpg";
const offEnv = { OFF_USER_ID: "essen-tracker-app", OFF_PASSWORD: "geheim" };

function productPhotoRequest(headers: Record<string, string> = {}, photo = jpeg(300)): Request {
  const request = photoRequest({ body: photo, headers: { "X-Barcode": barcode, ...headers } });
  return new Request(`https://meal-ai.example${PRODUCT_PHOTO_ENDPOINT}`, request);
}

interface OffCall {
  method: string;
  url: URL;
  headers: Headers;
  form: FormData | null;
}

/**
 * A fake Open Food Facts. [products] are the answers to the product reads in
 * order (the last one repeats): a product without front photo, with one, or
 * `null` (unknown barcode).
 */
function fakeOff(
  options: {
    products?: Array<Record<string, unknown> | null>;
    upload?: Record<string, unknown> | Response;
  } = {},
) {
  const products = options.products ?? [whey(), whey({ image_front_small_url: frontUrl })];
  const calls: OffCall[] = [];
  let reads = 0;
  const fetch = async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
    const request = new Request(input, init);
    const url = new URL(request.url);
    const form = request.method === "POST" ? await request.formData() : null;
    calls.push({ method: request.method, url, headers: request.headers, form });
    if (url.pathname.startsWith("/api/v2/product/")) {
      const product = products[Math.min(reads++, products.length - 1)];
      return Response.json(product === null ? { status: 0 } : { status: 1, product });
    }
    if (url.pathname === "/cgi/product_image_upload.pl") {
      const upload = options.upload ?? { status: "status ok", imgid: 7, image: { imgid: 7 } };
      return upload instanceof Response ? upload : Response.json(upload);
    }
    if (url.pathname === "/cgi/product_image_crop.pl") return Response.json({ status: "status ok" });
    return new Response("not found", { status: 404 });
  };
  return { fetch: fetch as typeof globalThis.fetch, calls };
}

function whey(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    product_name: "Designer Whey Protein Stracciatella",
    brands: "ESN",
    quantity: "300 g",
    lang: "de",
    ...overrides,
  };
}

const verdict = (value: string, seen = "") => claudeMessage({ verdict: value, seen });

describe("a photo of the right product", () => {
  it("goes to Open Food Facts as the front photo; the answer has its address", async () => {
    const claude = fakeAnthropic(verdict("match"));
    const off = fakeOff();
    const photo = jpeg(300);
    const response = await send(productPhotoRequest({}, photo), {
      anthropicFetch: claude.fetch,
      offFetch: off.fetch,
      now: noon,
      env: offEnv,
    });
    expect(response.status).toBe(200);
    expect(response.headers.get("Cache-Control")).toBe("no-store");
    expect(await body(response)).toEqual({ image_url: frontUrl, remaining_today: 4 });

    const upload = off.calls.find((call) => call.url.pathname === "/cgi/product_image_upload.pl")!;
    expect(upload.url.origin).toBe("https://world.openfoodfacts.org");
    const form = upload.form!;
    expect(form.get("code")).toBe(barcode);
    expect(form.get("imagefield")).toBe("front_de");
    expect(form.get("user_id")).toBe("essen-tracker-app");
    expect(form.get("password")).toBe("geheim");
    expect(form.get("app_name")).toBe("EssenTracker");
    expect(form.get("app_version")).toBe("0.2.0");
    expect(form.get("app_uuid")).toMatch(/^[0-9a-f]{32}$/);
    const file = form.get("imgupload_front_de") as File;
    expect(new Uint8Array(await file.arrayBuffer())).toEqual(photo);
    expect(upload.headers.get("User-Agent")).toBe("EssenTracker/0.2.0");
    // Auto-selected: no extra selection call.
    expect(off.calls.some((call) => call.url.pathname === "/cgi/product_image_crop.pl")).toBe(false);
  });

  it("sends Claude the photo with the product's data from Open Food Facts", async () => {
    const claude = fakeAnthropic(verdict("match"));
    await send(productPhotoRequest({ "Accept-Language": "en" }), {
      anthropicFetch: claude.fetch,
      offFetch: fakeOff().fetch,
      now: noon,
      env: offEnv,
    });
    const request = claude.sent[0]!.body;
    expect(request.max_tokens).toBe(PRODUCT_PHOTO_MAX_TOKENS);
    expect(request.system).toBe(PRODUCT_PHOTO_SYSTEM_PROMPT);
    expect(request.output_config.format).toEqual({
      type: "json_schema",
      schema: PRODUCT_PHOTO_SCHEMA,
    });
    const [image, text] = request.messages[0].content;
    expect(image.source.media_type).toBe("image/jpeg");
    expect(text.text).toBe(
      [
        "The product on Open Food Facts:",
        `Barcode: ${barcode}`,
        "Name: Designer Whey Protein Stracciatella",
        "Brand: ESN",
        "Quantity: 300 g",
        "Write seen in English.",
      ].join("\n"),
    );
  });

  it("selects the photo when it did not become the front photo by itself", async () => {
    const off = fakeOff({ products: [whey(), whey(), whey({ image_front_small_url: frontUrl })] });
    const response = await send(productPhotoRequest(), {
      anthropicFetch: fakeAnthropic(verdict("match")).fetch,
      offFetch: off.fetch,
      now: noon,
      env: offEnv,
    });
    expect(await body(response)).toEqual({ image_url: frontUrl, remaining_today: 4 });
    const select = off.calls.find((call) => call.url.pathname === "/cgi/product_image_crop.pl")!;
    expect(select.form!.get("imgid")).toBe("7");
    expect(select.form!.get("id")).toBe("front_de");
    expect(select.form!.get("code")).toBe(barcode);
  });

  it("uses the product's language for the photo and the staging server's login", async () => {
    const off = fakeOff({ products: [whey({ lang: "fr" }), whey({ image_front_small_url: frontUrl })] });
    await send(productPhotoRequest(), {
      anthropicFetch: fakeAnthropic(verdict("match")).fetch,
      offFetch: off.fetch,
      now: noon,
      env: { ...offEnv, OFF_BASE_URL: "https://world.openfoodfacts.net/", OFF_CONTACT: "app@example.com" },
    });
    const upload = off.calls.find((call) => call.url.pathname === "/cgi/product_image_upload.pl")!;
    expect(upload.url.origin).toBe("https://world.openfoodfacts.net");
    expect(upload.form!.get("imagefield")).toBe("front_fr");
    expect(upload.headers.get("Authorization")).toBe(`Basic ${btoa("off:off")}`);
    expect(upload.headers.get("User-Agent")).toBe("EssenTracker/0.2.0 (app@example.com)");
  });

  it("a refused upload is an error (the check still counts)", async () => {
    const off = fakeOff({ upload: { status: "status not ok", debug: "x" } });
    const response = await send(productPhotoRequest(), {
      anthropicFetch: fakeAnthropic(verdict("match")).fetch,
      offFetch: off.fetch,
      now: noon,
      env: offEnv,
    });
    expect(response.status).toBe(502);
    expect((await body(response)).error.code).toBe("upload_failed");
  });
});

describe("a photo that must not go up", () => {
  for (const [answer, code, extra] of [
    [verdict("other_product", "More Protein Clear Whey Mango"), "wrong_product", { seen: "More Protein Clear Whey Mango" }],
    [verdict("no_package"), "not_package", {}],
    [verdict("face"), "face", {}],
  ] as const) {
    it(`${code}: 422 and nothing is uploaded`, async () => {
      const off = fakeOff();
      const response = await send(productPhotoRequest(), {
        anthropicFetch: fakeAnthropic(answer).fetch,
        offFetch: off.fetch,
        now: noon,
        env: offEnv,
      });
      expect(response.status).toBe(422);
      const error = (await body(response)).error;
      expect(error.code).toBe(code);
      expect(error).toMatchObject(extra);
      expect(off.calls.every((call) => call.method === "GET")).toBe(true);
    });
  }
});

describe("before Claude is asked", () => {
  it("a product with a front photo: 409 with its address, Claude is not asked", async () => {
    const claude = fakeAnthropic(verdict("match"));
    const response = await send(productPhotoRequest(), {
      anthropicFetch: claude.fetch,
      offFetch: fakeOff({ products: [whey({ image_front_small_url: frontUrl })] }).fetch,
      now: noon,
      env: offEnv,
    });
    expect(response.status).toBe(409);
    const error = (await body(response)).error;
    expect(error.code).toBe("has_photo");
    expect(error.image_url).toBe(frontUrl);
    expect(claude.sent).toHaveLength(0);
  });

  it("an unknown barcode: 404", async () => {
    const claude = fakeAnthropic(verdict("match"));
    const response = await send(productPhotoRequest(), {
      anthropicFetch: claude.fetch,
      offFetch: fakeOff({ products: [null] }).fetch,
      now: noon,
      env: offEnv,
    });
    expect(response.status).toBe(404);
    expect((await body(response)).error.code).toBe("product_not_found");
    expect(claude.sent).toHaveLength(0);
  });

  it("a missing or wrong barcode: 400", async () => {
    for (const value of ["", "123", "40123456789012345", "4250519665a66"]) {
      const response = await send(productPhotoRequest({ "X-Barcode": value }), {
        offFetch: fakeOff().fetch,
        env: offEnv,
      });
      expect(response.status).toBe(400);
    }
  });

  it("without the Open Food Facts account: 503", async () => {
    const response = await send(productPhotoRequest(), {
      offFetch: fakeOff().fetch,
      env: { OFF_USER_ID: "", OFF_PASSWORD: "" },
    });
    expect(response.status).toBe(503);
    expect((await body(response)).error.code).toBe("unavailable");
  });

  it("Open Food Facts not reachable: 503", async () => {
    const response = await send(productPhotoRequest(), {
      offFetch: (async () => {
        throw new TypeError("network");
      }) as typeof fetch,
      env: offEnv,
    });
    expect(response.status).toBe(503);
  });
});

describe("readProductPhotoAnswer", () => {
  const usage = { input_tokens: 1, output_tokens: 1 } as never;
  const message = (output: unknown) =>
    ({ ...claudeMessage(output), usage }) as never;

  it("reads the verdicts and shortens what was seen", () => {
    expect(readProductPhotoAnswer(message({ verdict: "match", seen: "" })).type).toBe("match");
    const other = readProductPhotoAnswer(message({ verdict: "other_product", seen: ` ${"x".repeat(100)} ` }));
    expect(other).toMatchObject({ type: "other_product", seen: "x".repeat(80) });
    expect(readProductPhotoAnswer(message({ verdict: "maybe", seen: "" })).type).toBe("bad_output");
    expect(readProductPhotoAnswer(message("no json")).type).toBe("bad_output");
  });
});
