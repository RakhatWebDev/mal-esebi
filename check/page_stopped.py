"""page_stopped.py <simulator> <old | routes | race | open | apart> <folder, empty>
<port>: does a small page open without a network after iOS stopped its process in
the background?"""
import json
import time

import remote
import small_site
import stacks
import watched_site
from remote import UDID, js, leave, simctl, tell
from small_site import Handler, begin, close_safari, new_page, open_site, page_id, process_of_page, processes, reload, state, stop, stop_process

ALL = ["file", "worker", "blob", "registration"]


def once(title, seconds, only_page=False):
    old = page_id()
    pid = process_of_page() if only_page else None
    leave()
    time.sleep(seconds)
    tell("processes", processes())
    if only_page:
        stop_process(pid)
    else:
        stop("WebContent")
    time.sleep(3)
    at = len(watched_site.lines)
    simctl("launch", UDID, "com.apple.mobilesafari")
    up = new_page(old, 30)
    if not up:
        began = time.time()
        stacks.show()
        up = new_page(old, 65) and f"after {30 + time.time() - began:.0f} s"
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


def files_taken(title):
    """iOS stops the process that reads the files, then the page is loaded again."""
    old = page_id()
    leave()
    stop("Networking")
    time.sleep(3)
    simctl("launch", UDID, "com.apple.mobilesafari")
    time.sleep(3)
    tell("the same page is there:", page_id() == old)
    tell("RESULT", title, "| loaded again:", reload(95), state())


def main():
    if not begin():
        return stacks.show()
    Handler.has_network = False
    tell("loaded again without a network:", reload(), state())
    close_safari()
    old = page_id()
    open_site()
    tell("RESULT opened without a network after Safari was closed:", new_page(old, 95), state())
    files_taken("0 the files were taken")
    once("1 only the page stopped after 5 s", 0, only_page=True)
    once("2 only the page stopped after 35 s", 30, only_page=True)
    once("3 all pages stopped after 5 s", 0)
    once("4 all pages stopped after 35 s", 30)
    Handler.has_network = True
    once("5 with a network", 0)


try:
    main()
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
