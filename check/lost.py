"""lost.py <simulator> <name> <address>: saves, stops the process with the files, saves again."""
import base64
import json
import subprocess
import sys
import time
import urllib.error
import urllib.request

UDID, NAME, URL = sys.argv[1:4]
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
    name = f"{NAME}-{name}"
    subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", "--type=jpeg", f"{name}.jpg"], check=True, capture_output=True)
    subprocess.run(["sips", "-Z", "900", "-s", "formatOptions", "50", f"{name}.jpg"], check=True, capture_output=True)
    with open(f"{name}.jpg", "rb") as file:
        text = base64.b64encode(file.read()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(text), 4000):
        print(text[i : i + 4000])
    print("IMAGE>>>", flush=True)


session = call("POST", "/session", {"capabilities": {"alwaysMatch": {
    "browserName": "Safari", "platformName": "iOS", "safari:useSimulator": True, "safari:deviceUDID": UDID}}}, 300)
print(NAME, "session", json.dumps(session["capabilities"])[:300], flush=True)
base = f"/session/{session['sessionId']}"
call("POST", f"{base}/timeouts", {"script": 30000, "pageLoad": 120000})


def js(script, wait=False):
    if wait:
        script = f"const done = arguments[arguments.length - 1]; (async () => {{ {script} }})().then(done, (e) => done('ERROR ' + e));"
    return call("POST", f"{base}/execute/{'async' if wait else 'sync'}", {"script": script, "args": []})


def ready():
    for _ in range(90):
        if js("return !!document.querySelector('flt-semantics-placeholder, flt-semantics')"):
            break
        time.sleep(1)
    else:
        raise RuntimeError("the app did not start")
    time.sleep(2)
    js("""const p = document.querySelector('flt-semantics-placeholder'); if (!p) return;
        const r = p.getBoundingClientRect();
        p.dispatchEvent(new MouseEvent('click', {bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2}));""")
    for _ in range(40):
        if js("return document.querySelectorAll('flt-semantics').length > 3"):
            return
        time.sleep(0.5)


LABELS = """[...document.querySelectorAll('flt-semantics')].map((e) => [e, (e.getAttribute('aria-label') || e.textContent || '').trim()])"""


def press(label):
    print(NAME, "press", label, js(f"""const e = {LABELS}.filter(([e, t]) => t === {json.dumps(label)}).pop();
        if (!e) return false; e[0].click(); return true;"""), flush=True)


def is_there(label, seconds=20):
    end = time.time() + seconds
    while time.time() < end:
        if js(f"return {LABELS}.some(([e, t]) => t === {json.dumps(label)})"):
            return True
        time.sleep(0.5)
    return False


def tell(title):
    print(NAME, title, json.dumps(js("""const q = await navigator.locks.query();
        const short = (l) => l.map((x) => x.name.slice(0, 18) + ' ' + x.clientId.slice(-6));
        const log = window.log ?? []; window.log = [];
        return {held: short(q.held), pending: short(q.pending), page: Math.round(performance.timeOrigin) % 1e6, name: window.name, log};""", True), ensure_ascii=False)[:1500], flush=True)


def watch():
    """Remembers what the app prints, and in the name of the tab when it is hidden and shown."""
    js("""window.log = [];
        for (const kind of ['log', 'error', 'warn']) { const old = console[kind]; console[kind] = (...x) => { window.log.push(x.join(' ').slice(0, 200)); old.apply(console, x); }; }
        addEventListener('unhandledrejection', (e) => window.log.push('rejection ' + e.reason));
        document.addEventListener('visibilitychange', () => { window.name += ' ' + document.visibilityState + '@' + Math.round(performance.now()); });""")


PROBE = """
    const work = () => {
      let old;
      const say = async (what) => { try { return await what(); } catch (e) { return String(e); } };
      const open = async (file) => { const h = await file.createSyncAccessHandle(); const size = h.getSize(); h.close(); return 'opened, size ' + size; };
      const find = async () => (await navigator.storage.getDirectory()).getFileHandle('probe', {create: true});
      onmessage = async (m) => {
        if (m.data === 'start') old = await find();
        postMessage({old: await say(() => open(old)), again: await say(async () => open(await find()))});
      };
    };
"""


def probe(message):
    print(NAME, "a file by itself,", message, js(f"""{PROBE}
        window.probe ??= new Worker(URL.createObjectURL(new Blob([`(${{work}})()`])));
        return await new Promise((ok) => {{ window.probe.onmessage = (m) => ok(m.data); window.probe.postMessage({json.dumps(message)}); setTimeout(() => ok('no answer in 10 s'), 10000); }});""", True), flush=True)


def stop_files():
    lines = subprocess.run(["ps", "axo", "pid,etime,command"], capture_output=True, text=True).stdout.splitlines()
    found = [line for line in lines if "com.apple.WebKit.Networking" in line and ("Simulator" in line or "simruntime" in line)]
    for line in found:
        print(NAME, "stop", line[:200], flush=True)
        subprocess.run(["kill", "-9", line.split()[0]])
    if not found:
        print(NAME, "no process to stop:", [line for line in lines if "WebKit" in line][:10], flush=True)


EXAMPLES, DELETE = "Посмотреть на примерах", "Удалить примеры"


def delete_examples(title):
    if is_there(EXAMPLES, 1):
        press(EXAMPLES)
        is_there(DELETE, 30)
        time.sleep(4)
    press(DELETE)
    is_there("Отмена", 5)
    press(DELETE)
    time.sleep(1)
    shot(title)
    print(NAME, title, "| deleted:", is_there(EXAMPLES, 8), flush=True)
    tell(title)


call("POST", f"{base}/url", {"url": URL})
ready()
watch()
is_there(EXAMPLES, 30)
press(EXAMPLES)
is_there(DELETE, 30)
time.sleep(4)
probe("start")
tell("before")
stop_files()
time.sleep(3)
probe("after the process was stopped")
delete_examples("1-first-try")
delete_examples("2-second-try")

born = js("return performance.timeOrigin")
subprocess.run(["xcrun", "simctl", "launch", UDID, "com.apple.Preferences"], check=True, capture_output=True)
time.sleep(5)
subprocess.run(["xcrun", "simctl", "launch", UDID, "com.apple.mobilesafari"], check=True, capture_output=True)
time.sleep(6)
print(NAME, "loaded again:", js("return performance.timeOrigin") != born, "| the tab saw:", js("return window.name"), flush=True)
ready()
shot("3-back")
delete_examples("4-after-return")
call("DELETE", base)
