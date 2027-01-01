// Public live page (docs/06 → share-view, ADR-019). Asks the share-view
// function where the rider is and draws it. Holds no account and no key: the
// part of the address after # is the only thing that opens a ride.
import { buildRouteLine } from '/live/route.js';

const $ = (id) => document.getElementById(id);
const endpoint = document.querySelector('meta[name="share-endpoint"]').content;
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

let token, view, cursor, rideKey, points, seenOnce, problem, clockSkew, timer, misses;

function reset() {
  token = location.hash.slice(1);
  view = cursor = rideKey = problem = null;
  points = new Map();
  seenOnce = false;
  clockSkew = misses = 0;
}

// ---------------------------------------------------------------- asking

async function look() {
  clearTimeout(timer);
  if (!/^[A-Za-z0-9_-]{43}$/.test(token)) {
    problem = 'incomplete';
    return show();
  }
  const asked = token;
  try {
    const res = await fetch(endpoint, {
      method: 'POST',
      // text/plain needs no extra permission request before every look.
      headers: { 'Content-Type': 'text/plain' },
      body: JSON.stringify({ token, since: cursor }),
      signal: AbortSignal.timeout(15000),
    });
    if (asked !== token) return;
    if (res.ok) {
      take(await res.json());
      problem = null;
      misses = 0;
    } else if (res.status === 404) {
      gone();
    } else {
      problem = 'retrying';
    }
  } catch {
    if (asked !== token) return;
    problem = 'retrying';
  }
  show();
  timer = setTimeout(look, pause());
}

function take(v) {
  const key = v.ride ?? null, changed = key !== rideKey;
  if (v.full || changed) points.clear();
  rideKey = key;
  if (key && changed && !v.full) {
    // A ride began since the last look: ask again, for all of it.
    cursor = null;
    view = v;
    return;
  }
  if (v.trail === false) points.clear();
  for (const p of v.points ?? []) points.set(p[2], p);
  cursor = v.cursor;
  clockSkew = Date.parse(v.now) - Date.now();
  seenOnce = true;
  view = v;
}

// Stopped, over or unknown: keep nothing on the page.
function gone() {
  const finished = view?.state === 'finished';
  points.clear();
  cursor = rideKey = null;
  misses++;
  problem = null;
  if (!finished) view = { state: seenOnce ? 'ended' : 'unavailable' };
}

const age = (iso) => iso ? (Date.now() + clockSkew - Date.parse(iso)) / 1000 : Infinity;

function pause() {
  if (problem === 'retrying') return 6000;
  if (view?.ride && cursor === null) return 200;
  switch (view?.state) {
    case 'live': return age(view.seen_at) > 300 ? 12000 : 4000;
    case 'paused': return 8000;
    case 'waiting': return 8000;
    case 'finished': return 60000;
    default: return misses < 60 ? 10000 : 60000;
  }
}

// ---------------------------------------------------------------- words

function span(s) {
  if (s < 60) return `${Math.max(1, Math.round(s))} seconds`;
  const m = Math.round(s / 60);
  if (m < 60) return m === 1 ? '1 minute' : `${m} minutes`;
  const h = Math.round(m / 60);
  return h === 1 ? '1 hour' : `${h} hours`;
}
const clock = (iso) => new Date(iso).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });

function words() {
  const who = view?.name ?? 'The rider';
  switch (view?.state) {
    case 'live': {
      const silent = age(view.seen_at), still = age(view.last_at);
      const title = `${who} is riding`;
      if (silent > 60) return [title, `No signal for ${span(silent)}. The route fills in when their phone reconnects.`, false];
      if (!view.last_at) return [title, 'Waiting for the first GPS position.', true];
      if (view.hidden) return [title, 'Close to where they started, so the exact place is hidden. The map follows from about 300 m on.', true];
      if (still > 60) return [title, `Standing still for ${span(still)}.`, true];
      return [title, still < 10 ? 'Live now.' : `Live. Updated ${span(still)} ago.`, true];
    }
    case 'paused': return [`${who} has paused`, 'This page carries on when they do.', false];
    case 'waiting': return [`${who} hasn’t started yet`, 'Keep this page open. It goes live when the ride starts.', false];
    case 'finished': return [view.safe ? `${who} reached safely` : `${who} has finished`, view.ended_at ? `The ride ended at ${clock(view.ended_at)}.` : 'The ride is over.', false];
    case 'ended': return ['Sharing has ended', 'The rider stopped sharing, or the link ran out.', false];
    case 'unavailable': return ['This link isn’t available', 'It may have been stopped or run out. If it was only just sent to you, keep this page open: it starts as soon as the rider’s phone is online.', false];
    default: return ['Opening the ride', 'One moment.', false];
  }
}

// Arrival time and battery, when the rider shows them. Both are only as fresh
// as the last contact, so after a while without signal they say so.
function phone() {
  if (view?.state !== 'live' && view?.state !== 'paused') return '';
  const old = age(view.seen_at) > 300, parts = [];
  if (view.eta && Date.parse(view.eta) > Date.now() + clockSkew) parts.push(`Expected to arrive around ${clock(view.eta)}.`);
  if (view.battery != null) {
    parts.push(`Phone battery ${old ? 'was ' : ''}${view.battery}%${view.charging ? ', charging' : ''}.`
      + (view.battery <= 15 && !view.charging ? ' If this page stops updating, the phone may have run out.' : ''));
  }
  return parts.join(' ');
}

function show() {
  let [title, detail, live] = words();
  if (problem === 'incomplete') [title, detail] = ['This link is incomplete', 'Ask the rider to send it again, and open the whole link.'];
  if (problem === 'retrying') detail = view ? 'Your connection dropped. Trying again.' : 'Can’t reach REPSI TRACK. Trying again.';
  live &&= problem === null;
  set('title', title);
  set('detail', detail);
  document.title = `${title} | REPSI TRACK`;
  document.body.toggleAttribute('data-live', live);

  const numbers = view?.distance_m !== undefined;
  $('numbers').hidden = !numbers;
  if (numbers) {
    set('distance', (view.distance_m / 1000).toFixed(view.distance_m < 99950 ? 1 : 0));
    $('speed-box').hidden = view.state === 'finished';
    const moving = view.state === 'live' && age(view.last_at) < 15 && view.speed_mps > 0.5;
    set('speed', (moving ? view.speed_mps * 3.6 : 0).toFixed(1));
    const m = Math.floor((view.moving_s ?? 0) / 60);
    set('moving', m < 60 ? `${m} min` : `${Math.floor(m / 60)} h ${String(m % 60).padStart(2, '0')}`);
  }
  set('phone', phone());
  set('note', !view?.ride ? '' : view.state === 'finished'
    ? 'The start and the end of the ride are hidden to protect the rider’s home.'
    : view.expires_at ? `This link works until ${clock(view.expires_at)}.` : 'This link stops when the ride ends.');
  draw(live);
}

function set(id, text) {
  if ($(id).textContent !== text) $(id).textContent = text;
}

// ---------------------------------------------------------------- map

let map, rider, start, following = true, framed = false, drawn = '';

function makeMap(center) {
  map = new maplibregl.Map({
    container: 'map', style: '/assets/assets/map/repsi_dark.json', center, zoom: 15,
    attributionControl: { compact: true }, dragRotate: false, pitchWithRotate: false, touchPitch: false,
  });
  map.touchZoomRotate.disableRotation();
  map.on('dragstart', () => { following = false; $('follow').hidden = !rider; });
  map.on('load', () => {
    const line = (id, data, paint) => {
      map.addSource(id, { type: 'geojson', data });
      map.addLayer({ id, type: 'line', source: id, layout: { 'line-cap': 'round', 'line-join': 'round' }, paint }, firstLabel());
    };
    const none = { type: 'FeatureCollection', features: [] };
    line('jumps', none, { 'line-color': '#f15a24', 'line-opacity': .55, 'line-width': 3, 'line-dasharray': [.1, 2.2] });
    line('route-edge', none, { 'line-color': '#000', 'line-width': 10 });
    line('route', none, { 'line-color': '#f15a24', 'line-width': 5.5 });
    drawn = '';
    show();
  });
}
const firstLabel = () => map.getStyle().layers.find((l) => l.type === 'symbol')?.id;

const pin = (className) => Object.assign(document.createElement('div'), { className });
function place(marker, className, at) {
  if (!at) { marker?.remove(); return null; }
  if (marker) marker.setLngLat(at);
  else marker = new maplibregl.Marker({ element: pin(className) }).setLngLat(at).addTo(map);
  return marker;
}

function draw(live) {
  const list = [...points.values()].sort((a, b) => a[2] - b[2]);
  const here = list.length > 0 && window.maplibregl !== undefined;
  document.body.dataset.view = here ? 'map' : 'none';
  if (!here) {
    // Also takes the last place off a page that was open when sharing ended.
    rider = place(rider); start = place(start);
    if (map?.getSource('route')) for (const id of ['route', 'route-edge', 'jumps']) map.getSource(id).setData({ type: 'FeatureCollection', features: [] });
    $('follow').hidden = true;
    framed = false;
    drawn = '';
    return;
  }
  const parts = view.trail ? buildRouteLine(list) : [[[list[0][1], list[0][0]]]];
  const end = parts[parts.length - 1].at(-1);
  if (!map) {
    try { makeMap(end); } catch { window.maplibregl = undefined; return draw(live); }
  }
  map.resize();

  const showRider = view.state !== 'finished' && !view.hidden;
  rider = place(rider, 'rider', showRider && end);
  rider?.getElement().classList.toggle('live', live);
  start = place(start, 'start', view.trail && parts[0][0]);

  const key = `${list.length}/${list.at(-1)[2]}/${view.state}`;
  if (key !== drawn && map.getSource('route')) {
    const lines = (coordinates) => ({ type: 'Feature', properties: {}, geometry: { type: 'MultiLineString', coordinates } });
    const solid = lines(parts.filter((p) => p.length > 1));
    map.getSource('route').setData(solid);
    map.getSource('route-edge').setData(solid);
    map.getSource('jumps').setData(lines(parts.slice(1).map((p, i) => [parts[i].at(-1), p[0]])));
    drawn = key;
  }
  if (!framed) {
    const all = parts.flat();
    const box = all.reduce((b, c) => b.extend(c), new maplibregl.LngLatBounds(all[0], all[0]));
    map.fitBounds(box, { padding: 56, maxZoom: 15.5, animate: false });
    framed = true;
    if (showRider && map.getZoom() < 13) map.jumpTo({ center: end, zoom: 14 });
  } else if (following && rider) {
    map.easeTo({ center: end, duration: calm ? 0 : 900 });
  }
}

$('follow').addEventListener('click', () => {
  following = true;
  $('follow').hidden = true;
  if (rider) map.easeTo({ center: rider.getLngLat(), zoom: Math.max(map.getZoom(), 14), duration: calm ? 0 : 600 });
});

// ---------------------------------------------------------------- running

// The words say how long ago; keep them true between looks.
setInterval(() => { if (view && problem === null && view.state === 'live') show(); }, 1000);
document.addEventListener('visibilitychange', () => { document.hidden ? clearTimeout(timer) : look(); });
addEventListener('online', look);
addEventListener('hashchange', () => { reset(); show(); look(); });
reset();
look();
