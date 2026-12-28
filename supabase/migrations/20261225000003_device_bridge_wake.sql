-- What the "wake" function needs to know. Only the server's own key may ask:
-- a phone never gets to see where the other one is reached.

/* Where the other phone of [phone]'s pair is reached, if it said so. */
create function public.peer_push_token(phone uuid) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object('token', (
    select o.push_token
    from public.pair_members m
    join public.pairs p on p.id = m.pair_id and p.active_at is not null
    join public.pair_members o on o.pair_id = m.pair_id and o.user_id <> m.user_id
    where m.user_id = peer_push_token.phone))
$$;

/* A token the push service no longer knows. A new one the phone sent meanwhile stays. */
create function public.forget_push_token(token text) returns void
language sql security definer set search_path = '' as $$
  update public.pair_members m set push_token = null where m.push_token = forget_push_token.token
$$;

revoke all on function public.peer_push_token(uuid), public.forget_push_token(text) from public, anon, authenticated;
grant execute on function public.peer_push_token(uuid), public.forget_push_token(text) to service_role;
