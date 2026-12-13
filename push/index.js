// Chinnari — new-song notifications.
// When the admin uploads (config/catalog changes), every song that just became playable
// (MP3 added, or a new song with its MP3) is sent to all phones (topic "all") with its thumbnail.
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

admin.initializeApp();

const REGION = process.env.DB_REGION || 'asia-south1';
const secName = { bg: 'బాల గేయాలు', te: 'గేయాలు', en: 'Rhymes', pa: 'పద్యాలు' };
const clsName = (c) => (c === 0 ? 'Special' : c === -1 ? 'పద్యాలు' : c === -2 ? 'పాటలు' : `${c}వ తరగతి`);
const ready = (s) => s && !s.deleted && typeof s.media === 'string' && s.media.startsWith('http');

exports.push = onDocumentWritten({ document: 'config/catalog', region: REGION }, async (ev) => {
  const before = (ev.data.before.exists && ev.data.before.data().songs) || {};
  const after = (ev.data.after.exists && ev.data.after.data().songs) || {};
  const fresh = [];
  for (const [id, s] of Object.entries(after)) {
    if (ready(s) && !ready(before[id])) fresh.push({ id, ...s });
  }
  if (!fresh.length) return;

  const android = (img) => ({ priority: 'high', notification: { sound: 'default', ...(img ? { imageUrl: img } : {}) } });
  if (fresh.length <= 3) {
    for (const s of fresh) {
      const img = (s.thumb || s.cover || '').startsWith('http') ? s.thumb || s.cover : '';
      const where = [clsName(Number(s.cls)), secName[s.sec] || ''].filter(Boolean).join(' • ');
      await admin.messaging().send({
        topic: 'all',
        notification: { title: `🎵 కొత్త పాట: ${s.title}`, body: `${where} — ఇప్పుడే వినండి`, ...(img ? { imageUrl: img } : {}) },
        android: android(img),
        data: { songId: String(s.id) },
      });
    }
  } else {
    const names = fresh.slice(0, 3).map((s) => s.title).join(', ');
    await admin.messaging().send({
      topic: 'all',
      notification: { title: `🎵 ${fresh.length} కొత్త పాటలు వచ్చాయి`, body: `${names}… ఇప్పుడే వినండి` },
      android: android(''),
      data: { songId: String(fresh[0].id) },
    });
  }
  console.log('sent', fresh.map((s) => s.id));
});
