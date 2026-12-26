"""twice.py <simulator> <name> <address or folder of the site> <port>: iOS stops the
process that opens files once more while the app opens them again. The app must
save or say that it did not, and the next save must work."""
from remote import *  # noqa: F403

SAYS = """return [document.body.innerText, ...[...document.querySelectorAll('flt-announcement-polite, flt-announcement-assertive, flt-semantics')]
    .map((e) => e.getAttribute('aria-label') || e.textContent || '')].some((text) => text.includes('Что-то пошло не так'))"""


def once(delay):
    label, other = (EXAMPLES, DELETE) if is_there(EXAMPLES, 3) else (DELETE, EXAMPLES)
    mark()
    leave()
    stop_files()
    time.sleep(3)
    come_back()
    press(label)
    if label == DELETE:
        is_there("Отмена", 5)
        press(DELETE)
    time.sleep(delay)
    stop_files()
    began, answer = time.time(), "NOTHING in 60 s"
    while time.time() - began < 60:
        if is_there(other, 1):
            answer = f"saved after {time.time() - began:.0f} s"
            break
        if js(SAYS, 8) is True:
            answer = f"says that it is not saved after {time.time() - began:.0f} s"
            break
    tell("RESULT", f"lost again after {delay} s |", answer, "|", is_same())
    if answer.startswith("NOTHING"):
        shot(f"lost-again-{delay}")
    time.sleep(3)
    add_or_delete(f"lost again after {delay} s, the next one")


tell("open", f"http://localhost:{PORT}/?n={NAME}")
simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
ready(240)
try:
    mark()
    add_or_delete("0 at first")
    for delay in (0.1, 0.4, 0.8, 1.5, 0.4, 0.8):
        once(delay)
except Exception as error:  # What is known by now must be seen.
    tell("the check itself failed:", repr(error))
