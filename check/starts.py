"""starts.py <simulator udid>: opens the present and the new build in turn in
the usual Safari of the simulator and says how long each start takes."""
import re
import subprocess
import sys
import time

udid = sys.argv[1]
ports = {"main": 8127, "new": 8128}


def simulator(*command):
    done = subprocess.run(["xcrun", "simctl", *command], capture_output=True, text=True, timeout=180)
    if done.returncode:
        print(command[0], done.returncode, done.stderr[-300:], flush=True)


def lines(name, n):
    return [line for line in open(f"{name}.log") if re.search(rf"\] {n}-", line)]


def open_app(name, n, limit=90):
    began = time.time()
    simulator("openurl", udid, f"http://localhost:{ports[name]}/?n={n}")
    while time.time() - began < limit and not any("STARTED" in line for line in lines(name, n)):
        time.sleep(0.3)
    seen = lines(name, n)
    started = next((line for line in seen if "STARTED" in line), None)
    opened = next((line for line in seen if " OPEN " in line), None)
    at = lambda line: int(line.split("] ")[1].split(" ")[1])
    print(f"== {name} {n}:", f"first frame {at(started) - at(opened)} ms after the page" if started else f"did NOT start in {limit} s", flush=True)


for n in range(1, 7):
    for name in ports:
        open_app(name, n)
        time.sleep(5)
        simulator("terminate", udid, "com.apple.mobilesafari")
        time.sleep(1)
# The second run checks the final code of the pull request.
