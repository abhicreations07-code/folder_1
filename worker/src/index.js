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

    if (url.pathname === '/' || url.pathname === '/ping') return text(200, 'chinnari files ok');
    if (!key || !KEY_OK.test(key) || key.includes('..')) return text(400, 'bad name');

    if (kind === 'f' && (req.method === 'GET' || req.method === 'HEAD')) return serve(req, env, key);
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
