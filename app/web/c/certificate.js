// Checks a ride certificate (docs/06 → certificate-view, ADR-038). Shows only
// what the server answers; nothing on this page comes from the link itself.
const $ = (id) => document.getElementById(id);
const endpoint = document.querySelector('meta[name="certificate-endpoint"]').content;

let asked = 0;

async function check() {
  const code = decodeURIComponent(location.hash.slice(1)).trim();
  const mine = ++asked;
  $('ride').hidden = true;
  $('ask').hidden = false;
  $('code').value = code;
  if (!code) return say('Check a ride', 'Type the code from the certificate, or scan its QR code.');
  say('Checking', 'One moment.');
  let res, view;
  try {
    res = await fetch(endpoint, {
      method: 'POST',
      // text/plain needs no extra permission request.
      headers: { 'Content-Type': 'text/plain' },
      body: JSON.stringify({ code }),
      signal: AbortSignal.timeout(15000),
    });
    view = await res.json();
  } catch {
    if (mine === asked) say('Can’t check right now', 'Check your connection, then press Check again.');
    return;
  }
  if (mine !== asked) return;
  if (res.status === 404) return say('No such certificate', 'The code is wrong, or the rider withdrew the certificate. Whoever shows it to you, don’t count on it.');
  if (!res.ok) return say('Can’t check right now', 'Wait a minute, then press Check again.');
  show(view);
}

function say(title, detail) {
  $('title').textContent = title;
  $('detail').textContent = detail;
  document.title = `${title} | REPSI TRACK`;
}

function show(v) {
  const f = v.facts;
  say(v.name, v.title ? `${v.title}. This certificate is real.` : 'This certificate is real.');
  $('ask').hidden = true;
  $('ride').hidden = false;
  $('distance').firstElementChild.textContent = (f.distance_m / 1000).toFixed(1);
  const rows = [
    ['Started', when(f.started_at)],
    ['Finished', when(f.ended_at)],
    ['Start to finish', span((Date.parse(f.ended_at) - Date.parse(f.started_at)) / 1000)],
    ['Time moving', span(f.moving_s)],
    ['GPS points', f.points.toLocaleString()],
    ['Gaps of 2 minutes or more', f.gaps ? `${f.gaps}, the longest ${span(f.longest_gap_s)}` : 'None'],
  ];
  if (f.gaps) rows.push(['Distance inside gaps', `${(f.gap_m / 1000).toFixed(1)} km`]);
  rows.push(['Faster than 80 km/h', f.fast_m >= 50 ? `${(f.fast_m / 1000).toFixed(1)} km` : 'Nowhere']);
  $('facts').replaceChildren(...rows.map(([name, value]) => {
    const box = document.createElement('div');
    const dt = document.createElement('dt'), dd = document.createElement('dd');
    dt.textContent = name;
    dd.textContent = value;
    box.append(dt, dd);
    return box;
  }));
  $('proof').textContent = `REPSI TRACK worked these numbers out from the points the phone recorded. ${f.on_time_pct}% of them reached our server within 15 minutes of being recorded, which can’t be added afterwards.`
    + (f.on_time_pct < 50 ? ' The rest came later, as happens on roads without internet.' : '');
  $('note').textContent = `Certificate ${v.code.match(/.{4}/g).join('-')}, made on ${when(v.issued_at)}. Times are in your own time zone.`
    + (v.route ? ' The start and the end of the route are left out.' : '');
  draw(v.route);
}

const when = (iso) => new Date(iso).toLocaleString([], { day: 'numeric', month: 'short', year: 'numeric', hour: 'numeric', minute: '2-digit' });
function span(s) {
  const m = Math.round(s / 60), h = Math.floor(m / 60);
  return h ? `${h} h ${String(m % 60).padStart(2, '0')} min` : `${m} min`;
}

// The shape only, without a map.
function draw(route) {
  const shown = route?.length > 1;
  // An SVG element has the attribute but not the property.
  $('route').toggleAttribute('hidden', !shown);
  if (!shown) return;
  const k = Math.cos(route[0][0] * Math.PI / 180);
  const xy = route.map(([lat, lng]) => [lng * k, -lat]);
  const xs = xy.map((p) => p[0]), ys = xy.map((p) => p[1]);
  const low = (a) => a.reduce((x, y) => Math.min(x, y)), high = (a) => a.reduce((x, y) => Math.max(x, y));
  const x0 = low(xs), y0 = low(ys), w = high(xs) - x0 || 1e-6, h = high(ys) - y0 || 1e-6;
  const s = Math.min(94 / w, 54 / h);
  const at = ([x, y]) => `${((x - x0) * s + (100 - w * s) / 2).toFixed(2)} ${((y - y0) * s + (60 - h * s) / 2).toFixed(2)}`;
  $('route').firstElementChild.setAttribute('d', 'M' + xy.map(at).join('L'));
}

function go() {
  const code = $('code').value.trim();
  if (`#${code}` === location.hash) check();
  else location.hash = code;
}
$('check').addEventListener('click', go);
$('code').addEventListener('keydown', (e) => { if (e.key === 'Enter') go(); });
addEventListener('hashchange', check);
check();
