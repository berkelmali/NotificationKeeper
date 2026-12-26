// The Device Bridge for a phone that only receives, which is all an iPhone can do:
// no app there may read SMS, calls or what other apps notify of.
//
// It speaks the same protocol as the Android app. Handshake.kt says why it goes the
// way it does, Pairing.kt what the steps are, Envelope.kt how things are sealed. This
// file is the second half of each and changes together with them; the fixture in
// supabase/tests/fixtures keeps the two in step.
//
// The page and its service worker both load it. They share what is stored, so what
// must not be done twice at a time is done under a lock.
'use strict';
(() => {
  const VERSION = 'nk-bridge-1';
  const BLOCK = 256;
  const IV_BYTES = 12;
  const STATUS_ID = 'status';
  const NAME_LENGTH = 40;
  const EVENTS_KEPT = 500;
  const EARLY_MS = 60_000;
  const GONE = [400, 401, 403, 404];
  const utf8 = new TextEncoder();

  const encode = (bytes) => btoa(String.fromCharCode(...new Uint8Array(bytes)));
  const decode = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));

  function join(...parts) {
    const all = new Uint8Array(parts.reduce((length, part) => length + part.length, 0));
    let at = 0;
    for (const part of parts) {
      all.set(part, at);
      at += part.length;
    }
    return all;
  }

  // --- The handshake (Handshake.kt) ---

  /** Every part goes in with its length, so none can pass for a piece of the next. */
  async function hash(purpose, ...parts) {
    const all = [utf8.encode(`${VERSION} ${purpose}`), ...parts].flatMap((part) => {
      const length = new Uint8Array(4);
      new DataView(length.buffer).setUint32(0, part.length);
      return [length, part];
    });
    return new Uint8Array(await crypto.subtle.digest('SHA-256', join(...all)));
  }

  const commitment = (share) => hash('commitment', share.publicKey, share.nonce);
  const same = (a, b) => a.length === b.length && a.every((byte, i) => byte === b[i]);

  /** One phone's half of one pairing. The private key cannot be read, not even by this page. */
  async function start() {
    const pair = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, false, ['deriveBits']);
    return {
      privateKey: pair.privateKey,
      share: {
        publicKey: new Uint8Array(await crypto.subtle.exportKey('spki', pair.publicKey)),
        nonce: crypto.getRandomValues(new Uint8Array(32)),
      },
    };
  }

  /**
   * The number to compare and a key for each direction, on the phone the code is
   * entered on. Throws when the other one does not show what it committed to, or
   * no point on the curve.
   */
  async function agree(mine, theirs, committed, pairId) {
    if (!same(await commitment(theirs), committed)) throw new Error('Not the key it committed to');
    const key = await crypto.subtle.importKey('spki', theirs.publicKey, { name: 'ECDH', namedCurve: 'P-256' }, false, []);
    const shared = await crypto.subtle.deriveBits({ name: 'ECDH', public: key }, mine.privateKey, 256);
    const transcript = await hash(
      'transcript', utf8.encode(pairId), committed,
      theirs.publicKey, theirs.nonce, mine.share.publicKey, mine.share.nonce,
    );
    const secret = await crypto.subtle.importKey('raw', shared, 'HKDF', false, ['deriveKey']);
    const derive = (direction, use) => crypto.subtle.deriveKey(
      { name: 'HKDF', hash: 'SHA-256', salt: transcript, info: utf8.encode(`${VERSION} ${direction}`) },
      secret, { name: 'AES-GCM', length: 256 }, false, [use],
    );
    const first = new DataView((await hash('number', transcript)).buffer).getBigUint64(0);
    return {
      number: String(first % 1_000_000n).padStart(6, '0'),
      sendKey: await derive('join to offer', 'encrypt'),
      receiveKey: await derive('offer to join', 'decrypt'),
    };
  }

  // --- What is sent (Envelope.kt) ---

  const binding = (pairId, id) => utf8.encode(`${VERSION}|${pairId}|${id}`);

  async function seal(key, pairId, id, text) {
    const plain = utf8.encode(text);
    const filled = new Uint8Array((Math.floor(plain.length / BLOCK) + 1) * BLOCK);
    filled.set(plain);
    filled[plain.length] = 0x80;
    const iv = crypto.getRandomValues(new Uint8Array(IV_BYTES));
    const sealed = await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: binding(pairId, id) }, key, filled);
    return `1.${encode(join(iv, new Uint8Array(sealed)))}`;
  }

  /** The text, or null for anything that is not from the other phone, for this id, unchanged. */
  async function open(key, pairId, id, envelope) {
    if (typeof envelope !== 'string' || !envelope.startsWith('1.')) return null;
    try {
      const bytes = decode(envelope.slice(2));
      const filled = new Uint8Array(await crypto.subtle.decrypt(
        { name: 'AES-GCM', iv: bytes.slice(0, IV_BYTES), additionalData: binding(pairId, id) }, key, bytes.slice(IV_BYTES)));
      const end = filled.findLastIndex((byte) => byte !== 0);
      return filled[end] === 0x80 ? new TextDecoder().decode(filled.slice(0, end)) : null;
    } catch {
      return null;
    }
  }

  // --- What arrives (RemoteEvent.kt) ---

  const text = (value) => (typeof value === 'string' ? value : null);

  /** Null for what this version does not know: the other phone may have a newer one. */
  function event(sealedText) {
    try {
      const json = JSON.parse(sealedText);
      if (!Number.isFinite(json.at)) return null;
      const common = { kind: json.kind, at: json.at, app: text(json.app) };
      switch (json.kind) {
        case 'note': return { ...common, label: text(json.label), title: text(json.title), text: text(json.text), code: text(json.code) };
        case 'sms': return { ...common, title: text(json.from), text: text(json.text), code: text(json.code) };
        case 'call': return ['RINGING', 'MISSED', 'ANSWERED'].includes(json.state) ? { ...common, title: text(json.who), state: json.state } : null;
        case 'battery': return Number.isFinite(json.percent) ? { ...common, percent: json.percent } : null;
        case 'test': return common;
        default: return null;
      }
    } catch {
      return null;
    }
  }

  // --- What is kept on this phone ---

  /** Both the page and the service worker reach it. The keys in it can be used and not read. */
  const indexedDb = () => {
    const run = (table, mode, work) => new Promise((done, failed) => {
      const opening = indexedDB.open('bridge', 1);
      opening.onupgradeneeded = () => {
        opening.result.createObjectStore('values');
        opening.result.createObjectStore('events', { keyPath: 'id' });
      };
      opening.onerror = () => failed(opening.error);
      opening.onsuccess = () => {
        const db = opening.result;
        const transaction = db.transaction(table, mode);
        const request = work(transaction.objectStore(table));
        const end = (then, value) => { db.close(); then(value); };
        transaction.oncomplete = () => end(done, request?.result);
        transaction.onabort = () => end(failed, transaction.error);
      };
    });
    return {
      get: (name) => run('values', 'readonly', (t) => t.get(name)),
      set: (name, value) => run('values', 'readwrite', (t) => (value == null ? t.delete(name) : t.put(value, name))),
      events: () => run('events', 'readonly', (t) => t.getAll()),
      putEvent: (row) => run('events', 'readwrite', (t) => t.put(row)),
      removeEvents: (ids) => run('events', 'readwrite', (t) => { for (const id of ids) t.delete(id); }),
    };
  };

  /** Worth trying again later. */
  class Unreachable extends Error {}

  function create(config, { store, fetch = (...a) => globalThis.fetch(...a), now = Date.now, lock } = {}) {
    lock ??= (name, work) => navigator.locks.request(`bridge ${name}`, work);

    // --- The server (SupabaseServer.kt) ---

    async function post(path, body, token) {
      let answer;
      try {
        answer = await fetch(config.url.replace(/\/+$/, '') + path, {
          method: 'POST',
          headers: { 'content-type': 'application/json', apikey: config.key, ...(token && { authorization: `Bearer ${token}` }) },
          body: JSON.stringify(body),
          // The session goes to this server and to no other it may point to.
          redirect: 'error',
          signal: AbortSignal.timeout(15_000),
        });
      } catch (error) {
        throw new Unreachable(error.message);
      }
      if (answer.status === 429 || answer.status >= 500) throw new Unreachable(`The server says ${answer.status}`);
      return answer;
    }

    async function body(answer) {
      if (!answer.ok) throw new Error(`The server says ${answer.status}`);
      try {
        return await answer.json();
      } catch {
        // The sign-in page of a public Wi-Fi, as a rule.
        throw new Unreachable('Not an answer from the bridge');
      }
    }

    async function keep(answer) {
      const { access_token: access, refresh_token: refresh, expires_in: seconds } = await body(answer);
      if (!access || !refresh) throw new Unreachable('Not an answer to signing in');
      await store.set('session', { access, refresh, expiresAt: now() + seconds * 1000 });
      return access;
    }

    // One at a time: a session can be renewed only once.
    const token = (refused) => lock('session', async () => {
      const session = await store.get('session');
      if (session) {
        if (session.access !== refused && now() < session.expiresAt - EARLY_MS) return session.access;
        const answer = await post('/auth/v1/token?grant_type=refresh_token', { refresh_token: session.refresh });
        // Only a clear no ends a session, and with it the pair.
        if (!GONE.includes(answer.status)) return keep(answer);
        await store.set('session', null);
      }
      return keep(await post('/auth/v1/signup', { data: {} }));
    });

    async function call(name, args = {}) {
      const path = `/rest/v1/rpc/${name}`;
      const access = await token();
      const answer = await post(path, args, access);
      return body(answer.status === 401 ? await post(path, args, await token(access)) : answer);
    }

    // --- Pairing (Pairing.kt). This phone is always the one the code is entered on. ---

    /** Only in memory: closing the page ends it. */
    let attempt = null;

    async function end() {
      attempt = null;
      for (const name of ['pair', 'peer', 'sendKey', 'receiveKey']) await store.set(name, null);
    }

    async function finishLeaving() {
      if (!await store.get('leaving')) return;
      await call('leave_pair');
      await store.set('leaving', null);
    }

    /** This phone forgets the keys at once; the server is told as soon as there is a connection. */
    async function leaving() {
      await end();
      await store.set('leaving', true);
      try {
        await finishLeaving();
      } catch (error) {
        if (!(error instanceof Unreachable)) throw error;
      }
    }

    async function broken(why) {
      await leaving();
      return { state: 'failed', why };
    }

    async function follow(answer, again = false) {
      const pair = await store.get('pair');
      if (answer.status === 'none' || answer.pair_id !== (attempt ?? pair)?.id) {
        await end();
        return { state: 'failed', why: 'ENDED' };
      }
      if (answer.status === 'expired') {
        await end();
        return { state: 'failed', why: 'EXPIRED' };
      }
      if (answer.status === 'active') {
        // Not without this phone's own yes: the server cannot say it for the owner.
        if (!pair) return broken('TAMPERED');
        attempt = null;
        return paired(pair, answer);
      }
      if (pair) {
        // The yes did not get through the last time.
        if (!answer.confirmed && !again) return follow(await call('confirm_pairing'), true);
        return { state: 'confirmed', number: attempt?.agreed?.number };
      }
      if (!attempt.agreed) {
        if (!answer.offer_key || !answer.offer_nonce) return { state: 'connecting' };
        try {
          const theirs = { publicKey: decode(answer.offer_key), nonce: decode(answer.offer_nonce) };
          // Settled once: a key that changes after ours was shown is not looked at.
          attempt.agreed = await agree(attempt.half, theirs, attempt.committed, attempt.id);
        } catch {
          return broken('TAMPERED');
        }
      }
      return { state: 'comparing', number: attempt.agreed.number };
    }

    async function paired(pair, answer) {
      const key = await store.get('receiveKey');
      if (!key) return broken('ENDED');
      const sealed = answer.peer_status && await open(key, pair.id, STATUS_ID, answer.peer_status);
      const known = await store.get('peer');
      let peer = known;
      if (sealed) {
        const news = JSON.parse(sealed);
        // The server can hold a status back, but not bring an old one again.
        if (news.at > (known?.at ?? -1)) await store.set('peer', peer = news);
      }
      return { state: 'paired', peer, seen: answer.peer_seen == null ? null : now() - (answer.now - answer.peer_seen) };
    }

    async function refresh() {
      await finishLeaving();
      if (!attempt && !await store.get('pair')) return { state: 'unpaired' };
      return follow(await call('pairing_state'));
    }

    const state = () => lock('pairing', refresh);

    /** Enters the code the other phone shows. */
    const enter = (typed) => lock('pairing', async () => {
      if (await store.get('pair')) return refresh();
      await finishLeaving();
      const code = typed.replace(/\D/g, '');
      if (code.length !== 6) return { state: 'failed', why: 'WRONG_CODE' };
      const half = await start();
      const entered = { code, public_key: encode(half.share.publicKey), nonce: encode(half.share.nonce) };
      let answer = await call('join_pairing', entered);
      if (answer.status === 'already_paired') {
        // The server knows of a pair this phone has no keys for (any more).
        await call('leave_pair');
        answer = await call('join_pairing', entered);
      }
      if (answer.status !== 'joined') return { state: 'failed', why: answer.status === 'wrong_code' ? 'WRONG_CODE' : 'TOO_MANY' };
      attempt = { id: answer.pair_id, committed: decode(answer.commitment), half, agreed: null };
      return { state: 'connecting' };
    });

    /** The owner says the numbers are the same. */
    const confirm = () => lock('pairing', async () => {
      if (!attempt?.agreed) return refresh();
      // Kept first: should the page be closed now, it is still paired later.
      await store.set('sendKey', attempt.agreed.sendKey);
      await store.set('receiveKey', attempt.agreed.receiveKey);
      await store.set('pair', { id: attempt.id });
      return follow(await call('confirm_pairing'), true);
    });

    /** Says the numbers differ, gives up a pairing, or unpairs. */
    const leave = () => lock('pairing', async () => {
      if (attempt || await store.get('pair')) await leaving();
      return { state: 'unpaired' };
    });

    /** Tells the other phone that this one is there, and where a push reaches it. */
    const checkIn = (pushToken) => lock('pairing', async () => {
      await finishLeaving();
      const pair = await store.get('pair');
      if (!pair) return { state: 'unpaired' };
      const name = ((await store.get('name')) ?? 'iPhone').slice(0, NAME_LENGTH);
      const status = { name, sends: false, receives: true, charging: false, at: now() };
      return follow(await call('check_in', {
        status: await seal(await store.get('sendKey'), pair.id, STATUS_ID, JSON.stringify(status)),
        ...(pushToken && { push_token: pushToken }),
      }));
    });

    // --- What arrives (Courier.kt) ---

    /** Takes what waits, keeps it, and lets the server delete it. Returns how many were new. */
    const receive = () => lock('fetch', async () => {
      const tried = new Set();
      let count = 0;
      while (true) {
        const pair = await store.get('pair');
        const key = await store.get('receiveKey');
        if (!pair || !key) break;
        const done = [];
        for (const { id, body: envelope } of (await call('waiting_events')).events) {
          if (tried.has(id)) continue;
          tried.add(id);
          const opened = await open(key, pair.id, id, envelope);
          const arrived = opened && event(opened);
          // Not from the other phone, or from a newer version of the app: it goes unseen.
          if (arrived && await add(id, arrived)) count++;
          done.push(id);
        }
        if (!done.length) break;
        await call('received_events', { ids: done });
      }
      return count;
    });

    async function add(id, arrived) {
      const rows = await store.events();
      if (rows.some((row) => row.id === id)) return false;
      // The other phone's clock may be ahead; nothing is from tomorrow.
      await store.putEvent({ id, ...arrived, at: Math.min(arrived.at, now()), call: arrived.kind === 'call' ? arrived.at : null, told: false });
      const old = rows.sort((a, b) => b.at - a.at).slice(EVENTS_KEPT - 1);
      // What became of a call takes the place of its ringing.
      const rang = arrived.kind === 'call' && arrived.state !== 'RINGING' ? rows.filter((row) => row.call === arrived.at && row.state === 'RINGING') : [];
      const gone = [...old, ...rang].map((row) => row.id);
      if (gone.length) await store.removeEvents(gone);
      return true;
    }

    /** What nobody was told of yet, the oldest first. From here on it counts as told. */
    async function untold(since) {
      const rows = (await store.events()).filter((row) => !row.told).sort((a, b) => a.at - b.at);
      for (const row of rows) await store.putEvent({ ...row, told: true });
      return rows.filter((row) => row.at >= since);
    }

    return { state, enter, confirm, leave, checkIn, receive, untold };
  }

  globalThis.Bridge = { create, indexedDb, Unreachable, agree, commitment, seal, open, event, decode, encode, NAME_LENGTH };
})();
