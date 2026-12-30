// Maniraj Flex: owner and staff logins, face registration, approvals, attendance. Everything is kept in R2.
//   db/secret.json            signing key for logins, made on first use
//   db/shop.json              owner and staff accounts (passwords only as salted hashes)
//   db/att/YYYY-MM.json       { "YYYY-MM-DD": { "<id>": { in: ms, out: ms } } }
//   db/print/YYYY-MM.json     { items: { "<id>": what a printing operator printed } }
//   db/jobs.json              flexes waiting to be printed, without prices or customers
//   db/trip/YYYY-MM-DD/<id>.json  one staff member's work outside that day: the trips and, only between Start and Back, the way
//   db/trip/shop.json         where the shop is, and the places used before
//   db/owner/<key>.json       the owner's own backup (salary, advances, borrows)
//   doc/<worker>/f.jpg, b.jpg  ID card of a staff member, only for the owner
//   photo/<id>/<set>/<n>.jpg  face photos; set = "now" (approved or first) or "new" (waiting after registering again)
// The bucket is private: nothing in it can be opened without a login.

const enc = new TextEncoder(), dec = new TextDecoder();
const ID = /^(?!__proto__$)[^\u0000-\u001f]{1,80}$/;
const FACE_OK = 0.6; // likeness needed between today's face and the registered one
const FACE_ANY = 0.66; // to be picked out of everybody, without an ID
const FACE_RESET = 0.64; // a little stricter for choosing a new password
const MAX_BODY = 3_500_000;

class Err extends Error { constructor(status, msg) { super(msg); this.status = status; } }
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');
const unhex = (s) => new Uint8Array((s.match(/../g) || []).map((x) => parseInt(x, 16)));
const rnd = (n) => { const b = new Uint8Array(n); crypto.getRandomValues(b); return hex(b); };
const sha = async (s) => hex(await crypto.subtle.digest('SHA-256', enc.encode(s)));
const b64u = (s) => btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const unb64u = (s) => atob(s.replace(/-/g, '+').replace(/_/g, '/'));
const same = (a, b) => { if (a.length !== b.length) return false; let d = 0; for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i); return d === 0; };

async function hashPw(pw, salt) {
  const k = await crypto.subtle.importKey('raw', enc.encode(pw), 'PBKDF2', false, ['deriveBits']);
  return hex(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: unhex(salt), iterations: 25000 }, k, 256));
}
async function newPw(pw) { const salt = rnd(16); return { salt, hash: await hashPw(pw, salt) }; }

async function read(env, key, dflt) {
  const o = await env.BUCKET.get(key);
  return o ? { v: await o.json(), tag: o.etag } : { v: dflt, tag: null };
}
// Reads, changes and writes back; if somebody else wrote in between, starts again.
async function change(env, key, dflt, fn, meta) {
  for (let i = 0; i < 8; i++) {
    const { v, tag } = await read(env, key, structuredClone(dflt));
    const out = await fn(v);
    const cond = tag ? { etagMatches: tag } : { etagDoesNotMatch: '*' };
    const ok = await env.BUCKET.put(key, JSON.stringify(v), { onlyIf: cond, httpMetadata: { contentType: 'application/json' }, customMetadata: meta ? meta(v) : undefined });
    if (ok) return out;
    await new Promise((r) => setTimeout(r, 40 + Math.random() * 160));
  }
  throw new Err(503, 'Server is busy. Try again.');
}
const SHOP = { owner: null, next: 101, members: {} };
// OWNER_RESET: the owner asked to take his old login away and to sign up again. Only the login goes (it is kept aside as
// ownerOld); bills, staff, salary and attendance are other files and stay. For two days a new owner can sign up.
// STAFF_RESET does the same for the staff: everybody registered before it registers again (kept aside as membersOld).
const fresh = (env, s) => {
  if (s.owner && (s.owner.at || 0) < +env.OWNER_RESET) { s.ownerOld = s.owner; delete s.owner; }
  for (const [id, m] of Object.entries(s.members || {})) if ((m.at || 0) < +env.STAFF_RESET) { (s.membersOld ||= {})[id] = m; delete s.members[id]; }
  return s;
};
const shop = async (env) => fresh(env, (await read(env, 'db/shop.json', structuredClone(SHOP))).v);
const editShop = (env, fn) => change(env, 'db/shop.json', SHOP, (s) => fn(fresh(env, s)));

let secretMem = null;
async function secret(env) {
  if (secretMem) return secretMem;
  let { v } = await read(env, 'db/secret.json', null);
  if (!v) {
    await env.BUCKET.put('db/secret.json', JSON.stringify({ k: rnd(32) }), { onlyIf: { etagDoesNotMatch: '*' } });
    v = (await read(env, 'db/secret.json', null)).v;
  }
  return (secretMem = v.k);
}
async function sign(env, body) {
  const key = await crypto.subtle.importKey('raw', unhex(await secret(env)), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return hex(await crypto.subtle.sign('HMAC', key, enc.encode(body)));
}
async function token(env, r, id, ver, ms = 400 * 86400e3) {
  const b = b64u(JSON.stringify({ r, id, ver, exp: Date.now() + ms }));
  return b + '.' + (await sign(env, b));
}
// who is asking; ver changes when a password is changed, which ends older logins
async function who(req, env, role) {
  const t = (req.headers.get('authorization') || '').replace(/^Bearer /, '');
  const [b, s] = t.split('.');
  if (!b || !s || !same(s, await sign(env, b))) throw new Err(401, 'Please login again.');
  const p = JSON.parse(unb64u(b));
  if (p.exp < Date.now() || p.r !== role) throw new Err(401, 'Please login again.');
  const sh = await shop(env);
  const me = role === 'owner' ? sh.owner : Object.hasOwn(sh.members, p.id) ? sh.members[p.id] : null;
  if (!me || me.ver !== p.ver) throw new Err(401, 'Please login again.');
  return { sh, me };
}

// Wrong passwords: eight from one place, or eighty from everywhere, close that login for ten minutes.
// A phone that somebody signed in on with the password keeps a key for that account. The key opens nothing alone:
// only together with the face of the same person (see POST /face). A new password makes old keys useless.
async function known(env, sh, t) {
  const [b, s] = String(t || '').split('.');
  if (!b || !s || !same(s, await sign(env, b))) return null;
  const p = JSON.parse(unb64u(b));
  if (p.r !== 'dev' || p.exp < Date.now()) return null;
  const me = p.id === 'owner' ? sh.owner : Object.hasOwn(sh.members, p.id) ? sh.members[p.id] : null;
  return me && me.ver === p.ver && me.emb && (p.id === 'owner' || me.status === 'ok') ? { id: p.id, me } : null;
}
async function guard(env, req, name, tryIt, few = 8, many = 80) {
  const ip = req.headers.get('cf-connecting-ip') || '-';
  const slots = await Promise.all([[name + '|' + ip, few], [name, many]].map(async ([n, max]) => {
    const key = 'db/fail/' + (await sha(n)).slice(0, 24) + '.json';
    const f = (await read(env, key, { n: 0, at: 0 })).v;
    return { key, max, n: Date.now() - f.at < 600e3 ? f.n : 0, old: f.n };
  }));
  if (slots.some((x) => x.n >= x.max)) throw new Err(429, 'Too many wrong tries. Try again after 10 minutes.');
  if (await tryIt()) { if (slots[0].old) await env.BUCKET.delete(slots[0].key); return; }
  await Promise.all(slots.map((x) => env.BUCKET.put(x.key, JSON.stringify({ n: x.n + 1, at: Date.now() }))));
  throw new Err(403, 'Wrong details. Check and try again.');
}

const str = (v, max, what, min = 1) => {
  const s = String(v ?? '').trim();
  if (s.length < min || s.length > max) throw new Err(400, what);
  return s;
};
const pwIn = (v) => { const s = String(v ?? ''); if (s.length < 6 || s.length > 100) throw new Err(400, 'Password must have 6 letters or more.'); return s; };
const mailIn = (v) => { const s = str(v, 120, 'Enter the email.').toLowerCase(); if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(s)) throw new Err(400, 'Email is not correct.'); return s; };

function faceIn(b) {
  if (!Array.isArray(b.emb) || b.emb.length !== 3 || !b.emb.every(vecOk)) throw new Err(400, 'Face photos are not complete.');
  if (!Array.isArray(b.photos) || b.photos.length !== 3) throw new Err(400, 'Face photos are not complete.');
  const jpgs = b.photos.map((p) => {
    const raw = atob(String(p)); const u = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) u[i] = raw.charCodeAt(i);
    if (u.length < 500 || u.length > 700_000 || u[0] !== 0xff || u[1] !== 0xd8) throw new Err(400, 'Photo is not correct.');
    return u;
  });
  return { emb: b.emb.map(unit), jpgs };
}
const vecOk = (v) => Array.isArray(v) && v.length === 128 && v.every((x) => Number.isFinite(x)) && Math.hypot(...v) > 1e-6;
const unit = (v) => { const n = Math.hypot(...v); return v.map((x) => +(x / n).toFixed(5)); };
const like = (a, b) => a.reduce((s, x, i) => s + x * b[i], 0);
async function savePhotos(env, id, set, jpgs) {
  await Promise.all(jpgs.map((u, i) => env.BUCKET.put(`photo/${id}/${set}/${i}.jpg`, u, { httpMetadata: { contentType: 'image/jpeg' } })));
}
async function dropPhotos(env, prefix) {
  const l = await env.BUCKET.list({ prefix });
  if (l.objects.length) await env.BUCKET.delete(l.objects.map((o) => o.key));
}

// A Google sign-in is good only if Google signed it, for this app, and the email is a checked one.
let gKeys = null, gUntil = 0;
async function googleEmail(env, t) {
  const [h, p, s] = String(t || '').split('.');
  if (!h || !p || !s) throw new Err(400, 'Google login did not finish.');
  const bytes = (x) => Uint8Array.from(unb64u(x), (c) => c.charCodeAt(0));
  let head, body;
  try { head = JSON.parse(dec.decode(bytes(h))); body = JSON.parse(dec.decode(bytes(p))); } catch { throw new Err(400, 'Google login did not finish.'); }
  if (!gKeys || Date.now() > gUntil || !gKeys.some((k) => k.kid === head.kid)) {
    const r = await fetch('https://www.googleapis.com/oauth2/v3/certs');
    if (!r.ok) throw new Err(503, 'Google is not answering. Try again.');
    gKeys = (await r.json()).keys; gUntil = Date.now() + 3600e3;
  }
  const jwk = gKeys.find((k) => k.kid === head.kid), now = Date.now() / 1000;
  const bad = new Err(403, 'Google login is not correct.');
  if (!jwk || head.alg !== 'RS256') throw bad;
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, bytes(s), enc.encode(h + '.' + p)))) throw bad;
  if (body.aud !== env.GOOGLE_CLIENT_ID || !['accounts.google.com', 'https://accounts.google.com'].includes(body.iss)) throw bad;
  if (!(body.exp > now) || body.email_verified !== true || !body.email) throw bad;
  return String(body.email).toLowerCase();
}

// a staff member is found by the number or by the email
function memberId(sh, v) {
  const t = String(v || '').trim();
  if (Object.hasOwn(sh.members, t)) return t;
  const e = t.toLowerCase();
  return e.includes('@') ? Object.keys(sh.members).find((i) => sh.members[i].email === e) || null : null;
}

// What the owner wrote about one staff member: days, salary, advances and borrows. Nobody else's.
async function money(env, id) {
  const raw = (await read(env, 'db/owner/part/workers.json', { data: '' })).v.data;
  let list = [];
  try { list = JSON.parse(raw || '[]'); } catch { /* nothing readable yet */ }
  const w = Array.isArray(list) ? list.find((x) => x && String(x.code || '') === id) : null;
  if (!w) return null;
  return { id: String(w.id || ''), name: w.name || '', role: w.role || '', salary: +w.salary || 0, emi: +w.emi || 0, from: w.from || '', att: w.att || {}, times: w.times || {}, tx: Array.isArray(w.tx) ? w.tx : [] };
}

// India time
const day = (ms = Date.now()) => new Date(ms + 19800e3).toISOString().slice(0, 10);
const monthIn = (s) => (/^\d{4}-\d{2}$/.test(s || '') ? s : day().slice(0, 7));

// The machine is run by an operator; the other staff do not see the printing work.
const prints = (role) => /oper|print/i.test(role || '');
async function printer(req, env) {
  const { me } = await who(req, env, 'staff');
  const id = JSON.parse(unb64u(req.headers.get('authorization').slice(7).split('.')[0])).id;
  if (me.status !== 'ok') throw new Err(403, 'The owner has not approved you yet.');
  if (!prints(me.role) && !prints((await money(env, id))?.role)) throw new Err(403, 'Only the printing operator can do this.');
  return { me, id };
}
const monthBefore = (m) => { const d = new Date(m + '-01T00:00:00Z'); d.setUTCMonth(d.getUTCMonth() - 1); return d.toISOString().slice(0, 7); };
const printed = async (env, m) => Object.values((await read(env, `db/print/${m}.json`, { items: {} })).v.items);
const JOBS = { jobs: [], drop: [] };


// ---- work outside ----
// The owner sends a staff member to a place. The staff member taps Start; from then until Back at shop (or twelve hours)
// the phone sends where it is. Nothing is taken before Start or after Back. Days older than thirty are thrown away.
const LONG = 12 * 3600e3, TRIP = { trips: [], pts: [], last: null };
const idOf = (req) => JSON.parse(unb64u(req.headers.get('authorization').slice(7).split('.')[0])).id;
const posIn = (b) => {
  const lat = +b.lat, lng = +b.lng;
  if (b.lat == null || b.lng == null || !(Math.abs(lat) <= 90) || !(Math.abs(lng) <= 180) || (!lat && !lng)) throw new Err(400, 'Put the pin on the place.');
  return { lat: +lat.toFixed(6), lng: +lng.toFixed(6) };
};
const dayIn = (s) => (/^\d{4}-\d{2}-\d{2}$/.test(s || '') ? s : day());
const tripKey = (id, d = day()) => `db/trip/${d}/${id}.json`;
const runs = (t, now = Date.now()) => !!t.start && !t.back && now - t.start < LONG;
const PLACES = { shop: null, places: [] };
async function dropOldTrips(env) {
  const limit = day(Date.now() - 30 * 86400e3), l = await env.BUCKET.list({ prefix: 'db/trip/2', limit: 200 });
  const old = l.objects.map((o) => o.key).filter((k) => k.slice(8, 18) < limit);
  if (old.length) await env.BUCKET.delete(old);
}
const metres = (a, b) => {
  const r = Math.PI / 180, x = (b[1] - a[1]) * r * Math.cos(((a[0] + b[0]) / 2) * r), y = (b[0] - a[0]) * r;
  return Math.hypot(x, y) * 6371000;
};
const km = (pts) => { let m = 0; for (let i = 1; i < pts.length; i++) if (!pts[i][3]) m += metres([pts[i - 1][1], pts[i - 1][2]], [pts[i][1], pts[i][2]]); return +(m / 1000).toFixed(2); };

const pub = (id, m) => ({ id, name: m.name, role: m.role, phone: m.phone, email: m.email, status: m.status, at: m.at, since: m.since || null, again: !!m.again, againAt: m.again?.at || null });

// name -> version of every file under a folder, without opening the files
async function versions(env, prefix) {
  const out = {}; let cursor;
  do {
    const l = await env.BUCKET.list({ prefix, include: ['customMetadata'], cursor });
    for (const o of l.objects) out[o.key.slice(prefix.length, -5)] = +(o.customMetadata?.ver || 0);
    cursor = l.truncated ? l.cursor : null;
  } while (cursor);
  return out;
}
const PARTS = new Set(['workers', 'bills', 'shop', 'biz_labour', 'biz_rent', 'biz_supplier', 'biz_stock', 'biz_print', 'biz_cbill', 'stock_used', 'stock_used_w', 'stock_used_t', 'stock_used_ink', 'stock_counted', 'stock_base']);

const R = {
  'GET /ping': async () => json({ ok: true, app: 'maniraj' }),
  // A clear Telugu voice for the spoken reminders: Cloudflare's own AI (Gemini voice) on this account, or
  // Google Cloud's Chirp 3 HD when a Google key is set. Only for somebody signed in; each sentence is made once
  // and kept in the bucket, so it is paid for once.
  'GET /tts': async (req, env, b, q) => {
    await who(req, env, 'owner').catch(() => who(req, env, 'staff'));
    const t = String(q.get('t') || '').trim().slice(0, 400), en = q.get('l') === 'en', male = q.get('g') === 'm';
    if (!t) throw new Err(400, 'Nothing to say.');
    const how = env.GOOGLE_TTS_KEY ? 'g' : env.AI ? 'cf' : '';
    if (!how) throw new Err(503, 'No voice yet.');
    const name = male ? (env.TTS_VOICE_M || 'Charon') : (env.TTS_VOICE || 'Aoede');
    const key = 'db/tts/' + (await sha(how + '|' + name + '|' + (en ? 'en' : 'te') + '|' + t)).slice(0, 32);
    const kept = await env.BUCKET.get(key);
    const send = (body, type) => new Response(body, { headers: { 'content-type': type, 'cache-control': 'private, max-age=31536000' } });
    if (kept) return send(kept.body, kept.httpMetadata?.contentType || 'audio/mpeg');
    let bytes, type;
    const b64 = (x) => Uint8Array.from(atob(x), (c) => c.charCodeAt(0));
    if (how === 'g') {
      const lang = en ? 'en-IN' : 'te-IN';
      const r = await fetch('https://texttospeech.googleapis.com/v1/text:synthesize?key=' + encodeURIComponent(env.GOOGLE_TTS_KEY), {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ input: { text: t }, voice: { languageCode: lang, name: `${lang}-Chirp3-HD-${name}` }, audioConfig: { audioEncoding: 'MP3' } }),
      });
      if (!r.ok) { console.log('tts', r.status, (await r.text()).slice(0, 300)); throw new Err(502, 'Voice is not ready.'); }
      bytes = b64((await r.json()).audioContent || ''); type = 'audio/mpeg';
    } else {
      let out;
      try {
        out = await env.AI.run('google/gemini-3.8-flash-lite-tts', { text: (en ? 'Say clearly in Indian English: ' : 'Say clearly in Telugu: ') + t, voice: name });
      } catch (e) { console.log('tts cf', String(e).slice(0, 300)); throw new Err(502, 'Voice is not ready.'); }
      const a = out?.audio ?? out?.result?.audio;
      if (typeof a === 'string' && /^https?:/.test(a)) { const r = await fetch(a); if (!r.ok) throw new Err(502, 'Voice is not ready.'); bytes = new Uint8Array(await r.arrayBuffer()); }
      else if (typeof a === 'string') bytes = b64(a);
      else if (out instanceof ReadableStream || out instanceof ArrayBuffer) bytes = new Uint8Array(await new Response(out).arrayBuffer());
      type = 'audio/wav';
    }
    if (!bytes || !bytes.length) throw new Err(502, 'Voice is not ready.');
    await env.BUCKET.put(key, bytes, { httpMetadata: { contentType: type } });
    return send(bytes, type);
  },


  'GET /open': async (req, env) => json({ owner: !!(await shop(env)).owner }),

  // The first sign up makes the owner. After that only the shop code (kept for a forgotten password) can change the account.
  'POST /owner/setup': async (req, env, b) => {
    const code = String(b.code || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
    const email = mailIn(b.email), pw = pwIn(b.password);
    if (code) await guard(env, req, 'setup', async () => same(await sha(code), env.SETUP_HASH));
    // no code: a new shop, or the owner himself. He is signed in on this phone, or he was before and shows his face.
    // The face alone is not enough: anybody could have a photo of him.
    let self = !code && await who(req, env, 'owner').then(() => true, () => false);
    const sh = await shop(env);
    if (!code && !self && sh.owner && vecOk(b.emb)) {
      const keys = await Promise.all((Array.isArray(b.devs) ? b.devs.slice(0, 8) : []).map((t) => known(env, sh, t)));
      const me = keys.find((k) => k && k.id === 'owner')?.me, e = unit(b.emb);
      if (me) {
        try { await guard(env, req, 'ownerface', async () => Math.max(...me.emb.map((v) => like(v, e))) >= FACE_RESET); self = true; }
        catch (x) { throw x.status === 403 ? new Err(422, 'Face does not match the owner.') : x; }
      }
    }
    const p = await newPw(pw), ver = rnd(6);
    await editShop(env, (s) => {
      if (!code && !self && s.owner) throw new Err(409, 'This shop has an owner already. Sign in once on this phone with the owner email or Google, then sign up.');
      if (!code && !s.owner && s.ownerOld && Date.now() > +env.OWNER_RESET + 48 * 3600e3) throw new Err(403, 'The time for a new sign up is over.');
      s.owner = { ...(s.owner?.emb ? { emb: s.owner.emb } : {}), email, ...p, ver, at: Date.now() }; });
    return json({ role: 'owner', token: await token(env, 'owner', 'owner', ver) });
  },

  'POST /login': async (req, env, b) => {
    const sh = await shop(env), pw = String(b.password || '');
    if (b.as === 'owner') {
      const email = String(b.email || '').trim().toLowerCase(), o = sh.owner;
      if (!o) throw new Err(404, 'Owner account is not made yet. Tap "First time".');
      await guard(env, req, 'owner', async () => same(await hashPw(pw, o.salt), o.hash) && email === o.email);
      return json({ role: 'owner', token: await token(env, 'owner', 'owner', o.ver) });
    }
    if (!b.as) {
      // one page for everybody: the email says whose account it is. The same email in both: the password decides.
      const mail = String(b.email || '').trim().toLowerCase().slice(0, 120), o = sh.owner, own = !!o && mail === o.email;
      const id = memberId(sh, mail), m = id ? sh.members[id] : null; let as = null;
      await guard(env, req, own ? 'owner' : 'staff' + (id || mail), async () => {
        if (own && same(await hashPw(pw, o.salt), o.hash)) as = 'owner';
        else if (m && same(await hashPw(pw, m.salt), m.hash)) as = 'staff';
        return !!as;
      });
      return as === 'owner' ? json({ role: 'owner', token: await token(env, 'owner', 'owner', o.ver) })
        : json({ role: 'staff', id, name: m.name, token: await token(env, 'staff', id, m.ver) });
    }
    const id = memberId(sh, b.id || b.email), m = id ? sh.members[id] : null;
    await guard(env, req, 'staff' + (id || String(b.id || b.email || '').trim().toLowerCase().slice(0, 120)), async () => !!m && same(await hashPw(pw, m.salt), m.hash));
    return json({ role: 'staff', id, name: m.name, token: await token(env, 'staff', id, m.ver) });
  },

  'POST /google': async (req, env, b) => {
    const email = await googleEmail(env, b.idToken), sh = await shop(env), o = sh.owner;
    if (o && email === o.email) return json({ role: 'owner', token: await token(env, 'owner', 'owner', o.ver) });
    const id = memberId(sh, email), m = id ? sh.members[id] : null;
    if (!m) throw new Err(404, 'This is not the registered email. Choose the email you registered with.');
    return json({ role: 'staff', id, name: m.name, token: await token(env, 'staff', id, m.ver) });
  },

  'POST /owner/google': async (req, env, b) => {
    const email = await googleEmail(env, b.idToken), o = (await shop(env)).owner;
    if (!o) throw new Err(404, 'First open the owner account once with the shop code.');
    if (email !== o.email) throw new Err(403, 'This Google account is not the owner of the shop.');
    return json({ role: 'owner', token: await token(env, 'owner', 'owner', o.ver) });
  },

  'GET /dev': async (req, env) => {
    const p = JSON.parse(unb64u((req.headers.get('authorization') || 'Bearer e30').slice(7).split('.')[0]) || '{}');
    const { me } = await who(req, env, p.r === 'owner' ? 'owner' : 'staff');
    return json({ dev: await token(env, 'dev', p.r === 'owner' ? 'owner' : p.id, me.ver) });
  },

  // Face attendance without typing anything: whose face is it? The pass works for ten minutes.
  'POST /face': async (req, env, b) => {
    if (!vecOk(b.emb)) throw new Err(400, 'Face is not clear.');
    const e = unit(b.emb), sh = await shop(env); let hit = null;
    const mine = (await Promise.all((Array.isArray(b.devs) ? b.devs.slice(0, 8) : []).map((t) => known(env, sh, t)))).filter(Boolean);
    let open = null;
    try {
      await guard(env, req, 'face', async () => {
        // this phone knows the person: the face opens their own page
        const best = mine.map((x) => ({ ...x, s: Math.max(...x.me.emb.map((v) => like(v, e))) })).sort((a, c) => c.s - a.s)[0];
        if (best && best.s >= FACE_RESET) { open = best; return true; }
        const all = Object.entries(sh.members).filter(([, m]) => m.status === 'ok')
          .map(([id, m]) => ({ id, m, s: Math.max(...m.emb.map((x) => like(x, e))) })).sort((a, c) => c.s - a.s);
        if (all.length && all[0].s >= FACE_ANY && (all.length < 2 || all[0].s - all[1].s >= 0.08)) hit = all[0];
        return !!hit;
      }, 40, 400);
    } catch (x) {
      if (x.status !== 403) throw x;
      throw new Err(422, 'Face is not known. Come to the light, or use your ID.');
    }
    const d = day(), rec = ((await read(env, `db/att/${d.slice(0, 7)}.json`, {})).v[d] || {})[(open || hit).id] || {};
    if (open) {
      const r = open.id === 'owner' ? 'owner' : 'staff';
      return json({ id: open.id, name: open.me.name || '', day: d, rec, open: { role: r, ...(r === 'staff' ? { id: open.id, name: open.me.name } : {}), token: await token(env, r, open.id, open.me.ver) } });
    }
    return json({ id: hit.id, name: hit.m.name, day: d, rec, token: await token(env, 'staff', hit.id, hit.m.ver, 600e3) });
  },

  // Staff who forgot the password choose a new one themselves: ID, their email and their own face.
  'POST /forgot': async (req, env, b) => {
    const email = String(b.email || '').trim().toLowerCase(), pw = pwIn(b.password);
    if (!vecOk(b.emb)) throw new Err(400, 'Face is not clear.');
    const e = unit(b.emb), sh = await shop(env), id = memberId(sh, b.id || email), m = id ? sh.members[id] : null;
    await guard(env, req, 'forgot' + (id || email.slice(0, 120)), async () => !!m && m.email === email && Math.max(...m.emb.map((x) => like(x, e))) >= FACE_RESET);
    const p = await newPw(pw), ver = rnd(6);
    await editShop(env, (s) => { Object.assign(s.members[id], p, { ver }); });
    return json({ role: 'staff', id, name: m.name, token: await token(env, 'staff', id, ver) });
  },

  'POST /register': async (req, env, b) => {
    if (b.agree !== true) throw new Err(400, 'Please agree to save the face photos.');
    const name = str(b.name, 60, 'Enter the name.'), role = str(b.role, 30, 'Choose the work.');
    const phone = str(b.phone, 16, 'Enter the phone number.', 8).replace(/[^\d+]/g, '');
    const email = mailIn(b.email), p = await newPw(pwIn(b.password)), { emb, jpgs } = faceIn(b);
    const ver = rnd(6);
    const id = await editShop(env, (s) => {
      const all = Object.values(s.members);
      if (all.some((m) => m.email === email)) throw new Err(409, 'This email already has an ID.');
      if (all.filter((m) => m.status === 'pending').length >= 20) throw new Err(429, 'Too many new staff are waiting for the owner.');
      const n = String(s.next++);
      s.members[n] = { name, role, phone, email, ...p, ver, status: 'pending', at: Date.now(), emb };
      return n;
    });
    await savePhotos(env, id, 'now', jpgs);
    return json({ role: 'staff', id, name, token: await token(env, 'staff', id, ver) });
  },

  // ---- staff ----
  'GET /me': async (req, env, b, q) => {
    const { me } = await who(req, env, 'staff');
    const p = JSON.parse(unb64u(req.headers.get('authorization').slice(7).split('.')[0]));
    const m = monthIn(q.get('month')), att = (await read(env, `db/att/${m}.json`, {})).v, days = {};
    for (const [d, r] of Object.entries(att)) if (r[p.id]) days[d] = r[p.id];
    const pay = me.status === 'ok' ? await money(env, p.id) : null;
    return json({ ...pub(p.id, me), today: day(), now: Date.now(), days, money: pay, printer: me.status === 'ok' && (prints(me.role) || prints(pay?.role)) });
  },
  // ---- printing: what to print, and what was printed ----
  'GET /print': async (req, env) => {
    const { id } = await printer(req, env), m = day().slice(0, 7);
    const [j, a, b] = await Promise.all([read(env, 'db/jobs.json', JOBS), printed(env, m), printed(env, monthBefore(m))]);
    return json({ me: id, today: day(), jobs: j.v.jobs, drop: j.v.drop, prints: [...b, ...a] });
  },
  'POST /print': async (req, env, b) => {
    const { me, id } = await printer(req, env);
    const no = str(b.id, 40, 'Print?'), pass = str(b.pass, 12, 'Type the pass.'), q = Math.floor(+b.q);
    if (!/^[A-Za-z0-9-]+$/.test(no)) throw new Err(400, 'Print?');
    if (!(q >= 1 && q <= 999)) throw new Err(400, 'How many printed?');
    let j = b.k ? (await read(env, 'db/jobs.json', JOBS)).v.jobs.find((x) => x.k === b.k) : null;
    // printed without a bill, or the bill was finished in between: the type and the size come from the operator
    if (!j && b.t && b.sz) {
      const sz = str(b.sz, 24, 'Type the size.');
      if (!/^\s*\d+(\.\d+)?\s*\D{1,4}\s*\d+(\.\d+)?\D*$/.test(sz)) throw new Err(400, 'Type the size like 10 x 5.');
      j = { k: '', no: '', t: str(b.t, 40, 'Choose the flex type.'), sz, for: String(b.for || '').trim().slice(0, 80) };
    }
    if (!j) throw new Err(404, 'This work is not in the list now.');
    const at = Date.now(), e = { id: no, k: j.k, no: j.no, t: j.t, sz: j.sz, for: j.for || '', pass, q, by: id, name: me.name, at };
    // the same Submit sent twice (weak internet) is written once
    const kept = await change(env, `db/print/${day(at).slice(0, 7)}.json`, { items: {} }, (s) => (Object.hasOwn(s.items, no) ? s.items[no] : (s.items[no] = e)));
    return json({ print: kept });
  },
  'POST /att': async (req, env, b) => {
    const { me } = await who(req, env, 'staff');
    const id = JSON.parse(unb64u(req.headers.get('authorization').slice(7).split('.')[0])).id;
    if (me.status !== 'ok') throw new Err(403, 'The owner has not approved you yet.');
    if (b.kind !== 'in' && b.kind !== 'out') throw new Err(400, 'Login or logout?');
    if (!vecOk(b.emb)) throw new Err(400, 'Face is not clear.');
    const e = unit(b.emb), score = Math.max(...me.emb.map((x) => like(x, e)));
    if (score < FACE_OK) throw new Err(422, 'Face does not match this ID. Come to the light and try again.');
    const now = Date.now(), d = day(now);
    const rec = await change(env, `db/att/${d.slice(0, 7)}.json`, {}, (a) => {
      const r = ((a[d] ??= {})[id] ??= {});
      if (b.kind === 'in') { if (r.in) throw new Err(409, 'Login is already done today.'); r.in = now; }
      else { if (!r.in) throw new Err(409, 'Login first.'); if (r.out) throw new Err(409, 'Logout is already done today.'); r.out = now; }
      return r;
    });
    return json({ day: d, rec });
  },
  'POST /reregister': async (req, env, b) => {
    await who(req, env, 'staff');
    const id = JSON.parse(unb64u(req.headers.get('authorization').slice(7).split('.')[0])).id;
    const { emb, jpgs } = faceIn(b);
    const first = await editShop(env, (s) => {
      const m = s.members[id];
      // before the first approval the new photos simply replace the old ones
      if (m.status !== 'ok') { m.emb = emb; m.status = 'pending'; m.at = Date.now(); return true; }
      m.again = { at: Date.now(), emb }; return false;
    });
    await savePhotos(env, id, first ? 'now' : 'new', jpgs);
    return json({ ok: true });
  },

  // ---- work outside: staff ----
  'GET /trip': async (req, env) => {
    const { me } = await who(req, env, 'staff'), id = idOf(req);
    if (me.status !== 'ok') return json({ trips: [], shop: null });
    const [t, p] = await Promise.all([read(env, tripKey(id), TRIP), read(env, 'db/trip/shop.json', PLACES)]);
    return json({ now: Date.now(), trips: t.v.trips.map((x) => ({ ...x, on: runs(x) })), shop: p.v.shop });
  },
  'POST /trip': async (req, env, b) => {
    const { me } = await who(req, env, 'staff'), id = idOf(req), now = Date.now();
    if (me.status !== 'ok') throw new Err(403, 'The owner has not approved you yet.');
    if (!['start', 'reached', 'back'].includes(b.kind)) throw new Err(400, 'Start or back?');
    const d = dayIn(b.day);
    if (d !== day() && d !== day(now - LONG)) throw new Err(400, 'This work is old.');
    const t = await change(env, tripKey(id, d), TRIP, (s) => {
      const x = s.trips.find((y) => y.id === b.trip);
      if (!x) throw new Err(404, 'This work is not here now.');
      if (b.kind === 'start') { if (s.trips.some((y) => y !== x && runs(y, now))) throw new Err(409, 'First tap Back at shop.'); if (!x.back) x.start ??= now; }
      else { if (!x.start) throw new Err(409, 'Tap Start first.'); if (b.kind === 'reached') x.reached ??= now; else x.back ??= now; }
      return x;
    });
    return json({ trip: { ...t, on: runs(t) } });
  },
  // The way since the last time. Only what lies between Start and Back is kept, whatever the phone sends.
  'POST /trip/pts': async (req, env, b) => {
    await who(req, env, 'staff');
    const id = idOf(req), now = Date.now(), d = dayIn(b.day);
    const ok = (p) => Array.isArray(p) && p.length >= 3 && p.slice(0, 3).every(Number.isFinite) && Math.abs(p[1]) <= 90 && Math.abs(p[2]) <= 180;
    if (!Array.isArray(b.pts) || b.pts.length > 3000 || !b.pts.every(ok)) throw new Err(400, 'Way?');
    if (d !== day() && d !== day(now - LONG)) return json({ on: false });
    const on = await change(env, tripKey(id, d), TRIP, (s) => {
      const x = s.trips.find((y) => y.id === b.trip);
      if (!x || !x.start) return false;
      const end = x.back || Math.min(now + 60e3, x.start + LONG), from = s.pts.length ? s.pts[s.pts.length - 1][0] : 0;
      let last = from;
      for (const p of b.pts) {
        const t = Math.round(p[0]);
        if (t < x.start || t > end || t <= last || s.pts.length >= 12000) continue;
        // a fourth number says that a new trip begins here, so that no line is drawn from the last one
        const first = !s.pts.some((q) => q[0] >= x.start);
        s.pts.push(first ? [t, +p[1].toFixed(6), +p[2].toFixed(6), 1] : [t, +p[1].toFixed(6), +p[2].toFixed(6)]);
        last = t;
      }
      if (!x.back) s.last = { t: now, off: b.off ? 1 : 0 };
      return runs(x, now);
    });
    return json({ on });
  },

  // ---- work outside: owner ----
  'POST /owner/shop': async (req, env, b) => {
    await who(req, env, 'owner');
    const p = posIn(b);
    await change(env, 'db/trip/shop.json', PLACES, (s) => { s.shop = p; });
    return json({ shop: p });
  },
  'POST /owner/send': async (req, env, b) => {
    const { sh } = await who(req, env, 'owner'), id = String(b.id || '');
    if (!Object.hasOwn(sh.members, id) || sh.members[id].status !== 'ok') throw new Err(404, 'This staff has no login yet.');
    const p = posIn(b), place = str(b.place, 80, 'Type the place.'), what = String(b.what || '').trim().slice(0, 120), at = Date.now();
    const trip = { id: rnd(5), at, place, ...p, what };
    await change(env, tripKey(id), TRIP, (s) => { if (s.trips.length >= 60) throw new Err(400, 'Too much for one day.'); s.trips.push(trip); });
    await change(env, 'db/trip/shop.json', PLACES, (s) => { s.places = [{ place, ...p }, ...s.places.filter((x) => x.place.toLowerCase() !== place.toLowerCase())].slice(0, 60); });
    await dropOldTrips(env);
    return json({ trip });
  },
  'POST /owner/unsend': async (req, env, b) => {
    await who(req, env, 'owner');
    const id = String(b.id || '');
    if (!/^\d{1,6}$/.test(id)) throw new Err(400, 'ID?');
    await change(env, tripKey(id), TRIP, (s) => {
      const x = s.trips.find((y) => y.id === b.trip);
      if (x && x.start) { if (!x.back) x.back = Date.now(); } else s.trips = s.trips.filter((y) => y !== x);
    });
    return json({ ok: true });
  },
  // everybody at a glance, without the ways
  'GET /owner/trips': async (req, env, b, q) => {
    const { sh } = await who(req, env, 'owner'), d = dayIn(q.get('day')), now = Date.now();
    const ids = Object.keys(sh.members).filter((i) => sh.members[i].status === 'ok');
    const [p, ...all] = await Promise.all([read(env, 'db/trip/shop.json', PLACES), ...ids.map((i) => read(env, tripKey(i, d), TRIP))]);
    return json({
      day: d, now, ...p.v,
      staff: ids.map((i, n) => { const t = all[n].v; return { id: i, name: sh.members[i].name, phone: sh.members[i].phone, trips: t.trips.map((x) => ({ ...x, on: runs(x, now) })), last: t.last, at: t.pts.length ? t.pts[t.pts.length - 1] : null, km: km(t.pts) }; }),
    });
  },
  // one person's way; [since] brings only what is new
  'GET /owner/trip': async (req, env, b, q) => {
    await who(req, env, 'owner');
    const id = q.get('id') || '', since = +q.get('since') || 0, now = Date.now();
    if (!/^\d{1,6}$/.test(id)) throw new Err(400, 'ID?');
    const t = (await read(env, tripKey(id, dayIn(q.get('day'))), TRIP)).v;
    return json({ now, trips: t.trips.map((x) => ({ ...x, on: runs(x, now) })), last: t.last, km: km(t.pts), pts: t.pts.filter((x) => x[0] > since) });
  },

  // ---- owner ----
  // The owner's own day: login and logout by face, or by the password when the camera does not work.
  'GET /owner/me': async (req, env) => {
    const { me } = await who(req, env, 'owner'), d = day();
    return json({ email: me.email, face: !!me.emb, today: d, rec: ((await read(env, `db/att/${d.slice(0, 7)}.json`, {})).v[d] || {}).owner || {} });
  },
  'POST /owner/face': async (req, env, b) => {
    await who(req, env, 'owner');
    if (!Array.isArray(b.emb) || b.emb.length !== 3 || !b.emb.every(vecOk)) throw new Err(400, 'Face photos are not complete.');
    await editShop(env, (s) => { s.owner.emb = b.emb.map(unit); });
    return json({ ok: true });
  },
  'POST /owner/att': async (req, env, b) => {
    const { me } = await who(req, env, 'owner');
    if (b.kind !== 'in' && b.kind !== 'out') throw new Err(400, 'Login or logout?');
    if (b.password != null) {
      await guard(env, req, 'owner', async () => same(await hashPw(String(b.password), me.salt), me.hash));
    } else {
      if (!me.emb) throw new Err(409, 'Register your face first.');
      if (!vecOk(b.emb)) throw new Err(400, 'Face is not clear.');
      const e = unit(b.emb);
      if (Math.max(...me.emb.map((x) => like(x, e))) < FACE_OK) throw new Err(422, 'Face does not match. Come to the light and try again.');
    }
    const now = Date.now(), d = day(now);
    const rec = await change(env, `db/att/${d.slice(0, 7)}.json`, {}, (a) => {
      const r = ((a[d] ??= {}).owner ??= {});
      if (b.kind === 'in') r.in ??= now;
      else { if (!r.in) throw new Err(409, 'Login first.'); if (r.out) throw new Err(409, 'Logout is already done today.'); r.out = now; }
      return r;
    });
    return json({ day: d, rec });
  },
  'POST /owner/jobs': async (req, env, b) => {
    await who(req, env, 'owner');
    const ok = (x) => x && typeof x === 'object' && typeof x.k === 'string' && x.k.length <= 300 && typeof x.t === 'string' && typeof x.sz === 'string' && +x.q > 0;
    if (!Array.isArray(b.jobs) || b.jobs.length > 3000 || !b.jobs.every(ok) || !Array.isArray(b.drop)) throw new Err(400, 'Printing work?');
    const jobs = b.jobs.map((x) => ({ k: x.k, no: String(x.no || ''), t: x.t.slice(0, 60), sz: x.sz.slice(0, 30), q: +x.q, p: +x.p || 0, pass: String(x.pass || '').slice(0, 12), for: String(x.for || '').slice(0, 80) }));
    await env.BUCKET.put('db/jobs.json', JSON.stringify({ at: Date.now(), jobs, drop: b.drop.map(String).slice(-2000) }));
    return json({ ok: true });
  },
  'GET /owner/state': async (req, env, b, q) => {
    const { sh } = await who(req, env, 'owner');
    const m = monthIn(q.get('month'));
    const [bills, parts] = await Promise.all([versions(env, 'db/owner/bill/'), versions(env, 'db/owner/part/')]);
    return json({ today: day(), now: Date.now(), month: m, bills, parts, members: Object.entries(sh.members).map(([i, x]) => pub(i, x)), att: (await read(env, `db/att/${m}.json`, {})).v, prints: await printed(env, m) });
  },
  'GET /owner/photo': async (req, env, b, q) => {
    await who(req, env, 'owner');
    const id = q.get('id'), set = q.get('set') === 'new' ? 'new' : 'now', n = q.get('n');
    if (!/^\d{1,6}$/.test(id || '') || !/^[0-2]$/.test(n || '')) throw new Err(400, 'Photo?');
    const o = await env.BUCKET.get(`photo/${id}/${set}/${n}.jpg`);
    if (!o) throw new Err(404, 'No photo');
    return new Response(o.body, { headers: { 'content-type': 'image/jpeg', 'cache-control': 'private, no-store' } });
  },
  // ---- ID card of a staff member (two sides): only the owner can put, see or remove it ----
  'POST /owner/doc': async (req, env, b) => {
    await who(req, env, 'owner');
    if (!/^[\w-]{1,40}$/.test(b.id || '')) throw new Err(400, 'Card?');
    if (b.side === 'all' && b.data == null) { await dropPhotos(env, `doc/${b.id}/`); return json({ ok: true }); }
    if (b.side !== 'f' && b.side !== 'b') throw new Err(400, 'Card?');
    const key = `doc/${b.id}/${b.side}.jpg`;
    if (b.data == null) { await env.BUCKET.delete(key); return json({ ok: true }); }
    let raw; try { raw = atob(String(b.data)); } catch { throw new Err(400, 'Photo is not correct.'); }
    const u = Uint8Array.from(raw, (c) => c.charCodeAt(0));
    if (u.length < 500 || u.length > 2_000_000 || u[0] !== 0xff || u[1] !== 0xd8) throw new Err(400, 'Photo is not correct.');
    await env.BUCKET.put(key, u, { httpMetadata: { contentType: 'image/jpeg' } });
    return json({ ok: true });
  },
  'GET /owner/doc': async (req, env, b, q) => {
    await who(req, env, 'owner');
    if (!/^[\w-]{1,40}$/.test(q.get('id') || '') || !/^[fb]$/.test(q.get('side') || '')) throw new Err(400, 'Card?');
    const o = await env.BUCKET.get(`doc/${q.get('id')}/${q.get('side')}.jpg`);
    if (!o) throw new Err(404, 'No photo');
    return new Response(o.body, { headers: { 'content-type': 'image/jpeg', 'cache-control': 'private, no-store' } });
  },
  'POST /owner/approve': async (req, env, b) => {
    await who(req, env, 'owner');
    const id = String(b.id);
    const what = await editShop(env, (s) => {
      const m = Object.hasOwn(s.members, id) ? s.members[id] : null;
      if (!m) throw new Err(404, 'This staff is not here.');
      if (m.again) { const a = m.again; delete m.again; if (b.ok) { m.emb = a.emb; return 'swap'; } return 'dropnew'; }
      if (b.ok) { m.status = 'ok'; m.since ??= day(); return 'ok'; }
      m.status = 'rejected'; return 'no';
    });
    if (what === 'swap') for (let i = 0; i < 3; i++) {
      const o = await env.BUCKET.get(`photo/${id}/new/${i}.jpg`);
      if (o) await env.BUCKET.put(`photo/${id}/now/${i}.jpg`, await o.arrayBuffer(), { httpMetadata: { contentType: 'image/jpeg' } });
    }
    if (what === 'swap' || what === 'dropnew') await dropPhotos(env, `photo/${id}/new/`);
    return json({ ok: true });
  },
  // The owner changes his own password: the old one first. Other phones signed in with the old one must login again.
  'POST /owner/password': async (req, env, b) => {
    const { me } = await who(req, env, 'owner');
    const old = String(b.old || '');
    await guard(env, req, 'owner', async () => same(await hashPw(old, me.salt), me.hash));
    const p = await newPw(pwIn(b.password)), ver = rnd(6);
    await editShop(env, (s) => { Object.assign(s.owner, p, { ver }); });
    return json({ role: 'owner', token: await token(env, 'owner', 'owner', ver) });
  },
  'POST /owner/reset': async (req, env, b) => {
    await who(req, env, 'owner');
    const p = await newPw(pwIn(b.password));
    await editShop(env, (s) => {
      const m = Object.hasOwn(s.members, String(b.id)) ? s.members[String(b.id)] : null;
      if (!m) throw new Err(404, 'This staff is not here.');
      Object.assign(m, p, { ver: rnd(6) });
    });
    return json({ ok: true });
  },
  // Deleting removes the account, the face photos and the face numbers; old attendance times stay.
  'POST /owner/delete': async (req, env, b) => {
    await who(req, env, 'owner');
    const id = String(b.id);
    if (!/^\d{1,6}$/.test(id)) throw new Err(400, 'ID?');
    await editShop(env, (s) => { delete s.members[id]; });
    await dropPhotos(env, `photo/${id}/`);
    const ways = await env.BUCKET.list({ prefix: 'db/trip/2' });
    await Promise.all(ways.objects.filter((o) => o.key.endsWith(`/${id}.json`)).map((o) => env.BUCKET.delete(o.key)));
    return json({ ok: true });
  },
  // Bills, one file for each month. Every bill has the number of the change that touched it last, so that
  // each phone gets only what it has not seen. A deleted bill is marked, never thrown away.
  'POST /owner/bills': async (req, env, b) => {
    await who(req, env, 'owner');
    const m = String(b.m || ''), since = +b.since || 0, put = b.put || [], del = b.del || [];
    if (!/^(\d{4}-\d{2}|old)$/.test(m) || !Array.isArray(put) || !Array.isArray(del)) throw new Err(400, 'Bills?');
    if (!put.every((x) => x && x.b && typeof x.b === 'object' && ID.test(x.b.id)) || !del.every((x) => ID.test(x))) throw new Err(400, 'Bills?');
    const key = `db/owner/bill/${m}.json`, none = { ver: 0, items: {} };
    const reply = (s, mine, also) => ({ ver: s.ver, items: Object.entries(s.items).filter(([i, x]) => also?.has(i) || (x.v > since && !mine.has(i))).map(([id, x]) => (x.d ? { id, d: 1 } : { id, b: x.b })) });
    if (!put.length && !del.length) return json(reply((await read(env, key, none)).v, new Set()));
    // before the first change of a day, the file as it was is put aside and never touched again
    const old = await env.BUCKET.get(key);
    if (old) await env.BUCKET.put(`db/owner/old/bill/${m}/${day()}.json`, await old.arrayBuffer(), { onlyIf: { etagDoesNotMatch: '*' } });
    return json(await change(env, key, none, (s) => {
      const v = ++s.ver, mine = new Set(), also = new Set();
      for (const { b: bill, n } of put) {
        const old = Object.hasOwn(s.items, bill.id) ? s.items[bill.id] : null;
        // a phone that never saw the server's copy must not write over it
        if (n && old && !old.d && JSON.stringify(old.b) !== JSON.stringify(bill)) { also.add(bill.id); continue; }
        s.items[bill.id] = { v, b: bill }; mine.add(bill.id);
      }
      for (const id of del) if (Object.hasOwn(s.items, id)) { s.items[id] = { v, d: 1, b: s.items[id].b }; mine.add(id); }
      return reply(s, mine, also);
    }, (s) => ({ ver: String(s.ver) })));
  },

  // Everything else (staff, stock, rent ...): a list sent by a phone that has not seen the newest one is refused, and it joins the two.
  'POST /owner/part': async (req, env, b) => {
    await who(req, env, 'owner');
    if (!PARTS.has(b.key) || typeof b.data !== 'string') throw new Err(400, 'Part?');
    const old = await env.BUCKET.get(`db/owner/part/${b.key}.json`), was = old ? await old.json() : null;
    if (was && (day(was.at) < day() || b.data.length < was.data.length * 0.8)) {
      await env.BUCKET.put(`db/owner/old/${b.key}/${was.ver}.json`, JSON.stringify(was));
    }
    const ver = await change(env, `db/owner/part/${b.key}.json`, { ver: 0, data: '' }, (s) => {
      if (s.ver !== (+b.base || 0)) throw new Err(409, 'Newer on the server');
      s.ver++; s.at = Date.now(); s.data = b.data; return s.ver;
    }, (s) => ({ ver: String(s.ver) }));
    return json({ ver });
  },
  'GET /owner/part': async (req, env, b, q) => {
    await who(req, env, 'owner');
    if (!PARTS.has(q.get('key'))) throw new Err(400, 'Part?');
    const s = (await read(env, `db/owner/part/${q.get('key')}.json`, { ver: 0, data: null })).v;
    return json({ ver: s.ver, data: s.data });
  },

  // (older app) The shop's own books, one file for each part. The last copy of every earlier day is kept too.
  'POST /owner/backup': async (req, env, b) => {
    await who(req, env, 'owner');
    if (!PARTS.has(b.key) || b.data == null) throw new Err(400, 'Backup?');
    const key = `db/owner/${b.key}.json`, old = await env.BUCKET.get(key);
    if (old) {
      const v = await old.json(), d = day(v.at || 0);
      if (d < day()) await env.BUCKET.put(`db/owner/old/${b.key}/${d}.json`, JSON.stringify(v));
    }
    await env.BUCKET.put(key, JSON.stringify({ at: Date.now(), data: b.data }));
    return json({ ok: true });
  },
  'GET /owner/backup': async (req, env, b, q) => {
    await who(req, env, 'owner');
    const key = q.get('key') || 'workers';
    if (!PARTS.has(key)) throw new Err(400, 'Backup?');
    return json((await read(env, `db/owner/${key}.json`, { at: 0, data: null })).v);
  },
};

export default {
  async fetch(req, env) {
    try {
      const u = new URL(req.url), k = req.method + ' ' + u.pathname;
      if (!Object.hasOwn(R, k)) return json({ error: 'Not found' }, 404);
      let b = {};
      if (req.method === 'POST') {
        const t = await req.text();
        const max = /^\/owner\/(backup|part|bills|jobs)$/.test(u.pathname) ? 20_000_000 : MAX_BODY;
        if (t.length > max) throw new Err(413, 'Too big');
        try { b = JSON.parse(t); } catch { throw new Err(400, 'Bad request'); }
        if (!b || typeof b !== 'object') throw new Err(400, 'Bad request');
      }
      return await R[k](req, env, b, u.searchParams);
    } catch (e) {
      if (e instanceof Err) return json({ error: e.message }, e.status);
      console.log(e.stack || String(e));
      return json({ error: 'Server problem. Try again.' }, 500);
    }
  },
};
