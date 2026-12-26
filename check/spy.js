// Tells the server what the page and its database workers do.
(() => {
  const id = (new URLSearchParams(location.search).get('n') ?? '?') + '-' + Math.random().toString(36).slice(2, 5);
  let queue = [];
  let timer = null;
  const send = () => {
    const body = queue.join('\n');
    queue = [];
    timer = null;
    fetch('/log', { method: 'POST', body, keepalive: true }).catch(() => {});
  };
  const say = (...all) => {
    queue.push(`${id} ${Math.round(performance.now())} ms ${all.join(' ')}`.slice(0, 900).replaceAll('\n', ' / '));
    timer ??= setTimeout(send, 30);
  };
  const brief = (data) => { try { return JSON.stringify(data)?.slice(0, 420); } catch (e) { return String(data); } };

  const version = navigator.userAgent.match(/(iPhone OS|Version|Chrome)[ /]\S+/g)?.join(' ');
  say('OPEN', location.href, navigator.serviceWorker?.controller ? 'with a service worker' : 'without a service worker', 'isolated', window.crossOriginIsolated, 'on the home screen', !!navigator.standalone, 'screen', screen.width, screen.height, version);
  for (const kind of ['error', 'warn']) {
    const real = console[kind];
    console[kind] = (...all) => { say('console', kind, all.map((a) => a?.stack ?? String(a)).join(' ')); real.apply(console, all); };
  }
  addEventListener('error', (e) => say('error', e.message ?? e.target?.src), true);
  addEventListener('unhandledrejection', (e) => say('rejection', e.reason?.stack ?? e.reason));
  addEventListener('pagehide', () => { say('pagehide'); send(); });
  document.addEventListener('visibilitychange', () => { say('hidden', document.hidden); send(); });

  for (const name of ['SharedWorker', 'Worker']) {
    const Real = window[name];
    if (!Real) { say('no', name); continue; }
    window[name] = new Proxy(Real, { construct(target, args) {
      const worker = Reflect.construct(target, args);
      say('new', name);
      worker.addEventListener('error', (e) => say(name, 'ERROR', e.message));
      (worker.port ?? worker).addEventListener('message', (e) => say(name, 'message', brief(e.data)));
      return worker;
    } });
  }

  const storage = async () => {
    const files = [];
    const walk = async (folder, at) => {
      for await (const [n, h] of folder.entries()) {
        if (h.kind === 'directory') await walk(h, `${at}${n}/`);
        else files.push(`${at}${n}`);
      }
    };
    await navigator.storage.getDirectory().then((root) => walk(root, '')).catch((e) => files.push(String(e)));
    const idb = await indexedDB.databases().then((all) => all.map((d) => d.name), String);
    const locks = await navigator.locks.query().then((l) => JSON.stringify([l.held?.length, l.pending?.length]), String);
    say('storage files', JSON.stringify(files), 'indexedDB', JSON.stringify(idb), 'locks held/waiting', locks, 'persisted', await navigator.storage.persisted?.().catch(String));
  };
  // What is told on every change: the cursor, the keyboard, the finger.
  let told = '';
  setInterval(() => {
    let e = document.activeElement;
    while (e?.shadowRoot?.activeElement) e = e.shadowRoot.activeElement;
    const r = e?.getBoundingClientRect(), v = window.visualViewport;
    const now = JSON.stringify({ focus: e?.tagName, text: e?.value ?? null, mode: e?.inputMode ?? null,
      at: r && [r.x, r.y, r.width, r.height].map(Math.round), visible: Math.round(v.height), top: Math.round(v.offsetTop),
      inner: innerHeight, client: document.documentElement.clientHeight, scroll: Math.round(scrollY) });
    if (now !== told) { told = now; fetch('/state', { method: 'POST', body: `${id} ${Math.round(performance.now())} ${now}` }).catch(() => {}); }
  }, 100);
  for (const kind of ['pointerdown', 'pointerup', 'pointercancel', 'click']) {
    addEventListener(kind, (e) => say(kind, e.pointerType, e.pointerId, 'buttons', e.buttons, Math.round(e.clientX), Math.round(e.clientY), e.target?.tagName), true);
  }
  for (const kind of ['focusin', 'focusout']) {
    addEventListener(kind, (e) => say(kind, e.target?.tagName, e.target?.inputMode ?? ''), true);
  }

  // Every key: whether it was the page that lost a digit or the keyboard.
  addEventListener('keydown', (e) => say('keydown', e.key), true);
  addEventListener('beforeinput', (e) => say('beforeinput', e.inputType, e.data), true);
  addEventListener('input', (e) => say('input', e.target?.value), true);

  // How often the app draws.
  const draw = requestAnimationFrame.bind(window);
  let frames = 0;
  window.requestAnimationFrame = (f) => { frames++; return draw(f); };
  setInterval(() => { if (frames) say('frames in 5 s:', frames); frames = 0; }, 5000);

  let started = false;
  addEventListener('flutter-first-frame', () => { started = true; say('STARTED'); setTimeout(storage, 2500); }, { once: true });
  let beats = 0;
  const beat = setInterval(() => {
    if (started) return clearInterval(beat);
    beats++;
    say('still loading', !!document.querySelector('flutter-view'));
    if (beats !== 3) return;
    say('resources', performance.getEntriesByType('resource').map((r) => `${r.name.replace(location.origin, '').slice(0, 40)}:${Math.round(r.startTime)}+${Math.round(r.duration)}`).join(' '));
    storage();
  }, 5000);
})();
