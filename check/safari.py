"""Walks through the app in Safari of the booted simulator, prints what it sees."""
import base64
import json
import subprocess
import sys
import time
import urllib.error
import urllib.request

UDID = sys.argv[1]
URL = "http://localhost:8123/"
DRIVER = "http://localhost:4444"


def call(method, path, body=None, timeout=120):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(DRIVER + path, data, {"Content-Type": "application/json"}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.load(response)["value"]
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{path}: {error.read().decode()[:500]}") from None


def shot(name):
    subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", "--type=jpeg", f"{name}.jpg"], check=True, capture_output=True)
    subprocess.run(["sips", "-Z", "1100", "-s", "formatOptions", "60", f"{name}.jpg"], check=True, capture_output=True)
    with open(f"{name}.jpg", "rb") as file:
        text = base64.b64encode(file.read()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(text), 4000):
        print(text[i : i + 4000])
    print("IMAGE>>>", flush=True)


session = call("POST", "/session", {"capabilities": {"alwaysMatch": {
    "browserName": "Safari", "platformName": "iOS", "safari:useSimulator": True, "safari:deviceUDID": UDID}}}, 300)
print("session", json.dumps(session["capabilities"])[:600], flush=True)
base = f"/session/{session['sessionId']}"
call("POST", f"{base}/timeouts", {"script": 30000, "pageLoad": 120000})


def js(script, wait=True):
    kind = "async" if wait else "sync"
    if wait:
        script = f"const done = arguments[arguments.length - 1]; (async () => {{ {script} }})().then(done, (e) => done('ERROR ' + e));"
    return call("POST", f"{base}/execute/{kind}", {"script": script, "args": []})


def ready():
    for _ in range(60):
        if js("return !!document.querySelector('flt-semantics-placeholder, flt-semantics')", False):
            break
        time.sleep(1)
    else:
        raise RuntimeError("the app did not start")
    time.sleep(3)
    js("""const p = document.querySelector('flt-semantics-placeholder'); if (!p) return;
        const r = p.getBoundingClientRect();
        p.dispatchEvent(new MouseEvent('click', {bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2}));""", False)
    for _ in range(20):
        if js("return document.querySelectorAll('flt-semantics').length > 3", False):
            break
        time.sleep(0.5)


def texts():
    return js("""return [...document.querySelectorAll('flt-semantics')].filter((e) => !e.querySelector('flt-semantics'))
        .map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim()).filter(Boolean)""", False)


def press(label):
    print("press", label, js(f"""const e = [...document.querySelectorAll('flt-semantics')]
        .filter((e) => (e.getAttribute('aria-label') || e.textContent || '').trim() === {json.dumps(label)}).pop();
        if (!e) return false; e.click(); return true;""", False), flush=True)
    time.sleep(2)


start = time.time()
call("POST", f"{base}/url", {"url": URL})
ready()
print("first start, s", round(time.time() - start, 1))
print(js("""const o = {agent: navigator.userAgent, isolated: crossOriginIsolated, width: innerWidth, height: innerHeight,
    opfs: !!navigator.storage?.getDirectory, sharedWorker: typeof SharedWorker, errors: window.__errors};
    const d = document.createElement('div'); d.style.cssText = 'position:fixed;padding:env(safe-area-inset-top) 0 env(safe-area-inset-bottom)';
    document.body.append(d); const s = getComputedStyle(d); o.insets = [s.paddingTop, s.paddingBottom]; d.remove(); return o;"""), flush=True)
shot("1-empty")
print("empty:", " | ".join(texts()).replace("\n", " ")[:300], flush=True)
press("Посмотреть на примерах")
shot("2-examples")
print("examples:", " | ".join(texts()).replace("\n", " ")[:600], flush=True)
print("storage", js("""const o = [], root = await navigator.storage.getDirectory();
    const walk = async (d, p) => { for await (const [n, h] of d.entries()) { if (h.kind === 'directory') await walk(h, p + n + '/'); else o.push(p + n + ' ' + (await h.getFile().catch(() => ({size: 'locked'}))).size); } };
    await walk(root, ''); return {files: o, idb: (await indexedDB.databases()).map((d) => d.name), persisted: await navigator.storage.persisted()};"""), flush=True)
print("worker", js("""const r = await Promise.race([navigator.serviceWorker.ready, new Promise((d) => setTimeout(() => d(null), 25000))]);
    return {active: r?.active?.state, caches: await Promise.all((await caches.keys()).map(async (k) => [k, (await (await caches.open(k)).keys()).length]))};"""), flush=True)
press("Стадо")
print("herd:", js("return location.href", False), " | ".join(texts()).replace("\n", " ")[:400], flush=True)
shot("3-herd")
call("POST", f"{base}/back", {})
time.sleep(2)
print("back:", js("return location.href", False), flush=True)

with open("serve.pid") as file:
    subprocess.run(["kill", file.read().strip()], check=True)
time.sleep(1)
try:
    urllib.request.urlopen(URL, timeout=5)
    print("the server still answers", flush=True)
except urllib.error.URLError as error:
    print("the server is stopped:", error.reason, flush=True)
start = time.time()
call("POST", f"{base}/refresh", {})
ready()
print("without the server, s", round(time.time() - start, 1), "|", " | ".join(texts()).replace("\n", " ")[:600], flush=True)
shot("4-offline")
press("Стадо")
print("herd:", js("return location.href", False), " | ".join(texts()).replace("\n", " ")[:400], flush=True)
call("DELETE", base)
