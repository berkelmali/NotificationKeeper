// The page itself: pairing, how the other phone is, and what has arrived.
'use strict';
(async () => {
  const t = self.WORDS[self.LANG];
  const config = self.BRIDGE_CONFIG;
  const $ = (id) => document.getElementById(id);
  const SILENCE_MS = 60 * 60_000;
  const iPhone = /iPhone|iPad|iPod/.test(navigator.userAgent) || navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1;
  const installed = matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;

  /** Everything that is shown goes through here as text: what arrives is never read as HTML. */
  function el(tag, props = {}, ...children) {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children.filter((child) => child != null && child !== false));
    return node;
  }
  const card = (...children) => el('div', { className: 'card' }, ...children);
  const soft = (text) => el('p', { className: 'soft', textContent: text });
  const button = (label, onclick, className = '') => el('button', { type: 'button', textContent: label, onclick, className });

  document.documentElement.lang = self.LANG;
  document.title = $('title').textContent = t.title;
  $('privacy').textContent = t.privacy;
  $('clear').textContent = t.clear;

  if (!config?.url || !config.key || config.url.includes('YOUR-PROJECT')) return $('main').replaceChildren(card(el('p', { textContent: t.notSetUp })));
  if (!globalThis.crypto?.subtle || !navigator.locks || !('serviceWorker' in navigator)) {
    return $('main').replaceChildren(card(el('p', { textContent: t.oldBrowser })));
  }
  document.head.append(el('meta', { httpEquiv: 'Content-Security-Policy', content: `connect-src 'self' ${new URL(config.url).origin}` }));

  const worker = navigator.serviceWorker.register('sw.js').then(() => navigator.serviceWorker.ready).catch(() => null);
  const store = Bridge.indexedDb();
  const bridge = Bridge.create(config, { store });
  let state = null;
  let busy = false;
  let timer;
  let asked = 0;
  let pushState = null;

  // --- What is shown at the top ---

  function say(text) {
    $('status').hidden = !text;
    if ($('status').textContent !== (text ?? '')) $('status').textContent = text ?? '';
  }

  const digits = (number) => el('p', { className: 'digits', role: 'img', ariaLabel: [...number].join(' '), textContent: `${number.slice(0, 3)} ${number.slice(3)}` });

  function ago(ms) {
    const minutes = Math.round((Date.now() - ms) / 60_000);
    const words = new Intl.RelativeTimeFormat(self.LANG, { numeric: 'auto' });
    if (minutes < 60) return words.format(-Math.max(0, minutes), 'minute');
    if (minutes < 24 * 60) return words.format(-Math.round(minutes / 60), 'hour');
    return words.format(-Math.round(minutes / 1440), 'day');
  }

  async function form() {
    const name = el('input', { id: 'name', maxLength: Bridge.NAME_LENGTH, value: (await store.get('name')) ?? 'iPhone', autocomplete: 'off' });
    const code = el('input', { id: 'code', inputMode: 'numeric', autocomplete: 'off', maxLength: 7 });
    const wrong = el('p', { className: 'warn', role: 'alert' });
    return el('form', {
      className: 'card',
      onsubmit: async (e) => {
        e.preventDefault();
        const typed = code.value.replace(/\D/g, '');
        wrong.textContent = typed.length === 6 ? '' : t.incomplete;
        if (typed.length !== 6) return code.focus();
        await store.set('name', name.value.trim() || 'iPhone');
        await act(() => bridge.enter(typed));
      },
    }, el('p', { textContent: t.intro }), el('label', {}, t.name, name), el('label', {}, t.code, code), soft(t.codeHint), wrong,
    el('button', { className: 'main', textContent: t.connect }), el('p', { className: 'soft small', textContent: t.receiveOnly }));
  }

  function peerCard() {
    const { peer, seen } = state;
    const low = Number.isFinite(peer?.battery) && peer.battery < 15 && !peer.charging;
    return card(
      el('h2', { textContent: peer?.name || t.other }),
      Number.isFinite(peer?.battery) && el('p', { className: low ? 'warn' : 'soft', textContent: t.battery(peer.battery, peer.charging) }),
      seen && soft(t.seen(ago(seen))),
      peer?.sends !== false && seen && Date.now() - seen > SILENCE_MS && el('p', { className: 'warn', textContent: t.silent }),
      ...pushRow(),
      button(t.unpair, () => confirm(t.unpairSure) && act(bridge.leave), 'danger'),
    );
  }

  function pushRow() {
    if (!config.push || !('PushManager' in self)) return [el('p', { className: 'soft small', textContent: t.noPush })];
    if (Notification.permission === 'denied') return [el('p', { className: 'warn', textContent: t.denied })];
    if (Notification.permission === 'granted') return pushState === 'failed' ? [el('p', { className: 'warn', textContent: t.pushFailed })] : [];
    return [button(t.allow, allow, 'main'), el('p', { className: 'soft small', textContent: t.allowWhy })];
  }

  async function view() {
    switch (state.state) {
      case 'unpaired':
        // A pairing made in Safari would be unknown to the app on the Home Screen: iOS keeps the two apart.
        if (iPhone && !installed) return [card(el('h2', { textContent: t.install }), el('p', { textContent: t.installHow }), el('p', { className: 'soft small', textContent: t.receiveOnly }))];
        return [await form()];
      case 'connecting': return [card(el('p', { className: 'center', textContent: t.connecting }), button(t.cancel, () => act(bridge.leave)))];
      case 'comparing': return [card(
        el('h2', { className: 'center', textContent: t.compare }), digits(state.number), soft(t.compareWhy),
        button(t.same, () => act(bridge.confirm), 'main'), button(t.different, () => act(bridge.leave)))];
      case 'confirmed': return [card(
        el('h2', { className: 'center', textContent: t.confirmed }), state.number && digits(state.number), button(t.cancel, () => act(bridge.leave)))];
      case 'failed': return [card(el('p', { className: 'warn', role: 'alert', textContent: t[state.why] ?? t.failed }), button(t.again, () => act(bridge.state), 'main'))];
      default: return [peerCard()];
    }
  }

  let drawn;
  async function draw() {
    // Drawn anew only when something is different: a field that is being typed in stays.
    const key = JSON.stringify([state, state.state === 'paired' && [ago(state.seen ?? 0), self.Notification?.permission, pushState]]);
    if (key !== drawn) $('main').replaceChildren(...await view());
    drawn = key;
    for (const b of document.querySelectorAll('main button')) b.disabled = busy;
    await list();
  }

  // --- What has arrived ---

  let listed;
  async function list() {
    const rows = (await store.events()).sort((a, b) => b.at - a.at);
    $('arrived').hidden = !rows.length && state.state !== 'paired';
    $('clear').hidden = !rows.length;
    const key = JSON.stringify([rows.map((row) => row.id), new Date().toDateString()]);
    if (key === listed) return;
    listed = key;
    $('events').replaceChildren(...(rows.length ? rows.map(item) : [el('li', { className: 'card soft', textContent: t.nothing })]));
  }

  function item(row) {
    const notice = self.noticeOf(row, state.peer?.name || t.other, t);
    const at = new Date(row.at);
    const today = at.toDateString() === new Date().toDateString();
    const app = row.kind === 'sms' ? t.sms : row.kind === 'note' ? row.label ?? row.app : null;
    const node = el('li', { className: 'card', id: `event-${row.id}` },
      el('p', { className: 'soft small' }, [app, at.toLocaleString(self.LANG, today ? { timeStyle: 'short' } : { dateStyle: 'medium', timeStyle: 'short' })].filter(Boolean).join(' · ')),
      el('h2', { textContent: (row.kind === 'note' || row.kind === 'sms' ? row.title : notice.title) || app || '' }),
      el('p', { className: 'text', textContent: row.kind === 'note' || row.kind === 'sms' ? row.text ?? '' : notice.body }));
    if (row.code) {
      const copy = button(t.copy(row.code), async () => {
        let done = t.copied;
        try {
          await navigator.clipboard.writeText(row.code);
        } catch {
          done = t.copyFailed;
        }
        copy.textContent = done;
        setTimeout(() => { copy.textContent = t.copy(row.code); }, 2000);
      }, 'code');
      node.append(copy);
    }
    return node;
  }

  function show(id) {
    const node = id && $(`event-${id}`);
    if (!node) return;
    for (const other of document.querySelectorAll('.shown')) other.classList.remove('shown');
    node.classList.add('shown');
    node.scrollIntoView({ block: 'center' });
    node.querySelector('button')?.focus({ preventScroll: true });
  }

  // --- What it asks the server ---

  /** An answer that a later question has overtaken is not shown. */
  async function take(step, aloud) {
    clearTimeout(timer);
    const mine = ++asked;
    let after = 10_000;
    try {
      const next = await step();
      if (mine !== asked) return;
      const news = next.state === 'paired' && state?.state !== 'paired';
      state = next;
      if (state.state === 'paired') await bridge.receive();
      if (mine !== asked) return;
      say('');
      after = { connecting: 2000, comparing: 2000, confirmed: 2000, paired: 5000 }[state.state] ?? 0;
      await draw();
      // At once, and where a push reaches it.
      if (news) subscribe().then((token) => bridge.checkIn(token)).catch(() => {});
    } catch (error) {
      if (mine !== asked) return;
      const offline = error instanceof Bridge.Unreachable;
      if (!offline) console.error(error);
      if (offline || aloud) say(offline ? t.offline : t.failed);
      // What has arrived can be read without a connection.
      state ??= await store.get('pair') ? { state: 'paired', peer: await store.get('peer'), seen: null } : null;
      if (state) await draw();
    }
    if (after && !document.hidden) timer = setTimeout(refresh, after);
  }

  const refresh = () => (busy ? undefined : take(bridge.state));

  /** Something the owner asked for. */
  async function act(step) {
    if (busy) return;
    busy = true;
    for (const b of document.querySelectorAll('main button')) b.disabled = true;
    await take(step, true);
    busy = false;
    for (const b of document.querySelectorAll('main button')) b.disabled = false;
  }

  // --- Being reached while it is closed ---

  /** Where a push reaches this phone, or nothing without the owner's leave. */
  async function subscribe() {
    if (!config.push || !('PushManager' in self) || Notification.permission !== 'granted') return undefined;
    try {
      const { pushManager } = await worker;
      const key = Uint8Array.from(atob(config.push.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0));
      const subscription = await pushManager.getSubscription() ?? await pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: key });
      pushState = 'on';
      return `web:${subscription.endpoint}`;
    } catch (error) {
      console.error(error);
      pushState = 'failed';
      return undefined;
    }
  }

  async function allow() {
    await Notification.requestPermission();
    const token = await subscribe();
    // What is on the screen already needs no notification.
    if (token) await bridge.untold(0);
    await act(() => (token ? bridge.checkIn(token) : bridge.state()));
  }

  $('clear').onclick = async () => {
    if (!confirm(t.clearSure)) return;
    await store.removeEvents((await store.events()).map((row) => row.id));
    await list();
  };
  document.addEventListener('visibilitychange', () => {
    clearTimeout(timer);
    // Why it failed stays to be read; asked again it would say "not paired".
    if (!document.hidden && state?.state !== 'failed') refresh();
  });
  navigator.serviceWorker.addEventListener('message', async ({ data }) => {
    if (data === 'arrived') await list();
    if (data?.show) show(data.show);
  });
  navigator.storage?.persist?.().catch(() => {});

  await take(bridge.state);
  show(location.hash.slice(1));
  history.replaceState(null, '', location.pathname);
})();
