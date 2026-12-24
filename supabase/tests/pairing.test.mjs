import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { open, paired } from './database.mjs';

test('two phones pair with a six digit code', async () => {
  const b = await open();
  const home = await b.signUp();
  const away = await b.signUp();
  const offer = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  assert.match(offer.code, /^\d{6}$/);
  const left = offer.expires_at - Date.now();
  assert.ok(left > 4.9 * 60_000 && left < 5.1 * 60_000, `${left} ms`);
  assert.equal((await b.rpc(home, 'pairing_state')).status, 'waiting');

  const joined = await b.rpc(away, 'join_pairing', { code: offer.code, public_key: 'kb', nonce: 'nb' });
  assert.deepEqual(joined, { status: 'joined', pair_id: offer.pair_id, commitment: 'c' });
  const seen = await b.rpc(home, 'pairing_state');
  assert.deepEqual([seen.status, seen.side, seen.join_key, seen.join_nonce], ['joined', 'offer', 'kb', 'nb']);

  await b.rpc(home, 'reveal_pairing', { public_key: 'ka', nonce: 'na' });
  const opened = await b.rpc(away, 'pairing_state');
  assert.deepEqual([opened.status, opened.side, opened.offer_key, opened.offer_nonce], ['revealed', 'join', 'ka', 'na']);

  assert.equal((await b.rpc(home, 'confirm_pairing')).status, 'revealed');
  assert.equal((await b.rpc(home, 'confirm_pairing')).status, 'revealed', 'one phone cannot say yes for both');
  assert.equal((await b.rpc(away, 'confirm_pairing')).status, 'active');
});

test('a code works once, for five minutes, and not on the phone that shows it', async () => {
  const b = await open();
  const [home, away, third] = [await b.signUp(), await b.signUp(), await b.signUp()];
  const enter = (who, code) => b.rpc(who, 'join_pairing', { code, public_key: 'k', nonce: 'n' });

  const first = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  assert.equal((await enter(home, first.code)).status, 'wrong_code');
  assert.equal((await enter(away, first.code)).status, 'joined');
  assert.equal((await enter(third, first.code)).status, 'wrong_code');

  const second = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  assert.equal((await b.rpc(away, 'pairing_state')).status, 'none', 'starting over ends the old attempt');
  await b.db.query("update pairs set code_expires_at = now() - interval '1 second'");
  assert.equal((await b.rpc(home, 'pairing_state')).status, 'expired');
  assert.equal((await enter(third, second.code)).status, 'wrong_code');
});

test('codes cannot be tried out', async () => {
  const b = await open();
  const [home, thief] = [await b.signUp(), await b.signUp()];
  const { code } = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  const enter = (who, digits) => b.rpc(who, 'join_pairing', { code: digits, public_key: 'k', nonce: 'n' });
  const wrong = code === '000000' ? '000001' : '000000';
  for (let i = 0; i < 5; i++) assert.equal((await enter(thief, wrong)).status, 'wrong_code');
  assert.equal((await enter(thief, code)).status, 'too_many', 'not even the right one after five');

  // Nor with a new user for every five.
  await b.db.query("insert into private.attempts (user_id, kind, failed) select gen_random_uuid(), 'join', true from generate_series(1, 200)");
  assert.equal((await enter(await b.signUp(), code)).status, 'too_many');
});

test('the first phone shows its key only after the other one is bound to its own', async () => {
  const b = await open();
  const [home, away] = [await b.signUp(), await b.signUp()];
  const { code } = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  assert.equal((await b.rpc(home, 'reveal_pairing', { public_key: 'ka', nonce: 'na' })).offer_key, null);
  await b.rpc(away, 'join_pairing', { code, public_key: 'kb', nonce: 'nb' });
  assert.equal((await b.rpc(away, 'reveal_pairing', { public_key: 'x', nonce: 'x' })).offer_key, null, 'not for the other side');
  await b.rpc(home, 'reveal_pairing', { public_key: 'ka', nonce: 'na' });
  assert.equal((await b.rpc(home, 'reveal_pairing', { public_key: 'x', nonce: 'x' })).offer_key, 'ka', 'only once');
  assert.equal((await b.rpc(away, 'confirm_pairing')).confirmed, true);
});

test('unpairing takes everything with it, on both phones', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.rpc(home, 'send_event', { id: randomUUID(), body: 'x' });
  await b.rpc(away, 'leave_pair');
  assert.equal((await b.rpc(home, 'pairing_state')).status, 'none');
  assert.equal((await b.rpc(home, 'send_event', { id: randomUUID(), body: 'x' })).status, 'none');
  for (const table of ['pairs', 'pair_members', 'events']) {
    assert.deepEqual((await b.db.query(`select * from ${table}`)).rows, [], table);
  }
});

test('checking in tells the other phone how this one is', async () => {
  const b = await open();
  const { home, away } = await paired(b);
  await b.db.query("update pair_members set last_seen = now() - interval '1 hour'");
  await b.rpc(home, 'check_in', { status: 'sealed', push_token: 'token' });
  await b.rpc(home, 'check_in');
  const seen = await b.rpc(away, 'pairing_state');
  assert.equal(seen.peer_status, 'sealed');
  assert.ok(seen.now - seen.peer_seen < 5000);
  assert.ok(!JSON.stringify(seen).includes('token'));
  assert.equal((await b.rpc(home, 'pairing_state')).now - (await b.rpc(home, 'pairing_state')).peer_seen > 3_500_000, true);
});
