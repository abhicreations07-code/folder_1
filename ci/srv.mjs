import { Miniflare } from 'miniflare'; import fs from 'fs'; import crypto from 'crypto';
const mf = new Miniflare({ modules: true, script: fs.readFileSync('../cloud/src/index.js', 'utf8'), compatibilityDate: '2025-06-01', r2Buckets: ['BUCKET'], host: '0.0.0.0', port: 8787,
  bindings: { SETUP_HASH: crypto.createHash('sha256').update('TESTCODE').digest('hex'), GOOGLE_CLIENT_ID: 'x' } });
await mf.ready; console.log('up');
