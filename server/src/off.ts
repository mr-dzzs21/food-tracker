// Open Food Facts for "Foto hinzufügen" (POST /v1/product-photo): read a
// product, upload a photo as its front photo and select it.
//
// API (checked 2026-12-12 in the Open Food Facts docs):
// - Read: GET /api/v2/product/<barcode>?fields=…; `status` 1 = found.
// - Upload: POST /cgi/product_image_upload.pl, multipart: code, imagefield
//   (front_<lang>), imgupload_<imagefield> (the file), user_id, password;
//   answer `{"status": "status ok", "imgid": …}`. "The first photo uploaded
//   for a product is auto-selected as the product's front photo."
// - Select: POST /cgi/product_image_crop.pl, multipart: code, imgid,
//   id (front_<lang>).
// - Writes of an app with one shared ("global") account send app_name,
//   app_version and app_uuid ("a salted random uuid for the user"), so the
//   moderators can block one user without blocking the app.
// - Every request names the app: User-Agent "AppName/Version (Contact)".

/** Production; the staging server is https://world.openfoodfacts.net. */
export const OFF_BASE_URL = "https://world.openfoodfacts.org";

/** The app's name at Open Food Facts (User-Agent and app_name). */
export const OFF_APP_NAME = "EssenTracker";

/** Each request to Open Food Facts may take this long. */
export const OFF_TIMEOUT_MS = 15_000;

/** The shared account of the app and how to name it. */
export interface OffAccount {
  baseUrl: string;
  userId: string;
  password: string;
  userAgent: string;
  appVersion: string;
  /** The staging server sits behind HTTP basic auth (off/off). */
  basicAuth: string | null;
}

/**
 * The account from the secrets OFF_USER_ID and OFF_PASSWORD (optional:
 * OFF_CONTACT for the User-Agent, OFF_BASE_URL for the staging server), or
 * `null` when one is missing.
 */
export function offAccountOf(env: Env, appVersion: string): OffAccount | null {
  const userId = env.OFF_USER_ID?.trim();
  const password = env.OFF_PASSWORD;
  if (!userId || !password) return null;
  const baseUrl = (env.OFF_BASE_URL?.trim() || OFF_BASE_URL).replace(/\/+$/, "");
  const contact = env.OFF_CONTACT?.trim();
  return {
    baseUrl,
    userId,
    password,
    appVersion,
    userAgent: `${OFF_APP_NAME}/${appVersion}${contact ? ` (${contact})` : ""}`,
    basicAuth: new URL(baseUrl).hostname.endsWith("openfoodfacts.net") ? `Basic ${btoa("off:off")}` : null,
  };
}

/** What the check needs to know about a product. */
export interface OffProduct {
  name: string;
  brand: string;
  quantity: string;
  /** The product's main language ("de"): the front photo is stored for it. */
  lang: string;
  /** The small front photo, or `null` when it has none yet. */
  frontImageUrl: string | null;
}

/** The product, `null` when Open Food Facts does not know the barcode, or "error". */
export async function fetchOffProduct(
  fetcher: typeof fetch,
  account: OffAccount,
  barcode: string,
): Promise<OffProduct | null | "error"> {
  const fields = "product_name,product_name_de,product_name_en,brands,quantity,lang,image_front_small_url";
  let response: Response;
  try {
    response = await fetcher(`${account.baseUrl}/api/v2/product/${barcode}?fields=${fields}`, {
      headers: headersOf(account),
      signal: AbortSignal.timeout(OFF_TIMEOUT_MS),
    });
  } catch {
    return "error";
  }
  if (response.status === 404) return null;
  if (!response.ok) return "error";
  let json: unknown;
  try {
    json = await response.json();
  } catch {
    return "error";
  }
  if (!isRecord(json)) return "error";
  if (json.status !== 1 || !isRecord(json.product)) return null;
  const product = json.product;
  const lang = text(product.lang);
  const front = text(product.image_front_small_url);
  return {
    name: text(product.product_name) || text(product.product_name_de) || text(product.product_name_en),
    brand: text(product.brands),
    quantity: text(product.quantity),
    lang: /^[a-z]{2}$/.test(lang) ? lang : "de",
    frontImageUrl: front.startsWith("https://") ? front : null,
  };
}

/** Uploads [jpeg] as the front photo for [lang]; the new image's id, or `null`. */
export async function uploadOffFront(
  fetcher: typeof fetch,
  account: OffAccount,
  barcode: string,
  lang: string,
  jpeg: Uint8Array,
  appUuid: string,
): Promise<number | null> {
  const field = `front_${lang}`;
  const form = writeForm(account, appUuid, { code: barcode, imagefield: field });
  form.set(`imgupload_${field}`, new Blob([jpeg], { type: "image/jpeg" }), `${barcode}_${field}.jpg`);
  const json = await post(fetcher, account, "/cgi/product_image_upload.pl", form);
  if (!isRecord(json) || json.status !== "status ok") return null;
  const imgid = Number(json.imgid ?? (isRecord(json.image) ? json.image.imgid : undefined));
  return Number.isInteger(imgid) && imgid > 0 ? imgid : null;
}

/** Selects the uploaded image [imgid] as the front photo for [lang]. */
export async function selectOffFront(
  fetcher: typeof fetch,
  account: OffAccount,
  barcode: string,
  lang: string,
  imgid: number,
  appUuid: string,
): Promise<void> {
  const form = writeForm(account, appUuid, {
    code: barcode,
    imgid: String(imgid),
    id: `front_${lang}`,
  });
  await post(fetcher, account, "/cgi/product_image_crop.pl", form);
}

/**
 * The app_uuid for one installation: an HMAC of its id with the account's
 * password as the salt, so it cannot be traced back to the installation.
 */
export async function offAppUuid(installId: string, account: OffAccount): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(account.password),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(installId.toLowerCase()));
  return [...new Uint8Array(mac)]
    .slice(0, 16)
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function writeForm(account: OffAccount, appUuid: string, fields: Record<string, string>): FormData {
  const form = new FormData();
  for (const [name, value] of Object.entries(fields)) form.set(name, value);
  form.set("user_id", account.userId);
  form.set("password", account.password);
  form.set("app_name", OFF_APP_NAME);
  form.set("app_version", account.appVersion);
  form.set("app_uuid", appUuid);
  return form;
}

/** POSTs a form; the JSON answer, or `null` (no answer, not JSON, HTTP error). */
async function post(
  fetcher: typeof fetch,
  account: OffAccount,
  path: string,
  form: FormData,
): Promise<unknown> {
  try {
    const response = await fetcher(`${account.baseUrl}${path}`, {
      method: "POST",
      headers: headersOf(account),
      body: form,
      signal: AbortSignal.timeout(OFF_TIMEOUT_MS),
    });
    if (!response.ok) return null;
    return await response.json();
  } catch {
    return null;
  }
}

function headersOf(account: OffAccount): Record<string, string> {
  return {
    "User-Agent": account.userAgent,
    ...(account.basicAuth ? { Authorization: account.basicAuth } : {}),
  };
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function text(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}
