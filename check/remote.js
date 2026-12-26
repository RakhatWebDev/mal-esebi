// Does what the server tells it through control.html and answers.
(() => {
  let control, waiting = [];
  window.toServer = (message) => { if (waiting) waiting.push(message); else control.contentWindow.postMessage(message, '*'); };
  addEventListener('message', async (m) => {
    if (!control || m.source !== control.contentWindow) return;
    if (m.data.ready) { const all = waiting ?? []; waiting = null; all.forEach(window.toServer); return; }
    const { id, code } = m.data;
    let answer;
    try { answer = await new Function(`return (async () => {${code}})()`)(); } catch (e) { answer = `ERROR ${e}`; }
    window.toServer({ answer: { id, answer } });
  });
  addEventListener('DOMContentLoaded', () => {
    control = document.createElement('iframe');
    control.src = `http://127.0.0.1:${location.port}/control.html`;
    control.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:1px;border:0;opacity:0;pointer-events:none';
    document.documentElement.append(control);
  });
})();
