// Garmin Connect link (ADR-028, docs/06 → garmin).
//
// Off until REPSI is approved for Garmin's Connect Developer Program and
// the keys are set. With GARMIN_ENABLED unset, `status` answers
// {enabled: false} (the app shows "Coming soon") and everything else is
// refused with "disabled". Nothing here is live tracking: Garmin's
// Activity API only tells us about activities after they are finished
// and synced from the watch.
//
// One function, three callers:
//   POST {action} with the rider's JWT        app: status | start | disconnect
//   GET  ?code&state                           Garmin's OAuth redirect
//   POST {activityFiles: [...]}                Garmin's push/ping webhook
//
// The webhook carries no signature we can check, so it trusts nothing in
// the body: the Garmin user must have a link here, and the file is
// fetched from Garmin's own API host with that rider's token. A forged
// ping can at most make us download a rider's own activity again.
//
// Endpoints are settings because Garmin hands out the exact URLs with the
// approval; the defaults are the documented OAuth 2.0 PKCE ones. Check
// them against Garmin's documentation before switching on.

const URL_ = Deno.env.get("SUPABASE_URL")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ENABLED = Deno.env.get("GARMIN_ENABLED") === "true";
const CLIENT_ID = Deno.env.get("GARMIN_CLIENT_ID") ?? "";
const CLIENT_SECRET = Deno.env.get("GARMIN_CLIENT_SECRET") ?? "";
const AUTHORIZE = Deno.env.get("GARMIN_AUTHORIZE_URL") ??
  "https://connect.garmin.com/oauth2Confirm";
const TOKEN = Deno.env.get("GARMIN_TOKEN_URL") ??
  "https://diauth.garmin.com/di-oauth2-service/oauth/token";
const USER_ID = Deno.env.get("GARMIN_USER_ID_URL") ??
  "https://apis.garmin.com/wellness-api/rest/user/id";
const DEREGISTER = Deno.env.get("GARMIN_DEREGISTER_URL") ??
  "https://apis.garmin.com/wellness-api/rest/user/registration";
const FILE_HOSTS = (Deno.env.get("GARMIN_FILE_HOSTS") ?? "apis.garmin.com")
  .split(",").map((h) => h.trim());
// Where Garmin sends the rider back: this function's own URL.
const REDIRECT = Deno.env.get("GARMIN_REDIRECT_URL") ?? `${URL_}/functions/v1/garmin`;
const BUCKET = "garmin-files";
const MAX_FILE = 25 * 1024 * 1024;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
const refuse = (status: number, code: string) => reply(status, { error: { code } });
const page = (status: number, text: string) =>
  new Response(
    `<!doctype html><meta name="viewport" content="width=device-width">` +
      `<body style="background:#000;color:#fff;font-family:sans-serif;padding:32px">` +
      `<h1>REPSI TRACK</h1><p>${text}</p></body>`,
    { status, headers: { "Content-Type": "text/html; charset=utf-8" } },
  );

const db = (path: string, init: RequestInit = {}) =>
  fetch(`${URL_}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: SERVICE,
      Authorization: `Bearer ${SERVICE}`,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });

async function riderOf(req: Request): Promise<string | null> {
  const auth = req.headers.get("Authorization");
  if (!auth?.startsWith("Bearer ")) return null;
  const res = await fetch(`${URL_}/auth/v1/user`, {
    headers: { apikey: ANON, Authorization: auth },
  });
  if (!res.ok) return null;
  return (await res.json()).id ?? null;
}

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_")
    .replace(/=+$/, "");
const random = (n: number) => b64url(crypto.getRandomValues(new Uint8Array(n)));

type Link = {
  user_id: string;
  garmin_user_id: string;
  access_token: string;
  refresh_token: string | null;
  access_expires_at: string | null;
};

async function tokens(form: Record<string, string>) {
  const res = await fetch(TOKEN, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ client_id: CLIENT_ID, client_secret: CLIENT_SECRET, ...form }),
  });
  if (!res.ok) throw new Error(`token ${res.status}`);
  const t = await res.json();
  return {
    access_token: t.access_token as string,
    refresh_token: (t.refresh_token as string | undefined) ?? null,
    access_expires_at: t.expires_in
      ? new Date(Date.now() + (t.expires_in - 60) * 1000).toISOString()
      : null,
  };
}

async function freshToken(link: Link): Promise<string> {
  const expired = link.access_expires_at && new Date(link.access_expires_at) < new Date();
  if (!expired || !link.refresh_token) return link.access_token;
  const t = await tokens({ grant_type: "refresh_token", refresh_token: link.refresh_token });
  await db(`garmin_links?user_id=eq.${link.user_id}`, {
    method: "PATCH",
    body: JSON.stringify({ ...t, refresh_token: t.refresh_token ?? link.refresh_token }),
  });
  return t.access_token;
}

// ---- app actions ---------------------------------------------------------

async function app(req: Request): Promise<Response> {
  const body = await req.json().catch(() => ({}));
  const uid = await riderOf(req);
  if (!uid) return refuse(401, "unauthorized");

  if (body.action === "status") {
    if (!ENABLED) return reply(200, { enabled: false, connected: false });
    const rows = await (await db(`garmin_links?user_id=eq.${uid}&select=connected_at`)).json();
    return reply(200, {
      enabled: true,
      connected: rows.length > 0,
      connected_at: rows[0]?.connected_at ?? null,
    });
  }
  if (!ENABLED) return refuse(503, "disabled");

  if (body.action === "start") {
    const state = random(24);
    const verifier = random(48);
    const challenge = b64url(
      new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))),
    );
    // Old, unused states of this rider go first.
    await db(`garmin_oauth_states?user_id=eq.${uid}`, { method: "DELETE" });
    const saved = await db("garmin_oauth_states", {
      method: "POST",
      body: JSON.stringify({ state, user_id: uid, code_verifier: verifier }),
    });
    if (!saved.ok) return refuse(500, "upstream");
    const url = new URL(AUTHORIZE);
    url.search = new URLSearchParams({
      response_type: "code",
      client_id: CLIENT_ID,
      code_challenge: challenge,
      code_challenge_method: "S256",
      redirect_uri: REDIRECT,
      state,
    }).toString();
    return reply(200, { url: url.toString() });
  }

  if (body.action === "disconnect") {
    const rows: Link[] = await (await db(`garmin_links?user_id=eq.${uid}`)).json();
    if (rows[0]) {
      // Tell Garmin to stop sending; remove our side even if that fails.
      try {
        await fetch(DEREGISTER, {
          method: "DELETE",
          headers: { Authorization: `Bearer ${await freshToken(rows[0])}` },
        });
      } catch (_) { /* the link goes anyway */ }
    }
    await db(`garmin_links?user_id=eq.${uid}`, { method: "DELETE" });
    return reply(200, { connected: false });
  }
  return refuse(400, "bad_request");
}

// ---- OAuth redirect ------------------------------------------------------

async function callback(url: URL): Promise<Response> {
  if (!ENABLED) return page(503, "Garmin Connect is not switched on yet.");
  const code = url.searchParams.get("code");
  const state = url.searchParams.get("state");
  if (!code || !state) return page(400, "Garmin didn't finish connecting. Try again from the app.");
  const rows = await (await db(
    `garmin_oauth_states?state=eq.${encodeURIComponent(state)}&select=user_id,code_verifier,created_at`,
  )).json();
  await db(`garmin_oauth_states?state=eq.${encodeURIComponent(state)}`, { method: "DELETE" });
  const s = rows[0];
  if (!s || Date.now() - new Date(s.created_at).getTime() > 15 * 60 * 1000) {
    return page(400, "That link has expired. Start again from the app.");
  }
  try {
    const t = await tokens({
      grant_type: "authorization_code",
      code,
      code_verifier: s.code_verifier,
      redirect_uri: REDIRECT,
    });
    const who = await fetch(USER_ID, { headers: { Authorization: `Bearer ${t.access_token}` } });
    if (!who.ok) throw new Error(`user id ${who.status}`);
    const garminUser = (await who.json()).userId as string;
    // One Garmin account belongs to one rider: a new link replaces an old one.
    await db(`garmin_links?garmin_user_id=eq.${encodeURIComponent(garminUser)}`, {
      method: "DELETE",
    });
    const saved = await db("garmin_links", {
      method: "POST",
      headers: { Prefer: "resolution=merge-duplicates" },
      body: JSON.stringify({ user_id: s.user_id, garmin_user_id: garminUser, ...t }),
    });
    if (!saved.ok) throw new Error(`save ${saved.status}`);
  } catch (e) {
    console.error("garmin callback", (e as Error).message);
    return page(502, "Garmin didn't answer. Try again from the app in a minute.");
  }
  return page(200, "Garmin is connected. Go back to the app; finished rides will arrive there.");
}

// ---- webhook -------------------------------------------------------------

type Ping = {
  userId?: string;
  summaryId?: string;
  fileType?: string;
  callbackURL?: string;
  startTimeInSeconds?: number;
  activityName?: string;
};

async function take(p: Ping) {
  if (!p.userId || !p.summaryId || !p.callbackURL) return;
  if ((p.fileType ?? "FIT").toUpperCase() !== "FIT") return;
  const file = new URL(p.callbackURL);
  if (file.protocol !== "https:" || !FILE_HOSTS.includes(file.hostname)) return;
  const links: Link[] = await (await db(
    `garmin_links?garmin_user_id=eq.${encodeURIComponent(p.userId)}`,
  )).json();
  const link = links[0];
  if (!link) return;
  const summary = p.summaryId.replace(/[^A-Za-z0-9_-]/g, "").slice(0, 80);
  if (!summary) return;

  const res = await fetch(file, { headers: { Authorization: `Bearer ${await freshToken(link)}` } });
  if (!res.ok) throw new Error(`file ${res.status}`);
  const bytes = new Uint8Array(await res.arrayBuffer());
  if (bytes.length === 0 || bytes.length > MAX_FILE) return;

  const path = `${link.user_id}/${summary}.fit`;
  const up = await fetch(`${URL_}/storage/v1/object/${BUCKET}/${path}`, {
    method: "POST",
    headers: {
      apikey: SERVICE,
      Authorization: `Bearer ${SERVICE}`,
      "Content-Type": "application/octet-stream",
      "x-upsert": "true",
    },
    body: bytes,
  });
  if (!up.ok) throw new Error(`store ${up.status}`);
  await db("garmin_inbox?on_conflict=user_id,summary_id", {
    method: "POST",
    headers: { Prefer: "resolution=ignore-duplicates" },
    body: JSON.stringify({
      user_id: link.user_id,
      summary_id: summary,
      file_path: path,
      start_time: p.startTimeInSeconds
        ? new Date(p.startTimeInSeconds * 1000).toISOString()
        : null,
      name: p.activityName?.slice(0, 80) ?? null,
    }),
  });
}

async function webhook(body: { activityFiles?: Ping[] }): Promise<Response> {
  if (!ENABLED) return refuse(503, "disabled");
  let failed = false;
  for (const p of (body.activityFiles ?? []).slice(0, 100)) {
    try {
      await take(p);
    } catch (e) {
      // Logged without tokens or file contents. A ride must not be lost, so
      // Garmin is told to send the ping again; storing it twice does no harm.
      failed = true;
      console.error("garmin ping", (e as Error).message);
    }
  }
  return failed ? refuse(503, "retry") : reply(200, { ok: true });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  const url = new URL(req.url);
  if (req.method === "GET") return callback(url);
  if (req.method !== "POST") return refuse(405, "bad_request");
  const body = await req.clone().json().catch(() => null);
  if (!body || typeof body !== "object") return refuse(400, "bad_request");
  // The app sends {action} with its JWT (checked in app()); Garmin sends pings.
  if (typeof body.action === "string") return app(req);
  return webhook(body);
});
