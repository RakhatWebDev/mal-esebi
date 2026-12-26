// Does what the worker of the database does: starts another one from the same
// script, shares memory with it and opens a file.
if (self.name === 'inner') {
  onmessage = (m) => { new Int32Array(m.data)[0] = 7; postMessage('inner'); };
} else {
  (async () => {
    const inner = new Worker(self.location.href, { name: 'inner' });
    const shared = new SharedArrayBuffer(4);
    const told = await new Promise((ok, no) => {
      inner.onmessage = (m) => ok(m.data);
      inner.onerror = (e) => no(Error('inner worker ' + e.message));
      setTimeout(() => ok('NOTHING from inner'), 90000);
      inner.postMessage(shared);
    });
    const file = await (await navigator.storage.getDirectory()).getFileHandle(`probe-${Math.random()}`, { create: true });
    const access = await file.createSyncAccessHandle();
    access.close();
    postMessage(`${location.protocol} ${told} ${new Int32Array(shared)[0]} file`);
  })().catch((e) => postMessage(`ERROR in the worker ${e?.message ?? e}`));
}
