// The bridge on this computer: the real schema, behind as much of Supabase's REST
// API as the app uses. For tests and the emulator only; everything is gone when
// it stops.
//   npm run serve          then http://localhost:54321, from the emulator http://10.0.2.2:54321
// The page for the iPhone is at http://localhost:54321/iphone/, for any browser here.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { randomBytes } from 'node:crypto';
import { open } from './database.mjs';

const port = Number(process.env.PORT ?? 54321);
const bridge = await open();
const access = new Map();
const refresh = new Map();

const session = (user) => {
  const tokens = { access_token: randomBytes(24).toString('hex'), refresh_token: randomBytes(12).toString('hex'), expires_in: 3600 };
  access.set(tokens.access_token, user);
  refresh.set(tokens.refresh_token, user);
  return { ...tokens, token_type: 'bearer', user: { id: user, is_anonymous: true } };
};

async function answer(path, body, token, query) {
  if (path === '/auth/v1/signup') return [200, session(await bridge.signUp())];
  if (path === '/auth/v1/token') {
    const user = refresh.get(body.refresh_token);
    if (!user) return [400, { error_code: 'refresh_token_not_found' }];
    refresh.delete(body.refresh_token);
    return [200, session(user)];
  }
  if (path === '/rest/v1/events') {
    if (!access.has(token)) return [401, { code: 'PGRST301' }];
    return [200, (await bridge.as(access.get(token), (tx) => tx.query('select id from public.events where id = $1', [query.get('id')?.replace('eq.', '')]))).rows];
  }
  // Nobody is reached by push here: the app then asks for itself.
  if (path === '/functions/v1/wake') return access.has(token) ? [200, { status: 'not_set_up' }] : [401, {}];
  const name = path.match(/^\/rest\/v1\/rpc\/([a-z_]+)$/)?.[1];
  if (!name) return [404, {}];
  if (!access.has(token)) return [401, { code: 'PGRST301' }];
  return [200, await bridge.rpc(access.get(token), name, body)];
}

const types = { html: 'text/html', js: 'text/javascript', webmanifest: 'application/manifest+json', png: 'image/png' };

/** The page of tools/bridge_iphone, set up for this server. */
async function page(name) {
  const file = name || 'index.html';
  if (!/^[a-z0-9-]+\.[a-z]+$/.test(file)) return [404, 'text/plain', ''];
  if (file === 'config.js') return [200, types.js, `self.BRIDGE_CONFIG = ${JSON.stringify({ url: `http://localhost:${port}`, key: 'key', push: '' })};`];
  try {
    return [200, types[file.split('.').pop()] ?? 'text/plain', await readFile(new URL(`../../tools/bridge_iphone/${file}`, import.meta.url))];
  } catch {
    return [404, 'text/plain', ''];
  }
}

createServer(async (request, response) => {
  const asked = request.method === 'GET' && new URL(request.url, 'http://localhost').pathname.match(/^\/iphone\/(.*)$/);
  if (asked) {
    const [status, type, content] = await page(asked[1]);
    return response.writeHead(status, { 'content-type': type, 'cache-control': 'no-store' }).end(content);
  }
  let text = '';
  for await (const chunk of request) text += chunk;
  let result;
  try {
    const { pathname, searchParams } = new URL(request.url, 'http://localhost');
    result = await answer(pathname, text ? JSON.parse(text) : {}, request.headers.authorization?.replace('Bearer ', ''), searchParams);
  } catch (error) {
    result = [400, { code: error.code, message: error.message }];
  }
  response.writeHead(result[0], { 'content-type': 'application/json' }).end(JSON.stringify(result[1]));
}).listen(port, '127.0.0.1', () => console.log(`bridge on http://localhost:${port}`));
