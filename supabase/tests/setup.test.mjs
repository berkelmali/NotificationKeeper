// The setup tool: what it writes, what it refuses to write, and its check against the real schema.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { open as database } from './database.mjs';
import { wake } from '../functions/wake/index.ts';
import { addressOf, check, firebaseOf, pageConfig, propertiesOf, publishable, pushKey, schema, withProperties, Wrong } from '../setup.mjs';

const jwt = (role) => `e30.${Buffer.from(JSON.stringify({ role })).toString('base64url')}.x`;

test('the address is taken as it is shown, or from the dashboard', () => {
  const wanted = 'https://abcdefghijklmnopqrst.supabase.co';
  for (const given of [wanted, ` ${wanted}/ `, `${wanted}/rest/v1/`, 'https://supabase.com/dashboard/project/abcdefghijklmnopqrst/settings/api-keys', 'abcdefghijklmnopqrst']) {
    assert.equal(addressOf(given), wanted);
  }
  for (const given of ['', 'my project', 'http://abcdefgh.supabase.co']) assert.throws(() => addressOf(given), Wrong);
});

test('a secret key does not get into the app', () => {
  assert.equal(publishable(' sb_publishable_abc '), 'sb_publishable_abc');
  assert.equal(publishable(jwt('anon')), jwt('anon'));
  for (const secret of ['sb_secret_abc', jwt('service_role')]) {
    assert.throws(() => publishable(secret), (error) => error instanceof Wrong && !error.message.includes(secret));
  }
  for (const other of ['', 'abc', 'a.b.c']) assert.throws(() => publishable(other), Wrong);
});

test('what was in the file already stays', () => {
  const text = '# mine\r\nfirebase.app=1:2:android:3\r\nsupabase.url=old\r\n';
  const now = withProperties(text, { 'supabase.url': 'https://x', 'supabase.key': 'k=' });
  assert.equal(now, '# mine\nfirebase.app=1:2:android:3\nsupabase.url=https://x\nsupabase.key=k=\n');
  assert.deepEqual(propertiesOf(now), { 'firebase.app': '1:2:android:3', 'supabase.url': 'https://x', 'supabase.key': 'k=' });
  assert.equal(withProperties('', { a: 1 }), 'a=1\n');
  assert.equal(pageConfig("self.BRIDGE_CONFIG = { url: 'u', push: 'p' };").push, 'p');
  assert.deepEqual(pageConfig(''), {});
});

test('of Firebase only the values for this app are taken', () => {
  const client = (name) => ({ client_info: { mobilesdk_app_id: `id ${name}`, android_client_info: { package_name: name } }, api_key: [{ current_key: 'AIza' }] });
  const text = (...names) => JSON.stringify({ project_info: { project_number: '12', project_id: 'p' }, client: names.map(client) });
  const mine = 'com.example.notification_keeper.app';
  assert.deepEqual(firebaseOf(text('other', mine)), { 'firebase.app': `id ${mine}`, 'firebase.key': 'AIza', 'firebase.sender': '12', 'firebase.project': 'p' });
  assert.throws(() => firebaseOf(text('other')), Wrong);
});

test('all migrations are pasted, in order', () => {
  const names = [...schema().matchAll(/^-- (\d+_\w+)\.sql$/gm)].map(([, name]) => name);
  assert.equal(names.length, 3);
  assert.deepEqual(names, names.toSorted());
});

/** A project of Supabase's: the real schema and the real function, with as much around them as the check asks for. */
async function project({ b, anonymous = true, tables = true, deployed = true, verifies = false, secrets = {} } = {}) {
  b ??= await database();
  const answer = (status, value) => new Response(JSON.stringify(value), { status });
  const inside = async (url, { headers, body }) => {
    const { hostname, pathname } = new URL(url);
    if (hostname !== 'x.supabase.co') return answer(400, { reason: 'BadPath' });
    if (pathname === '/auth/v1/user') return answer(200, { id: headers.authorization.slice(7) });
    return answer(200, await b.asServer(pathname.split('/').pop(), JSON.parse(body)));
  };
  return async (url, { headers, body }) => {
    const path = new URL(url).pathname;
    if (path === '/auth/v1/signup') return anonymous ? answer(200, { access_token: await b.signUp() }) : answer(422, { error_code: 'anonymous_provider_disabled' });
    if (path === '/functions/v1/wake') {
      if (!deployed) return answer(404, {});
      if (verifies) return answer(401, { message: 'Invalid JWT' });
      const env = { SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SECRET_KEYS: '{"default":"sb_secret_x"}', ...secrets };
      return wake(new Request(url, { method: 'POST', headers }), (name) => env[name], inside);
    }
    if (!tables) return answer(404, { code: 'PGRST202' });
    try {
      return answer(200, await b.rpc(headers.authorization.slice(7), path.split('/').pop(), JSON.parse(body)));
    } catch (error) {
      return answer(403, { message: error.message });
    }
  };
}

async function findings(options) {
  const found = [];
  await check({ url: 'https://x.supabase.co', key: 'sb_publishable_x' }, (state, text) => found.push([state, text]), await project(options));
  return found;
}

test('the check tells what is missing', async () => {
  await assert.rejects(findings({ anonymous: false }), /Allow anonymous sign-ins/);
  await assert.rejects(findings({ tables: false }), /"sql"/);
  assert.deepEqual((await findings({ deployed: false })).map(([state]) => state), ['ok', 'ok', 'ok', 'off']);
  assert.deepEqual((await findings({ verifies: true })).at(-1).map((v) => v.slice(0, 6)), ['bad', '"wake"']);
  assert.deepEqual((await findings()).map(([state]) => state), ['ok', 'ok', 'ok', 'off', 'off']);
  const { secret } = await pushKey();
  assert.deepEqual((await findings({ secrets: { WEB_PUSH_KEY: secret } })).map(([state]) => state), ['ok', 'ok', 'ok', 'ok', 'off']);
  assert.equal((await findings({ secrets: { WEB_PUSH_KEY: 'pasted wrong' } })).at(-2)[0], 'off');
});

test('the check leaves no pair behind', async () => {
  const b = await database();
  const left = async () => (await b.db.query('select (select count(*) from public.pairs) + (select count(*) from public.events) as n')).rows[0].n;
  await findings({ b });
  assert.equal(Number(await left()), 0);
});
