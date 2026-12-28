// The page for the iPhone (tools/bridge_iphone): its protocol against the real schema,
// and against the numbers and keys the Android app comes to (HandshakeFixtureTest.kt).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import { randomUUID } from 'node:crypto';
import { open as database } from './database.mjs';
import '../../tools/bridge_iphone/bridge.js';

const { Bridge } = globalThis;
const page = (file) => new URL(`../../tools/bridge_iphone/${file}`, import.meta.url);
const fixture = JSON.parse(await readFile(new URL('fixtures/handshake.json', import.meta.url), 'utf8'));
const P256 = { name: 'ECDH', namedCurve: 'P-256' };

const memory = () => {
  const values = new Map();
  const events = new Map();
  return {
    get: async (name) => values.get(name),
    set: async (name, value) => { if (value == null) values.delete(name); else values.set(name, value); },
    events: async () => [...events.values()].map((row) => ({ ...row })),
    putEvent: async (row) => { events.set(row.id, row); },
    removeEvents: async (ids) => { for (const id of ids) events.delete(id); },
  };
};

/** Locks that are this phone's own. */
const locks = () => {
  const last = new Map();
  return (name, work) => {
    const run = (last.get(name) ?? Promise.resolve()).then(work);
    last.set(name, run.catch(() => {}));
    return run;
  };
};

/** The database behind Supabase's REST API, for one phone. */
function phone(b) {
  const store = memory();
  const net = { down: false, log: [], alter: (name, answer) => answer };
  let user;
  const fetch = async (url, { body, headers }) => {
    const path = new URL(url).pathname;
    net.log.push(path);
    if (net.down) throw new TypeError('Load failed');
    const answer = (status, value) => new Response(JSON.stringify(value), { status });
    const session = () => answer(200, { access_token: `a${net.log.length}`, refresh_token: 'r', expires_in: 3600 });
    if (path === '/auth/v1/signup') {
      user = await b.signUp();
      return session();
    }
    if (path === '/auth/v1/token') return session();
    assert.match(headers.authorization, /^Bearer a\d+$/);
    const name = path.split('/').pop();
    return answer(200, net.alter(name, await b.rpc(user, name, JSON.parse(body))));
  };
  const lock = locks();
  const make = () => Bridge.create({ url: 'https://x.supabase.co/', key: 'k' }, { store, fetch, lock });
  return { store, net, make, bridge: make(), get user() { return user; } };
}

/** The Android phone, with as much of the protocol as it takes to answer. */
async function android(b) {
  const user = await b.signUp();
  const pair = await crypto.subtle.generateKey(P256, false, ['deriveBits']);
  const share = {
    publicKey: new Uint8Array(await crypto.subtle.exportKey('spki', pair.publicKey)),
    nonce: crypto.getRandomValues(new Uint8Array(32)),
  };
  const committed = await Bridge.commitment(share);
  const offered = await b.rpc(user, 'start_pairing', { commitment: Bridge.encode(committed) });
  return {
    user,
    code: offered.code,
    pairId: offered.pair_id,
    reveal: (shown = share) => b.rpc(user, 'reveal_pairing', { public_key: Bridge.encode(shown.publicKey), nonce: Bridge.encode(shown.nonce) }),
    confirm: () => b.rpc(user, 'confirm_pairing', {}),
    async send(key, event, id = randomUUID()) {
      await b.rpc(user, 'send_event', { id, body: await Bridge.seal(key, offered.pair_id, id, typeof event === 'string' ? event : JSON.stringify(event)) });
      return id;
    },
  };
}

/** Two that are paired. The Android's key is made here: what it would come to is the fixture's business. */
async function pairUp(b) {
  const home = await android(b);
  const mine = phone(b);
  assert.deepEqual(await mine.bridge.enter(home.code), { state: 'connecting' });
  await home.reveal();
  const comparing = await mine.bridge.state();
  assert.equal(comparing.state, 'comparing');
  assert.match(comparing.number, /^\d{6}$/);
  assert.equal((await mine.bridge.confirm()).state, 'confirmed');
  await home.confirm();
  assert.equal((await mine.bridge.state()).state, 'paired');
  const key = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  await mine.store.set('receiveKey', key);
  return { home, mine, key };
}

test('it comes to the same number and keys as the Android app', async () => {
  const bytes = (name) => Bridge.decode(fixture[name]);
  const privateKey = await crypto.subtle.importKey('pkcs8', bytes('joinPrivate'), P256, false, ['deriveBits']);
  const mine = { privateKey, share: { publicKey: bytes('joinKey'), nonce: bytes('joinNonce') } };
  const theirs = { publicKey: bytes('offerKey'), nonce: bytes('offerNonce') };
  assert.equal(Bridge.encode(await Bridge.commitment(theirs)), fixture.commitment);
  const agreed = await Bridge.agree(mine, theirs, bytes('commitment'), fixture.pairId);
  assert.equal(agreed.number, fixture.number);
  assert.equal(await Bridge.open(agreed.receiveKey, fixture.pairId, fixture.eventId, fixture.fromAndroid), fixture.text);
  // The other way round, with the key the Android app has to open it with.
  const theirReceive = await crypto.subtle.importKey('raw', bytes('joinToOffer'), 'AES-GCM', false, ['decrypt']);
  assert.equal(await Bridge.open(theirReceive, fixture.pairId, 'status', await Bridge.seal(agreed.sendKey, fixture.pairId, 'status', 'ğ')), 'ğ');
  // Not for another event, another pair, or in the other direction.
  assert.equal(await Bridge.open(agreed.receiveKey, fixture.pairId, 'other', fixture.fromAndroid), null);
  assert.equal(await Bridge.open(agreed.receiveKey, 'other', fixture.eventId, fixture.fromAndroid), null);
  assert.equal(await Bridge.open(theirReceive, fixture.pairId, fixture.eventId, fixture.fromAndroid), null);
  await assert.rejects(crypto.subtle.exportKey('raw', agreed.sendKey), 'a key cannot be taken out of the browser');
  const flipped = bytes('offerKey');
  flipped[flipped.length - 1] ^= 1;
  await assert.rejects(Bridge.agree(mine, { ...theirs, publicKey: flipped }, bytes('commitment'), fixture.pairId));
});

test('it pairs, takes what was sent, and says how it is', async () => {
  const b = await database();
  const { home, mine, key } = await pairUp(b);
  await home.send(key, { kind: 'sms', app: 'sms', from: 'Bank', text: 'Your code: 482913', code: '482913', at: 1000 });
  assert.equal(await mine.bridge.receive(), 1);
  assert.equal(await mine.bridge.receive(), 0);
  const [row] = await mine.store.events();
  assert.deepEqual([row.title, row.code, row.at], ['Bank', '482913', 1000]);
  assert.equal((await b.rpc(mine.user, 'waiting_events', {})).events.length, 0, 'gone from the server');

  await mine.store.set('name', 'Pocket');
  // The real one can only seal; a test has to look inside.
  await mine.store.set('sendKey', key);
  await mine.bridge.checkIn('web:https://web.push.apple.com/x');
  const seen = await b.rpc(home.user, 'pairing_state', {});
  const status = JSON.parse(await Bridge.open(key, home.pairId, 'status', seen.peer_status));
  assert.deepEqual([status.name, status.sends, status.receives, 'battery' in status], ['Pocket', false, true, false]);
  assert.equal((await b.asServer('peer_push_token', { phone: home.user })).token, 'web:https://web.push.apple.com/x');
});

test('what is not from the other phone, or not known, is not shown and does not block the rest', async () => {
  const b = await database();
  const { home, mine, key } = await pairUp(b);
  const wrong = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt']);
  await home.send(wrong, { kind: 'sms', from: 'x', text: 'forged', at: 1 });
  await home.send(key, 'no JSON');
  await home.send(key, { kind: 'from the future', at: 1 });
  await home.send(key, { kind: 'note', app: 'a', title: { toString: 'no text' }, text: 'fine', at: Date.now() + 1e9 });
  assert.equal(await mine.bridge.receive(), 1);
  const [row] = await mine.store.events();
  assert.deepEqual([row.text, row.title], ['fine', null]);
  assert.ok(row.at <= Date.now(), 'nothing is from tomorrow');
});

test('a key that is not the one committed to ends the pairing, on the server too', async () => {
  const b = await database();
  const home = await android(b);
  const mine = phone(b);
  await mine.bridge.enter(home.code);
  const other = await crypto.subtle.generateKey(P256, false, ['deriveBits']);
  await home.reveal({ publicKey: new Uint8Array(await crypto.subtle.exportKey('spki', other.publicKey)), nonce: new Uint8Array(32) });
  assert.deepEqual(await mine.bridge.state(), { state: 'failed', why: 'TAMPERED' });
  assert.equal((await b.rpc(home.user, 'pairing_state', {})).status, 'none');
});

test('the server cannot pair it without its owner', async () => {
  const b = await database();
  const home = await android(b);
  const mine = phone(b);
  await mine.bridge.enter(home.code);
  await home.reveal();
  mine.net.alter = (name, answer) => (name === 'pairing_state' ? { ...answer, status: 'active' } : answer);
  assert.deepEqual(await mine.bridge.state(), { state: 'failed', why: 'TAMPERED' });
  assert.equal(await mine.store.get('receiveKey'), undefined);
});

test('wrong codes, a pairing that is over, and one that was given up', async () => {
  const b = await database();
  const mine = phone(b);
  assert.deepEqual(await mine.bridge.enter('12 34'), { state: 'failed', why: 'WRONG_CODE' });
  const home = await android(b);
  assert.deepEqual(await mine.bridge.enter(home.code === '000000' ? '111111' : '000000'), { state: 'failed', why: 'WRONG_CODE' });
  assert.deepEqual(await mine.bridge.enter(` ${home.code.slice(0, 3)} ${home.code.slice(3)}`), { state: 'connecting' });
  await b.rpc(home.user, 'leave_pair', {});
  assert.deepEqual(await mine.bridge.state(), { state: 'failed', why: 'ENDED' });
  assert.deepEqual(await mine.bridge.state(), { state: 'unpaired' });
});

test('a yes that did not get through is said again, also by a page that was opened anew', async () => {
  const b = await database();
  const home = await android(b);
  const mine = phone(b);
  await mine.bridge.enter(home.code);
  await home.reveal();
  await home.confirm();
  await mine.bridge.state();
  mine.net.down = true;
  await assert.rejects(mine.bridge.confirm(), Bridge.Unreachable);
  mine.net.down = false;
  assert.equal((await mine.make().state()).state, 'paired');
});

test('unpaired without a connection, the keys are gone at once and the server hears of it later', async () => {
  const b = await database();
  const { home, mine } = await pairUp(b);
  mine.net.down = true;
  assert.deepEqual(await mine.bridge.leave(), { state: 'unpaired' });
  assert.equal(await mine.store.get('receiveKey'), undefined);
  assert.equal((await b.rpc(home.user, 'pairing_state', {})).status, 'active');
  mine.net.down = false;
  await mine.bridge.state();
  assert.equal((await b.rpc(home.user, 'pairing_state', {})).status, 'none');
});

test('two at once renew a session only once', async () => {
  const b = await database();
  const { mine } = await pairUp(b);
  await mine.store.set('session', { ...await mine.store.get('session'), expiresAt: 0 });
  mine.net.log.length = 0;
  await Promise.all([mine.bridge.state(), mine.bridge.receive()]);
  assert.equal(mine.net.log.filter((path) => path === '/auth/v1/token').length, 1);
});

// --- The service worker ---

/** sw.js with a phone's store in place of the browser's. */
async function worker(mine) {
  const listeners = {};
  const shown = [];
  const self = {
    addEventListener: (name, listener) => { listeners[name] = listener; },
    registration: { showNotification: async (title, options) => { shown.push({ title, ...options }); } },
    clients: { matchAll: async () => [] },
    navigator: { language: 'tr-TR' }, console: { error() {} },
    BRIDGE_CONFIG: {}, Bridge: { ...Bridge, indexedDb: () => mine.store, create: () => mine.bridge }, URL, Date,
  };
  self.self = self;
  const context = vm.createContext(self);
  self.importScripts = (...files) => { for (const file of files) if (file === 'words.js') vm.runInContext(words, context); };
  const words = await readFile(page('words.js'), 'utf8');
  vm.runInContext(await readFile(page('sw.js'), 'utf8'), context);
  return {
    shown,
    async push() {
      let work;
      listeners.push({ waitUntil: (promise) => { work = promise; } });
      await work;
      return shown.splice(0);
    },
  };
}

test('a push shows the code, and never nothing', async () => {
  const b = await database();
  const { home, mine, key } = await pairUp(b);
  const { push } = await worker(mine);
  await home.send(key, { kind: 'sms', app: 'sms', from: 'Bank', text: 'Your code: 482913', code: '482913', at: Date.now() });
  const [code, ...rest] = await push();
  assert.equal(rest.length, 0);
  assert.deepEqual([code.title, code.body], ['Kod: 482913', 'SMS: Bank\nYour code: 482913']);

  // Already told: still something, or iOS takes the permission away.
  assert.deepEqual((await push()).map((n) => n.title), ['Yeni bir şey geldi']);
  mine.net.down = true;
  assert.equal((await push()).length, 1);
  mine.net.down = false;

  // The open page fetched it a moment before the push came.
  await home.send(key, { kind: 'note', app: 'chat', label: 'Chat', title: 'Ada', text: 'hi', at: Date.now() });
  await mine.bridge.receive();
  assert.deepEqual((await push()).map((n) => n.title), ['Chat: Ada']);
});

test('what became of a call takes the place of its ringing', async () => {
  const b = await database();
  const { home, mine, key } = await pairUp(b);
  const { push } = await worker(mine);
  const at = Date.now() - 5000;
  await home.send(key, { kind: 'call', app: 'phone', who: null, state: 'RINGING', at });
  const [ringing] = await push();
  assert.deepEqual([ringing.title, ringing.body], ['Gelen arama', 'Bilinmeyen numara']);
  await home.send(key, { kind: 'call', app: 'phone', who: 'Ada', state: 'MISSED', at });
  const [missed] = await push();
  assert.deepEqual([missed.title, missed.body, missed.tag], ['Cevapsız arama', 'Ada', ringing.tag]);
  assert.deepEqual((await mine.store.events()).map((row) => row.state), ['MISSED']);
  await home.send(key, { kind: 'battery', percent: 14, at: Date.now() });
  assert.equal((await push())[0].title, 'Diğer telefon: Pil %14');
});

test('a test says that it is one', async () => {
  const b = await database();
  const { home, mine, key } = await pairUp(b);
  const { push } = await worker(mine);
  await home.send(key, { kind: 'test', at: Date.now() });
  const [shown] = await push();
  assert.deepEqual([shown.title, shown.body], ['Köprü çalışıyor', 'Diğer telefon bir deneme gönderdi. Bir kod da böyle gelir.']);
});

test('both languages say the same things', async () => {
  const self = { navigator: { language: 'en' } };
  vm.runInNewContext(await readFile(page('words.js'), 'utf8'), { self, navigator: self.navigator });
  assert.deepEqual(Object.keys(self.WORDS.tr), Object.keys(self.WORDS.en));
});
