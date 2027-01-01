// Public check of a ride certificate (docs/06 → certificate-view, ADR-038).
// The code is the permission; public.certificate_view() looks it up, limits
// how often one address may ask, and returns only what was frozen when the
// certificate was made. Same shape as share-view.
//
// POST, not GET, so a code never ends up in an address or an access log.

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Cache-Control": "no-store",
  "Content-Type": "application/json",
  "X-Content-Type-Options": "nosniff",
};

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers });
const refuse = (status: number, code: string) => reply(status, { error: { code } });

const bytes = new TextEncoder();
const hex = (b: ArrayBuffer) =>
  [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

// Visitors are counted, not identified: only a keyed hash is stored.
const ipKey = crypto.subtle.importKey(
  "raw", bytes.encode(KEY), { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
);
const hashIp = async (ip: string) => hex(await crypto.subtle.sign("HMAC", await ipKey, bytes.encode(ip)));

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return refuse(405, "method");

  let code: unknown;
  try {
    const text = await req.text();
    if (text.length > 200) return refuse(400, "bad_request");
    ({ code } = JSON.parse(text));
  } catch {
    return refuse(400, "bad_request");
  }
  if (typeof code !== "string") return refuse(400, "bad_request");
  // Typed over by hand: dashes, small letters, and O, I and L for 0 and 1.
  const clean = code.toUpperCase().replace(/[\s-]/g, "").replace(/O/g, "0").replace(/[IL]/g, "1");
  if (!/^[0-9A-HJKMNP-TV-Z]{12}$/.test(clean)) return refuse(404, "unknown");

  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || "unknown";
  const res = await fetch(`${URL_}/rest/v1/rpc/certificate_view`, {
    method: "POST",
    headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({ p_code: clean, p_ip_hash: await hashIp(ip) }),
  });
  if (!res.ok) {
    const err = await res.json().catch(() => ({}));
    if (err?.message === "rate_limited") return refuse(429, "rate_limited");
    console.error("certificate_view failed", res.status, err?.code, err?.message);
    return refuse(500, "server");
  }
  const view = await res.json();
  return view === null ? refuse(404, "unknown") : reply(200, view);
});
