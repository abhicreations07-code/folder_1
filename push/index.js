// Chinnari — new-song notifications.
// When the admin uploads (config/catalog changes), every song that just became playable
// (MP3 added, or a new song with its MP3) is sent to all phones (topic "all") with its thumbnail.
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

admin.initializeApp();

const REGION = process.env.DB_REGION || 'asia-south1';
const secName = { bg: 'Bala Geyalu', te: 'Geyalu', en: 'Rhymes', pa: 'Padyalu' };
const clsName = (c) => (c === 0 ? 'Special' : c === -1 ? 'Padyalu' : c === -2 ? '' : `Class ${c}`);
const ready = (s) => s && !s.deleted && typeof s.media === 'string' && s.media.startsWith('http');

exports.push = onDocumentWritten({ document: 'config/catalog', region: REGION }, async (ev) => {
  const before = (ev.data.before.exists && ev.data.before.data().songs) || {};
  const after = (ev.data.after.exists && ev.data.after.data().songs) || {};
  const fresh = [];
  for (const [id, s] of Object.entries(after)) {
    if (ready(s) && !ready(before[id])) fresh.push({ id, ...s });
  }
  if (!fresh.length) return;

  // చిన్న, neat box — కుడి వైపు చతురస్ర బొమ్మ (1000×1000 cover); నొక్కితే నేరుగా app లో ఆ పాట
  const android = (img) => ({ priority: 'high', notification: { sound: 'default', tag: 'new-song', ...(img ? { imageUrl: img } : {}) } });
  const sq = (s) => [s.cover, s.thumb].find((u) => typeof u === 'string' && u.startsWith('http')) || '';
  if (fresh.length <= 3) {
    for (const s of fresh) {
      const where = [clsName(Number(s.cls)), secName[s.sec] || ''].filter(Boolean).join(' • ');
      await admin.messaging().send({
        topic: 'all',
        notification: { title: `🎵 ${s.title}`, body: `${where} — కొత్త పాట, ఇప్పుడే వినండి`, ...(sq(s) ? { imageUrl: sq(s) } : {}) },
        android: android(sq(s)),
        data: { songId: String(s.id) },
      });
    }
  } else {
    const names = fresh.slice(0, 3).map((s) => s.title).join(', ');
    await admin.messaging().send({
      topic: 'all',
      notification: { title: `🎵 ${fresh.length} కొత్త పాటలు వచ్చాయి`, body: `${names}… ఇప్పుడే వినండి`, ...(sq(fresh[0]) ? { imageUrl: sq(fresh[0]) } : {}) },
      android: android(sq(fresh[0])),
      data: { songId: String(fresh[0].id) },
    });
  }
  console.log('sent', fresh.map((s) => s.id));
});
