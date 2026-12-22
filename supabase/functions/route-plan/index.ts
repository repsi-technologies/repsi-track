// Route planner for journeys (ADR-027, docs/06 → route-plan).
//
// The app never calls OpenStreetMap's public services itself. This function
// does, on behalf of a signed-in rider, because their usage policies ask
// apps to identify themselves, stay under 1 request per second, cache
// answers, never autocomplete, and be able to switch service without an
// app update:
//   - place search: Nominatim (GEOCODE_URL), on submit only;
//   - cycling routes: OSRM with the bike profile (ROUTING_URL), by default
//     FOSSGIS's public server.
// Both URLs are settings, so a self-hosted OSRM/Valhalla or a paid
// provider replaces them without a release. ROUTE_PLAN_ENABLED=false
// switches the planner off ("disabled").
//
// Body (JSON): {action: "search", q} → {places: [{label, lat, lng}]}
//              {action: "route", from: {lat, lng}, to: {lat, lng}}
//                → {routes: [{distance_m, duration_s, coordinates: [[lng, lat]…]}]}
// Errors: {error: {code}} with rate_limited, not_found, too_far, disabled,
// bad_request, upstream.

const URL_ = Deno.env.get("SUPABASE_URL")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ENABLED = (Deno.env.get("ROUTE_PLAN_ENABLED") ?? "true") !== "false";
const ROUTING = Deno.env.get("ROUTING_URL") ??
  "https://routing.openstreetmap.de/routed-bike/route/v1/driving";
const GEOCODE = Deno.env.get("GEOCODE_URL") ??
  "https://nominatim.openstreetmap.org/search";
const UA = "RepsiTrack/1.0 (+https://track.repsi.app; support@repsi.app)";
const MAX_KM = 2500;

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers });
const refuse = (status: number, code: string) => reply(status, { error: { code } });

// One request per second to each public service, from this instance.
const last: Record<string, number> = {};
async function polite(host: string) {
  const wait = (last[host] ?? 0) + 1100 - Date.now();
  if (wait > 0) await new Promise((r) => setTimeout(r, wait));
  last[host] = Date.now();
}

const rest = (path: string, init: RequestInit & { key: string; auth: string }) =>
  fetch(`${URL_}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: init.key,
      Authorization: init.auth,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });

async function cached(key: string): Promise<unknown | null> {
  const r = await rest(
    `route_cache?key=eq.${encodeURIComponent(key)}&created_at=gt.${
      new Date(Date.now() - 30 * 864e5).toISOString()
    }&select=body`,
    { key: SERVICE, auth: `Bearer ${SERVICE}` },
  );
  if (!r.ok) return null;
  const rows = await r.json();
  return rows.length ? rows[0].body : null;
}

async function store(key: string, body: unknown) {
  await rest("route_cache", {
    method: "POST",
    key: SERVICE,
    auth: `Bearer ${SERVICE}`,
    headers: { Prefer: "resolution=merge-duplicates" },
    body: JSON.stringify({ key, body, created_at: new Date().toISOString() }),
  });
}

const num = (v: unknown, lo: number, hi: number) =>
  typeof v === "number" && Number.isFinite(v) && v >= lo && v <= hi;
const point = (p: unknown): p is { lat: number; lng: number } =>
  typeof p === "object" && p !== null &&
  num((p as { lat: unknown }).lat, -90, 90) && num((p as { lng: unknown }).lng, -180, 180);

function km(a: { lat: number; lng: number }, b: { lat: number; lng: number }) {
  const r = (d: number) => (d * Math.PI) / 180;
  const h = Math.sin(r(b.lat - a.lat) / 2) ** 2 +
    Math.cos(r(a.lat)) * Math.cos(r(b.lat)) * Math.sin(r(b.lng - a.lng) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

async function search(q: string) {
  const key = `s:${q.toLowerCase()}`;
  const hit = await cached(key);
  if (hit) return hit;
  await polite("geocode");
  const u = new URL(GEOCODE);
  u.searchParams.set("q", q);
  u.searchParams.set("format", "jsonv2");
  u.searchParams.set("limit", "5");
  const r = await fetch(u, { headers: { "User-Agent": UA, "Accept-Language": "en" } });
  if (!r.ok) throw new Error(`geocode ${r.status}`);
  const rows = await r.json() as { display_name: string; lat: string; lon: string }[];
  const body = {
    places: rows.map((p) => ({ label: p.display_name, lat: Number(p.lat), lng: Number(p.lon) })),
  };
  await store(key, body);
  return body;
}

async function route(from: { lat: number; lng: number }, to: { lat: number; lng: number }) {
  const c = (p: { lat: number; lng: number }) => `${p.lng.toFixed(5)},${p.lat.toFixed(5)}`;
  const key = `r:${c(from)};${c(to)}`;
  const hit = await cached(key);
  if (hit) return hit;
  await polite("routing");
  const u = `${ROUTING}/${c(from)};${c(to)}?overview=simplified&geometries=geojson&alternatives=3`;
  const r = await fetch(u, { headers: { "User-Agent": UA } });
  if (!r.ok) throw new Error(`routing ${r.status}`);
  const res = await r.json() as {
    code: string;
    routes?: { distance: number; duration: number; geometry: { coordinates: number[][] } }[];
  };
  const body = {
    routes: (res.routes ?? []).map((x) => ({
      distance_m: x.distance,
      duration_s: x.duration,
      coordinates: x.geometry.coordinates.map(([lng, lat]) => [
        Math.round(lng * 1e5) / 1e5,
        Math.round(lat * 1e5) / 1e5,
      ]),
    })),
  };
  await store(key, body);
  return body;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return refuse(405, "method");
  if (!ENABLED) return refuse(503, "disabled");

  // A signed-in rider, under their quota. route_quota fails for anon.
  const auth = req.headers.get("authorization") ?? "";
  const quota = await rest("rpc/route_quota", { method: "POST", key: ANON, auth, body: "{}" });
  if (!quota.ok) return refuse(401, "not_authenticated");
  if ((await quota.json()) !== true) return refuse(429, "rate_limited");

  let body: Record<string, unknown>;
  try {
    const text = await req.text();
    if (text.length > 2000) return refuse(400, "bad_request");
    body = JSON.parse(text);
  } catch {
    return refuse(400, "bad_request");
  }

  try {
    if (body.action === "search") {
      const q = typeof body.q === "string" ? body.q.trim().replace(/\s+/g, " ") : "";
      if (q.length < 2 || q.length > 120) return refuse(400, "bad_request");
      return reply(200, await search(q));
    }
    if (body.action === "route") {
      if (!point(body.from) || !point(body.to)) return refuse(400, "bad_request");
      if (km(body.from, body.to) > MAX_KM) return refuse(400, "too_far");
      const r = await route(body.from, body.to) as { routes: unknown[] };
      if (!r.routes.length) return refuse(404, "not_found");
      return reply(200, r);
    }
    return refuse(400, "bad_request");
  } catch (e) {
    console.error("route-plan", e);
    return refuse(502, "upstream");
  }
});
