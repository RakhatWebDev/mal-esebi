"""serve.py <dir> <port>: static files with the headers of the real site, and
a spy that tells what the page and its workers do."""
import functools
import http.server
import sys

PAGE = """<script>
window.said = []; window.t0 = performance.now();
window.say = (...a) => said.push(Math.round(performance.now()) + ' ' + a.map(String).join(' ').slice(0, 400));
new BroadcastChannel('spy').onmessage = (e) => say('worker', e.data);
for (const kind of ['log', 'warn', 'error', 'info', 'debug']) {
  const old = console[kind]; console[kind] = (...a) => { say(kind, ...a); old.apply(console, a); };
}
addEventListener('error', (e) => say('error event', e.message || e.target?.src), true);
addEventListener('unhandledrejection', (e) => say('rejection', e.reason?.stack || e.reason));
for (const name of ['Worker', 'SharedWorker']) {
  const Old = window[name]; if (!Old) { say('no', name); continue; }
  window[name] = class extends Old { constructor(...a) { say('new', name, a[0]); super(...a); this.addEventListener('error', (e) => say(name, 'failed', e.message)); } };
}
</script>"""
BOTH = """(() => {
const say = self.window ? window.say : ((c) => (...a) => c.postMessage(self.constructor.name + ' ' + a.join(' ').slice(0, 400)))(new BroadcastChannel('spy'));
say('starts');
const wrap = (object, method, label) => { const old = object?.[method]; if (!old) return say('no', label);
  object[method] = function (...a) { const what = label + ' ' + (typeof a[0] === 'string' ? a[0] : a[0]?.url || ''); say('>', what);
    const r = old.apply(this, a); if (r && r.then) r.then(() => say('<', what), (e) => say('x', what, e)); 
    else if (r && 'onsuccess' in r) { r.addEventListener('success', () => say('<', what)); r.addEventListener('error', () => say('x', what, r.error)); r.addEventListener('blocked', () => say('blocked', what)); }
    return r; }; };
wrap(self, 'fetch', 'fetch'); wrap(self.StorageManager?.prototype, 'getDirectory', 'getDirectory');
wrap(self.LockManager?.prototype, 'request', 'lock'); wrap(self.IDBFactory?.prototype, 'open', 'indexedDB.open'); wrap(self.IDBFactory?.prototype, 'deleteDatabase', 'indexedDB.delete');
wrap(self.FileSystemFileHandle?.prototype, 'createSyncAccessHandle', 'createSyncAccessHandle'); wrap(self.FileSystemDirectoryHandle?.prototype, 'getFileHandle', 'getFileHandle');
wrap(self.FileSystemDirectoryHandle?.prototype, 'getDirectoryHandle', 'getDirectoryHandle'); wrap(self.FileSystemDirectoryHandle?.prototype, 'removeEntry', 'removeEntry');
wrap(WebAssembly, 'instantiateStreaming', 'instantiateStreaming'); wrap(WebAssembly, 'instantiate', 'instantiate');
if (!self.window) { self.addEventListener('error', (e) => say('error', e.message)); self.addEventListener('unhandledrejection', (e) => say('rejection', e.reason)); }
})();
"""


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        path = self.path.split("?")[0]
        if path in ("/", "/index.html"):
            with open(self.directory + "/index.html") as file:
                self.answer("text/html", file.read().replace("<head>", "<head>" + PAGE + "<script>" + BOTH + "</script>", 1))
        elif path == "/drift_worker.js":
            with open(self.directory + path) as file:
                self.answer("text/javascript", BOTH + file.read())
        else:
            super().do_GET()

    def answer(self, kind, text):
        body = text.encode()
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


handler = functools.partial(Handler, directory=sys.argv[1])
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), handler).serve_forever()
