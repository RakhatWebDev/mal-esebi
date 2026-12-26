"""small_site.py: a small page with the service worker of the app. The page, the
service worker and the server tell what becomes of them."""
import base64
import functools
import hashlib
import json
import pathlib
import subprocess
import tempfile
import threading
import time

import remote
import watched_site
from remote import PORT, UDID, js, simctl, tell

HERE = pathlib.Path(__file__).parent
site = pathlib.Path(tempfile.mkdtemp())
# old: the service worker of PR 43 answers every request.
# routes: the browser takes the files from the cache by itself.
# race: so it does, but the page comes from the network or from the memory of
# the browser if it is there, else from the service worker.
# open: race, and before the page asks for its files it opens the cache, because
# iOS 27 finds nothing in a cache that nobody opened since Safari was started.
# The browser may show the page from its memory while it asks for a new one.
# apart: old without Cross-Origin-Embedder-Policy, so that on iOS 27 it does not
# live in the process of the page.
# With -late the page registers the service worker 3 s after it was loaded, as the
# app does after its first frame, else at once.
kind, _, when = remote.NAME.partition("-")

SAY = """
const me = 'SW-' + Math.random().toString(36).slice(2, 5);
function say(...all) { fetch('/log', {method: 'POST', body: `${me} ${all.join(' ')}`}).catch(() => {}); }
say('started');
self.addEventListener('install', () => say('install'));
self.addEventListener('activate', () => say('activate'));
self.addEventListener('message', (event) => say('message', event.data));
"""
OWN = "['/next', '/answer', '/log', '/state'].map((path) => ({condition: {urlPattern: path}, source: 'network'}))"


def change(text, old, new):
    assert old in text, old
    return text.replace(old, new, 1)


def service_worker(files):
    text = change((HERE / f"service_worker_{'old' if kind in ('old', 'apart') else 'new'}.js").read_text(), "const files = {};", f"const files = {json.dumps(files)};")
    if kind in ("old", "apart"):
        text = change(text, "  return (await cache.match(key(path))) ?? fetch(request);", "  const found = await cache.match(key(path));\n  say(path, found ? 'found' : 'NOT FOUND');\n  return found ?? fetch(request);")
        # The orders to the page do not keep it awake.
        return text + SAY + f"self.addEventListener('install', (event) => event.waitUntil(event.addRoutes?.({OWN})));\n"
    text = change(text, "  return (await cache.match(address(path))) ?? fetch(request);", "  const found = await cache.match(address(path));\n  say(path, found ? 'found' : 'NOT FOUND');\n  return found ?? fetch(request);")
    text = change(text, "  await event.addRoutes?.([", f"  await event.addRoutes?.([...{OWN},")
    text = change(text, "event.waitUntil(route(event));", "event.waitUntil(route(event).then(() => say(event.addRoutes ? 'has routes' : 'does not know routes'), (e) => say('NO ROUTES', e)));")
    if kind in ("race", "open"):
        text = change(text, "source: {cacheName},", "source: path === 'index.html' ? 'race-network-and-fetch-handler' : {cacheName},")
    return text + SAY


def publish(version):
    """A version of the site where the real one is after a build."""
    text = (HERE / "plain/index.html").read_text().replace("/* remote.js */", (HERE / "remote.js").read_text())
    script = '<script src="version.js"></script>'
    if kind == "open":
        script = '''<script>
const next = () => { const script = document.createElement('script'); script.src = 'version.js'; document.head.append(script); };
caches.keys().then(next, next);
</script>'''
    text = change(text, "<title>plain</title>", f"<title>{version}</title>{script}")
    text = change(text, "navigator.serviceWorker.register('service_worker.js');", """const time = IS_LATE ? new Promise((ok) => addEventListener('load', () => setTimeout(ok, 3000))) : Promise.resolve();
time.then(() => navigator.serviceWorker.register('service_worker.js')).then((registration) => {
  const update = () => { if (!document.hidden) registration.update().catch(() => {}); };
  if (IS_NEW) { registration.active?.postMessage('clean'); update(); }
  document.addEventListener('visibilitychange', update);
});""".replace("IS_NEW", json.dumps(kind not in ("old", "apart"))).replace("IS_LATE", json.dumps(when == "late")))
    content = {"index.html": text, "version.js": f"window.version = '{version}';", "w.js": (HERE / "plain/w.js").read_text(), "a.txt": "a small file\n"}
    for name, text in content.items():
        (site / name).write_text(text)
    files = {name: "sha256-" + base64.b64encode(hashlib.sha256(text.encode()).digest()).decode() for name, text in content.items()}
    (site / "service_worker.js").write_text(service_worker(files))


class Handler(remote.Handler):
    def do_GET(self):
        if self.path != "/next":
            print(f"[{time.time() - watched_site.began:6.1f}] {'asked for' if Handler.has_network else 'refused'} {self.path}", flush=True)
        super().do_GET()

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        if not (kind == "apart" and self.path == "/service_worker.js"):
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        kept = {"race": "public, max-age=31536000", "open": "public, max-age=0, stale-while-revalidate=31536000"}.get(kind)
        self.send_header("Cache-Control", kept if kept and self.path == "/" else "public, max-age=0, must-revalidate")
        super(watched_site.Handler, self).end_headers()


def serve():
    server = watched_site.Server(("127.0.0.1", PORT), functools.partial(Handler, directory=str(site)))
    threading.Thread(target=server.serve_forever, daemon=True).start()


def processes():
    done = subprocess.run(["ps", "axo", "pid,etime,stat,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []
    return [" ".join(line.split()[:3] + [line.split("com.apple.WebKit.")[1].split()[0].split("/")[0]]) for line in done if "com.apple.WebKit." in line and "simruntime" in line]


def process_of_page():
    """The page keeps its process busy for a while."""
    js("setTimeout(() => { for (const end = Date.now() + 5000; Date.now() < end;); }, 100); return 1", 10)
    time.sleep(3.5)
    done = subprocess.run(["ps", "axo", "pcpu,pid,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []
    found = sorted(((float(line.split()[0].replace(",", ".")), line.split()[1]) for line in done if "com.apple.WebKit.WebContent" in line and "simruntime" in line), reverse=True)
    tell("how busy the processes are:", found)
    time.sleep(3)
    return found[0][1] if found else None


def stop_process(pid):
    tell("stop the page only", pid)
    if pid:
        subprocess.run(["kill", "-9", pid])


def stop(name):
    for line in processes():
        pid, _, _, what = line.split()
        if what.startswith(name):
            tell("stop", what, pid)
            subprocess.run(["kill", "-9", pid])


def open_site():
    simctl("openurl", UDID, f"http://localhost:{PORT}/")


def close_safari():
    simctl("terminate", UDID, "com.apple.mobilesafari")
    time.sleep(3)


def page_id():
    return js("return window.id", 10)


def new_page(old, limit):
    """Another page than the one with the id [old], and how long it took."""
    began = time.time()
    while time.time() - began < limit:
        new = js("return document.readyState === 'complete' ? window.id : null", 5)
        if new not in (old, "NO ANSWER", None):
            return f"in {time.time() - began:.1f} s"
        time.sleep(0.3)
    return None


def reload(limit=60):
    old = page_id()
    js("setTimeout(() => location.reload(), 100); return 1", 10)
    return new_page(old, limit)


STATE = """const r = await navigator.serviceWorker.getRegistration();
    const {workerMatchedRouterSource: matched, workerFinalRouterSource: final, transferSize, responseStatus} = performance.getEntriesByType('navigation')[0].toJSON();
    return {page: document.title, files: window.version, address: location.pathname + location.search, 'came by': {matched, final, transferSize, responseStatus},
      controller: !!navigator.serviceWorker.controller, installing: !!r?.installing, waiting: !!r?.waiting, active: r?.active?.state,
      caches: await Promise.all((await caches.keys()).map(async (name) => name.slice(0, 14) + ' ' + (await (await caches.open(name)).keys()).length + ' files'))};"""


def state():
    return json.dumps(js(STATE, 15), ensure_ascii=False)


def begin():
    """Opens the first version and waits until it is there without a network."""
    publish("one")
    serve()
    Handler.has_network = True
    close_safari()
    open_site()
    if page_id_within(200) == "NO ANSWER":
        remote.shot("did-not-open")
        tell("the page did not open")
        return False
    if js("await navigator.serviceWorker.ready; return 1", 100) != 1:
        remote.shot("no-service-worker")
        tell("NO SERVICE WORKER")
        return False
    tell("loaded again with a network:", reload(), state())
    return True


def page_id_within(limit):
    return js("return window.id", limit)
