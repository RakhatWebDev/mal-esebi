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


TEXTS = json.load(open("app/lib/l10n/app_ru.arb"))
CAMERA = """
    const picture = new Image(); picture.src = 'data:image/jpeg;base64,%s'; await picture.decode();
    window.asked = []; window.tracks = [];
    MediaDevices.prototype.getUserMedia = async (wanted) => {
        asked.push(JSON.stringify(wanted));
        const canvas = document.createElement('canvas'); canvas.width = 1280; canvas.height = 720;
        const pen = canvas.getContext('2d');
        const draw = () => { pen.drawImage(picture, 0, 0); requestAnimationFrame(draw); }; draw();
        const stream = canvas.captureStream(30); tracks.push(stream.getVideoTracks()[0]); return stream;
    };
    return true;""" % base64.b64encode(open("check/tag.jpg", "rb").read()).decode()


def wait(label, seconds=40):
    start = time.time()
    while time.time() - start < seconds:
        if any(label in text for text in texts()):
            print("see", label, "after, s", round(time.time() - start, 1), flush=True)
            return True
        time.sleep(0.3)
    print("NOT SEEN", label, "|", " | ".join(texts()).replace("\n", " ")[:600], flush=True)
    return False


def tracks():
    return js("return (window.tracks ?? []).map((track) => track.readyState)", False)


def pictures():
    """How many pictures a second Safari tells the page about."""
    return js("""const all = (root) => [...root.querySelectorAll('*')].flatMap((e) => [e, ...(e.shadowRoot ? all(e.shadowRoot) : [])]);
        const video = all(document).filter((e) => e.localName === 'video').pop(); if (!video) return 'no video';
        let n = 0; const next = () => { n++; video.requestVideoFrameCallback(next); }; video.requestVideoFrameCallback(next);
        await new Promise((done) => setTimeout(done, 2000)); return n / 2;""")


call("POST", f"{base}/url", {"url": URL})
ready()
print(js("return {agent: navigator.userAgent, media: !!navigator.mediaDevices}"), flush=True)
press(TEXTS["emptyAddExamples"])
wait(TEXTS["todayExamplesDelete"], 90)
print("worker", js("""const r = await Promise.race([navigator.serviceWorker.ready, new Promise((d) => setTimeout(() => d(null), 25000))]);
    return {active: r?.active?.state, caches: await Promise.all((await caches.keys()).map(async (k) => [k, (await (await caches.open(k)).keys()).length]))};"""), flush=True)
with open("serve.pid") as file:
    subprocess.run(["kill", file.read().strip()], check=True)
time.sleep(1)
call("POST", f"{base}/refresh", {})
ready()
press(TEXTS["tabHerd"])
shot("1-herd")
press(TEXTS["scanTitle"])
time.sleep(3)
shot("2-no-camera")
print("pictures a second of the camera of the simulator:", pictures(), flush=True)
print("without a camera:", " | ".join(texts()).replace("\n", " ")[:600], flush=True)
press(TEXTS["cancel"])
print("fake camera", js(CAMERA), flush=True)
press(TEXTS["scanTitle"])
shot("3-scanner")
wait(TEXTS["scanNotFound"])
shot("4-not-found")
print("tracks", tracks(), js("return asked", False), flush=True)
print("pictures a second:", pictures(), flush=True)
press(TEXTS["emptyAddOne"])
time.sleep(1)
print("tracks after closing", tracks(), flush=True)
print("add:", js("return location.href", False), " | ".join(texts()).replace("\n", " ")[:400], flush=True)
shot("5-add")
press(TEXTS["tabHerd"])
press(TEXTS["scanTitle"])
wait(TEXTS["scanNotFound"])
for turn in range(2):
    call("POST", f"{base}/back", {})
    time.sleep(2)
    print("after the back button:", tracks(), js("return location.href", False), " | ".join(texts()).replace("\n", " ")[:300], flush=True)
shot("6-back")
call("DELETE", base)
