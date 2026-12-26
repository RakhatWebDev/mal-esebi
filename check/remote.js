// Asks the server what to do, does it and answers. It goes on when a request
// fails, also after the process that makes the requests was stopped.
(async () => {
  const pause = (ms) => new Promise((ok) => setTimeout(ok, ms));
  for (;;) {
    if (document.hidden) { await pause(150); continue; }  // Another tab is being checked.
    try {
      const order = await (await fetch('/next', { cache: 'no-store' })).json();
      if (order.code) {
        let answer;
        try { answer = await new Function(`return (async () => {${order.code}})()`)(); } catch (e) { answer = `ERROR ${e}`; }
        await fetch('/answer', { method: 'POST', body: JSON.stringify({ id: order.id, answer }) });
      }
    } catch (e) { /* It is asked again. */ }
    await pause(150);
  }
})();
