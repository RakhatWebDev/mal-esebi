"""remote.py <simulator> <name> <folder with the site> <port>: what is left of the
herd after iOS stopped the process that opens its files. The page is told what to
do by this server, since Safari ends the session of safaridriver with the process."""
import base64
import json
import os
import pathlib
import subprocess
import sys
import time
import urllib.request

import watched_site
from watched_site import lines

UDID, NAME, FOLDER, PORT = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
order, answers = {}, {}


class Handler(watched_site.Handler):
    has_network = True
    refused = []

    def do_GET(self):
        if self.path == "/next":
            return self.reply(json.dumps(order).encode())
        if self.has_network:
            return super().do_GET()
        self.refused.append(self.path)
        self.close_connection = True  # Without an answer.

    def do_POST(self):
        if self.path != "/answer":
            return super().do_POST()
        got = json.loads(self.body())
        if got["id"] == order.get("id"):
            order.clear()
        answers[got["id"]] = got.get("answer")
        self.reply()


told = 0


def tell(*what):
    """A result is seen at once in a status of the commit, the log only at the end."""
    global told
    print(f"== {NAME}:", *what, flush=True)
    if "GITHUB_TOKEN" not in os.environ or not str(what[0]).startswith("RESULT"):
        return
    told += 1
    status = {"state": "success", "context": f"{os.environ.get('SYSTEM')} {NAME} {told:02}", "description": " ".join(map(str, what))[7:146]}
    request = urllib.request.Request(f"https://api.github.com/repos/{os.environ['GITHUB_REPOSITORY']}/statuses/{os.environ['GITHUB_SHA']}",
                                     json.dumps(status).encode(), {"Authorization": "Bearer " + os.environ["GITHUB_TOKEN"]})
    try:
        urllib.request.urlopen(request, timeout=20)
    except OSError as error:
        print("no status:", error, flush=True)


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


def has_service_worker(limit):
    """From the second time the page has its files without a network."""
    began = time.time()
    if js("await navigator.serviceWorker.ready; return 1", limit) == 1:
        tell(f"the service worker is ready after {time.time() - began:.0f} s:", js("return await window.states()"))
        return True
    tell(f"NO SERVICE WORKER after {limit} s:", js("return await window.states()"))
    shot("no-service-worker")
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
    simctl("launch", UDID, "com.apple.MobileAddressBook")
    time.sleep(5)


def come_back():
    simctl("launch", UDID, "com.apple.mobilesafari")
    time.sleep(8)


def why(began):
    """What the system says about pages that were taken down or loaded again."""
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'process CONTAINS "Safari" OR process CONTAINS "WebKit"'], capture_output=True, text=True, timeout=240)
    words = ("invalid message", "terminat", "crash", "didclose", "exited", "message_check", "unresponsive", "reload", "memory limit", "memory use", "jetsam")
    noise = ("backgroundtask", "suddentermination", "canterminate", "webbookmarks", "terminating session", "connection is lost")
    told = [line[:19] + line[23:360] for line in done.stdout.splitlines() if any(word in line.lower() for word in words) and not any(word in line.lower() for word in noise)]
    for line in list(dict.fromkeys(told))[:70]:
        print("   ", line, flush=True)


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


if FOLDER:
    watched_site.serve(FOLDER, PORT, Handler)


def mark():
    js("window.mark = 1; return 1")


def is_same():
    """The mark is gone when the page was loaded again, there is no answer when it is down."""
    answer = js("return window.mark ?? 'loaded again'", 12)
    return "the same page" if answer == 1 else f"NOT the same page: {answer}"


def add_or_delete(title):
    """Whatever is possible now. Tells how long it takes."""
    add = is_there(EXAMPLES, 3)
    began = time.time()
    if add:
        press(EXAMPLES)
        done = is_there(DELETE, 25)
    else:
        press(DELETE)
        is_there("Отмена", 5)
        press(DELETE)
        done = is_there(EXAMPLES, 25)
    same = is_same()
    tell("RESULT", title, "| examples", "added:" if add else "deleted:", done, f"in {time.time() - began:.1f} s |", same)
    if same != "the same page":  # The buttons are to be shown again.
        shot(title.replace(" ", "-"))
        ready(60)
        mark()
    time.sleep(3)
    return done


def before_the_fix():
    """The page goes down. Here is why."""
    began = time.strftime("%Y-%m-%d %H:%M:%S")
    add_or_delete("0 at first")
    mark()
    stop_files()
    time.sleep(3)
    add_or_delete("1 files lost while open")
    time.sleep(12)
    why(began)
    reports()


def lose_in_background(title):
    leave()
    stop_files()
    time.sleep(3)
    come_back()
    tell("back in the app:", is_same())
    add_or_delete(f"{title} lost in the background")
    add_or_delete(f"{title} once more")


def after_the_fix():
    # From the second time the page has its files without a network.
    js("await navigator.serviceWorker.ready; return 1")
    js("setTimeout(() => location.reload(), 300); return 1")
    time.sleep(5)
    ready()
    tell("the page has a service worker:", js("return !!navigator.serviceWorker.controller"))
    mark()
    add_or_delete("0 at first")
    for n in range(1, 4):
        lose_in_background(n)
    for n in range(4, 7):
        stop_files()
        time.sleep(2)
        add_or_delete(f"{n} lost while open")
        add_or_delete(f"{n} once more")
    locks()
    time.sleep(45)
    tell("RESULT after 45 s with nothing to do:", is_same())
    add_or_delete("7 after that")

    Handler.has_network = False
    lose_in_background("8 without a network")
    tell("asked from the network:", Handler.refused)
    before = is_there(EXAMPLES, 3)
    js("setTimeout(() => location.reload(), 300); return 1")
    time.sleep(5)
    ready(60)
    tell("RESULT the same herd after the page is loaded again without a network:", is_there(EXAMPLES if before else DELETE, 10))
    shot("8-without-a-network")
    Handler.has_network = True
    mark()

    # The process is stopped when the first animal is being saved.
    if not is_there(EXAMPLES, 3):
        add_or_delete("9 the herd is empty")
    js("""const {postMessage} = MessagePort.prototype;
        MessagePort.prototype.postMessage = function (...args) {
          if (!JSON.stringify(args[0]).includes('INSERT')) return postMessage.apply(this, args);
          MessagePort.prototype.postMessage = postMessage;
          window.isSaving = true;
          setTimeout(() => postMessage.apply(this, args), 6000);
        }; return 1;""")
    press(EXAMPLES)
    tell("it is saving:", js("return !!window.isSaving"))
    stop_files()
    time.sleep(8)
    leave()
    come_back()
    tell("RESULT 9 lost while saving | says that it is not saved:",
         js("return document.body.innerText.includes('Что-то пошло не так') || [...document.querySelectorAll('flt-announcement-polite, flt-announcement-assertive, flt-semantics')].some((e) => (e.getAttribute('aria-label') || e.textContent || '').includes('Что-то пошло не так'))"), "|", is_same())
    shot("9-lost-while-saving")
    add_or_delete("9 after that")
    locks()


def app():
    began = time.strftime("%Y-%m-%d %H:%M:%S")
    tell("open", f"http://localhost:{PORT}/?n={NAME}")
    simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
    ready(240)
    try:
        before_the_fix() if NAME == "old" else after_the_fix()
    except Exception as error:  # What is known by now must be seen.
        tell("the check itself failed:", repr(error))
    if NAME != "old":
        why(began)
        reports()


if __name__ == "__main__":
    app()
