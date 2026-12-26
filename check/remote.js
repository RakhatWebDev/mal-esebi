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
