"""page_stopped.py <simulator> <port> <events | routes>: does a small page open
without a network after iOS stopped its process in the background? With the service
worker of the app (events), or with one that also tells the browser to take the
files from the cache by itself (routes)."""
import base64
import functools
import hashlib
import json
import pathlib
import subprocess
import sys
import tempfile
import threading
import time

KIND = sys.argv[3]
sys.argv = [sys.argv[0], sys.argv[1], KIND, "", sys.argv[2]]
import remote  # noqa: E402
import watched_site  # noqa: E402
from remote import PORT, UDID, come_back, js, leave, simctl, tell  # noqa: E402

HERE = pathlib.Path(__file__).parent
site = pathlib.Path(tempfile.mkdtemp())
for name in ("index.html", "w.js", "a.txt"):
    text = (HERE / "plain" / name).read_text().replace("/* remote.js */", (HERE / "remote.js").read_text())
    (site / name).write_text(text)
files = {name: "sha256-" + base64.b64encode(hashlib.sha256((site / name).read_bytes()).digest()).decode() for name in ("index.html", "w.js", "a.txt")}
worker = (HERE.parent / "app/web/service_worker.js").read_text().replace("const files = {};", f"const files = {json.dumps(files)};")
worker = watched_site.telling(worker)
if KIND == "routes":
    worker += """
self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open('plain');
    for (const [path, file] of [['/', 'index.html'], ['/w.js', 'w.js'], ['/a.txt', 'a.txt']]) {
      await cache.put(path, await fetch(file, {cache: 'no-cache'}));
      try { await event.addRoutes({condition: {urlPattern: path}, source: {cacheName: 'plain'}}); say('route for', path); } catch (e) { say('no route:', e); }
    }
  })());
});
"""
(site / "service_worker.js").write_text(worker)


class Handler(remote.Handler):
    def do_GET(self):
        if self.path != "/next" and not Handler.has_network:
            print(f"[{time.time() - watched_site.began:6.1f}] refused {self.path}", flush=True)
        super().do_GET()


server = watched_site.Server(("127.0.0.1", PORT), functools.partial(Handler, directory=str(site)))
threading.Thread(target=server.serve_forever, daemon=True).start()
ALL = ["file", "worker", "cache", "blob", "registration"]


def processes():
    done = subprocess.run(["ps", "axo", "pid,etime,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []
    return [line.split()[:2] + [line.split("com.apple.WebKit.")[1].split()[0].split("/")[0]] for line in done if "com.apple.WebKit." in line and "simruntime" in line]


def stop(name):
    for pid, _, kind in processes():
        if kind.startswith(name):
            tell("stop", kind, pid)
            subprocess.run(["kill", "-9", pid])


def new_page(old, limit):
    """Another page than the one with the id [old]."""
    began = time.time()
    while time.time() - began < limit:
        new = js("return document.readyState === 'complete' ? window.id : null", 5)
        if new not in (old, "NO ANSWER", None):
            return f"in {time.time() - began:.1f} s"
        time.sleep(0.3)
    return None


def once(title, seconds):
    old = js("return window.id", 10)
    leave()
    time.sleep(seconds)
    tell("processes", processes())
    stop("WebContent")
    time.sleep(3)
    at = len(watched_site.lines)
    simctl("launch", UDID, "com.apple.mobilesafari")
    up = new_page(old, 95)
    tell("RESULT", title, "| the page comes up by itself:", up, "| the service worker:", [line for line in watched_site.lines[at:] if line.startswith("SW-")])
    if not up:
        remote.shot(title.replace(" ", "-"))
        simctl("openurl", UDID, f"http://localhost:{PORT}/")
        up = new_page(old, 20)
        tell("RESULT", title, "| when it is opened once more:", up)
    if not up:
        simctl("terminate", UDID, "com.apple.mobilesafari")
        time.sleep(3)
        simctl("openurl", UDID, f"http://localhost:{PORT}/")
        up = new_page(old, 40)
        tell("RESULT", title, "| after Safari was closed:", up)
    if up:
        tell("      ", title, json.dumps(js(f"return await window.all({json.dumps(ALL)}, 20000)", 30)))


def main():
    Handler.has_network = True
    simctl("openurl", UDID, f"http://localhost:{PORT}/")
    if js("return window.id", 200) == "NO ANSWER":
        remote.shot("did-not-open")
        return tell("the page did not open")
    if not remote.has_service_worker(100):
        return
    old = js("return window.id", 10)
    js("setTimeout(() => location.reload(), 100); return 1", 10)
    tell("loaded again with a network:", new_page(old, 60))
    Handler.has_network = False
    old = js("return window.id", 10)
    js("setTimeout(() => location.reload(), 100); return 1", 10)
    tell("loaded again without a network:", new_page(old, 60))
    once("1 stopped after 5 s", 0)
    once("2 stopped after 5 s", 0)
    once("3 stopped after 35 s", 30)
    once("4 stopped after 35 s", 30)


began = time.strftime("%Y-%m-%d %H:%M:%S")
try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
if UDID and KIND == "events":
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'subsystem == "com.apple.WebKit" AND (category == "ServiceWorker" OR eventMessage CONTAINS[c] "serviceworker" OR eventMessage CONTAINS "SWServer" OR eventMessage CONTAINS[c] "RemoteWorker" OR eventMessage CONTAINS "processDidTerminate")'],
                          capture_output=True, text=True, timeout=240)
    for line in done.stdout.splitlines()[:900]:
        print("   ", line[11:23] + line[26:300], flush=True)
