// Wakes the other phone of a pair: "something is waiting for you", and no more.
// Google's push service gets to see neither what it is nor who it is from.
//
// The phone calls this with its own session after it has sent something. Which
// phone is woken is not for the caller to say: it is the other one of its pair.
//
// Needs one secret, FCM_SERVICE_ACCOUNT: the JSON of a service account of the
// Firebase project (see supabase/README.md). Without it nobody is
// woken, and a phone that has no push address asks for itself.

type Env = (name: string) => string | undefined;
type Fetch = typeof fetch;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

/** The key that may ask for a push token: the new kind, or the older "service_role". */
function serverKey(env: Env): string {
  const keys = env('SUPABASE_SECRET_KEYS');
  const named = keys ? (JSON.parse(keys) as Record<string, string>) : {};
  return named.default ?? Object.values(named)[0] ?? env('SUPABASE_SERVICE_ROLE_KEY') ?? '';
}

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');

/** Google's access tokens hold for an hour; asking for one takes longer than the push. */
let google: { token: string; until: number; account: string } | undefined;

async function googleToken(account: { client_email: string; private_key: string }, fetcher: Fetch): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (google && google.account === account.client_email && google.until > now + 60) return google.token;
  const text = new TextEncoder();
  const part = (value: unknown) => base64url(text.encode(JSON.stringify(value)));
  const claim = `${part({ alg: 'RS256', typ: 'JWT' })}.${part({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  })}`;
  const pem = account.private_key.replace(/-----[A-Z ]+-----|\s/g, '');
  const key = await crypto.subtle.importKey(
    'pkcs8', Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const signature = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, text.encode(claim)));
  const answer = await fetcher('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${claim}.${base64url(signature)}`,
    }).toString(),
  });
  if (!answer.ok) throw new Error(`Google refused the service account: ${answer.status}`);
  const { access_token, expires_in } = await answer.json();
  google = { token: access_token, until: now + expires_in, account: account.client_email };
  return access_token;
}

export async function wake(request: Request, env: Env, fetcher: Fetch = fetch): Promise<Response> {
  if (request.method !== 'POST') return json({ status: 'not_allowed' }, 405);
  const url = env('SUPABASE_URL');
  const key = serverKey(env);
  const session = request.headers.get('authorization') ?? '';

  const asked = await fetcher(`${url}/auth/v1/user`, { headers: { apikey: key, authorization: session } });
  if (asked.status >= 500) return json({ status: 'busy' }, 503);
  const phone = asked.ok ? (await asked.json()).id : undefined;
  if (!phone) return json({ status: 'not_signed_in' }, 401);

  const secret = env('FCM_SERVICE_ACCOUNT');
  if (!secret) return json({ status: 'not_set_up' });

  const rpc = (name: string, args: unknown) => fetcher(`${url}/rest/v1/rpc/${name}`, {
    method: 'POST',
    // A key of the new kind is no JWT, and goes into "apikey" alone.
    headers: { apikey: key, 'content-type': 'application/json', ...(key.startsWith('sb_') ? {} : { authorization: `Bearer ${key}` }) },
    body: JSON.stringify(args),
  });
  const found = await rpc('peer_push_token', { phone });
  if (!found.ok) return json({ status: 'busy' }, 503);
  const { token } = await found.json();
  if (!token) return json({ status: 'no_token' });

  try {
    const account = JSON.parse(secret);
    const push = await fetcher(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
      method: 'POST',
      headers: { authorization: `Bearer ${await googleToken(account, fetcher)}`, 'content-type': 'application/json' },
      // One is enough, however many are waiting, and none for what has run out.
      body: JSON.stringify({ message: { token, data: { wake: '1' }, android: { priority: 'HIGH', collapse_key: 'wake', ttl: '86400s' } } }),
    });
    if (push.ok) return json({ status: 'woken' });
    const why = await push.text();
    console.error(`FCM: ${push.status} ${why}`);
    // The app was removed there, or got a new token: it says so when it checks in.
    if (why.includes('UNREGISTERED')) {
      await rpc('forget_push_token', { token });
      return json({ status: 'no_token' });
    }
    if (push.status === 401) google = undefined;
    return json({ status: 'busy' }, push.status === 429 || push.status >= 500 ? 503 : 502);
  } catch (error) {
    console.error(error);
    return json({ status: 'not_set_up' });
  }
}

// deno-lint-ignore no-explicit-any
const deno = (globalThis as any).Deno;
if (deno) deno.serve((request: Request) => wake(request, (name) => deno.env.get(name)));
