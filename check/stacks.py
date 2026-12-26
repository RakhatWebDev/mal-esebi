"""stacks.py: what the threads of Safari and of its processes wait for."""
import re
import subprocess

NAMES = ("com.apple.WebKit.", "MobileSafari.app/MobileSafari")


def processes():
    done = subprocess.run(["ps", "axo", "pid,etime,stat,command"], capture_output=True, text=True).stdout.splitlines()
    for line in done:
        if "simruntime" in line and any(name in line for name in NAMES):
            pid, age, state, command = line.split(None, 3)
            yield pid, f"{command.split('/')[-1].split()[0]} {age} {state}"


def threads(text):
    """The threads of a sample with their frames, the deepest one is the last."""
    found = []
    for line in text.split("Call graph:")[-1].split("Total number in stack")[0].splitlines():
        if re.match(r"\s+\d+ Thread_", line):
            found.append([line.strip()])
        elif found and line.strip():
            frame = re.sub(r"^[\s+!:|]*\d*\s*", "", line)
            found[-1].append(re.sub(r"\s*\(in ([^)]*)\).*", r"  [\1]", frame))
    return found


def short(frames):
    """Who began and who is at work now, a frame that repeats is there once."""
    once = [frame for i, frame in enumerate(frames) if i == 0 or frame != frames[i - 1]]
    return once if len(once) < 46 else once[:30] + ["..."] + once[-14:]


def show():
    for pid, name in list(processes()):
        done = subprocess.run(["sudo", "sample", pid, "1", "-mayDie", "-file", "/tmp/sample.txt"], capture_output=True, text=True)
        try:
            text = subprocess.run(["sudo", "cat", "/tmp/sample.txt"], capture_output=True, text=True, check=True).stdout
        except subprocess.CalledProcessError:
            print("   ", pid, name, "no sample:", done.stderr[-300:], flush=True)
            continue
        print(f"--- {pid} {name}", flush=True)
        for head, *frames in threads(text):
            ours = [frame for frame in frames if re.search(r"\[(WebKit|WebCore|JavaScriptCore|WebInspector|MobileSafari|Safari)", frame)]
            if not ours and "main-thread" not in head:
                continue
            print("  *", head[:150])
            for frame in short(frames):
                print("       ", frame[:170])
        subprocess.run(["sudo", "rm", "-f", "/tmp/sample.txt"])


if __name__ == "__main__":
    show()
