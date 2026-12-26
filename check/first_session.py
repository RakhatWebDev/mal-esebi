"""first_session.py <simulator> <name> <address or folder of the site> <port>: the
scanner is loaded when it is needed. Is it there without a network while the app is
open for the very first time? Its page was loaded without a service worker."""
import functools
import threading
import time

import remote
from remote import FOLDER, PORT, UDID, Handler, has_service_worker, js, ready, simctl, tell
from watched_site import Server, copy_site

SCAN = """return await new Promise((ok) => {
    const reader = new Worker('scan/worker.js');
    reader.onerror = (e) => ok(`ERROR ${e.message ?? 'the worker did not start'}`);
    reader.onmessage = (e) => ok(`works, found ${JSON.stringify(e.data)}`);
    const pixels = new Uint8ClampedArray(64 * 64 * 4).fill(255).buffer;
    reader.postMessage({pixels, width: 64, height: 64}, [pixels]);
    setTimeout(() => ok('NO ANSWER in 15 s'), 15000);
});"""


def scan(title):
    Handler.refused.clear()
    controller = js("return navigator.serviceWorker.controller?.state ?? 'none'", 20)
    tell("RESULT", title, "| the page has a service worker:", controller, "| the scanner", js(SCAN, 30), "| refused:", sorted(set(Handler.refused)))


def try_site(title, port):
    Handler.has_network = True
    simctl("openurl", UDID, f"http://localhost:{port}/?n={title}")
    ready(240)
    if not has_service_worker(120):
        return
    time.sleep(3)
    Handler.has_network = False
    scan(f"{title}, the first time")
    Handler.has_network = True
    js("setTimeout(() => location.reload(), 300); return 1")
    time.sleep(5)
    ready(120)
    Handler.has_network = False
    scan(f"{title}, loaded again")


def claiming():
    """The same site, but its service worker takes the open page, too."""
    folder = copy_site(FOLDER, "claims")
    text = (folder / "service_worker.js").read_text()
    old = "event.waitUntil(clean())"
    assert old in text
    (folder / "service_worker.js").write_text(text.replace(old, "event.waitUntil(clean().then(() => self.clients.claim()))"))
    server = Server(("127.0.0.1", PORT + 1), functools.partial(Handler, directory=str(folder)))
    threading.Thread(target=server.serve_forever, daemon=True).start()


claiming()
for title, port in (("as-it-is", PORT), ("claims", PORT + 1)):
    try:
        try_site(title, port)
    except Exception as error:
        tell("RESULT the check itself failed:", repr(error))
