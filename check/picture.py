"""picture.py <simulator> <name> <folder with the site> <port>: is the app still on
the screen after iOS stopped the process that draws."""
from remote import *  # noqa: F403


def stop(name):
    """Stops the processes of WebKit with this name, and only them."""
    for line in subprocess.run(["ps", "axo", "pid,command"], capture_output=True, text=True).stdout.splitlines() if UDID else []:
        if f"com.apple.WebKit.{name}" in line and "simruntime" in line:
            tell("stop", name, line.split()[0])
            subprocess.run(["kill", "-9", line.split()[0]])


def look(title):
    tell("RESULT", title, "| pictures lost:", js("return window.losses", 12), "|", is_same())
    shot(title)


began = time.strftime("%Y-%m-%d %H:%M:%S")
simctl("openurl", UDID, f"http://localhost:{PORT}/?n={NAME}")
ready(240)
mark()
js("""window.losses = 0;
    document.querySelector('flt-glass-pane').shadowRoot.addEventListener('webglcontextlost', () => window.losses++, true); return 1""")
time.sleep(5)
look("0-at-first")

stop("GPU")
time.sleep(6)
look("1-lost-while-open")
press("Стадо")
time.sleep(3)
look("2-after-a-tap")

leave()
stop("GPU")
time.sleep(3)
come_back()
look("3-lost-in-the-background")
press("Сегодня")
time.sleep(3)
look("4-after-a-tap")

leave()
time.sleep(40)
come_back()
look("5-after-40-s-in-the-background")

if UDID:
    done = subprocess.run(["xcrun", "simctl", "spawn", UDID, "log", "show", "--start", began, "--style", "compact", "--info", "--predicate",
                           'process CONTAINS "Safari" OR process CONTAINS "WebKit"'], capture_output=True, text=True, timeout=240)
    words = ("gpuprocess", "gpu process", "webgl", "graphicscontextgl", "context lost")
    told = [line[11:19] + line[23:300] for line in done.stdout.splitlines() if any(word in line.lower() for word in words)]
    for line in told[:60]:
        print("   ", line, flush=True)
