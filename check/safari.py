"""Saves and restores a copy in Safari of the booted simulator."""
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
T = json.load(open("app/lib/l10n/app_ru.arb"))
COPY = open("app/test/data/export/copies/v2.json").read()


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
    subprocess.run(["sips", "-Z", "1000", "-s", "formatOptions", "60", f"{name}.jpg"], check=True, capture_output=True)
    with open(f"{name}.jpg", "rb") as file:
        text = base64.b64encode(file.read()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(text), 4000):
        print(text[i : i + 4000])
    print("IMAGE>>>", flush=True)


for attempt in range(5):  # Safari of a cold simulator can take too long.
    try:
        session = call("POST", "/session", {"capabilities": {"alwaysMatch": {
            "browserName": "Safari", "platformName": "iOS", "safari:useSimulator": True, "safari:deviceUDID": UDID}}}, 300)
        break
    except RuntimeError as error:
        print("no session yet:", str(error)[:200], flush=True)
        time.sleep(10)
base = f"/session/{session['sessionId']}"
call("POST", f"{base}/timeouts", {"script": 30000, "pageLoad": 120000})


def js(script, *args):
    return call("POST", f"{base}/execute/sync", {"script": script, "args": list(args)})


def state():
    print("said", js("return window.said"))
    print("page", js("""const gl = document.createElement('canvas').getContext('webgl2');
        const info = gl && gl.getExtension('WEBGL_debug_renderer_info');
        return {gl: !!gl, renderer: gl && gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER), isolated: crossOriginIsolated,
            loading: !!document.querySelector('#loading'), canvases: document.querySelectorAll('canvas').length, state: document.visibilityState,
            flutter: !!document.querySelector('flutter-view'), nodes: document.querySelectorAll('flt-semantics').length}"""))
    print("loaded", js("""return performance.getEntriesByType('resource')
        .map((e) => [e.name.replace(location.origin, ''), Math.round(e.startTime), Math.round(e.duration), e.decodedBodySize].join(' '))"""), flush=True)


def ready():
    for _ in range(60):
        if js("return !!document.querySelector('flt-semantics-placeholder, flt-semantics')"):
            break
        time.sleep(1)
    else:
        raise RuntimeError("the app did not start")
    time.sleep(3)
    js("""const p = document.querySelector('flt-semantics-placeholder'); if (!p) return;
        const r = p.getBoundingClientRect();
        p.dispatchEvent(new MouseEvent('click', {bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2}));""")
    for i in range(150):
        if len(texts()) > 60:
            print("opened after", i, "s more", flush=True)
            break
        time.sleep(1)
    else:
        state()
        shot("never-opened")
    touch("Close", quiet=True)


def texts():
    return " | ".join(js("""return [...document.querySelectorAll('flt-semantics')].filter((e) => !e.querySelector('flt-semantics'))
        .map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim()).filter(Boolean)""")).replace("\n", " ")


FIND = """const e = [...document.querySelectorAll('flt-semantics')]
    .filter((e) => (e.getAttribute('aria-label') || e.textContent || '').trim() === arguments[0]).pop();"""


def press(label, tap=False):
    """tap: the way a finger does it, so that the browser lets the page share."""
    for _ in range(12):
        box = js(FIND + "if (!e) return null; const r = e.getBoundingClientRect(); return [r.top, r.bottom, innerHeight];", label)
        if box and box[0] > 60 and box[1] < box[2] - 110:
            break
        js("""const v = document.querySelector('flutter-view') || document.body;
            v.dispatchEvent(new WheelEvent('wheel', {deltaY: 260, bubbles: true, cancelable: true, clientX: 200, clientY: 400}));""")
        time.sleep(0.8)
    else:
        print("not found:", label, "|", texts()[:900], flush=True)
        shot("not-found")
    if tap:
        element = js(FIND + "return e;", label)
        call("POST", f"{base}/element/{list(element.values())[0]}/click", {})
    else:
        js(FIND + "e.click();", label)
    print("press", label, flush=True)
    time.sleep(2)


def idb(*args):
    try:
        out = subprocess.run(["idb/bin/idb", *args, "--udid", UDID], capture_output=True, timeout=60)
        return out.stdout.decode() or "ERROR " + out.stderr.decode()[-400:]
    except Exception as error:
        return f"ERROR {error}"


def screen():
    """Everything on the screen of the phone, not only the page."""
    out = idb("ui", "describe-all")
    try:
        return [(e.get("AXLabel") or "", e["frame"]) for e in json.loads(out)]
    except Exception:
        print("idb:", out[:400])
        return []


def touch(label, quiet=False):
    for name, frame in screen():
        if label in name:
            print("touch", name, idb("ui", "tap", str(int(frame["x"] + frame["width"] / 2)), str(int(frame["y"] + frame["height"] / 2)))[:200], flush=True)
            time.sleep(3)
            return True
    if quiet:
        return False
    print("no", label, "among", [n for n, _ in screen()][:80], flush=True)
    return False


def settings():
    if js("return location.href").rstrip("/").endswith("settings"):
        print("already in the settings")
    else:
        press(T["settingsTitle"])


WATCH = """window.log = [];
    const share = navigator.share.bind(navigator), can = navigator.canShare.bind(navigator);
    navigator.canShare = (d) => { const a = can(d); log.push(['can', a]); return a; };
    navigator.share = (d) => { const f = d.files[0]; window.file = f;
        log.push(['share', f.name, f.type, f.size, navigator.userActivation?.isActive]);
        const p = share(d); p.then(() => log.push('shared'), (e) => log.push(e.name + ': ' + e.message)); return p; };"""

call("POST", f"{base}/url", {"url": URL})
ready()
print("agent", js("return navigator.userAgent"))
press(T["emptyAddExamples"])
time.sleep(3)
settings()
touch("Close", quiet=True)
js(WATCH)
press(T["settingsBackup"], tap=True)
time.sleep(3)
shot("i1-share")
print("log", js("return window.log"), flush=True)
print("screen", [n for n, _ in screen()][:80], flush=True)
if touch("Save to Files") or touch("Сохранить в"):
    shot("i2-files")
    touch("Save")
    shot("i3-saved")
    print("log", js("return window.log"), "|", texts()[:900], flush=True)

call("POST", f"{base}/refresh", {})
ready()
settings()
js(WATCH)
press(T["settingsExport"], tap=True)
time.sleep(3)
shot("i4-excel")
print("log", js("return window.log"), flush=True)

# A phone with nothing on it.
call("POST", f"{base}/url", {"url": URL.replace("localhost", "127.0.0.1")})
ready()
settings()
press(T["settingsRestore"], tap=True)
time.sleep(3)
shot("i5-picker")
print("screen", [n for n, _ in screen()][:80], flush=True)
if touch("Choose File") or touch("Выбрать"):
    shot("i6-choose")
    print("screen", [n for n, _ in screen()][:80], flush=True)
    if touch("mal-esebi"):
        touch("Open")
        shot("i7-chosen")
        print("texts", texts()[:900], flush=True)

call("POST", f"{base}/refresh", {})
ready()
settings()
js("""const text = arguments[0];
    HTMLInputElement.prototype.click = function () {
        const t = new DataTransfer(); t.items.add(new File([text], 'mal-esebi-2026-12-26.json', {type: 'application/json'}));
        this.files = t.files; this.dispatchEvent(new Event('change', {bubbles: true})); };""", COPY)
press(T["settingsRestore"])
print("question", texts()[:900], flush=True)
shot("i8-question")
press(T["settingsRestoreAction"])
print("restored", texts()[:900], flush=True)
shot("i9-restored")
call("POST", f"{base}/refresh", {})
ready()
press(T["tabHerd"])
print("herd", texts()[:900], flush=True)
print("at", js("return location.href"))
call("DELETE", base)
