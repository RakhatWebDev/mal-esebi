"""plain_offline.py <simulator> <port>: what is left to a page of its service
worker, cache and workers after iOS stopped the process that opens files and
makes requests, with a network and without. A small page, not the app."""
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

sys.argv = [sys.argv[0], sys.argv[1], "plain", "", sys.argv[2]]
import remote  # noqa: E402
import watched_site  # noqa: E402
from remote import PORT, UDID, Handler, come_back, js, leave, simctl, tell  # noqa: E402

HERE = pathlib.Path(__file__).parent
site = pathlib.Path(tempfile.mkdtemp())
for name in ("index.html", "w.js", "a.txt"):
    text = (HERE / "plain" / name).read_text().replace("/* remote.js */", (HERE / "remote.js").read_text())
    (site / name).write_text(text)
files = {name: "sha256-" + base64.b64encode(hashlib.sha256((site / name).read_bytes()).digest()).decode() for name in ("index.html", "w.js", "a.txt")}
worker = (HERE.parent / "app/web/service_worker.js").read_text()
assert "const files = {};" in worker
original = worker.replace("const files = {};", f"const files = {json.dumps(files)};")
(site / "service_worker.js").write_text(watched_site.telling(original))
server = watched_site.Server(("127.0.0.1", PORT), functools.partial(Handler, directory=str(site)))
threading.Thread(target=server.serve_forever, daemon=True).start()

ALL = ["file", "worker", "cache", "blob", "registration"]


def stop():
    done = subprocess.run(["ps", "axo", "pid,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []
    for line in done:
        if "com.apple.WebKit.Networking" in line and "simruntime" in line:
            tell("stop", line.split()[0])
            subprocess.run(["kill", "-9", line.split()[0]])


def network(is_there):
    Handler.has_network = is_there
    Handler.refused.clear()


def look(title, names=ALL, limit=85):
    at = len(watched_site.lines)
    answer = js(f"return await window.all({json.dumps(names)}, {limit * 1000})", limit + 15)
    tell("RESULT", title, "|", json.dumps(answer), "| asked in vain:", sorted(set(Handler.refused)),
         "| the service worker:", [line for line in watched_site.lines[at:] if line.startswith("SW-")])
    Handler.refused.clear()


def load_again(title, by="reload"):
    at, began, old = len(watched_site.lines), time.time(), js("return window.id", 10)
    if by == "reload":
        js("setTimeout(() => location.reload(), 100); return 1", 10)
    else:
        simctl("openurl", UDID, f"http://localhost:{PORT}/")
    new = old
    while time.time() - began < 100 and new in (old, "NO ANSWER", None):
        time.sleep(0.3)
        new = js("return document.readyState === 'complete' ? window.id : null", 6)
    up = new not in (old, "NO ANSWER", None)
    tell("RESULT", title, "| the page comes up:", up, f"in {time.time() - began:.1f} s | asked in vain:", sorted(set(Handler.refused)),
         "| the service worker:", [line for line in watched_site.lines[at:] if line.startswith("SW-")])
    Handler.refused.clear()
    return up


def main():
    simctl("openurl", UDID, f"http://localhost:{PORT}/")
    if js("return window.id", 200) == "NO ANSWER":
        remote.shot("did-not-open")
        return tell("the page did not open")
    if not remote.has_service_worker(100):
        # Is it because of what the check has added to it?
        (site / "service_worker.js").write_text(original)
        tell("the one of the app:", js("""for (const r of await navigator.serviceWorker.getRegistrations()) await r.unregister();
            await navigator.serviceWorker.register('service_worker.js?original'); return 1"""))
        if not remote.has_service_worker(60):
            return
    load_again("1 with a network")
    look("1 with a network")
    network(False)
    look("2 without a network")
    load_again("2 without a network")
    look("2 loaded without a network")

    stop()
    time.sleep(2)
    look("3 lost without a network")
    look("3 and taken again", ["claim"], 30)
    load_again("3 lost without a network")
    look("3 loaded after that")

    for n in (4, 5):
        stop()
        time.sleep(2)
        load_again(f"{n} lost without a network, loaded at once")
        look(f"{n} loaded after that", limit=40)

    leave()
    stop()
    time.sleep(4)
    come_back()
    look("6 lost in the background without a network")
    if not load_again("6 lost in the background without a network"):
        load_again("6 opened anew", "open")

    network(True)
    load_again("7 with a network again", "open")
    look("7 with a network again", limit=40)
    stop()
    time.sleep(2)
    look("8 lost with a network")
    network(False)
    look("8 and then without")
    load_again("8 and then without")
    look("8 loaded without a network", limit=40)


began = time.strftime("%Y-%m-%d %H:%M:%S")
try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
if UDID:
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'subsystem == "com.apple.WebKit" AND (category == "ServiceWorker" OR eventMessage CONTAINS[c] "serviceworker" OR eventMessage CONTAINS "SWServer" OR eventMessage CONTAINS "networkProcessConnectionClosed" OR eventMessage CONTAINS "Unresponsive")'],
                          capture_output=True, text=True, timeout=240)
    for line in done.stdout.splitlines()[:420]:
        print("   ", line[11:23] + line[26:300], flush=True)
