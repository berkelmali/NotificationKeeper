// Makes the key that lets the server wake an iPhone. Once is enough: with another
// one the iPhone has to allow notifications again.
//   node supabase/web-push-key.mjs
const { privateKey, publicKey } = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
const { kty, crv, x, y, d } = await crypto.subtle.exportKey('jwk', privateKey);
const point = new Uint8Array(await crypto.subtle.exportKey('raw', publicKey));

console.log(`Not secret. "push" in tools/bridge_iphone/config.js:

${Buffer.from(point).toString('base64url')}

SECRET. WEB_PUSH_KEY in Supabase, Edge Functions > Secrets. Keep it nowhere else:

${JSON.stringify({ kty, crv, x, y, d })}`);
