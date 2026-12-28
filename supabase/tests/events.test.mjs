import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { open, paired } from './database.mjs';

test('an event reaches the other phone, once, and never the one that sent it', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  const id = randomUUID();
  await b.rpc(home, 'send_event', { id, body: 'sealed' });
  await b.rpc(home, 'send_event', { id, body: 'sealed' });
  assert.deepEqual((await b.rpc(away, 'waiting_events')).events, [{ id, body: 'sealed' }]);
  assert.deepEqual((await b.rpc(home, 'waiting_events')).events, []);
  assert.equal((await b.rpc(home, 'received_events', { ids: [id] })).removed, 0);
  assert.equal((await b.rpc(away, 'received_events', { ids: [id] })).removed, 1);
  assert.deepEqual((await b.rpc(away, 'waiting_events')).events, []);
});

test('the phone that sent an event sees when it was taken, and nobody else does', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  const id = '00000000-0000-4000-8000-00000000000a';
  const waits = async (user) => (await b.as(user, (tx) => tx.query('select id from public.events where id = $1', [id]))).rows.length;
  await b.rpc(home, 'send_event', { id, body: 'x' });
  assert.equal(await waits(home), 1);
  assert.equal(await waits(await b.signUp()), 0);
  await b.rpc(away, 'received_events', { ids: [id] });
  assert.equal(await waits(home), 0);
});

test('an event cannot be read after 24 hours, and is deleted by the clean-up', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(home, 'send_event', { id: randomUUID(), body: 'old' });
  const { rows: [{ hours }] } = await b.db.query('select extract(epoch from expires_at - created_at) / 3600 as hours from events');
  assert.equal(Number(hours), 24);
  await b.db.query("update events set expires_at = now() - interval '1 second'");
  assert.deepEqual((await b.rpc(away, 'waiting_events')).events, []);
  const keep = randomUUID();
  await b.rpc(home, 'send_event', { id: keep, body: 'new' });
  await b.db.query('select private.purge()');
  assert.deepEqual((await b.db.query('select id from events')).rows, [{ id: keep }]);
});

test('the clean-up ends abandoned pairings and leaves living pairs alone', async () => {
  const b = await open();
  const { pair, home } = await paired(b);
  const waiting = await b.signUp();
  await b.rpc(waiting, 'start_pairing', { commitment: 'c' });
  await b.db.query("update pairs set created_at = now() - interval '1 day'");
  await b.db.query('select private.purge()');
  assert.deepEqual((await b.db.query('select id from pairs')).rows, [{ id: pair }]);
  assert.equal((await b.rpc(home, 'pairing_state')).status, 'active');
  await b.db.query("update pair_members set last_seen = now() - interval '91 days'");
  await b.db.query('select private.purge()');
  assert.deepEqual((await b.db.query('select id from pairs')).rows, []);
});

test('a phone gone wild is stopped, and a paired one does not pair again by accident', async () => {
  const b = await open();
  const { home, pair } = await paired(b);
  await b.db.query(
    "insert into events (id, pair_id, sender, body) select gen_random_uuid(), $1, $2, 'x' from generate_series(1, 2000)", [pair, home]);
  await assert.rejects(b.rpc(home, 'send_event', { id: randomUUID(), body: 'x' }), /too many events/);
  await assert.rejects(b.rpc(home, 'send_event', { id: randomUUID(), body: 'x'.repeat(16385) }), /violates check|too many/);
  assert.equal((await b.rpc(home, 'start_pairing', { commitment: 'c' })).status, 'already_paired');
  assert.equal((await b.rpc(home, 'join_pairing', { code: '123456', public_key: 'k', nonce: 'n' })).status, 'already_paired');
});
