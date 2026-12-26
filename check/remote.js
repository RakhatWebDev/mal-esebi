// Asks the server what to do, does it and answers. It goes on when a request
// fails, also after the process that makes the requests was stopped. The service
// worker has a route for these requests, so it is neither asked nor kept busy.
window.toServer = ({ log, state }) => { fetch(log ? '/log' : '/state', { method: 'POST', body: log ?? state, keepalive: true }).catch(() => {}); };
(async () => {
  const pause = (ms) => new Promise((ok) => setTimeout(ok, ms));
  for (;;) {
    if (document.hidden) { await pause(150); continue; }  // Another tab is being checked.
    try {
      const order = await (await fetch('/next', { cache: 'no-store', signal: AbortSignal.timeout(6000) })).json();
      if (order.code) {
        let answer;
        try { answer = await new Function(`return (async () => {${order.code}})()`)(); } catch (e) { answer = `ERROR ${e}`; }
        for (let i = 0; i < 20; i++) {
          try { await fetch('/answer', { method: 'POST', body: JSON.stringify({ id: order.id, answer }), signal: AbortSignal.timeout(6000) }); break; } catch (e) { await pause(200); }
        }
      }
    } catch (e) { /* It is asked again. */ }
    await pause(150);
  }
})();
// What becomes of the service worker.
(() => {
  const me = 'page-' + Math.random().toString(36).slice(2, 5);
  const tell = (...all) => window.toServer({ log: `${me} ${all.join(' ')}` });
  const watch = (worker) => {
    if (!worker) return;
    tell('service worker is', worker.state);
    worker.addEventListener('statechange', () => tell('service worker is', worker.state));
    worker.addEventListener('error', (e) => tell('service worker ERROR', e.message));
  };
  const { register } = ServiceWorkerContainer.prototype;
  ServiceWorkerContainer.prototype.register = async function (...args) {
    try {
      const registration = await register.apply(this, args);
      watch(registration.installing ?? registration.waiting ?? registration.active);
      registration.addEventListener('updatefound', () => watch(registration.installing));
      return registration;
    } catch (e) { tell('service worker is not registered:', e); throw e; }
  };
  navigator.serviceWorker.addEventListener('controllerchange', () => tell('has another service worker'));
  tell('loaded', navigator.serviceWorker.controller ? 'with a service worker' : 'WITHOUT a service worker');
  window.states = async () => {
    const r = await navigator.serviceWorker.getRegistration();
    return `installing ${r?.installing?.state}, waiting ${r?.waiting?.state}, active ${r?.active?.state}, controller ${navigator.serviceWorker.controller?.state}, caches ${await caches.keys()}, files ${(await (await caches.open('app')).keys()).length}`;
  };
})();
