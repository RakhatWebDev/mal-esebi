"""quiet.py <minutes>: waits until the machine has little to do, else a program of
the simulator needs minutes to start. Tells who is busy."""
import collections
import re
import subprocess
import sys
import time


def run(*what):
    return subprocess.run(what, capture_output=True, text=True).stdout


def load():
    return float(run("sysctl", "-n", "vm.loadavg").split()[1].replace(",", "."))


def seconds(text):
    """The time of the processor, such as 1:02.33 or 01:02:03."""
    days, _, rest = text.rpartition("-")
    total = 0.0
    for part in rest.replace(",", ".").split(":"):
        total = total * 60 + float(part)
    return total + int(days or 0) * 86400


def used():
    """Seconds of the processor by program, the ones of the simulator have a star."""
    found = collections.Counter()
    for line in run("ps", "axo", "pid,time,command").splitlines()[1:]:
        pid, spent, command = line.split(None, 2)
        name = re.split(r" -| \{", command)[0].rsplit("/", 1)[-1][:40]
        found[(pid, ("* " if "simruntime" in command or "CoreSimulator" in command else "  ") + name)] = seconds(spent)
    return found


def main(minutes):
    before, at, end = used(), time.time(), time.time() + minutes * 60
    while True:
        now = load()
        print(f"{time.strftime('%H:%M:%S', time.gmtime())} load {now:.0f}", flush=True)
        if now < 8 or time.time() > end:
            break
        time.sleep(30)
        if time.time() - at > 110:
            after = used()
            spent = collections.Counter()
            for key, value in after.items():
                spent[key[1]] += value - before.get(key, 0)
            took = time.time() - at
            print("    who was busy, % of one processor:", ", ".join(f"{name.strip()} {100 * value / took:.0f}" for name, value in spent.most_common(14)))
            print("   ", run("sysctl", "-n", "vm.swapusage").strip(), "|", len(after), "programs", flush=True)
            before, at = after, time.time()


main(float(sys.argv[1]))
