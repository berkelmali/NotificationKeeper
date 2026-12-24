-- Device Bridge: what two paired phones need between them, and nothing else.
--
-- The server never sees what a notification says, which app it is from or how
-- the phones are called: all of that is encrypted on the phone. It knows which
-- two anonymous users belong together, and when something was sent.
--
-- Tables are closed to everybody, and opened one privilege at a time. Pairing
-- goes through functions, because a six digit code needs limits that a row
-- policy cannot count.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- --- Tables ---------------------------------------------------------------

create table public.pairs (
  id              uuid primary key default gen_random_uuid(),
  created_at      timestamptz not null default now(),
  -- Gone as soon as it is used or run out.
  code            text check (code ~ '^[0-9]{6}$'),
  code_expires_at timestamptz,
  -- The handshake (see Handshake.kt): public values only.
  commitment      text not null check (length(commitment) between 1 and 200),
  offer_key       text check (length(offer_key) <= 400),
  offer_nonce     text check (length(offer_nonce) <= 200),
  join_key        text check (length(join_key) <= 400),
  join_nonce      text check (length(join_nonce) <= 200),
  -- When both owners said that the numbers on the two screens are the same.
  active_at       timestamptz
);
create unique index pairs_code on public.pairs (code) where code is not null;

create table public.pair_members (
  -- A phone is in one pair at a time.
  user_id      uuid primary key references auth.users (id) on delete cascade,
  pair_id      uuid not null references public.pairs (id) on delete cascade,
  side         text not null check (side in ('offer', 'join')),
  confirmed_at timestamptz,
  -- Encrypted: name, battery, what it sends.
  status       text check (length(status) <= 4096),
  push_token   text check (length(push_token) <= 4096),
  last_seen    timestamptz not null default now(),
  unique (pair_id, side)
);

create table public.events (
  -- Made on the phone, so that sending again after a lost answer adds nothing.
  id         uuid primary key,
  pair_id    uuid not null references public.pairs (id) on delete cascade,
  sender     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  body       text not null check (length(body) between 1 and 16384),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours'
);
create index events_pair on public.events (pair_id, created_at);
create index events_expiry on public.events (expires_at);

create table private.attempts (
  user_id uuid not null,
  kind    text not null,
  failed  boolean not null default false,
  at      timestamptz not null default now()
);
create index attempts_at on private.attempts (at);

-- --- Who may do what ------------------------------------------------------

create function private.my_pair() returns uuid
language sql stable security definer set search_path = '' as $$
  select pair_id from public.pair_members where user_id = auth.uid()
$$;

create function private.my_active_pair() returns uuid
language sql stable security definer set search_path = '' as $$
  select m.pair_id from public.pair_members m join public.pairs p on p.id = m.pair_id
  where m.user_id = auth.uid() and p.active_at is not null
$$;

alter table public.pairs enable row level security;
alter table public.pair_members enable row level security;
alter table public.events enable row level security;
alter table private.attempts enable row level security;

revoke all on public.pairs, public.pair_members, public.events from public, anon, authenticated;
revoke all on private.attempts from public, anon, authenticated;

-- Not the push token: it is nobody's business but the server's.
grant select (user_id, pair_id, side, status, last_seen) on public.pair_members to authenticated;
grant select, delete on public.events to authenticated;
-- Who sent it, when, and until when it stays is not for the phone to say.
grant insert (id, pair_id, body) on public.events to authenticated;

create policy "a pair sees its own two phones" on public.pair_members
  for select to authenticated using (pair_id = (select private.my_pair()));

create policy "a pair reads its events until they run out" on public.events
  for select to authenticated using (pair_id = (select private.my_active_pair()) and expires_at > now());

create policy "a phone writes to its own pair" on public.events
  for insert to authenticated with check (pair_id = (select private.my_active_pair()) and sender = (select auth.uid()));

create policy "a pair removes its events" on public.events
  for delete to authenticated using (pair_id = (select private.my_active_pair()));

-- One phone gone wild must not use up the free quota.
create function private.limit_events() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.events where pair_id = new.pair_id) >= 2000 then
    raise exception 'too many events are waiting' using errcode = '54000';
  end if;
  return new;
end $$;
create trigger limit_events before insert on public.events
  for each row execute function private.limit_events();

-- --- Pairing --------------------------------------------------------------
-- These answer with a status and do not raise: raising would also undo the
-- count of wrong codes.

create function private.millis(at timestamptz) returns bigint
language sql immutable set search_path = '' as $$
  select (extract(epoch from at) * 1000)::bigint
$$;

create function private.me() returns uuid
language plpgsql stable set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  return auth.uid();
end $$;

/* Shows a code on this phone, for the other one to enter. */
create function public.start_pairing(commitment text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.me();
  pair uuid;
  digits text;
  until timestamptz := now() + interval '5 minutes';
begin
  if private.my_active_pair() is not null then
    return json_build_object('status', 'already_paired');
  end if;
  if (select count(*) from private.attempts a where a.user_id = me and a.kind = 'start' and a.at > now() - interval '1 hour') >= 20 then
    return json_build_object('status', 'too_many');
  end if;
  insert into private.attempts (user_id, kind) values (me, 'start');
  delete from public.pairs p where p.id = private.my_pair();
  update public.pairs p set code = null where p.code_expires_at < now() and p.code is not null;

  for i in 1..20 loop
    -- The first 32 bits of a random UUID are all random.
    digits := lpad(((('x' || left(gen_random_uuid()::text, 8))::bit(32)::bigint) % 1000000)::text, 6, '0');
    begin
      insert into public.pairs (code, code_expires_at, commitment)
        values (digits, until, start_pairing.commitment) returning id into pair;
      exit;
    exception when unique_violation then
      pair := null;
    end;
  end loop;
  if pair is null then
    return json_build_object('status', 'too_many');
  end if;
  insert into public.pair_members (user_id, pair_id, side) values (me, pair, 'offer');
  return json_build_object('status', 'waiting', 'pair_id', pair, 'code', digits, 'expires_at', private.millis(until));
end $$;

/* Enters the code the other phone shows. A code works once. */
create function public.join_pairing(code text, public_key text, nonce text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.me();
  pair public.pairs;
begin
  if private.my_active_pair() is not null then
    return json_build_object('status', 'already_paired');
  end if;
  -- Five wrong ones in ten minutes for a phone, and a ceiling for all of them
  -- together, whoever they say they are.
  if (select count(*) from private.attempts a
        where a.user_id = me and a.kind = 'join' and a.failed and a.at > now() - interval '10 minutes') >= 5
     or (select count(*) from private.attempts a
        where a.kind = 'join' and a.failed and a.at > now() - interval '5 minutes') >= 200 then
    return json_build_object('status', 'too_many');
  end if;

  select * into pair from public.pairs p
    where p.code = join_pairing.code and p.code_expires_at > now() and p.join_key is null
    for update;
  if pair.id is null or pair.id = private.my_pair() then
    insert into private.attempts (user_id, kind, failed) values (me, 'join', true);
    return json_build_object('status', 'wrong_code');
  end if;

  delete from public.pairs p where p.id = private.my_pair();
  update public.pairs p
    set code = null, join_key = join_pairing.public_key, join_nonce = join_pairing.nonce where p.id = pair.id;
  insert into public.pair_members (user_id, pair_id, side) values (me, pair.id, 'join');
  return json_build_object('status', 'joined', 'pair_id', pair.id, 'commitment', pair.commitment);
end $$;

/* The first phone opens its commitment, once the other one can no longer change its key. */
create function public.reveal_pairing(public_key text, nonce text) returns json
language plpgsql security definer set search_path = '' as $$
begin
  update public.pairs p
    set offer_key = reveal_pairing.public_key, offer_nonce = reveal_pairing.nonce
    from public.pair_members m
    where m.user_id = private.me() and m.pair_id = p.id and m.side = 'offer'
      and p.join_key is not null and p.offer_key is null;
  return public.pairing_state();
end $$;

/* Its owner says the numbers match. Events pass once both have. */
create function public.confirm_pairing() returns json
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.me();
  pair uuid;
begin
  -- Locked, or two at the same moment would each miss the other's yes.
  select p.id into pair from public.pairs p
    where p.id = private.my_pair() and p.offer_key is not null and p.created_at > now() - interval '10 minutes'
    for update;
  if pair is not null then
    update public.pair_members m set confirmed_at = coalesce(m.confirmed_at, now()) where m.user_id = me;
    update public.pairs p set active_at = now()
      where p.id = pair and p.active_at is null
        and (select count(*) from public.pair_members m where m.pair_id = pair and m.confirmed_at is not null) = 2;
  end if;
  return public.pairing_state();
end $$;

create function public.pairing_state() returns json
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select json_build_object(
      'status', case
        when p.active_at is not null then 'active'
        when p.created_at < now() - interval '10 minutes'
          or p.join_key is null and p.code_expires_at < now() then 'expired'
        when p.offer_key is not null then 'revealed'
        when p.join_key is not null then 'joined'
        else 'waiting' end,
      'pair_id', p.id, 'side', m.side, 'commitment', p.commitment,
      'offer_key', p.offer_key, 'offer_nonce', p.offer_nonce,
      'join_key', p.join_key, 'join_nonce', p.join_nonce,
      'confirmed', m.confirmed_at is not null,
      'peer_status', o.status, 'peer_seen', private.millis(o.last_seen), 'now', private.millis(now()))
    from public.pair_members m
    join public.pairs p on p.id = m.pair_id
    left join public.pair_members o on o.pair_id = m.pair_id and o.user_id <> m.user_id
    where m.user_id = private.me()
  ), json_build_object('status', 'none'))
$$;

/* "I am still here", with this phone's encrypted status. Answers with the other's. */
create function public.check_in(status text default null, push_token text default null) returns json
language plpgsql security definer set search_path = '' as $$
begin
  update public.pair_members m
    set last_seen = now(), status = coalesce(check_in.status, m.status), push_token = coalesce(check_in.push_token, m.push_token)
    where m.user_id = private.me();
  return public.pairing_state();
end $$;

/* Unpairs both phones, with everything that was on its way. */
create function public.leave_pair() returns json
language plpgsql security definer set search_path = '' as $$
begin
  perform private.me();
  delete from public.pairs p where p.id = private.my_pair();
  return json_build_object('status', 'none');
end $$;

-- --- Events ---------------------------------------------------------------
-- These run as the phone itself: the policies above decide.

create function public.send_event(id uuid, body text) returns json
language plpgsql security invoker set search_path = '' as $$
declare
  pair uuid := private.my_active_pair();
begin
  if pair is null then
    return json_build_object('status', 'none');
  end if;
  insert into public.events (id, pair_id, body) values (send_event.id, pair, send_event.body)
    on conflict do nothing;
  return json_build_object('status', 'sent');
end $$;

create function public.waiting_events() returns json
language sql stable security invoker set search_path = '' as $$
  select json_build_object('events', coalesce(
    (select json_agg(json_build_object('id', e.id, 'body', e.body) order by e.created_at, e.id)
     from (select * from public.events where sender <> auth.uid() order by created_at, id limit 100) e), '[]'::json))
$$;

/* What has arrived need not wait for its 24 hours. */
create function public.received_events(ids uuid[]) returns json
language sql security invoker set search_path = '' as $$
  with gone as (delete from public.events e where e.id = any (ids) and e.sender <> auth.uid() returning 1)
  select json_build_object('removed', (select count(*) from gone))
$$;

-- --- Cleaning up ----------------------------------------------------------

create function private.purge() returns void
language sql security definer set search_path = '' as $$
  delete from public.events where expires_at <= now();
  delete from public.pairs where active_at is null and created_at < now() - interval '15 minutes';
  delete from public.pairs p where not exists (
    select 1 from public.pair_members m where m.pair_id = p.id and m.last_seen > now() - interval '90 days');
  delete from private.attempts where at < now() - interval '1 hour';
$$;

-- Everybody may run a new function unless told otherwise.
revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_pair(), private.my_active_pair() to authenticated;
revoke all on function
  public.start_pairing(text), public.join_pairing(text, text, text), public.reveal_pairing(text, text),
  public.confirm_pairing(), public.pairing_state(), public.check_in(text, text), public.leave_pair(),
  public.send_event(uuid, text), public.waiting_events(), public.received_events(uuid[])
  from public, anon;
grant execute on function
  public.start_pairing(text), public.join_pairing(text, text, text), public.reveal_pairing(text, text),
  public.confirm_pairing(), public.pairing_state(), public.check_in(text, text), public.leave_pair(),
  public.send_event(uuid, text), public.waiting_events(), public.received_events(uuid[])
  to authenticated;
