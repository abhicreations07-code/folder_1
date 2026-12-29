// everything is answered by the shop's own server
export default { fetch: (q, env) => env.APP.fetch(q) };
