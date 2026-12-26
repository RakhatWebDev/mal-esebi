"""page_stopped.py <simulator> <old | routes | race> <folder, empty> <port>: does a
small page open without a network after iOS stopped its process in the background?"""
import json
import time

import remote
import small_site
import watched_site
from remote import UDID, js, leave, simctl, tell
from small_site import Handler, begin, close_safari, new_page, open_site, page_id, processes, reload, state, stop

ALL = ["file", "worker", "blob", "registration"]


def once(title, seconds):
    old = page_id()
    leave()
    time.sleep(seconds)
    tell("processes", processes())
    stop("WebContent")
    time.sleep(3)
    at = len(watched_site.lines)
    simctl("launch", UDID, "com.apple.mobilesafari")
    up = new_page(old, 95)
    tell("RESULT", title, "| the page comes up by itself:", up, "| the service worker:", [line for line in watched_site.lines[at:] if line.startswith("SW-")])
    if not up:
        tell("processes", processes())
        remote.shot(title.replace(" ", "-"))
        open_site()
        up = new_page(old, 20)
        tell("RESULT", title, "| when it is opened once more:", up)
    if not up:
        close_safari()
        open_site()
        up = new_page(old, 40)
        tell("RESULT", title, "| after Safari was closed:", up)
    if up:
        tell("      ", title, state(), json.dumps(js(f"return await window.all({json.dumps(ALL)}, 20000)", 30)))


def main():
    if not begin():
        return
    Handler.has_network = False
    tell("loaded again without a network:", reload(), state())
    close_safari()
    old = page_id()
    open_site()
    tell("RESULT opened without a network after Safari was closed:", new_page(old, 95), state())
    once("1 stopped after 5 s", 0)
    once("2 stopped after 35 s", 30)
    if small_site.kind != "old":
        once("3 stopped after 5 s", 0)
        once("4 stopped after 35 s", 30)
    Handler.has_network = True
    once("5 with a network", 0)


try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
