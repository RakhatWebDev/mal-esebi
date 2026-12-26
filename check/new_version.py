"""new_version.py <simulator> <old | routes | race> <folder, empty> <port>: when does
an iPhone take a new version of a small page, and are the old files removed?"""
import time

import small_site
import watched_site
from remote import UDID, js, leave, simctl, tell
from small_site import Handler, begin, close_safari, new_page, open_site, page_id, publish, reload, state, stop


def told(at):
    return [line for line in watched_site.lines[at:] if line.startswith("SW-") and not line.endswith("found")]


def saved(limit=60):
    """The page has been told to look for a new version, now it is waiting."""
    return js("""for (const end = Date.now() + LIMIT; Date.now() < end;) {
        const r = await navigator.serviceWorker.getRegistration();
        if (r?.waiting && !r.installing) return 'saved, it waits';
        await new Promise((ok) => setTimeout(ok, 200));
    } return 'NOT SAVED';""".replace("LIMIT", str(limit * 1000)), limit + 10)


def main():
    if not begin():
        return
    # 1. The app is open, a person leaves it for a while and comes back.
    at = len(watched_site.lines)
    publish("two")
    leave()
    simctl("launch", UDID, "com.apple.mobilesafari")
    tell("1 a new version, the app was left and opened again:", saved())
    tell("RESULT 1 loaded again:", reload(), state(), told(at))
    # 2. The app is closed and opened again, now without a network.
    at = len(watched_site.lines)
    Handler.has_network = False
    old = page_id()
    close_safari()
    open_site()
    tell("RESULT 2 closed and opened without a network:", new_page(old, 95), state(), told(at))
    time.sleep(5)
    tell("       2 a little later:", state(), told(at))
    # 3. The version comes while the app is closed.
    close_safari()
    Handler.has_network = True
    publish("three")
    at = len(watched_site.lines)
    open_site()
    tell("RESULT 3 opened when there is a new version:", new_page(old, 95), state())
    tell("       3 what comes of it:", saved(), state(), told(at))
    # 4. The phone stops the page while a version is waiting.
    at = len(watched_site.lines)
    old = page_id()
    leave()
    stop("WebContent")
    time.sleep(3)
    simctl("launch", UDID, "com.apple.mobilesafari")
    tell("RESULT 4 the page was stopped while a version waited:", new_page(old, 95), state())
    time.sleep(5)
    tell("       4 a little later:", state(), told(at))


try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
