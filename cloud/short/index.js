// the short address: it only leads to the shop's website
const TO = 'https://maniraj-cloud.chinnari-app.workers.dev/';
export default { fetch: () => new Response(null, { status: 302, headers: { location: TO, 'cache-control': 'no-store' } }) };
