"""update.py <simulator> home <folder of an old site> <port> <address or folder of the
new site>: an old version of the app is on the home screen, and the site gets a new one.
When does the phone show it, and is the herd still there?"""
import http.server
import sys
import time

import home_screen
from home_screen import APP, PAGE, is_on_home_screen, leave, once, open_app, programs, run, shows_itself, stop
from remote import DELETE, Handler, add_or_delete, has_service_worker, is_same, is_there, js, mark, ready, shot, tell
from watched_site import copy_site


class Site:
    folder = None  # Now served, at first the old one.


def translate_path(self, path):
    self.directory = Site.folder or self.directory
    # The versions are copied in the same second, by its time a file looks unchanged.
    del self.headers["If-Modified-Since"]
    return http.server.SimpleHTTPRequestHandler.translate_path(self, path)


Handler.translate_path = translate_path


def version():
    return js("return window.version", 15)


def saved():
    """The first pages that are saved, the next version has its own."""
    return js("""const cache = await caches.open('app');
        return (await cache.keys()).map((r) => r.url).filter((url) => url.includes('index.html')).join(' ');""", 10)


def comes(before, limit=180):
    """After how long the next version is saved. The app looks for it when it is opened.
    It waits until the page is closed, but not for the very first page: that one was
    loaded without a service worker."""
    began = time.time()
    while time.time() - began < limit:
        if saved() != before and js("return !(await navigator.serviceWorker.getRegistration()).installing", 10) is True:
            return f"after {time.time() - began:.1f} s, {js('return await window.states()', 10)}"
        time.sleep(0.5)
    return f"NOT in {limit} s, {js('return await window.states()', 10)}"


def opened(title, *lost):
    once(title, *lost)
    tell("RESULT", title, "| the version:", version())


def main():
    new, newer = (str(copy_site(sys.argv[5], name)) for name in ("new", "newer"))
    if not is_on_home_screen():
        return
    open_app()
    tell("RESULT opened from the home screen:", shows_itself(120), "| the version:", version())
    ready(60)
    has_service_worker(120)
    add_or_delete("0 at first")
    if not is_there(DELETE, 3):
        add_or_delete("0 the examples must be there")
    mark()

    # The app is open, a person leaves it for a moment and comes back.
    before = saved()
    Site.folder = new
    leave()
    open_app()
    tell("RESULT 1 the app is opened again, the new version is saved", comes(before), "| the version:", version(), "|", is_same())
    add_or_delete("1 a save while it waits")
    add_or_delete("1 one more")
    opened("2 closed and opened", APP)
    Handler.has_network = False
    opened("3 closed and opened without a network", APP)
    Handler.has_network = True

    # The app is closed when the next version comes.
    before = saved()
    leave()
    stop(APP)
    time.sleep(3)
    Site.folder = newer
    open_app()
    tell("RESULT 4 opened after the next version came:", shows_itself(60), "| the version:", version(), "| the next one is saved", comes(before))
    ready(30)
    mark()
    opened("5 the phone stopped the page", PAGE)
    opened("6 closed and opened", APP)


if __name__ == "__main__":
    run(main)
