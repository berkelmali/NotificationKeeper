// The bridge's schema in a real Postgres (PGlite runs in this process), with the
// few things Supabase brings along: its roles and auth.uid().
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PGlite } from '@electric-sql/pglite';

const SUPABASE = `
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;
  create schema auth;
  grant usage on schema auth, public to anon, authenticated, service_role;
  create table auth.users (id uuid primary key default gen_random_uuid());
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  -- What a Supabase project hands out on its own: the migration must take it back.
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
`;

async function create() {
  const db = new PGlite();
  await db.exec(SUPABASE);
  // The clean-up's schedule is left out: there is no pg_cron in here.
  for (const name of ['20261225000001_device_bridge', '20261225000003_device_bridge_wake']) {
    await db.exec(await readFile(new URL(`../migrations/${name}.sql`, import.meta.url), 'utf8'));
  }
  return db;
}

let created;

/** An empty bridge. Starting Postgres takes seconds, emptying it does not: a file's tests share one. */
export async function open() {
  const db = await (created ??= create());
  await db.exec('truncate auth.users, public.pairs, private.attempts cascade');

  const within = (role, user, work) => db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? '']);
    await tx.exec(`set local role ${role}`);
    return work(tx);
  });

  /** Runs [work] with the rights of [user]; null is somebody who is not signed in. */
  const as = (user, work) => within(user ? 'authenticated' : 'anon', user, work);

  /** Calls a function the way the REST API does: by name, with named arguments. */
  const call = (name, args) => {
    if (!/^[a-z_]+$/.test(name)) throw new Error(`no function ${name}`);
    const names = Object.keys(args);
    if (!names.every((n) => /^[a-z_]+$/.test(n))) throw new Error('no such argument');
    const list = names.map((n, i) => `"${n}" => $${i + 1}`).join(', ');
    return async (tx) => (await tx.query(`select public.${name}(${list}) as answer`, Object.values(args))).rows[0].answer;
  };

  return {
    db,
    as,
    async signUp() {
      return (await db.query('insert into auth.users default values returning id')).rows[0].id;
    },
    rpc: async (user, name, args = {}) => as(user, call(name, args)),
    /** The same with the project's secret key, as the Edge Function does. */
    asServer: async (name, args = {}) => within('service_role', null, call(name, args)),
  };
}

/** For what must fail for want of a right, not for another reason. */
export const refused = (promise) => assert.rejects(promise, /permission denied|row-level security/);

/** Two phones up to the point where both show the number to compare. */
export async function shaken(b) {
  const home = await b.signUp();
  const away = await b.signUp();
  const offer = await b.rpc(home, 'start_pairing', { commitment: 'c' });
  const joined = await b.rpc(away, 'join_pairing', { code: offer.code, public_key: 'kb', nonce: 'nb' });
  await b.rpc(home, 'reveal_pairing', { public_key: 'ka', nonce: 'na' });
  return { home, away, offer, joined, pair: offer.pair_id };
}

export async function paired(b) {
  const s = await shaken(b);
  await b.rpc(s.home, 'confirm_pairing');
  await b.rpc(s.away, 'confirm_pairing');
  return s;
}
