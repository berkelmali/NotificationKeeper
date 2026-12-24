// The bridge on this computer: the real schema, behind as much of Supabase's REST
// API as the app uses. For tests and the emulator only; everything is gone when
// it stops.
//   npm run serve          then http://localhost:54321, from the emulator http://10.0.2.2:54321
import { createServer } from 'node:http';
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

async function answer(path, body, token) {
  if (path === '/auth/v1/signup') return [200, session(await bridge.signUp())];
  if (path === '/auth/v1/token') {
    const user = refresh.get(body.refresh_token);
    if (!user) return [400, { error_code: 'refresh_token_not_found' }];
    refresh.delete(body.refresh_token);
    return [200, session(user)];
  }
  // Nobody is reached by push here: the app then asks for itself.
  if (path === '/functions/v1/wake') return access.has(token) ? [200, { status: 'not_set_up' }] : [401, {}];
  const name = path.match(/^\/rest\/v1\/rpc\/([a-z_]+)$/)?.[1];
  if (!name) return [404, {}];
  if (!access.has(token)) return [401, { code: 'PGRST301' }];
  return [200, await bridge.rpc(access.get(token), name, body)];
}

createServer(async (request, response) => {
  let text = '';
  for await (const chunk of request) text += chunk;
  let result;
  try {
    const { pathname } = new URL(request.url, 'http://localhost');
    result = await answer(pathname, text ? JSON.parse(text) : {}, request.headers.authorization?.replace('Bearer ', ''));
  } catch (error) {
    result = [400, { code: error.code, message: error.message }];
  }
  response.writeHead(result[0], { 'content-type': 'application/json' }).end(JSON.stringify(result[1]));
}).listen(port, '127.0.0.1', () => console.log(`bridge on http://localhost:${port}`));
