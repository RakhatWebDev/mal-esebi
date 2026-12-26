"""Saves a copy in the app on the booted emulator, clears it, restores the copy."""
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
    find(T["emptyAddExamples"], 90)


adb("wait-for-device")
for _ in range(120):
    if shell("getprop sys.boot_completed", check=False).strip() == "1":
        break
    time.sleep(2)
print("Android", shell("getprop ro.build.version.release").strip())
adb("install", "-r", sys.argv[1])
start()
tap(T["emptyAddExamples"])
time.sleep(5)
tap(T["settingsTitle"])
tap(T["settingsBackup"], scroll=True, seconds=60)
time.sleep(4)
shot("a1-share")
print("sheet:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:800], flush=True)
files = shell(f"run-as {APP} find . -name '*.json' -path '*mal-esebi*'").split()
print("shared files:", files)
copy = adb("exec-out", "run-as", APP, "cat", files[0], text=False)
rows = json.loads(copy)["tables"]
print("in the copy:", {name: len(r) for name, r in rows.items()}, flush=True)
shell("input keyevent BACK")
time.sleep(1)
shot("a2-after-share")
print("after:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:900], flush=True)
tap(T["settingsExport"], scroll=True, seconds=60)
time.sleep(4)
print("excel sheet:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:500], flush=True)
print(shell(f"run-as {APP} find . -path '*export*' -type f"))
shell("input keyevent BACK")

name = files[0].rsplit("/", 1)[-1]
open(name, "wb").write(copy)
adb("push", name, f"/sdcard/Download/{name}")
shell(f"pm clear {APP}")
start()
tap(T["settingsTitle"])
tap(T["settingsRestore"], scroll=True, seconds=60)
time.sleep(4)
shot("a3-picker")
print("picker:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:800], flush=True)
if not any(name in label for label, _, _ in nodes()):
    tap("Show roots")
    tap("Downloads")
    time.sleep(2)
    shot("a4-downloads")
tap(name)
find(T["settingsRestoreConfirm"])
shot("a5-confirm")
tap(T["settingsRestoreAction"])
print("restored:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:900], flush=True)
shot("a6-restored")
tap(T["back"], part=True)
print("today:", " | ".join(n for n, _, _ in nodes()).replace("\n", " ")[:900], flush=True)
shot("a7-today")
