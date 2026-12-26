"""home_screen.py <simulator> home <address or folder of the site> <port>: the app is
put on the home screen and is opened from there, as on the farm. There is no network,
a person closes the app, and iOS stops its processes while it is in the background."""
import re
import subprocess
import time

import stacks
import touches
import watched_site

watched_site.START = "./?n=home"

import remote  # noqa: E402
import while_open  # noqa: E402
from remote import DELETE, EXAMPLES, UDID, Handler, add_or_delete, has_service_worker, is_same, is_there, js, lines, mark, ready, shot, simctl, tell  # noqa: E402
from touches import ask, touch, tree  # noqa: E402

ICON = "Мал есебі"


# The program that shows an app of the home screen, and what works for it.
APP, PAGE, FILES, PICTURE = "webapp", "com.apple.WebKit.WebContent", "com.apple.WebKit.Networking", "com.apple.WebKit.GPU"


def output(*what):
    return subprocess.run(what, capture_output=True, text=True).stdout.splitlines() if UDID else []


def programs(name):
    """The programs of the simulator with this name, by their numbers."""
    if name == APP:
        listed = [line.split("\t") for line in output("xcrun", "simctl", "spawn", UDID, "launchctl", "list") if "UIKitApplication" in line]
        return {pid: label for pid, _, label in listed if re.search("webapp|webclip", label, re.I) and pid.isdigit()}
    return {line.split()[0]: line.split(None, 1)[1][-90:] for line in output("ps", "axo", "pid,etime,command") if "simruntime" in line and name in line}


def stop(name):
    found = programs(name)
    tell("stop", name, found or "NOTHING IS FOUND")
    for pid in found:
        subprocess.run(["kill", "-9", pid])


def open_share_sheet():
    # Once, some seconds after its start, Safari of iOS 26 shows a tip over everything.
    # Until it is closed no button can be touched.
    for _ in range(4):
        touch("xmark.circle.fill", limit=3)
        time.sleep(1)
        if touch("Share", "ShareButton", limit=2):
            return True
        touch("More", "MoreMenuButton", "More Menu", "Page Menu", "PageMenuButton", limit=5)
        time.sleep(2)
        if touch("Share", "ShareButton", limit=5):
            return True
        tree()
        ask(do="swipe up")  # The page moves, and a tip goes away.
        time.sleep(2)
    return False


def put_on_home_screen():
    if not open_share_sheet():
        return False
    time.sleep(4)
    if not touch("Add to Home Screen", limit=5):
        touch("View More", "More", "Edit Actions…", limit=3)
        time.sleep(2)
        ask(do="swipe up")
        time.sleep(2)
        touch("Add to Home Screen", limit=5) or tree()
    time.sleep(4)
    shot("add")
    # It is grey until Safari has read the name of the app.
    is_added = touch("Add", limit=60) or tree()
    time.sleep(5)
    return is_added


def leave():
    ask(do="home")
    time.sleep(5)


def open_app():
    for _ in range(4):
        if touch(ICON, limit=5):
            return
        ask(do="swipe left")
        time.sleep(2)
    shot("no-icon")
    tree()


def shows_itself(limit):
    """Whether the app answers and has its buttons, and after how long."""
    began = time.time()
    while time.time() - began < limit:
        if js("return !document.hidden && !!document.querySelector('flt-semantics-placeholder, flt-semantics')", 5) is True:
            return f"in {time.time() - began:.1f} s"
        time.sleep(0.3)
    return None


def told(at):
    """What the service worker says, a file in one word."""
    return " ".join(line.split(" ", 1)[1].replace(" found", "") for line in lines[at:] if line.startswith("SW-"))[:300]


def once(title, *lost, seconds=5):
    """The app is left, loses this and is opened again."""
    at, before = len(lines), DELETE if is_there(DELETE, 3) else EXAMPLES
    Handler.refused.clear()
    leave()
    time.sleep(seconds)
    for pattern in lost:
        stop(pattern)
    time.sleep(3)
    open_app()
    up = shows_itself(30)
    if not up:
        began = time.time()
        stacks.show()
        up = shows_itself(65) and f"after {30 + time.time() - began:.0f} s"
    page = is_same()
    tell("RESULT", title, "| it is there:", up, "|", page, "| the service worker:", told(at) or "is not asked", "| refused:", sorted(set(Handler.refused)))
    if not up:
        shot(title.replace(" ", "-"))
        leave()
        stop(APP)
        time.sleep(3)
        open_app()
        up = shows_itself(60)
        tell("RESULT", title, "| after it was closed and opened:", up)
    time.sleep(2)
    shot(title.replace(" ", "-"))
    if up and page != "the same page":
        ready(30)
        tell("RESULT", title, "| the same herd is there:", is_there(before, 8), "with animals" if before == DELETE else "empty")
        mark()
    if up:
        add_or_delete(f"{title}, a save")
        add_or_delete(f"{title}, one more")


def is_on_home_screen():
    """The site is opened in Safari and put on the home screen, as a person does it."""
    simctl("openurl", UDID, f"http://localhost:{remote.PORT}/?n=safari")
    ready(240)
    has_service_worker(120)
    if not touches.begin():
        return tell("no fingers")
    time.sleep(5)
    if not put_on_home_screen():
        return tell("RESULT the app was NOT put on the home screen")
    ask(do="home")
    ask(do="use", name="com.apple.springboard")
    time.sleep(3)
    simctl("terminate", UDID, "com.apple.mobilesafari")
    time.sleep(2)
    return True


def main():
    if not is_on_home_screen():
        return
    # Safari has saved the files of the app. Does the home screen have them, too?
    Handler.has_network = False
    open_app()
    tell("RESULT opened from the home screen for the first time, without a network:", shows_itself(25))
    shot("first-without-a-network")
    Handler.has_network = True
    leave()
    stop(APP)
    time.sleep(3)
    open_app()
    tell("RESULT opened from the home screen with a network:", shows_itself(120))
    tell("it runs in", programs(APP), "of", [line.split("\t")[-1] for line in output("xcrun", "simctl", "spawn", UDID, "launchctl", "list") if "UIKitApplication" in line])
    ready(60)
    if not has_service_worker(120):
        stacks.show()
    tell("on the home screen:", js("return [navigator.standalone, crossOriginIsolated, location.href]"))
    add_or_delete("0 at first")
    if not is_there(DELETE, 3):
        add_or_delete("0 the examples must be there")
    mark()

    Handler.has_network = False
    once("1 closed", APP)
    once("2 closed again", APP)
    once("3 the page is lost", PAGE)
    once("4 the page is lost after 35 s", PAGE, seconds=35)
    once("5 the files are lost", FILES)
    once("6 the picture is lost", PICTURE)
    once("7 all is lost", PAGE, FILES, PICTURE)
    once("8 only left", seconds=35)
    while_open.held("9")
    Handler.has_network = True
    once("10 with a network the page is lost", PAGE)
    once("11 with a network closed", APP)


def run(steps):
    try:
        steps()
    except Exception as error:  # What is known by now must be seen.
        tell("the check itself failed:", repr(error))
    ask(do="quit")


if __name__ == "__main__":
    run(main)
