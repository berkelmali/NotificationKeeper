// Wakes the other phone of a pair: "something is waiting for you", and no more.
// Neither Google's push service nor Apple's gets to see what it is or who it is from.
//
// The phone calls this with its own session after it has sent something. Which
// phone is woken is not for the caller to say: it is the other one of its pair.
//
// Needs a secret for each kind of phone that is to be woken (see supabase/README.md):
//   FCM_SERVICE_ACCOUNT  Android: the JSON of a service account of the Firebase project
//   WEB_PUSH_KEY         iPhone: the private key that "node supabase/setup.mjs iphone" makes
// Without it that phone is not woken, and asks for itself.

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

/**
 * The push services of the browsers. The address is what a phone said it is, and a
 * phone is anybody: this server calls nothing else on its word.
 */
const PUSH_SERVICES = [
  /^web\.push\.apple\.com$/, /^fcm\.googleapis\.com$/, /^updates\.push\.services\.mozilla\.com$/, /\.notify\.windows\.com$/,
];

function pushService(token: string): URL | undefined {
  try {
    const url = new URL(token.slice(WEB.length));
    return url.protocol === 'https:' && !url.port && PUSH_SERVICES.some((host) => host.test(url.hostname)) ? url : undefined;
  } catch {
    return undefined;
  }
}

/** How the page for the iPhone says where it is reached (tools/bridge_iphone/app.js). */
const WEB = 'web:';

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

/** A push without a word in it (RFC 8030), signed with the key the phone subscribed to (VAPID, RFC 8292). */
async function webPush(service: URL, secret: string, subject: string, fetcher: Fetch): Promise<Response> {
  const jwk = JSON.parse(secret);
  const text = new TextEncoder();
  const part = (value: unknown) => base64url(text.encode(JSON.stringify(value)));
  const claim = `${part({ alg: 'ES256', typ: 'JWT' })}.${part({
    aud: service.origin, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: subject,
  })}`;
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
  const signature = new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, text.encode(claim)));
  const bytes = (value: string) => Uint8Array.from(atob(value.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0));
  const publicKey = base64url(new Uint8Array([4, ...bytes(jwk.x), ...bytes(jwk.y)]));
  return fetcher(service.href, {
    method: 'POST',
    redirect: 'manual',
    // One is enough, however many are waiting, and none for what has run out.
    headers: { authorization: `vapid t=${claim}.${base64url(signature)}, k=${publicKey}`, ttl: '86400', urgency: 'high', topic: 'wake' },
  });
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

  const isWeb = token.startsWith(WEB);
  const secret = env(isWeb ? 'WEB_PUSH_KEY' : 'FCM_SERVICE_ACCOUNT');
  if (!secret) return json({ status: 'not_set_up' });

  try {
    if (isWeb) {
      const service = pushService(token);
      const push = service && await webPush(service, secret, url!, fetcher);
      if (push?.ok) return json({ status: 'woken' });
      if (push) console.error(`Web Push: ${push.status} ${await push.text()}`);
      // The page was removed there, or its owner took the permission back.
      if (!push || push.status === 404 || push.status === 410) {
        await rpc('forget_push_token', { token });
        return json({ status: 'no_token' });
      }
      return json({ status: 'busy' }, push.status === 429 || push.status >= 500 ? 503 : 502);
    }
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
