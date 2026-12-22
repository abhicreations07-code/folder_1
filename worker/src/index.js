// Chinnari files on Cloudflare R2.
//   GET/HEAD /f/<key>          -> anyone (app plays videos/audio/PDF/images; Range supported)
//   PUT      /u/<key>          -> admin only, one request (files up to ~90 MB)
//   POST     /m/<key>?start    -> admin, start a big upload (returns uploadId)
//   PUT      /m/<key>?id=..&n=N-> admin, one 50 MB piece
//   POST     /m/<key>?id=..&done -> admin, finish (body: [{n, etag}])
// Admin = Firebase login of project chinnari-1cc41 whose admins/<uid> document exists
// (same rule the app already uses). No secret key is kept inside the APK.

// PROJECT / ADMIN_EMAILS come from wrangler.toml [vars] (one worker per app).
const JWKS = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const KEY_OK = /^[A-Za-z0-9][A-Za-z0-9._\-\/]{0,300}$/;

let keys = null, keysUntil = 0;
const adminCache = new Map(); // uid -> until (ms)

function b64urlBytes(s) {
  s = s.replace(/-/g, '+').replace(/_/g, '/');
  while (s.length % 4) s += '=';
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
const b64urlJson = (s) => JSON.parse(new TextDecoder().decode(b64urlBytes(s)));

async function googleKeys() {
  if (keys && Date.now() < keysUntil) return keys;
  const r = await fetch(JWKS);
  if (!r.ok) throw new Error('keys ' + r.status);
  const m = /max-age=(\d+)/.exec(r.headers.get('cache-control') || '');
  keys = (await r.json()).keys || [];
  keysUntil = Date.now() + (m ? +m[1] : 3600) * 1000;
  return keys;
}

async function verifyIdToken(tok, PROJECT) {
  const parts = tok.split('.');
  if (parts.length !== 3) throw new Error('bad token');
  const head = b64urlJson(parts[0]);
  const body = b64urlJson(parts[1]);
  const now = Date.now() / 1000;
  if (head.alg !== 'RS256') throw new Error('alg');
  if (body.aud !== PROJECT || body.iss !== 'https://securetoken.google.com/' + PROJECT) throw new Error('project');
  if (!body.sub || body.exp < now || body.iat > now + 300) throw new Error('expired');
  const jwk = (await googleKeys()).find((k) => k.kid === head.kid);
  if (!jwk) throw new Error('kid');
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64urlBytes(parts[2]),
    new TextEncoder().encode(parts[0] + '.' + parts[1]));
  if (!ok) throw new Error('signature');
  return body;
}

// returns null when allowed, else an error Response
async function needAdmin(req, env) {
  const PROJECT = env.PROJECT;
  // admin PIN (worker secret ADMIN_PIN) — Firebase లేకుండా
  const pin = req.headers.get('x-admin-pin');
  if (pin) {
    if (env.ADMIN_PIN && pin === String(env.ADMIN_PIN)) return null;
    await new Promise((r) => setTimeout(r, 1500)); // తప్పు PIN — నెమ్మదిగా
    return text(403, env.ADMIN_PIN ? 'Admin key తప్పు' : 'Admin key ఇంకా పెట్టలేదు');
  }
  const a = req.headers.get('authorization') || '';
  const tok = a.startsWith('Bearer ') ? a.slice(7) : '';
  if (!tok) return text(401, 'Login అవ్వలేదు (no token)');
  let body;
  try {
    body = await verifyIdToken(tok, PROJECT);
  } catch (e) {
    return text(401, 'Login పాతబడింది, మళ్ళీ login అవ్వండి (' + e.message + ')');
  }
  const uid = body.sub;
  // email list (The Leader admin web login)
  if (env.ADMIN_EMAILS !== undefined) {
    const list = String(env.ADMIN_EMAILS).toLowerCase().split(',').map((x) => x.trim()).filter(Boolean);
    const mail = String(body.email || '').toLowerCase();
    if (mail && list.includes(mail)) return null;
    return text(403, 'ఈ email (' + (body.email || '-') + ') కి upload అనుమతి లేదు');
  }
  // Firestore admins/<uid> (Chinnari)
  if ((adminCache.get(uid) || 0) > Date.now()) return null;
  const r = await fetch(`https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents/admins/${uid}`,
    { headers: { authorization: 'Bearer ' + tok } });
  if (r.ok) {
    adminCache.set(uid, Date.now() + 10 * 60 * 1000);
    return null;
  }
  return text(403, 'ఈ login admin కాదు (' + r.status + ')');
}

const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, HEAD, PUT, POST, DELETE, OPTIONS',
  'access-control-allow-headers': 'authorization, content-type, range',
  'access-control-expose-headers': 'content-length, content-range, etag',
  'access-control-max-age': '86400',
};

const text = (status, msg) => new Response(msg, { status, headers: { 'content-type': 'text/plain; charset=utf-8' } });
const json = (o) => new Response(JSON.stringify(o), { headers: { 'content-type': 'application/json' } });

function meta(req) {
  return {
    httpMetadata: {
      contentType: req.headers.get('content-type') || 'application/octet-stream',
      cacheControl: 'public, max-age=31536000, immutable',
    },
  };
}

async function serve(req, env, key) {
  const obj = req.method === 'HEAD'
    ? await env.BUCKET.head(key)
    : await env.BUCKET.get(key, { range: req.headers, onlyIf: req.headers });
  if (!obj) return text(404, 'not found');
  const h = new Headers();
  obj.writeHttpMetadata(h);
  h.set('etag', obj.httpEtag);
  h.set('accept-ranges', 'bytes');
  if (!h.get('cache-control')) h.set('cache-control', 'public, max-age=31536000, immutable');
  if (!('body' in obj) || !obj.body) {
    // HEAD, or "not modified"
    h.set('content-length', String(obj.size));
    return new Response(null, { status: req.method === 'HEAD' ? 200 : 304, headers: h });
  }
  const r = obj.range;
  if (r && req.headers.get('range')) {
    const start = 'suffix' in r ? obj.size - r.suffix : (r.offset ?? 0);
    const len = 'suffix' in r ? r.suffix : (r.length ?? obj.size - start);
    h.set('content-range', `bytes ${start}-${start + len - 1}/${obj.size}`);
    h.set('content-length', String(len));
    return new Response(obj.body, { status: 206, headers: h });
  }
  h.set('content-length', String(obj.size));
  return new Response(obj.body, { headers: h });
}

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    const res = await handle(req, env);
    const out = new Response(res.body, res);
    for (const [k, v] of Object.entries(CORS)) out.headers.set(k, v);
    return out;
  },
};

async function handle(req, env) {
  {
    const url = new URL(req.url);
    const [, kind, ...rest] = url.pathname.split('/');
    const key = decodeURIComponent(rest.join('/'));

    if (url.pathname === '/ping') return text(200, 'chinnari files ok');
    if (url.pathname === '/' || url.pathname === '/privacy' || url.pathname === '/terms') return page(url.pathname);
    if (!key || !KEY_OK.test(key) || key.includes('..')) return text(400, 'bad name');

    if (kind === 'f' && (req.method === 'GET' || req.method === 'HEAD')) {
      if (/^(users|sys|db)\//.test(key)) return text(404, 'not found'); // private
      return serve(req, env, key);
    }
    if (kind === 'auth' && req.method === 'POST') return auth(req, env, key);
    if (kind === 'd') return doc(req, env, key);
    if (kind === 'a') {
      const no = await needAdmin(req, env);
      return no || json({ admin: true });
    }

    const deny = await needAdmin(req, env);
    if (deny) return deny;

    if (kind === 'u' && req.method === 'PUT') {
      await env.BUCKET.put(key, req.body, meta(req));
      return json({ key });
    }
    if (kind === 'u' && req.method === 'DELETE') {
      await env.BUCKET.delete(key);
      return json({ deleted: key });
    }
    if (kind === 'm') {
      const id = url.searchParams.get('id');
      if (req.method === 'POST' && url.searchParams.has('start')) {
        const up = await env.BUCKET.createMultipartUpload(key, meta(req));
        return json({ id: up.uploadId });
      }
      if (!id) return text(400, 'no id');
      const up = env.BUCKET.resumeMultipartUpload(key, id);
      if (req.method === 'PUT') {
        const n = parseInt(url.searchParams.get('n') || '0', 10);
        if (!(n >= 1)) return text(400, 'bad part');
        const p = await up.uploadPart(n, req.body);
        return json({ n: p.partNumber, etag: p.etag });
      }
      if (req.method === 'POST' && url.searchParams.has('done')) {
        const list = await req.json();
        await up.complete(list.map((p) => ({ partNumber: p.n, etag: p.etag })));
        return json({ key });
      }
      if (req.method === 'DELETE') {
        await up.abort();
        return json({ aborted: key });
      }
    }
    return text(405, 'not allowed');
  }
}

// ───────── small JSON documents (catalog, views, daily stats) in R2: db/<name>.json ─────────
// write = deep merge; special values: {"$del":1} remove, {"$inc":n} add, {"$now":1} time, {"$set":v} replace
const isPublicRead = (k) => k.startsWith('config/') || k === 'stats/views';
const isPublicWrite = (k) => k.startsWith('stats/');

function merge(base, patch, admin) {
  if (patch === null || typeof patch !== 'object' || Array.isArray(patch)) return patch;
  if ('$inc' in patch) return (typeof base === 'number' ? base : 0) + Number(patch.$inc || 0);
  if ('$now' in patch) return new Date().toISOString();
  if ('$del' in patch) { if (!admin) throw new Error('no'); return undefined; }
  if ('$set' in patch) { if (!admin) throw new Error('no'); return patch.$set; }
  const out = base && typeof base === 'object' && !Array.isArray(base) ? { ...base } : {};
  for (const [k, v] of Object.entries(patch)) {
    const r = merge(out[k], v, admin);
    if (r === undefined) delete out[k]; else out[k] = r;
  }
  return out;
}

async function doc(req, env, name) {
  const key = 'db/' + name + '.json';
  if (req.method === 'GET') {
    if (!isPublicRead(name)) { const no = await needAdmin(req, env); if (no) return no; }
    const o = await env.BUCKET.get(key, { onlyIf: req.headers });
    if (!o) return json({});
    const h = new Headers({ 'content-type': 'application/json', etag: o.httpEtag, 'cache-control': 'no-cache' });
    if (!('body' in o) || !o.body) return new Response(null, { status: 304, headers: h });
    return new Response(o.body, { headers: h });
  }
  if (req.method !== 'POST') return text(405, 'not allowed');
  let admin = false;
  if (!isPublicWrite(name)) {
    const no = await needAdmin(req, env); if (no) return no; admin = true;
  } else if (req.headers.get('x-admin-pin') || req.headers.get('authorization')) {
    admin = !(await needAdmin(req, env));
  }
  const patch = await req.json();
  for (let t = 0; t < 6; t++) {
    const cur = await env.BUCKET.get(key);
    const base = cur ? await cur.json() : {};
    let next;
    try { next = merge(base, patch, admin); } catch (_) { return text(403, 'admin only'); }
    const body = JSON.stringify(next);
    const ok = await env.BUCKET.put(key, body, {
      httpMetadata: { contentType: 'application/json' },
      ...(cur ? { onlyIf: { etagMatches: cur.etag } } : {}),
    });
    if (ok) return json({ ok: true, size: body.length });
    await new Promise((r) => setTimeout(r, 50 + Math.random() * 200));
  }
  return text(409, 'busy, try again');
}

// ───────── user accounts (email + password, Google) — R2 users/<sha>.json ─────────
const enc = new TextEncoder();
const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');
const b64u = (u8) => btoa(String.fromCharCode(...u8)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
let secretKey = null;

async function sessionKey(env) {
  if (secretKey) return secretKey;
  let o = await env.BUCKET.get('sys/session-secret');
  let raw = o ? await o.text() : '';
  if (!raw) {
    raw = hex(crypto.getRandomValues(new Uint8Array(32)));
    await env.BUCKET.put('sys/session-secret', raw);
  }
  secretKey = await crypto.subtle.importKey('raw', enc.encode(raw), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign', 'verify']);
  return secretKey;
}

async function makeToken(env, user) {
  const body = b64u(enc.encode(JSON.stringify({ e: user.email, n: user.name, x: Date.now() + 365 * 864e5 })));
  const sig = await crypto.subtle.sign('HMAC', await sessionKey(env), enc.encode(body));
  return body + '.' + b64u(new Uint8Array(sig));
}

async function hashPass(pass, saltHex) {
  const k = await crypto.subtle.importKey('raw', enc.encode(pass), 'PBKDF2', false, ['deriveBits']);
  const bits = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: enc.encode(saltHex), iterations: 10000 }, k, 256);
  return hex(bits);
}

const userKey = async (email) => 'users/' + hex(await crypto.subtle.digest('SHA-256', enc.encode(email))) + '.json';
const okEmail = (e) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(e);

async function auth(req, env, what) {
  let b;
  try { b = await req.json(); } catch (_) { return text(400, 'bad request'); }
  const email = String(b.email || '').trim().toLowerCase();
  const reply = async (u) => json({ token: await makeToken(env, u), name: u.name, email: u.email });

  if (what === 'signup') {
    const name = String(b.name || '').trim().slice(0, 60);
    const pass = String(b.password || '');
    if (!okEmail(email)) return text(400, 'Email సరిగ్గా లేదు');
    if (pass.length < 6) return text(400, 'Password కనీసం 6 అక్షరాలు ఉండాలి');
    if (!name) return text(400, 'పేరు ఇవ్వండి');
    const k = await userKey(email);
    if (await env.BUCKET.head(k)) return text(409, 'ఈ email తో ఇప్పటికే account ఉంది — Sign in చేయండి');
    const salt = hex(crypto.getRandomValues(new Uint8Array(16)));
    const u = { name, email, salt, hash: await hashPass(pass, salt), at: new Date().toISOString(), via: 'email' };
    await env.BUCKET.put(k, JSON.stringify(u), { httpMetadata: { contentType: 'application/json' } });
    return reply(u);
  }
  if (what === 'signin') {
    const o = await env.BUCKET.get(await userKey(email));
    const u = o ? await o.json() : null;
    if (!u || !u.hash || (await hashPass(String(b.password || ''), u.salt)) !== u.hash) {
      await new Promise((r) => setTimeout(r, 800));
      return text(401, 'Email లేదా password తప్పు');
    }
    return reply(u);
  }
  if (what === 'google') {
    if (!env.GOOGLE_CLIENT_IDS) return text(503, 'Google login ఇంకా on చేయలేదు');
    let p;
    try { p = await verifyGoogle(String(b.idToken || ''), String(env.GOOGLE_CLIENT_IDS).split(',')); } catch (e) { return text(401, 'Google login కాలేదు (' + e.message + ')'); }
    const gmail = String(p.email || '').toLowerCase();
    const k = await userKey(gmail);
    const o = await env.BUCKET.get(k);
    let u = o ? await o.json() : null;
    if (!u) {
      u = { name: p.name || gmail.split('@')[0], email: gmail, at: new Date().toISOString(), via: 'google' };
      await env.BUCKET.put(k, JSON.stringify(u), { httpMetadata: { contentType: 'application/json' } });
    }
    return reply(u);
  }
  return text(404, 'not found');
}

let gkeys = null, gUntil = 0;
async function verifyGoogle(tok, auds) {
  const [h, p, s] = tok.split('.');
  if (!s) throw new Error('token');
  const head = b64urlJson(h), body = b64urlJson(p);
  if (!auds.includes(body.aud)) throw new Error('aud');
  if (!['accounts.google.com', 'https://accounts.google.com'].includes(body.iss)) throw new Error('iss');
  if (body.exp < Date.now() / 1000 || !body.email_verified) throw new Error('expired');
  if (!gkeys || Date.now() > gUntil) {
    gkeys = (await (await fetch('https://www.googleapis.com/oauth2/v3/certs')).json()).keys;
    gUntil = Date.now() + 3600e3;
  }
  const jwk = gkeys.find((k) => k.kid === head.kid);
  if (!jwk) throw new Error('kid');
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64urlBytes(s), enc.encode(h + '.' + p)))) throw new Error('signature');
  return body;
}

// ───────── public pages (Play Store / Google sign-in need these links) ─────────
const PAGE_CSS = 'body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;max-width:720px;margin:0 auto;padding:28px 20px 60px;color:#14203F;line-height:1.6}h1{font-size:26px;margin:0 0 4px}h2{font-size:18px;margin:26px 0 6px}p,li{font-size:15px;color:#33405e}small{color:#6b7690}a{color:#233F9E}';
function page(path) {
  const updated = '22 December 2026';
  const mail = 'manidesigns1981@gmail.com';
  let body;
  if (path === '/privacy') {
    body = `<h1>Chinnari — Privacy Policy</h1><small>Last updated: ${updated}</small>
<p>Chinnari is a learning app with Telugu songs, rhymes, poems, videos and lesson PDFs for children in Class 1–5. It is made to be used by children together with a parent or teacher. This policy explains what information the app uses.</p>
<h2>Information we collect</h2><ul>
<li><b>Account:</b> when a parent creates an account we keep the name and email address they enter, or the name and email of the Google account they choose. Passwords are never stored in readable form — only a salted one-way hash.</li>
<li><b>Usage counts:</b> how many times a song or video was played, counted without any name or account attached, so we can show popular items.</li>
<li><b>Device storage:</b> songs, videos and PDFs you open may be saved on your own phone so they play faster next time. This stays on the phone.</li></ul>
<h2>What we do not do</h2><ul>
<li>We do not show advertisements.</li><li>We do not sell or share personal information with anyone.</li>
<li>We do not collect location, contacts, photos or other personal files.</li>
<li>We do not knowingly collect personal information directly from children; accounts are meant to be created by parents.</li></ul>
<h2>Where data is kept</h2><p>Account and app data are stored on Cloudflare servers used only for this app. Listen Together rooms and app notifications use Google Firebase.</p>
<h2>Deleting your data</h2><p>To delete your account and its data, email <a href="mailto:${mail}">${mail}</a> from the account's email address. We delete it within 7 days.</p>
<h2>Contact</h2><p>Maniraj Flex Printing, Kavali, Andhra Pradesh, India — <a href="mailto:${mail}">${mail}</a></p>`;
  } else if (path === '/terms') {
    body = `<h1>Chinnari — Terms of Use</h1><small>Last updated: ${updated}</small>
<p>By using Chinnari you agree to use it for personal learning. The songs, videos, lessons and pictures in the app belong to Chinnari and may not be copied or re-published. Paid plans, when offered, give access for the period shown at the time of purchase. We may update the app and these terms; the latest version is always on this page.</p>
<p>Questions: <a href="mailto:${mail}">${mail}</a></p>`;
  } else {
    body = `<h1>Chinnari</h1><p>Telugu songs, rhymes, poems, videos and lessons for little learners (Class 1–5).</p><p><a href="/privacy">Privacy Policy</a> · <a href="/terms">Terms of Use</a></p><p>Contact: <a href="mailto:${mail}">${mail}</a></p>`;
  }
  return new Response(`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Chinnari</title><style>${PAGE_CSS}</style></head><body>${body}</body></html>`,
    { headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'public, max-age=3600' } });
}
