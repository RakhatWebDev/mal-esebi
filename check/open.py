"""Opens several builds one after another in Safari of the simulator and says
where each of them stops."""
import base64
import json
import subprocess
import sys
import time
import urllib.error
import urllib.request

UDID, builds = sys.argv[1], sys.argv[2:]
DRIVER = "http://localhost:4444"


def call(method, path, body=None, timeout=200):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(DRIVER + path, data, {"Content-Type": "application/json"}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.load(response)["value"]
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{path}: {error.read().decode()[:400]}") from None


def shot(name):
    subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", "--type=jpeg", f"{name}.jpg"], check=True, capture_output=True)
    subprocess.run(["sips", "-Z", "700", "-s", "formatOptions", "50", f"{name}.jpg"], check=True, capture_output=True)
    text = base64.b64encode(open(f"{name}.jpg", "rb").read()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(text), 4000):
        print(text[i : i + 4000])
    print("IMAGE>>>", flush=True)


def session():
    for attempt in range(5):
        try:
            value = call("POST", "/session", {"capabilities": {"alwaysMatch": {
                "browserName": "Safari", "platformName": "iOS", "safari:useSimulator": True, "safari:deviceUDID": UDID}}}, 300)
            break
        except RuntimeError as error:
            print("no session yet:", str(error)[:200], flush=True)
            time.sleep(10)
    base = f"/session/{value['sessionId']}"
    call("POST", f"{base}/timeouts", {"script": 30000, "pageLoad": 120000})
    return base


def watch(base, name, seconds):
    def js(script):
        return call("POST", f"{base}/execute/sync", {"script": script, "args": []})

    start = time.time()
    opened = False
    while time.time() - start < seconds and not opened:
        opened = js("return !!document.querySelector('flutter-view') && !document.querySelector('#loading')")
        time.sleep(1)
    print(f"== {name}: {'opened' if opened else 'NOT OPENED'} in {time.time() - start:.0f} s; load {subprocess.getoutput('sysctl -n vm.loadavg')}", flush=True)
    said = [line for line in js("return window.said || ['no spy']") if "font" not in line.lower() and "database-journal" not in line and "createSyncAccessHandle" not in line]
    for line in said if not opened else said[:4] + ["..."] + said[-3:]:
        print("   ", line)
    if not opened:
        shot(name.replace(" ", "-"))
    return opened


print("load", subprocess.getoutput("sysctl -n vm.loadavg"))
base = session()
ports = {}
for turn, order in enumerate([builds, builds[::-1]]):
    for name in order:
        port = 8100 + 10 * turn + builds.index(name)
        subprocess.Popen([sys.executable, "check/serve.py", f"builds/{name}", str(port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(1)
        call("POST", f"{base}/url", {"url": f"http://localhost:{port}/"})
        if not watch(base, f"{name} turn {turn + 1}", 90):
            call("POST", f"{base}/refresh", {})
            if not watch(base, f"{name} turn {turn + 1} after reload", 60):
                call("DELETE", base)
                base = session()
                call("POST", f"{base}/url", {"url": f"http://localhost:{port}/"})
                watch(base, f"{name} turn {turn + 1} in a new session", 60)
