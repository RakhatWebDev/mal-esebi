"""offline.py <simulator> <folder with the site> <port>: does the app open without
a network after iOS stopped the process that opens files and answers from the
cache. The service worker tells which files it had."""
import sys

sys.argv.insert(2, "off")
from remote import *  # noqa: E402,F403


def machine():
    def run(*what):
        return subprocess.run(what, capture_output=True, text=True).stdout.strip()

    if UDID:
        tell("machine:", run("uptime")[-40:], "|", run("sysctl", "-n", "vm.swapusage"))


def stop(name):
    """Stops the processes of WebKit with this name, and only them."""
    for line in subprocess.run(["ps", "axo", "pid,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []:
        if f"com.apple.WebKit.{name}" in line and "simruntime" in line:
            tell("stop", name, line.split()[0])
            subprocess.run(["kill", "-9", line.split()[0]])


def network(is_there):
    Handler.has_network = is_there
    Handler.refused.clear()


def told(began):
    """What the service worker has told since then."""
    lines_of_worker = [line for line in lines[began:] if line.startswith("SW-")]
    short = {}
    for line in lines_of_worker:
        name, what = line.split(" ", 1)
        words = what.split()
        key = (name, " ".join(words[1:-2]) if words[-1] == "ms" else what)
        short.setdefault(key, []).append(words[-2] if words[-1] == "ms" else "")
    return {f"{name} {what}": len(times) if not times[0] else f"{len(times)} files, up to {max(map(int, times))} ms" for (name, what), times in short.items()}


def load_again(title, how="reload"):
    """The page is opened anew. Does the app come up with the herd?"""
    began, at = time.time(), len(lines)
    js("window.isOld = 1; return 1", 8)
    if how == "reload":
        js("setTimeout(() => location.reload(), 200); return 1", 8)
    else:
        simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
    up = False
    while time.time() - began < 100 and not up:
        up = js("return !window.isOld && !!document.querySelector('flt-semantics-placeholder, flt-semantics')", 7) is True
        time.sleep(0.5)
    took = time.time() - began
    if up:
        ready(30)
    herd = up and (is_there(EXAMPLES, 5) or is_there(DELETE, 2))
    tell("RESULT", title, "| the app comes up:", up, f"in {took:.0f} s | with the herd:", herd, "| the worker:", json.dumps(told(at)), "| refused:", sorted(set(Handler.refused)))
    if not herd:
        shot(title.replace(" ", "-"))
    machine()
    return herd


def save(title):
    at = len(lines)
    mark()
    add_or_delete(title)
    tell("       the worker:", json.dumps(told(at)), "| refused:", sorted(set(Handler.refused)))


def lose(names, away=True):
    if away:
        leave()
    for name in names:
        stop(name)
    time.sleep(3)
    if away:
        come_back()


def start():
    network(True)
    simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
    ready(240)
    if not has_service_worker(300):
        sys.exit("The files are not saved, there is nothing to check.")
    if is_there(EXAMPLES, 5):
        add_or_delete("0 at first")


NETWORK, PAGE = "Networking", "WebContent"
began = time.strftime("%Y-%m-%d %H:%M:%S")
start()
load_again("1 with a network")
network(False)
load_again("2 without a network")
load_again("3 without a network once more")

network(True)
lose([NETWORK])
save("4 lost, with a network")
network(False)
save("5 then without a network")
lose([NETWORK])
save("6 lost without a network")
load_again("7 then the page is loaded again")
load_again("8 and again")

for number in (9, 10):
    lose([NETWORK])
    load_again(f"{number} lost without a network, and the page is loaded again")
for number in (11, 12):
    leave()
    lose([PAGE], away=False)
    come_back()
    load_again(f"{number} the page was stopped", "open")
for number in (13, 14):
    leave()
    lose([PAGE, NETWORK], away=False)
    come_back()
    load_again(f"{number} both were stopped", "open")

# Whatever does not come up without a network: is it better with one?
network(True)
load_again("15 with a network", "open")
network(False)
load_again("16 without a network at last")
if UDID:
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'process CONTAINS "Networking" OR process CONTAINS "Safari"'], capture_output=True, text=True, timeout=300)
    words = ("didnothandle", "did not handle", "timeouttimerfired", "cannothandle", "contextclosed", "some timeouts", "import", "terminat")
    noise = ("backgroundtask", "suddentermination", "canterminate", "terminating session")
    for line in [line[11:19] + line[23:330] for line in done.stdout.splitlines() if any(word in line.lower() for word in words) and not any(word in line.lower() for word in noise)][:140]:
        print("   ", line, flush=True)
