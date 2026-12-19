// Public live-share endpoint (docs/06 → share-view, ADR-019). The only door
// between a share link and a rider's location. It has no sign-in: the random
// token is the permission. public.share_view() checks that it is known, not
// stopped and not over, hides the privacy zone, logs the visit and limits how
// often a viewer may ask.
//
// POST, not GET, so the token never ends up in an address or an access log.
// The page sends text/plain to avoid an extra CORS request on every look.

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

// Visitors are counted, not identified: the address is stored only as a keyed
// hash that nobody can turn back without the server's secret.
const ipKey = crypto.subtle.importKey(
  "raw", bytes.encode(KEY), { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
);
const hashIp = async (ip: string) => hex(await crypto.subtle.sign("HMAC", await ipKey, bytes.encode(ip)));

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return refuse(405, "method");

  let token: unknown, since: unknown;
  try {
    const text = await req.text();
    if (text.length > 1000) return refuse(400, "bad_request");
    ({ token, since } = JSON.parse(text));
  } catch {
    return refuse(400, "bad_request");
  }
  // 32 random bytes as base64url. Anything else can't be a link.
  if (typeof token !== "string" || !/^[A-Za-z0-9_-]{43}$/.test(token)) return refuse(404, "unavailable");
  const cursor = typeof since === "string" && !Number.isNaN(Date.parse(since)) ? since : null;

  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || "unknown";
  const res = await fetch(`${URL_}/rest/v1/rpc/share_view`, {
    method: "POST",
    headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      p_token_hash: hex(await crypto.subtle.digest("SHA-256", bytes.encode(token))),
      p_since: cursor,
      p_ip_hash: await hashIp(ip),
      p_user_agent: req.headers.get("user-agent"),
    }),
  });
  if (!res.ok) {
    const err = await res.json().catch(() => ({}));
    if (err?.message === "rate_limited") return refuse(429, "rate_limited");
    console.error("share_view failed", res.status, err?.code, err?.message);
    return refuse(500, "server");
  }
  const view = await res.json();
  return view === null ? refuse(404, "unavailable") : reply(200, view);
});
