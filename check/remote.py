"""remote.py <simulator> <name> <folder with the site> <port>: what is left of the
herd after iOS stopped the process that opens its files. The page is told what to
do by this server, since Safari ends the session of safaridriver with the process."""
import base64
import json
import pathlib
import subprocess
import sys
import time

import watched_site
from watched_site import lines

UDID, NAME, FOLDER, PORT = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
order, answers = {}, {}


class Handler(watched_site.Handler):
    def do_GET(self):
        if self.path != "/next":
            return super().do_GET()
        self.reply(json.dumps(order).encode())

    def do_POST(self):
        if self.path != "/answer":
            return super().do_POST()
        got = json.loads(self.body())
        if got["id"] == order.get("id"):
            order.clear()
        answers[got["id"]] = got.get("answer")
        self.reply()


def tell(*what):
    print(f"== {NAME}:", *what, flush=True)


numbers = iter(range(1, 10**6))


def js(code, limit=40):
    """An order that was lost with a request is given again, so a step must bear it."""
    number = next(numbers)
    order.update(id=number, code=code)
    end = time.time() + limit
    while time.time() < end:
        if number in answers:
            return answers[number]
        time.sleep(0.05)
    order.clear()
    return "NO ANSWER"


def simctl(*what):
    if UDID:
        done = subprocess.run(["xcrun", "simctl", *what], capture_output=True, text=True)
        if done.returncode:
            tell("simctl", *what, "failed:", done.stderr[-300:])


def shot(name):
    if not UDID:
        return
    name = f"{NAME}-{name}"
    simctl("io", UDID, "screenshot", "--type=jpeg", f"{name}.jpg")
    subprocess.run(["sips", "-Z", "900", "-s", "formatOptions", "50", f"{name}.jpg"], check=True, capture_output=True)
    text = base64.b64encode(pathlib.Path(f"{name}.jpg").read_bytes()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(text), 4000):
        print(text[i : i + 4000])
    print("IMAGE>>>", flush=True)


def ready(limit=120):
    end = time.time() + limit
    while time.time() < end:
        if js("return !!document.querySelector('flt-semantics-placeholder, flt-semantics')", 10) is True:
            break
        time.sleep(1)
    else:
        return tell("the app did not start")
    time.sleep(2)
    js("""const p = document.querySelector('flt-semantics-placeholder'); if (!p) return;
        const r = p.getBoundingClientRect();
        p.dispatchEvent(new MouseEvent('click', {bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2}));""")
    for _ in range(40):
        if js("return document.querySelectorAll('flt-semantics').length > 3") is True:
            return
        time.sleep(0.5)
    tell("no buttons are found")


LABELS = """[...document.querySelectorAll('flt-semantics')].map((e) => [e, (e.getAttribute('aria-label') || e.textContent || '').trim()])"""


def press(label):
    found = js(f"""const e = {LABELS}.filter(([e, t]) => t === {json.dumps(label)}).pop();
        if (!e) return false; e[0].click(); return true;""")
    tell("press", label, found)


def is_there(label, seconds=20):
    end = time.time() + seconds
    while time.time() < end:
        if js(f"return {LABELS}.some(([e, t]) => t === {json.dumps(label)})") is True:
            return True
        time.sleep(0.3)
    return False


def locks():
    tell("locks", json.dumps(js("""const q = await navigator.locks.query();
        const short = (l) => l.map((x) => x.name.slice(0, 18) + ' ' + x.clientId.slice(-6));
        return {held: short(q.held), pending: short(q.pending), page: Math.round(performance.timeOrigin) % 1e6};""")))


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
    """What WebKit itself does with a file, without the app."""
    tell("a file by itself,", message, json.dumps(js(f"""{PROBE}
        window.probe ??= new Worker(URL.createObjectURL(new Blob([`(${{work}})()`])));
        return await new Promise((ok) => {{ window.probe.onmessage = (m) => ok(m.data); window.probe.postMessage({json.dumps(message)}); setTimeout(() => ok('no answer in 10 s'), 10000); }});""")))


def stop_files():
    processes = subprocess.run(["ps", "axo", "pid,etime,command"], capture_output=True, text=True).stdout.splitlines()
    found = [line for line in processes if "com.apple.WebKit.Networking" in line and "simruntime" in line]
    for line in found if UDID else []:
        tell("stop", line[:60], "...", line[-60:])
        subprocess.run(["kill", "-9", line.split()[0]])
    if not found:
        tell("no process to stop:", [line for line in processes if "WebKit" in line][:10])


EXAMPLES, DELETE = "Посмотреть на примерах", "Удалить примеры"


def add_examples():
    if is_there(EXAMPLES, 30):
        press(EXAMPLES)
    tell("the examples are there:", is_there(DELETE, 30))
    time.sleep(4)


def delete_examples(title):
    """The dialog has a button with the same words."""
    press(DELETE)
    is_there("Отмена", 5)
    press(DELETE)
    time.sleep(1)
    shot(title)
    done = is_there(EXAMPLES, 8)
    tell("RESULT", title, "| deleted:", done)
    locks()
    return done


def page():
    return js("return performance.timeOrigin")


def leave():
    simctl("launch", UDID, "com.apple.Preferences")
    time.sleep(5)


def come_back():
    simctl("launch", UDID, "com.apple.mobilesafari")
    time.sleep(8)


def why(began):
    """What the system says about pages that were taken down."""
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'process CONTAINS "Safari" OR process CONTAINS "WebKit"'], capture_output=True, text=True, timeout=120)
    words = ("invalid message", "terminat", "crash", "didclose", "exited", "requesttermination", "message_check", "connection is lost", "unresponsive")
    told = [line for line in done.stdout.splitlines() if any(word in line.lower() for word in words)]
    for line in told[-25:]:
        print("   ", line[:420], flush=True)


def reports():
    """The crash reports of the pages, the thread that crashed."""
    for path in sorted(pathlib.Path.home().glob("Library/Logs/DiagnosticReports/*WebContent*"))[-4:]:
        try:
            text = path.read_text()
            body = json.loads(text.split("\n", 1)[1])
            tell("crash report", path.name, json.dumps(body.get("exception")), json.dumps(body.get("termination")), json.dumps(body.get("asi")))
            thread = body["threads"][body.get("faultingThread", 0)]
            print("    thread", thread.get("name"), thread.get("queue"))
            for frame in thread["frames"][:30]:
                image = body["usedImages"][frame["imageIndex"]].get("name")
                print("   ", image, frame.get("symbol"), frame.get("symbolLocation"), flush=True)
        except Exception as error:
            tell("crash report", path.name, error)
    names = [path.name for path in pathlib.Path.home().glob("Library/Logs/DiagnosticReports/*")]
    tell("all reports:", names[-20:])


watched_site.serve(FOLDER, PORT, Handler)


def app():
    tell("open", f"http://localhost:{PORT}/?n={NAME}")
    simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
    ready(240)

    began = time.strftime("%Y-%m-%d %H:%M:%S")
    # As on a phone: the process is stopped while the person is in another app.
    add_examples()
    probe("start")
    locks()
    born = page()
    leave()
    stop_files()
    time.sleep(3)
    come_back()
    tell("RESULT back in the app | loaded again by itself:", abs(page() - born) > 1000)
    ready()
    locks()
    shot("1-back")
    if not delete_examples("2-first-save-after-return"):
        delete_examples("3-second-save-after-return")

    # The same while the app is open.
    js("setTimeout(() => location.reload(), 300)")
    time.sleep(5)
    ready()
    add_examples()
    probe("start")
    born = page()
    stop_files()
    time.sleep(3)
    probe("after the process was stopped")
    if not delete_examples("4-first-save"):
        if not delete_examples("5-second-save"):
            leave()
            come_back()
            tell("RESULT back in the app | loaded again by itself:", abs(page() - born) > 1000)
            ready()
            delete_examples("6-save-after-return")
    why(began)
    reports()


if __name__ == "__main__":
    app()
