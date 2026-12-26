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

scan()
time.sleep(3)
seen()
shot("b2-question")
for label in ["Don’t allow", "Don't allow"]:
    if any(n == label for n, _, _ in nodes()):
        tap(label)
find(T["cameraNoAccess"])
shot("b3-no-access")
shell("input keyevent HOME")
time.sleep(2)
shell(f"pm grant {APP} android.permission.CAMERA")
start()
start_time = time.time()
time.sleep(1.5)
shot("b4-allowed-in-the-settings")
print("camera is on:", camera(), flush=True)
find(T["scanNotFound"], 60)
print("read after, s", round(time.time() - start_time, 1), flush=True)
seen()
shot("b5-not-found")
shell("input keyevent HOME")
time.sleep(3)
print("camera is on after HOME:", camera(), flush=True)
start()
time.sleep(4)
print("camera is on after return:", camera(), flush=True)
shot("b6-return")
# The next one opens while this one still closes.
x, y = find(T["cancel"])
shell(f"input tap {x} {y}")
time.sleep(0.4)
shell("input tap 972 " + str(FIELD_Y))
time.sleep(3)
shot("b7-again")
print("camera is on after opening again:", camera(), flush=True)
find(T["scanNotFound"], 60)
shell("settings put system accelerometer_rotation 0; settings put system user_rotation 1")
time.sleep(4)
seen()
shot("b8-on-its-side")
shell("settings put system user_rotation 0")
time.sleep(3)
tap(T["emptyAddOne"])
time.sleep(2)
print("camera is on after closing:", camera(), flush=True)
seen()
shot("b9-add")
print(shell("logcat -d -s flutter AndroidRuntime | tail -20", check=False))
