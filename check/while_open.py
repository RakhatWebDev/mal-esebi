"""while_open.py <simulator> <name> <address or folder of the site> <port>: iOS stops
the process that opens files in the middle of a save, and the app stays open. The
app must say soon that nothing is saved, and the next save must work."""
from remote import *  # noqa: F403

SAYS = """return [document.body.innerText, ...[...document.querySelectorAll('flt-announcement-polite, flt-announcement-assertive, flt-semantics')]
    .map((e) => e.getAttribute('aria-label') || e.textContent || '')].some((text) => text.includes('Что-то пошло не так'))"""

# The first message with an animal waits, so that the process is surely stopped before it.
HOLD = """window.isSaving = false;
    const {postMessage} = MessagePort.prototype;
    MessagePort.prototype.postMessage = function (...args) {
      if (!JSON.stringify(args[0]).includes('INSERT')) return postMessage.apply(this, args);
      MessagePort.prototype.postMessage = postMessage;
      window.isSaving = true;
      setTimeout(() => postMessage.apply(this, args), 6000);
    }; return 1;"""


def answer(other, began, limit=40):
    while time.time() - began < limit:
        if js(SAYS, 8) is True:
            return f"says that it is not saved after {time.time() - began:.1f} s"
        if is_there(other, 0.1):
            return f"saved after {time.time() - began:.1f} s"
    return f"NOTHING in {limit} s"


def again(title):
    """The next try, also when the page was loaded again."""
    if is_same() != "the same page":
        ready(60)
        mark()
    time.sleep(3)
    add_or_delete(title)


def held(n):
    if not is_there(EXAMPLES, 3):
        add_or_delete(f"{n} the herd is empty")
    js(HOLD)
    press(EXAMPLES)
    time.sleep(0.5)
    tell("it is saving:", js("return window.isSaving"))
    stop_files()
    tell("RESULT", n, "lost while saving, the app is open |", answer(DELETE, time.time()), "|", is_same())
    shot(f"{n}-lost-while-saving")
    again(f"{n} the next one")


def natural(n):
    if not is_there(DELETE, 3):
        add_or_delete(f"{n} there are examples")
    press(DELETE)
    is_there("Отмена", 5)
    press(DELETE)
    stop_files()
    tell("RESULT", n, "lost at once after a tap |", answer(EXAMPLES, time.time()), "|", is_same())
    shot(f"{n}-lost-after-a-tap")
    again(f"{n} the next one")


def main():
    tell("open", f"http://localhost:{PORT}/?n={NAME}")
    simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
    ready(240)
    try:
        mark()
        add_or_delete("0 at first")
        for n in (1, 2, 3):
            held(n)
        for n in (4, 5, 6):
            natural(n)
        tell("RESULT nothing to do for 60 s:", time.sleep(60), is_same())
        add_or_delete("7 after that")
    except Exception as error:  # What is known by now must be seen.
        tell("the check itself failed:", repr(error))


if __name__ == "__main__":
    main()
