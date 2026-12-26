"""app_stopped.py <simulator> <old | apart> <address or folder of the site> <port>:
does the app open without a network after iOS stopped its page in the background?

old: with the headers of the site. apart: the service worker is sent without
Cross-Origin-Embedder-Policy, so that on iOS 27 it does not live in the process of
the page."""
import json
import subprocess
import sys
import time

import stacks
import watched_site

if sys.argv[2] == "apart":
    send_header = watched_site.Handler.send_header

    def without_policy(self, name, value):
        if not (name == "Cross-Origin-Embedder-Policy" and self.path.startswith("/service_worker.js")):
            send_header(self, name, value)

    watched_site.Handler.send_header = without_policy

import remote  # noqa: E402
from remote import DELETE, EXAMPLES, PORT, UDID, Handler, has_service_worker, is_there, js, leave, press, ready, shot, simctl, tell  # noqa: E402
from remote import lines  # noqa: E402


def processes():
    done = subprocess.run(["ps", "axo", "pcpu,pid,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []
    return sorted(((float(line.split()[0].replace(",", ".")), line.split()[1]) for line in done if "com.apple.WebKit.WebContent" in line and "simruntime" in line), reverse=True)


def process_of_page():
    """The page keeps its process busy for a while."""
    js("setTimeout(() => { for (const end = Date.now() + 5000; Date.now() < end;); }, 100); return 1", 10)
    time.sleep(3.5)
    found = processes()
    tell("how busy the processes are:", found)
    time.sleep(3)
    return [pid for _, pid in found[:1]]


def stop(pids):
    tell("stop", pids)
    for pid in pids:
        subprocess.run(["kill", "-9", pid])


def open_site():
    simctl("openurl", UDID, f"http://localhost:{PORT}/?n={remote.NAME}")


def close_safari():
    simctl("terminate", UDID, "com.apple.mobilesafari")
    time.sleep(3)


def page():
    return js("return performance.timeOrigin", 10)


def comes_up(old, limit):
    """Another page than the one that began at [old], and how long it took."""
    began = time.time()
    while time.time() - began < limit:
        if js(f"return performance.timeOrigin !== {json.dumps(old)} && !!document.querySelector('flt-semantics-placeholder, flt-semantics')", 5) is True:
            return f"in {time.time() - began:.0f} s"
        time.sleep(0.5)
    return None


def herd():
    ready(30)
    return "with the herd" if is_there(DELETE, 8) else "WITHOUT THE HERD"


def told(at):
    """What the service worker says, a file in one word."""
    return " ".join(line.split(" ", 1)[1].replace(" found", "") for line in lines[at:] if line.startswith("SW-"))[:400]


def once(title, seconds, only_page):
    old, at = page(), len(lines)
    Handler.refused.clear()
    pids = process_of_page() if only_page else None
    leave()
    time.sleep(seconds)
    stop(pids if only_page else [pid for _, pid in processes()])
    time.sleep(3)
    simctl("launch", UDID, "com.apple.mobilesafari")
    up = comes_up(old, 30)
    if not up:
        began = time.time()
        stacks.show()
        up = comes_up(old, 65) and f"after {30 + time.time() - began:.0f} s"
    tell("RESULT", title, "| comes up by itself:", up, up and herd(), "| the service worker:", told(at), "| refused:", sorted(set(Handler.refused)))
    if not up:
        shot(title.replace(" ", "-"))
        open_site()
        up = comes_up(old, 30)
        tell("RESULT", title, "| when it is opened once more:", up)
    if not up:
        close_safari()
        open_site()
        up = comes_up(old, 60)
        tell("RESULT", title, "| after Safari was closed:", up, up and herd())


def main():
    Handler.has_network = True
    open_site()
    ready(240)
    if not has_service_worker(90):
        return stacks.show()
    if is_there(EXAMPLES, 10):
        press(EXAMPLES)
    tell("the examples are there:", is_there(DELETE, 30))
    time.sleep(4)
    Handler.has_network = False
    old = page()
    js("setTimeout(() => location.reload(), 200); return 1", 8)
    tell("RESULT loaded again without a network:", comes_up(old, 95), herd())
    old = page()
    close_safari()
    open_site()
    tell("RESULT opened without a network after Safari was closed:", comes_up(old, 95), herd())
    once("1 only the page stopped after 5 s", 0, True)
    once("2 only the page stopped after 35 s", 30, True)
    once("3 all pages stopped after 5 s", 0, False)
    once("4 all pages stopped after 35 s", 30, False)
    Handler.has_network = True
    once("5 all pages stopped, with a network", 0, False)


try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
