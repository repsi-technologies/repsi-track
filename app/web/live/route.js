// The line drawn on the live page. The same steps as the app's
// lib/features/tracking/domain/route_builder.dart (explained there); change
// both together. test/fixtures/route_line.json holds the shared example.
const EARTH = 6371008.8, RAD = Math.PI / 180;
const LOST_S = 20, LOST_M = 150, ACCEL = 1.8, SIMPLIFY_M = 1;

// points: [[lat, lng, epochMs, accuracyM], …] in time order.
// Returns [[[lng, lat], …], …]: one list per unbroken stretch.
export function buildRouteLine(points) {
  const parts = [];
  let run = [];
  for (const p of points) {
    const last = run[run.length - 1];
    if (last && (p[2] - last[2]) / 1000 >= LOST_S && metres(last, p) > LOST_M) {
      parts.push(draw(run));
      run = [];
    }
    run.push(p);
  }
  if (run.length) parts.push(draw(run));
  return parts;
}

export function metres(a, b) {
  const dLat = (b[0] - a[0]) * RAD, dLng = (b[1] - a[1]) * RAD;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(a[0] * RAD) * Math.cos(b[0] * RAD) * Math.sin(dLng / 2) ** 2;
  return 2 * EARTH * Math.asin(Math.min(1, Math.sqrt(h)));
}

const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

function draw(run) {
  const [lat0, lng0] = run[0];
  const perLat = EARTH * RAD, perLng = perLat * Math.cos(lat0 * RAD);
  const fixes = run.map(([lat, lng, t, acc]) => ({
    x: (lng - lng0) * perLng, y: (lat - lat0) * perLat, t: t / 1000, acc,
  }));
  return simplify(smooth(withoutStandingStill(withoutSpikes(fixes))))
    .map((p) => [lng0 + p.x / perLng, lat0 + p.y / perLat]);
}

function withoutSpikes(p) {
  if (p.length < 3) return p;
  const out = [p[0]];
  for (let i = 1; i < p.length - 1; i++) {
    const last = out[out.length - 1];
    const a = dist(last, p[i]), b = dist(p[i], p[i + 1]);
    const far = Math.max(25, 3 * p[i].acc);
    if (a > far && b > far && a + b > 4 * dist(last, p[i + 1])) continue;
    out.push(p[i]);
  }
  out.push(p[p.length - 1]);
  return out;
}

function withoutStandingStill(p) {
  if (p.length < 3) return p;
  const out = [p[0]];
  for (let i = 1; i < p.length - 1; i++) {
    if (dist(out[out.length - 1], p[i]) >= Math.max(2.5, 0.5 * p[i].acc)) out.push(p[i]);
  }
  out.push(p[p.length - 1]);
  return out;
}

const noise = (f) => (0.6 * Math.min(30, Math.max(3, f.acc))) ** 2;

function smooth(p) {
  const n = p.length;
  if (n < 3) return p;
  const s = [{ x: p[0].x, y: p[0].y, vx: 0, vy: 0, p00: noise(p[0]), p01: 0, p11: 100 }];
  const a2 = ACCEL * ACCEL;
  for (let k = 1; k < n; k++) {
    const o = s[k - 1], dt = Math.max(0.1, p[k].t - p[k - 1].t);
    const q00 = o.p00 + 2 * dt * o.p01 + dt * dt * o.p11 + (a2 * dt ** 4) / 4;
    const q01 = o.p01 + dt * o.p11 + (a2 * dt ** 3) / 2;
    const q11 = o.p11 + a2 * dt * dt;
    const sum = q00 + noise(p[k]), g0 = q00 / sum, g1 = q01 / sum;
    const px = o.x + dt * o.vx, py = o.y + dt * o.vy;
    const ex = p[k].x - px, ey = p[k].y - py;
    s.push({
      x: px + g0 * ex, y: py + g0 * ey, vx: o.vx + g1 * ex, vy: o.vy + g1 * ey,
      p00: (1 - g0) * q00, p01: (1 - g0) * q01, p11: q11 - g1 * q01, q00, q01, q11,
    });
  }
  for (let k = n - 2; k >= 0; k--) {
    const f = s[k], g = s[k + 1], dt = Math.max(0.1, p[k + 1].t - p[k].t);
    const det = g.q00 * g.q11 - g.q01 * g.q01;
    const a = f.p00 + dt * f.p01, b = f.p01, c = f.p01 + dt * f.p11, d = f.p11;
    const c00 = (a * g.q11 - b * g.q01) / det, c01 = (b * g.q00 - a * g.q01) / det;
    const c10 = (c * g.q11 - d * g.q01) / det, c11 = (d * g.q00 - c * g.q01) / det;
    const dx = g.x - (f.x + dt * f.vx), dvx = g.vx - f.vx;
    const dy = g.y - (f.y + dt * f.vy), dvy = g.vy - f.vy;
    f.x += c00 * dx + c01 * dvx;
    f.y += c00 * dy + c01 * dvy;
    f.vx += c10 * dx + c11 * dvx;
    f.vy += c10 * dy + c11 * dvy;
  }
  return s;
}

function simplify(p) {
  if (p.length < 3) return p;
  const keep = new Set([0, p.length - 1]), todo = [[0, p.length - 1]];
  while (todo.length) {
    const [from, to] = todo.pop();
    let worst = SIMPLIFY_M, at = -1;
    for (let i = from + 1; i < to; i++) {
      const d = toSegment(p[i], p[from], p[to]);
      if (d > worst) [worst, at] = [d, i];
    }
    if (at < 0) continue;
    keep.add(at);
    todo.push([from, at], [at, to]);
  }
  return p.filter((_, i) => keep.has(i));
}

function toSegment(p, a, b) {
  const dx = b.x - a.x, dy = b.y - a.y, len2 = dx * dx + dy * dy;
  const t = len2 === 0 ? 0 : Math.min(1, Math.max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2));
  return Math.hypot(p.x - a.x - t * dx, p.y - a.y - t * dy);
}
