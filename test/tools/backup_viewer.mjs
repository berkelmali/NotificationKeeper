// Opens a backup in tools/backup_viewer/index.html and prints what it lists.
// The page needs a browser only to draw, so the few things it asks of one are here.
//   node backup_viewer.mjs <backup> [password]
import { Blob as FileLike } from 'node:buffer';
import { readFileSync } from 'node:fs';
import { webcrypto } from 'node:crypto';
import vm from 'node:vm';

class Element {
  constructor(tag) { Object.assign(this, { tag, children: [], attributes: {}, hidden: false, value: '', own: '' }); }
  classList = { add() {}, remove() {}, toggle() {} };
  get textContent() { return this.own + this.children.map(c => c.textContent ?? c).join(''); }
  set textContent(text) { this.own = text; this.children = []; }
  append(...nodes) { this.children.push(...nodes); }
  replaceChildren(...nodes) { this.children = nodes; }
  setAttribute(name, value) { this.attributes[name] = String(value); }
  removeAttribute(name) { delete this.attributes[name]; }
  add() {}
}

const [, , backup, password = ''] = process.argv;
const page = new URL('../../tools/backup_viewer/index.html', import.meta.url);
const script = /<script>([\s\S]*)<\/script>/.exec(readFileSync(page, 'utf8'))[1];
const byId = {};
const $ = id => byId[id] ??= new Element(id);
$('only').value = 'all';
const form = {};
const saved = [];
vm.runInNewContext(script, {
  document: {
    getElementById: $, createElement: tag => new Element(tag), querySelectorAll: () => [],
    documentElement: {}, forms: [form], addEventListener() {},
  },
  navigator: { language: 'en-US', userAgent: '' }, location: { protocol: 'file:' }, matchMedia: () => ({ matches: false }),
  crypto: webcrypto, atob, TextEncoder, TextDecoder, DecompressionStream, Response, Option: class {}, setTimeout() {},
  Blob: class { constructor(parts) { saved.push(parts.join('')); } }, URL: { createObjectURL: () => '' },
});

$('file').files = [new FileLike([readFileSync(backup)])];
$('password').value = password;
Element.prototype.click = () => {};
await form.onsubmit({ preventDefault() {} });

// A chat's name comes first in its button, and what is under it in <small>.
const list = () => $('chats').children.map(button => button.own);
const messages = () => $('messages').children.filter(e => e.tag === 'article').map(e => e.children[1]);
const csv = () => { saved.length = 0; $('csv').onclick(); return saved[0]; };
const search = text => { $('search').value = text; $('search').oninput(); };

const result = { status: $('status').textContent, files: $('files').textContent, chats: list(), messages: messages(), csv: csv() };
const hidden = $('chats').children.find(button => button.attributes['aria-expanded']);
if (hidden) {
  hidden.onclick();
  result.unfolded = list();
  result.unfoldedCsv = csv();
  $('chats').children.find(button => button.attributes['aria-expanded']).onclick();
  result.folded = list();
}
search('secret');
result.found = list();
result.foundMessages = messages();
console.log(JSON.stringify(result));
