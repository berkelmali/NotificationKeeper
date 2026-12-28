import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { open, paired, refused, shaken } from './database.mjs';

test('nothing passes before both have confirmed', async () => {
  const b = await open();
  const { home, away, pair } = await shaken(b);
  await b.rpc(home, 'confirm_pairing');
  assert.equal((await b.rpc(home, 'send_event', { id: randomUUID(), body: 'x' })).status, 'none');
  await refused(b.as(home, (tx) => tx.query('insert into events (id, pair_id, body) values ($1, $2, $3)', [randomUUID(), pair, 'x'])));
  assert.deepEqual((await b.rpc(away, 'waiting_events')).events, []);
});

test('another pair can neither read, write nor delete', async () => {
  const b = await open();
  const mine = await paired(b);
  const other = await paired(b);
  const id = randomUUID();
  await b.rpc(mine.home, 'send_event', { id, body: 'sealed' });
  const query = (who, sql, args = []) => b.as(who, (tx) => tx.query(sql, args));

  assert.equal((await query(mine.away, 'select id, body from events')).rows.length, 1);
  assert.equal((await query(other.home, 'select id, body from events')).rows.length, 0);
  assert.equal((await query(other.home, 'delete from events')).affectedRows, 0);
  assert.equal((await query(other.home, 'select user_id from pair_members')).rows.length, 2, 'only its own two');
  await refused(query(other.home, 'insert into events (id, pair_id, body) values ($1, $2, $3)', [randomUUID(), mine.pair, 'x']));
  // An id somebody else used says nothing about their event, and changes nothing in it.
  await b.rpc(other.home, 'send_event', { id, body: 'mine now' });
  assert.deepEqual((await b.rpc(mine.away, 'waiting_events')).events, [{ id, body: 'sealed' }]);
});

test('a phone cannot say who it is, how long something stays, or see push tokens', async () => {
  const b = await open();
  const { home, away, pair } = await paired(b);
  const query = (who, sql, args = []) => b.as(who, (tx) => tx.query(sql, args));
  await refused(query(home, 'insert into events (id, pair_id, body, sender) values ($1, $2, $3, $4)', [randomUUID(), pair, 'x', away]));
  await refused(query(home, "insert into events (id, pair_id, body, expires_at) values ($1, $2, $3, now() + interval '1 year')", [randomUUID(), pair, 'x']));
  await refused(query(home, "update events set body = 'x'"));
  await refused(query(home, 'select push_token from pair_members'));
  await refused(query(home, 'select * from pairs'));
  await refused(query(home, "update pair_members set status = 'x'"));
  await refused(query(home, 'select * from private.attempts'));
  await refused(query(home, 'select private.purge()'));
});

test('nobody gets in without signing in', async () => {
  const b = await open();
  for (const name of ['pairing_state', 'leave_pair', 'confirm_pairing', 'waiting_events', 'check_in']) await refused(b.rpc(null, name));
  await refused(b.rpc(null, 'start_pairing', { commitment: 'c' }));
  await refused(b.rpc(null, 'send_event', { id: randomUUID(), body: 'x' }));
  await refused(b.as(null, (tx) => tx.query('select * from events')));
});

test('every table is behind row level security', async () => {
  const b = await open();
  const { rows } = await b.db.query(
    "select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace where relkind = 'r' and nspname in ('public', 'private') and not relrowsecurity");
  assert.deepEqual(rows, []);
});
