"""Scans a drawn tag with the camera of the booted emulator."""
import base64
import json
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

APP = "kz.malesebi.app"
T = json.load(open("app/lib/l10n/app_ru.arb"))


def adb(*args, check=True, text=True):
    result = subprocess.run(["adb", *args], capture_output=True, timeout=180)
    if check and result.returncode:
        raise RuntimeError(f"{args}: {result.stderr.decode()[:300]} {result.stdout.decode()[:300]}")
    return result.stdout.decode(errors="replace") if text else result.stdout


def shell(command, **options):
    return adb("shell", command, **options)


def shot(name):
    data = adb("exec-out", "screencap", "-p", text=False)
    open(f"{name}.png", "wb").write(data)
    from PIL import Image
    picture = Image.open(f"{name}.png").convert("RGB")
    picture.thumbnail((1000, 1000))
    picture.save(f"{name}.jpg", quality=60)
    encoded = base64.b64encode(open(f"{name}.jpg", "rb").read()).decode()
    print(f"<<<IMAGE {name}")
    for i in range(0, len(encoded), 4000):
        print(encoded[i : i + 4000])
    print("IMAGE>>>", flush=True)


def nodes():
    for _ in range(5):
        out = shell("uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; cat /sdcard/ui.xml", check=False)
        try:
            found = []
            for node in ET.fromstring(out[out.index("<") :]).iter("node"):
                label = (node.get("text") or node.get("content-desc") or "").strip()
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
                if label and y2 > y1:
                    found.append((label, (x1 + x2) // 2, (y1 + y2) // 2))
            if found:
                return found
        except (ValueError, ET.ParseError):
            pass
        time.sleep(1)
    return []


def find(label, seconds=20, part=False, scroll=False):
    end = time.time() + seconds
    seen = []
    while time.time() < end:
        seen = nodes()
        for name, x, y in seen:
            # The bar of the app covers what is at the bottom of the list.
            if (name == label or part and label in name) and not (scroll and y > 2000):
                return x, y
        if scroll:
            shell("input swipe 540 1700 540 1100 400")
        time.sleep(0.5)
    print("on the screen:", " | ".join(n for n, _, _ in seen).replace("\n", " ")[:1500])
    shot("not-found")
    raise RuntimeError(f"no «{label}»")


def tap(label, **options):
    x, y = find(label, **options)
    shell(f"input tap {x} {y}")
    print("tap", label, flush=True)
    time.sleep(1.5)


def start():
    shell(f"monkey -p {APP} -c android.intent.category.LAUNCHER 1", check=False)


def button_after_field():
    """The scan button has only a tooltip, which is not in the dump."""
    for _ in range(10):
        out = shell("uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; cat /sdcard/ui.xml", check=False)
        for tag in re.findall(r"<node[^>]*EditText[^>]*>", out):
            x1, y1, x2, y2 = map(int, re.findall(r"\d+", re.search(r'bounds="([^"]*)"', tag)[1]))
            return 972, (y1 + y2) // 2
        time.sleep(1)
    raise RuntimeError("no field")


def scan():
    x, y = button_after_field()
    global FIELD_Y
    FIELD_Y = y
    shell(f"input tap {x} {y}")
    print("tap the scanner", flush=True)


def camera():
    out = shell("dumpsys media.camera", check=False)
    part = out[out.find("Active Camera Clients") :][:300].replace("\n", " ")
    print("camera:", part, flush=True)
    return "malesebi" in part


def client():
    out = shell("dumpsys media.camera", check=False)
    return "malesebi" in out[out.find("Active Camera Clients") :][:300].split("Allowed user IDs")[0]


def released(what, seconds=20):
    """After how long the phone says that nobody uses the camera."""
    start = time.time()
    while time.time() - start < seconds:
        if not client():
            print(what, "- the camera is off after, s", round(time.time() - start, 1), flush=True)
            return
        time.sleep(0.3)
    print(what, "- THE CAMERA IS STILL ON after, s", seconds, flush=True)


def events():
    out = shell("dumpsys media.camera", check=False)
    print("events:", *[line.strip()[:90] for line in out.splitlines() if "CONNECT device" in line][:8], shell("date").strip(), sep="\n  ", flush=True)


def seen():
    print("seen:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:700], flush=True)


adb("wait-for-device")
for _ in range(120):
    if shell("getprop sys.boot_completed", check=False).strip() == "1":
        break
    time.sleep(2)
print("Android", shell("getprop ro.build.version.release").strip())
adb("install", "-r", sys.argv[1])
print(shell("cmd connectivity airplane-mode enable; cmd connectivity airplane-mode"))
start()
tap(T["emptyAddExamples"], seconds=90)
time.sleep(5)
tap(T["tabHerd"])
time.sleep(2)
shot("b1-herd")

shell(f"pm grant {APP} android.permission.CAMERA")
scan()
find(T["scanNotFound"], 60)
print("on:", client())
shell("input keyevent HOME")
released("HOME", 40)
events()
start()
time.sleep(5)
print("on after return:", client())
for turn in range(2):
    x, y = find(T["cancel"])
    shell(f"input tap {x} {y}")
    released("closing with «Отмена»", 40)
    events()
    shot(f"c{turn}-closed")
    scan()
    find(T["scanNotFound"], 60)
x, y = find(T["cancel"])
shell(f"input tap {x} {y}; sleep 0.7; input tap 972 {FIELD_Y}")
time.sleep(6)
shot("c3-again")
events()
print("on after opening again:", client())
find(T["scanNotFound"], 60)
tap(T["emptyAddOne"])
released("«Добавить»", 40)
events()
