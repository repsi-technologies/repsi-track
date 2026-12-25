// Route planner for journeys (ADR-027, docs/06 → route-plan).
//
// The app never calls OpenStreetMap's public services itself. This function
// does, on behalf of a signed-in rider, because their usage policies ask
// apps to identify themselves, stay under 1 request per second, cache
// answers, never autocomplete, and be able to switch service without an
// app update:
//   - place search: Nominatim (GEOCODE_URL), on submit only;
//   - cycling routes: OSRM with the bike profile (ROUTING_URL), by default
//     FOSSGIS's public server;
//   - wind and weather: MET Norway (WEATHER_URL), which wants apps to go
//     through a server of their own and to wait for the Expires time.
// Both URLs are settings, so a self-hosted OSRM/Valhalla or a paid
// provider replaces them without a release. ROUTE_PLAN_ENABLED=false
// switches the planner off ("disabled").
//
// Body (JSON): {action: "search", q} → {places: [{label, lat, lng}]}
//              {action: "route", from: {lat, lng}, to: {lat, lng}}
//                → {routes: [{distance_m, duration_s, coordinates: [[lng, lat]…]}]}
//              {action: "weather", points: [{lat, lng}…]} (at most 5, rounded
//                to 0.1°) → {points: [{lat, lng, hours: [{at, temp_c, wind_mps,
//                wind_from_deg, rain_mm, symbol}…]}]}, the next 24 hours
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
const WEATHER = Deno.env.get("WEATHER_URL") ??
  "https://api.met.no/weatherapi/locationforecast/2.0/compact";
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

// The same line with fewer points, never further than [m] metres from the
// original (Douglas-Peucker). Riders follow it on the map, so it has to stay
// on the road.
function simplify(line: number[][], m: number): number[][] {
  if (line.length < 3) return line;
  const ky = 110540;
  const keep = new Uint8Array(line.length);
  keep[0] = keep[line.length - 1] = 1;
  const todo: [number, number][] = [[0, line.length - 1]];
  while (todo.length) {
    const [a, b] = todo.pop()!;
    const kx = 111320 * Math.cos((line[a][1] * Math.PI) / 180);
    const dx = (line[b][0] - line[a][0]) * kx, dy = (line[b][1] - line[a][1]) * ky;
    const len2 = dx * dx + dy * dy;
    let far = 0, at = -1;
    for (let i = a + 1; i < b; i++) {
      const px = (line[i][0] - line[a][0]) * kx, py = (line[i][1] - line[a][1]) * ky;
      const t = len2 ? Math.min(1, Math.max(0, (px * dx + py * dy) / len2)) : 0;
      const d = Math.hypot(px - t * dx, py - t * dy);
      if (d > far) [far, at] = [d, i];
    }
    if (far > m) {
      keep[at] = 1;
      todo.push([a, at], [at, b]);
    }
  }
  return line.filter((_, i) => keep[i]);
}

// 10 m from the road, and further only where a long route has too many points.
function thin(line: number[][]): number[][] {
  let m = 10, out = simplify(line, m);
  while (out.length > 8000) out = simplify(line, m *= 2);
  return out;
}

type Step = {
  time: string;
  data: {
    instant: { details: Record<string, number> };
    next_1_hours?: { summary?: { symbol_code?: string }; details?: { precipitation_amount?: number } };
  };
};

// One place, rounded to 0.1° (about 11 km): enough for a forecast, and too
// rough to say where a rider is.
async function weatherAt(p: { lat: number; lng: number }) {
  const lat = p.lat.toFixed(1), lng = p.lng.toFixed(1);
  const key = `w:${lat},${lng}`;
  const hit = await cached(key) as { expires: string; hours: unknown[] } | null;
  if (hit && Date.parse(hit.expires) > Date.now()) {
    return { lat: Number(lat), lng: Number(lng), hours: hit.hours };
  }
  await polite("weather");
  const r = await fetch(`${WEATHER}?lat=${lat}&lon=${lng}`, { headers: { "User-Agent": UA } });
  if (!r.ok) throw new Error(`weather ${r.status}`);
  const res = await r.json() as { properties: { timeseries: Step[] } };
  const hours = res.properties.timeseries.slice(0, 24).map((s) => ({
    at: s.time,
    temp_c: s.data.instant.details.air_temperature,
    wind_mps: s.data.instant.details.wind_speed,
    wind_from_deg: s.data.instant.details.wind_from_direction,
    rain_mm: s.data.next_1_hours?.details?.precipitation_amount ?? null,
    symbol: s.data.next_1_hours?.summary?.symbol_code ?? null,
  }));
  const until = Date.parse(r.headers.get("expires") ?? "") || 0;
  const expires = new Date(Math.max(until, Date.now() + 36e5)).toISOString();
  await store(key, { expires, hours });
  return { lat: Number(lat), lng: Number(lng), hours };
}

async function route(from: { lat: number; lng: number }, to: { lat: number; lng: number }) {
  const c = (p: { lat: number; lng: number }) => `${p.lng.toFixed(5)},${p.lat.toFixed(5)}`;
  // "r2": lines close to the road; "r:" had rough ones.
  const key = `r2:${c(from)};${c(to)}`;
  const hit = await cached(key);
  if (hit) return hit;
  await polite("routing");
  const u = `${ROUTING}/${c(from)};${c(to)}?overview=full&geometries=geojson&alternatives=3`;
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
      coordinates: thin(x.geometry.coordinates).map(([lng, lat]) => [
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
    if (body.action === "weather") {
      const pts = body.points;
      if (!Array.isArray(pts) || !pts.length || pts.length > 5 || !pts.every(point)) {
        return refuse(400, "bad_request");
      }
      const points = [];
      for (const p of pts) points.push(await weatherAt(p));
      return reply(200, { points });
    }
    return refuse(400, "bad_request");
  } catch (e) {
    console.error("route-plan", e);
    return refuse(502, "upstream");
  }
});
