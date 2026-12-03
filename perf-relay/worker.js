// VIctory perf relay: a Cloudflare Worker that takes a Perf Logger report from anyone's PC and
// stores it in the private repository's perf-reports branch (reports/<file>.json), so testers need
// no GitHub account and the repository's key never leaves Cloudflare.
//
// Set up (see README.md beside this file): paste this file into a new Worker, add the secret
// GITHUB_TOKEN (a fine-grained token for this one repository, Contents: read and write), deploy, and
// put the Worker's address in Perf Logger.ps1 ($DefaultRelay).
//
// What it takes: POST /report, a JSON report of schema 1, at most 256 KB. Every field is checked and
// rebuilt from a fixed list: anything not on it is dropped, text is cut short and kept to plain
// characters, and settings with a path in them are left out. It keeps no address of the sender; a
// sender is held to REPORTS_PER_HOUR reports an hour (counted per Cloudflare location).

const REPO = 'HelmXGaming/Winning-HxG-Build';
const BRANCH = 'perf-reports';
const MAX_BYTES = 256 * 1024;
const REPORTS_PER_HOUR = 12;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'GET' && url.pathname === '/') return reply(200, { relay: 'VIctory perf relay', post: '/report' });
    if (url.pathname !== '/report') return reply(404, { error: 'not found' });
    if (request.method !== 'POST') return reply(405, { error: 'POST a report' });
    if (!env.GITHUB_TOKEN) return reply(500, { error: 'the relay has no GITHUB_TOKEN secret yet' });

    if (Number(request.headers.get('content-length') || 0) > MAX_BYTES) return reply(413, { error: 'report too large' });
    const raw = await request.text();
    if (raw.length > MAX_BYTES) return reply(413, { error: 'report too large' });

    if (!(await allowed(request))) return reply(429, { error: `at most ${REPORTS_PER_HOUR} reports an hour from one place` });

    let report;
    try { report = JSON.parse(raw); } catch { return reply(400, { error: 'not JSON' }); }
    const clean = check(report);
    if (typeof clean === 'string') return reply(400, { error: clean });
    clean.received = new Date().toISOString().replace(/\.\d+Z$/, 'Z');

    const name = fileName(clean);
    const res = await fetch(`https://api.github.com/repos/${REPO}/contents/reports/${name}`, {
      method: 'PUT',
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'victory-perf-relay',
      },
      body: JSON.stringify({ message: `perf: ${name}`, branch: BRANCH, content: base64(JSON.stringify(clean, null, 2)) }),
    });
    if (!res.ok) return reply(502, { error: `the repository did not take it (GitHub ${res.status})` });
    return reply(201, { stored: `reports/${name}` });
  },
};

function reply(status, body) {
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
}

// A count per sender in this location's cache, an hour long. The address is only the cache's key
// (hashed), never stored in a report.
async function allowed(request) {
  const ip = request.headers.get('CF-Connecting-IP') || 'unknown';
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(`victory-perf:${ip}`));
  const key = new Request(`https://perf-relay.internal/limit/${[...new Uint8Array(hash)].slice(0, 12).map((b) => b.toString(16).padStart(2, '0')).join('')}`);
  const cache = caches.default;
  const seen = await cache.match(key);
  const count = seen ? Number(await seen.text()) || 0 : 0;
  if (count >= REPORTS_PER_HOUR) return false;
  await cache.put(key, new Response(String(count + 1), { headers: { 'Cache-Control': 'max-age=3600' } }));
  return true;
}

// ---- the report, rebuilt from what is allowed ----

// Plain text, cut to `most` characters: letters, digits, spaces and a few marks; nothing else survives.
function text(v, most) {
  if (typeof v !== 'string') return '';
  return v.replace(/[^A-Za-z0-9 .,()+@#&'_\-]/g, '').replace(/\s+/g, ' ').trim().slice(0, most);
}

function num(v, lo, hi) {
  return typeof v === 'number' && Number.isFinite(v) && v >= lo && v <= hi ? v : null;
}

function check(r) {
  if (!r || typeof r !== 'object' || Array.isArray(r)) return 'a report is a JSON object';
  if (r.schema !== 1) return 'unknown report schema';
  if (typeof r.when !== 'string' || !/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(r.when)) return 'when: not a time';
  const m = r.machine, run = r.run, me = r.measured;
  if (!m || typeof m !== 'object' || !run || typeof run !== 'object' || !me || typeof me !== 'object') return 'machine, run and measured are needed';

  const machine = {
    kind: m.kind === 'laptop' ? 'laptop' : 'desktop',
    gpu: text(m.gpu, 80),
    vram_gb: num(m.vram_gb, 0, 512),
    driver: text(m.driver, 24),
    cpu: text(m.cpu, 80),
    cores: num(m.cores, 0, 1024),
    threads: num(m.threads, 0, 2048),
    ram_gb: num(m.ram_gb, 0, 8192),
  };
  if (!machine.gpu) return 'machine.gpu is needed';

  const switches = {};
  if (run.switches && typeof run.switches === 'object' && !Array.isArray(run.switches)) {
    for (const [k, v] of Object.entries(run.switches).slice(0, 400)) {
      if (!/^VICTORY_[A-Z0-9_]{1,60}$/.test(k) || typeof v !== 'string' || /[\\/:]/.test(v)) continue;
      switches[k] = text(v, 80);
    }
  }
  const fg = num(run.frame_generation, 1, 8);
  const runOut = {
    preset: text(run.preset, 40) || 'custom',
    console: run.console === 'series-s' ? 'series-s' : 'series-x',
    resolution: text(run.resolution, 16),
    dlss: text(run.dlss, 20),
    frame_generation: fg === null ? 1 : Math.round(fg),
    fps_cap: text(String(run.fps_cap ?? ''), 8),
    switches,
  };

  const fields = ['seconds', 'lines', 'first_seconds_left_out', 'fps_median', 'fps_slowest_tenth', 'fps_fastest_tenth',
    'shown_fps_median', 'ms_per_frame_median', 'preparing_ms_median', 'copies_ms_median', 'textures_ms_median',
    'gpu_ms_median', 'draws_median', 'dropped_draws_mean', 'pipelines_being_made_at_end'];
  const measured = {};
  for (const f of fields) measured[f] = num(me[f], 0, 1e7);
  if (measured.fps_median === null || measured.seconds === null) return 'measured.fps_median and measured.seconds are needed';

  const samples = [];
  if (Array.isArray(r.samples)) {
    for (const s of r.samples.slice(0, 5000)) {
      if (!Array.isArray(s) || s.length !== 4) continue;
      const row = s.map((x) => num(x, 0, 1e7));
      if (row.every((x) => x !== null)) samples.push(row);
    }
  }

  return {
    schema: 1,
    when: r.when,
    note: text(r.note, 80),
    machine,
    windows_build: text(r.windows_build, 24),
    run: runOut,
    measured,
    samples,
  };
}

function slug(s, most) {
  return s.toLowerCase().replace(/nvidia|geforce/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, most) || 'x';
}

// <yyyy-MM-dd_HHmm>_<kind>-<gpu>_<preset>_<6 random hex>.json: made here, never from the sender's text as it is.
function fileName(r) {
  const t = r.when.slice(0, 16).replace('T', '_').replace(':', '');
  const rnd = [...crypto.getRandomValues(new Uint8Array(3))].map((b) => b.toString(16).padStart(2, '0')).join('');
  return `${t}_${r.machine.kind}-${slug(r.machine.gpu, 40)}_${slug(r.run.preset, 30)}_${rnd}.json`;
}

function base64(s) {
  const bytes = new TextEncoder().encode(s);
  let bin = '';
  for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(bin);
}
