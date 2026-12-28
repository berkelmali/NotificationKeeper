import { test } from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { open, paired, refused } from './database.mjs';
import { wake } from '../functions/wake/index.ts';

const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });

const account = (email) => JSON.stringify({
  project_id: 'my-project', client_email: email, private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }),
});

/** The function between the real database and a Google of our own. */
function setUp(b, { user, env = {}, push = () => [200, {}], key = 'sb_secret_x' } = {}) {
  const calls = [];
  const fetcher = async (url, init = {}) => {
    calls.push({ url, ...init });
    const answer = (status, body) => new Response(JSON.stringify(body), { status });
    if (url.endsWith('/auth/v1/user')) return user ? answer(200, { id: user }) : answer(401, {});
    const rpc = url.match(/\/rpc\/([a-z_]+)$/)?.[1];
    if (rpc) return answer(200, await b.asServer(rpc, JSON.parse(init.body)));
    if (url === 'https://oauth2.googleapis.com/token') return answer(200, { access_token: 'google', expires_in: 3600 });
    return answer(...push());
  };
  const values = { SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SECRET_KEYS: JSON.stringify({ default: key }), ...env };
  const request = new Request('https://x.supabase.co/functions/v1/wake', { method: 'POST', headers: { authorization: 'Bearer session' } });
  return { calls, run: async () => { const r = await wake(request, (n) => values[n], fetcher); return [r.status, (await r.json()).status]; } };
}

test('the other phone is woken, and told nothing', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(away, 'check_in', { push_token: 'token of away' });
  const { calls, run } = setUp(b, { user: home, env: { FCM_SERVICE_ACCOUNT: account('a@x') } });
  assert.deepEqual(await run(), [200, 'woken']);

  assert.equal(calls[0].headers.authorization, 'Bearer session');
  assert.equal(calls[1].headers.authorization, undefined, 'a new key is not a JWT');
  const [head, claims, signature] = new URLSearchParams(calls[2].body).get('assertion').split('.');
  assert.ok(verify('sha256', Buffer.from(`${head}.${claims}`), publicKey, Buffer.from(signature, 'base64url')));
  assert.equal(JSON.parse(Buffer.from(claims, 'base64url')).iss, 'a@x');
  assert.equal(calls[3].url, 'https://fcm.googleapis.com/v1/projects/my-project/messages:send');
  assert.deepEqual(JSON.parse(calls[3].body).message, {
    token: 'token of away', data: { wake: '1' }, android: { priority: 'HIGH', collapse_key: 'wake', ttl: '86400s' },
  });
  await run();
  assert.equal(calls.filter((c) => c.url.includes('oauth2')).length, 1, 'one token does for an hour');
});

test('nobody is woken without a session, a pair, a token or a service account', async () => {
  const b = await open();
  const env = { FCM_SERVICE_ACCOUNT: account('b@x') };
  const { home, away } = await paired(b);
  assert.deepEqual(await setUp(b, { env }).run(), [401, 'not_signed_in']);
  assert.deepEqual(await setUp(b, { user: home, env }).run(), [200, 'no_token']);
  assert.deepEqual(await setUp(b, { user: await b.signUp(), env }).run(), [200, 'no_token']);
  await b.rpc(away, 'check_in', { push_token: 't' });
  assert.deepEqual(await setUp(b, { user: home }).run(), [200, 'not_set_up']);
  assert.deepEqual(await setUp(b, { user: home, env: { FCM_SERVICE_ACCOUNT: 'nonsense' } }).run(), [200, 'not_set_up']);
  // Its own token is not the one: a phone does not wake itself.
  assert.deepEqual(await setUp(b, { user: away, env }).run(), [200, 'no_token']);
});

test('a token Google no longer knows is forgotten, a busy Google is for later', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(away, 'check_in', { push_token: 'old' });
  const env = { FCM_SERVICE_ACCOUNT: account('c@x') };
  assert.deepEqual(await setUp(b, { user: home, env, push: () => [503, {}] }).run(), [503, 'busy']);
  assert.equal((await b.asServer('peer_push_token', { phone: home })).token, 'old');
  assert.deepEqual(await setUp(b, { user: home, env, push: () => [404, { error: 'UNREGISTERED' }] }).run(), [200, 'no_token']);
  assert.equal((await b.asServer('peer_push_token', { phone: home })).token, null);
});

test('no phone can ask where another one is reached', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(away, 'check_in', { push_token: 't' });
  for (const user of [home, away, null]) {
    await refused(b.rpc(user, 'peer_push_token', { phone: home }));
    await refused(b.rpc(user, 'forget_push_token', { token: 't' }));
  }
});

// --- An iPhone, over Web Push ---

const { privateKey: pushKey, publicKey: pushPublic } = generateKeyPairSync('ec', { namedCurve: 'P-256' });
const WEB_PUSH_KEY = JSON.stringify(pushKey.export({ format: 'jwk' }));

test('an iPhone is woken over Web Push, and told nothing either', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(away, 'check_in', { push_token: 'web:https://web.push.apple.com/QAbc' });
  const { calls, run } = setUp(b, { user: home, env: { WEB_PUSH_KEY }, push: () => [201, {}] });
  assert.deepEqual(await run(), [200, 'woken']);

  const push = calls.at(-1);
  assert.equal(push.url, 'https://web.push.apple.com/QAbc');
  assert.equal(push.body, undefined);
  const [, token, key] = push.headers.authorization.match(/^vapid t=(\S+), k=(\S+)$/);
  const [head, claims, signature] = token.split('.');
  assert.ok(verify('sha256', Buffer.from(`${head}.${claims}`), { key: pushPublic, dsaEncoding: 'ieee-p1363' }, Buffer.from(signature, 'base64url')));
  const { aud, exp, sub } = JSON.parse(Buffer.from(claims, 'base64url'));
  assert.deepEqual([aud, sub], ['https://web.push.apple.com', 'https://x.supabase.co']);
  assert.ok(exp > Date.now() / 1000 && exp < Date.now() / 1000 + 24 * 3600, 'Apple takes no more than a day');
  // The point the page subscribed with: 0x04, x, y.
  const { x, y } = pushPublic.export({ format: 'jwk' });
  assert.equal(key, Buffer.concat([Buffer.from([4]), Buffer.from(x, 'base64url'), Buffer.from(y, 'base64url')]).toString('base64url'));
});

test('an address that is no push service is not called, whatever a phone says', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  for (const address of ['https://example.com/', 'http://web.push.apple.com/x', 'https://web.push.apple.com.example.com/', 'https://web.push.apple.com:8443/', 'https://x@example.com/web.push.apple.com', 'nonsense']) {
    await b.rpc(away, 'check_in', { push_token: `web:${address}` });
    const { calls, run } = setUp(b, { user: home, env: { WEB_PUSH_KEY } });
    assert.deepEqual(await run(), [200, 'no_token'], address);
    assert.ok(calls.every((c) => c.url.startsWith('https://x.supabase.co/')), address);
  }
});

test('an iPhone that took its permission back is forgotten; without the key nobody is called', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  const token = 'web:https://web.push.apple.com/old';
  await b.rpc(away, 'check_in', { push_token: token });
  assert.deepEqual(await setUp(b, { user: home, env: { FCM_SERVICE_ACCOUNT: account('d@x') } }).run(), [200, 'not_set_up']);
  assert.deepEqual(await setUp(b, { user: home, env: { WEB_PUSH_KEY }, push: () => [500, {}] }).run(), [503, 'busy']);
  assert.equal((await b.asServer('peer_push_token', { phone: home })).token, token);
  assert.deepEqual(await setUp(b, { user: home, env: { WEB_PUSH_KEY }, push: () => [410, {}] }).run(), [200, 'no_token']);
  assert.equal((await b.asServer('peer_push_token', { phone: home })).token, null);
});
