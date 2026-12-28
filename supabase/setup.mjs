// Sets the Device Bridge's server up, step by step (see README.md):
//   node supabase/setup.mjs sql        the schema, to the clipboard for the SQL Editor
//   node supabase/setup.mjs app        asks for the address and the publishable key, and writes them for the app and the iPhone page
//   node supabase/setup.mjs wake       the function that wakes the other phone, to the clipboard
//   node supabase/setup.mjs iphone     makes the key for the iPhone's notifications; the secret half goes to the clipboard
//   node supabase/setup.mjs firebase FILE   takes the four values from a google-services.json
//   node supabase/setup.mjs check      plays two phones against the server
// Nothing here ever asks for a secret key, and nothing is sent anywhere but to the server itself.
import { createInterface } from 'node:readline/promises';
import { execFileSync } from 'node:child_process';
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import vm from 'node:vm';

const file = (path) => new URL(`../${path}`, import.meta.url);
const BUILD = file('android/bridge.properties');
const PAGE = file('tools/bridge_iphone/config.js');
const PACKAGE = 'com.example.notification_keeper.app';

const turkish = (process.env.BRIDGE_LANG ?? Intl.DateTimeFormat().resolvedOptions().locale).startsWith('tr');
const t = (tr, en) => (turkish ? tr : en);

/** Something the owner can put right. */
export class Wrong extends Error {}

// --- What is written ---

/** [text] of a properties file with [values] in it; every other line stays. */
export function withProperties(text, values) {
  const lines = text.split(/\r?\n/).filter((line, i, all) => line || i < all.length - 1);
  for (const [name, value] of Object.entries(values)) {
    const at = lines.findIndex((line) => line.split('=')[0].trim() === name);
    if (at < 0) lines.push(`${name}=${value}`);
    else lines[at] = `${name}=${value}`;
  }
  return `${lines.join('\n')}\n`;
}

export function propertiesOf(text) {
  const pairs = text.split(/\r?\n/).filter((line) => line.includes('=') && !line.startsWith('#'));
  return Object.fromEntries(pairs.map((line) => [line.slice(0, line.indexOf('=')).trim(), line.slice(line.indexOf('=') + 1).trim()]));
}

/** What the page's config.js holds; it is a script. */
export function pageConfig(text) {
  const self = {};
  vm.runInNewContext(text, { self });
  return { ...self.BRIDGE_CONFIG };
}

const pageText = ({ url, key, push }) => `// Written by supabase/setup.mjs. Nothing in it is secret.
self.BRIDGE_CONFIG = ${JSON.stringify({ url, key, push: push ?? '' }, null, 2)};
`;

/** The project's address, also from its page in the dashboard. */
export function addressOf(text) {
  const given = text.trim();
  const project = given.match(/supabase\.com\/dashboard\/project\/([a-z0-9]{15,})/)?.[1] ?? given.match(/^([a-z]{20})$/)?.[1];
  if (project) return `https://${project}.supabase.co`;
  let url;
  try {
    url = new URL(given);
  } catch {
    // Said below.
  }
  const here = url && ['localhost', '127.0.0.1'].includes(url.hostname);
  if (!url || !(here || url.protocol === 'https:')) throw new Wrong(t('Bu bir proje adresi değil. Örnek: https://abcdefgh.supabase.co', 'Not the address of a project, like https://abcdefgh.supabase.co'));
  return url.origin;
}

/** Only a key that may be in an app: whoever has the secret one reads and deletes everything. */
export function publishable(text) {
  const key = text.trim();
  if (key.startsWith('sb_publishable_')) return key;
  let role;
  try {
    role = JSON.parse(Buffer.from(key.split('.')[1], 'base64url').toString()).role;
  } catch {
    // Said below.
  }
  if (role === 'anon') return key;
  if (key.startsWith('sb_secret_') || role) {
    throw new Wrong(t('Bu GİZLİ anahtar, uygulamaya giremez. Hiçbir yere yazılmadı. "Publishable key" olanı (sb_publishable_…) kopyala.',
      'This is the SECRET key and must not be in the app. It was not written anywhere. Copy the "publishable key" (sb_publishable_...).'));
  }
  throw new Wrong(t('Bu bir publishable key değil; sb_publishable_ ile başlar.', 'Not a publishable key; it starts with sb_publishable_.'));
}

/** The four values the app needs of a google-services.json. */
export function firebaseOf(text) {
  const { project_info: project, client = [] } = JSON.parse(text);
  const app = client.find((c) => c.client_info?.android_client_info?.package_name === PACKAGE);
  if (!project || !app) throw new Wrong(t(`Dosyada ${PACKAGE} adlı uygulama yok.`, `There is no app named ${PACKAGE} in it.`));
  return {
    'firebase.app': app.client_info.mobilesdk_app_id,
    'firebase.key': app.api_key[0].current_key,
    'firebase.sender': project.project_number,
    'firebase.project': project.project_id,
  };
}

export async function pushKey() {
  const { privateKey, publicKey } = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const { kty, crv, x, y, d } = await crypto.subtle.exportKey('jwk', privateKey);
  const point = Buffer.from(await crypto.subtle.exportKey('raw', publicKey));
  return { push: point.toString('base64url'), secret: JSON.stringify({ kty, crv, x, y, d }) };
}

export const schema = () => readdirSync(file('supabase/migrations')).filter((name) => name.endsWith('.sql')).sort()
  .map((name) => `-- ${name}\n${readFileSync(file(`supabase/migrations/${name}`), 'utf8')}`).join('\n');

// --- The check ---

const NOBODY = '00000000-0000-4000-8000-000000000000';

/** Plays two phones against the server. [say] gets each finding: 'ok', 'off' for what is optional, or 'bad'. */
export async function check({ url, key }, say, fetcher = fetch) {
  const post = async (path, body, session) => {
    let answer;
    try {
      answer = await fetcher(url + path, {
        method: 'POST',
        headers: { 'content-type': 'application/json', apikey: key, ...(session && { authorization: `Bearer ${session}` }) },
        body: JSON.stringify(body),
        redirect: 'error',
        signal: AbortSignal.timeout(20_000),
      });
    } catch {
      throw new Wrong(t(`${url} yanıt vermiyor. Adres doğru mu, proje duraklatılmış mı?`, `${url} does not answer. Is the address right, or the project paused?`));
    }
    const text = await answer.text();
    let value = {};
    try {
      value = JSON.parse(text);
    } catch {
      // Not from the bridge: the status says enough.
    }
    return { status: answer.status, ok: answer.ok, value, text };
  };

  const signUp = async () => {
    const { status, ok, value, text } = await post('/auth/v1/signup', { data: {} });
    if (ok && value.access_token) return value.access_token;
    if (/anonymous/i.test(text)) throw new Wrong(t('Anonim giriş kapalı: Authentication > Sign In / Providers > Allow anonymous sign-ins, sonra Save.', 'Anonymous sign-ins are off: Authentication > Sign In / Providers > Allow anonymous sign-ins, then Save.'));
    if (status === 429) throw new Wrong(t('Supabase bir saatte sınırlı sayıda anonim girişe izin veriyor. Daha sonra yeniden dene.', 'Supabase allows only so many anonymous sign-ins an hour. Try again later.'));
    if (status === 401 || status === 403) throw new Wrong(t('Anahtar bu projenin değil: "app" adımını yeniden yap.', 'The key is not this project\'s: do the "app" step again.'));
    throw new Wrong(`signup: ${status} ${text.slice(0, 200)}`);
  };
  const home = await signUp();
  const away = await signUp();
  say('ok', t('Adres, anahtar ve anonim giriş', 'Address, key and anonymous sign-ins'));

  const rpc = async (session, name, args = {}) => {
    const { status, ok, value, text } = await post(`/rest/v1/rpc/${name}`, args, session);
    if (ok) return value;
    if (status === 404) throw new Wrong(t('Tablolar yok: "sql" adımını yap.', 'The tables are missing: do the "sql" step.'));
    throw new Wrong(`${name}: ${status} ${text.slice(0, 200)}`);
  };

  try {
    const offer = await rpc(home, 'start_pairing', { commitment: 'check' });
    if (!offer.code) throw new Wrong(`start_pairing: ${offer.status}`);
    await rpc(away, 'join_pairing', { code: offer.code, public_key: 'check', nonce: 'check' });
    await rpc(home, 'reveal_pairing', { public_key: 'check', nonce: 'check' });
    await rpc(home, 'confirm_pairing');
    await rpc(away, 'confirm_pairing');
    const id = crypto.randomUUID();
    await rpc(home, 'send_event', { id, body: 'check' });
    const { events } = await rpc(away, 'waiting_events');
    if (events?.length !== 1 || events[0].id !== id) throw new Wrong(t('Gönderilen olay diğer telefona ulaşmadı.', 'What was sent did not reach the other phone.'));
    await rpc(away, 'received_events', { ids: [id] });
    say('ok', t('İki telefon eşleşti, gönderilen ulaştı', 'Two phones paired, and what was sent arrived'));

    const asked = await post('/rest/v1/rpc/peer_push_token', { phone: NOBODY }, home);
    if (asked.ok) throw new Wrong(t('Bir telefon sunucunun kendi fonksiyonunu çağırabiliyor: "sql" adımının tamamı çalışmamış.', 'A phone may call the server\'s own function: the "sql" step did not run to its end.'));
    say('ok', t('Telefonlar birbirinin bildirim adresini göremiyor', 'No phone sees where the other is reached'));

    for (const [name, token] of [
      ['WEB_PUSH_KEY (iPhone)', 'web:https://web.push.apple.com/check'],
      ['FCM_SERVICE_ACCOUNT (Android)', 'check'],
    ]) {
      await rpc(away, 'check_in', { push_token: token });
      const { status, value, text } = await post('/functions/v1/wake', {}, home);
      if (status === 404) {
        say('off', t('"wake" fonksiyonu yok; telefonlar kendileri sorar', 'No "wake" function; the phones ask for themselves'));
        break;
      }
      if (status === 401) {
        say('bad', t('"wake" isteği reddediliyor: fonksiyonun ayarlarında JWT doğrulamasını (Verify JWT) kapat. Kimin çağırdığına kendisi bakıyor.', '"wake" refuses the call: switch "Verify JWT" off in its settings. It checks itself who is calling.'));
        break;
      }
      if (value.status === 'not_set_up') say('off', t(`${name} yok ya da hatalı; o telefon bildirimle uyandırılmaz`, `${name} is missing or not right; that phone is not woken`));
      // The address is made up: that it was tried at all is what counts.
      else if (['no_token', 'busy', 'woken'].includes(value.status) && status !== 503) say('ok', t(`wake ve ${name}`, `wake and ${name}`));
      else say('bad', `wake: ${status} ${text.slice(0, 200)}`);
    }
  } finally {
    await post('/rest/v1/rpc/leave_pair', {}, home).catch(() => {});
  }
}

// --- On the command line ---

/** False where there is no clipboard to be had. */
function copy(text) {
  // Not "clip": it leaves an invisible mark in front, which neither SQL nor a key survives.
  const take = 'Set-Clipboard -Value ([IO.StreamReader]::new([Console]::OpenStandardInput(), [Text.Encoding]::UTF8).ReadToEnd())';
  const [program, args] = process.platform === 'win32' ? ['powershell', ['-NoProfile', '-Command', take]]
    : process.platform === 'darwin' ? ['pbcopy', []] : ['xclip', ['-selection', 'clipboard']];
  try {
    execFileSync(program, args, { input: text, stdio: ['pipe', 'ignore', 'ignore'] });
    return true;
  } catch {
    return false;
  }
}

const read = (path) => (existsSync(path) ? readFileSync(path, 'utf8') : '');

function written() {
  const values = propertiesOf(read(BUILD));
  if (!values['supabase.url'] || !values['supabase.key']) throw new Wrong(t('Önce: node supabase/setup.mjs app', 'First: node supabase/setup.mjs app'));
  return { url: values['supabase.url'], key: values['supabase.key'] };
}

async function ask(...questions) {
  const terminal = createInterface({ input: process.stdin, output: process.stdout });
  try {
    const answers = [];
    for (const [question, accept] of questions) {
      for (;;) {
        try {
          answers.push(accept(await terminal.question(`${question}\n> `)));
          break;
        } catch (error) {
          if (!(error instanceof Wrong)) throw error;
          console.log(`✗ ${error.message}\n`);
        }
      }
    }
    return answers;
  } finally {
    terminal.close();
  }
}

const steps = {
  sql() {
    if (!copy(schema())) throw new Wrong(t('Panoya kopyalanamadı. supabase/migrations içindeki dosyaları sırayla yapıştır.', 'No clipboard here. Paste the files in supabase/migrations, in order.'));
    console.log(t('✓ SQL panoda. Supabase\'de SQL Editor > yeni sorgu, yapıştır, Run. "Success. No rows returned" ya da tek satırlık bir sayı görmelisin.', '✓ The SQL is in the clipboard. In Supabase: SQL Editor > new query, paste, Run.'));
  },

  async app() {
    const [url, key] = await ask(
      [t('Projenin adresi (Project URL) ya da paneldeki proje sayfasının adresi:', 'The project URL, or the address of its page in the dashboard:'), addressOf],
      ['Publishable key (sb_publishable_…):', publishable],
    );
    writeFileSync(BUILD, withProperties(read(BUILD), { 'supabase.url': url, 'supabase.key': key }));
    writeFileSync(PAGE, pageText({ ...pageConfig(read(PAGE)), url, key }));
    console.log(t('✓ Yazıldı: android/bridge.properties ve tools/bridge_iphone/config.js. İkisi de git\'e girmiyor.', '✓ Written: android/bridge.properties and tools/bridge_iphone/config.js. Git ignores both.'));
  },

  wake() {
    if (!copy(readFileSync(file('supabase/functions/wake/index.ts'), 'utf8'))) throw new Wrong(t('Panoya kopyalanamadı: supabase/functions/wake/index.ts dosyasını yapıştır.', 'No clipboard here: paste supabase/functions/wake/index.ts.'));
    console.log(t('✓ Fonksiyon panoda. Supabase\'de Edge Functions > Deploy a new function > Via Editor; içindekini sil, yapıştır, adı "wake", Deploy.\n  Sonra fonksiyonun ayarlarında Verify JWT\'yi kapat.', '✓ The function is in the clipboard. In Supabase: Edge Functions > Deploy a new function > Via Editor; replace what is there, name it "wake", Deploy.\n  Then switch "Verify JWT" off in its settings.'));
  },

  async iphone(option) {
    const { url, key } = written();
    if (pageConfig(read(PAGE)).push && option !== '--new') throw new Wrong(t('Anahtar zaten var. Yenisiyle iPhone\'da bildirimlere yeniden izin vermek gerekir; yine de istersen sonuna --new ekle.', 'There is a key already. With another one the iPhone has to allow notifications again; add --new if you want that.'));
    const { push, secret } = await pushKey();
    if (!copy(secret)) throw new Wrong(t('Panoya kopyalanamadı; anahtar yazılmadı.', 'No clipboard here; no key was written.'));
    writeFileSync(PAGE, pageText({ url, key, push }));
    console.log(t('✓ Açık yarısı config.js\'e yazıldı. GİZLİ yarısı panoda; ekrana ya da dosyaya yazılmadı.', '✓ The public half is in config.js. The SECRET half is in the clipboard, and was neither shown nor saved.'));
    await ask([t('Supabase\'de Edge Functions > Secrets: adı WEB_PUSH_KEY, değeri yapıştır, Save. Bitince Enter\'a bas, pano boşaltılsın.', 'In Supabase, Edge Functions > Secrets: name WEB_PUSH_KEY, paste the value, Save. Then press Enter, to empty the clipboard.'), () => copy(' ')]);
  },

  firebase(path) {
    if (!path || !existsSync(path)) throw new Wrong(t('google-services.json dosyasının yolunu ver.', 'Give the path of the google-services.json.'));
    writeFileSync(BUILD, withProperties(read(BUILD), firebaseOf(readFileSync(path, 'utf8'))));
    console.log(t('✓ Firebase\'in dört değeri android/bridge.properties dosyasına yazıldı. Hiçbiri gizli değil.', '✓ The four values of Firebase are in android/bridge.properties. None is secret.'));
  },

  async check() {
    const marks = { ok: '✓', off: '–', bad: '✗' };
    await check(written(), (state, text) => {
      console.log(`${marks[state]} ${text}`);
      if (state === 'bad') process.exitCode = 1;
    });
    if (!process.exitCode) console.log(t('Sunucu hazır.', 'The server is ready.'));
  },
};

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [name, option] = process.argv.slice(2);
  if (!Object.hasOwn(steps, name ?? '')) {
    console.log(`node supabase/setup.mjs ${Object.keys(steps).join(' | ')}`);
    process.exitCode = 1;
  } else {
    try {
      await steps[name](option);
    } catch (error) {
      if (!(error instanceof Wrong)) throw error;
      console.error(`✗ ${error.message}`);
      process.exitCode = 1;
    }
  }
}
