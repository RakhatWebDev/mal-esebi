"""raw.py <simulator> <folder with the site> <port>: which use of a file takes the
page down after iOS stopped the process that opens files, without the app."""
import sys

sys.argv.insert(2, "raw")
from remote import *  # noqa: E402,F403  The page takes orders from the same server.

WORKER = """
    const work = () => {
      const say = async (what) => { try { return String(await what()); } catch (e) { return String(e); } };
      let root, folder, file, access;
      const steps = {
        async start(open) {
          root = await navigator.storage.getDirectory();
          folder = await root.getDirectoryHandle('raw', {create: true});
          file = await folder.getFileHandle(open ? 'open' : 'closed', {create: true});
          access = await file.createSyncAccessHandle();
          access.write(new Uint8Array(4096), {at: 0});
          if (!open) { access.close(); access = null; }
          return 'started';
        },
        sync: async (n) => { const all = []; for (let i = 0; i < n; i++) all.push(await say(async () => { const h = await file.createSyncAccessHandle(); h.close(); return 'opened'; })); return all.join(', '); },
        find: () => folder.getFileHandle('other').then(() => 'found'),
        create: () => folder.getFileHandle('new', {create: true}).then(() => 'created'),
        remove: () => folder.removeEntry('new').then(() => 'removed'),
        size: async () => access.getSize(),
        read: async () => access.read(new Uint8Array(16), {at: 0}),
        write: async () => access.write(new Uint8Array(16), {at: 0}),
        grow: async () => access.write(new Uint8Array(1 << 21), {at: 4096}),
        flush: async () => access.flush(),
        truncate: async () => access.truncate(0),
        close: async () => access.close(),
        again: async () => { const r = await navigator.storage.getDirectory(); const f = await (await r.getDirectoryHandle('raw')).getFileHandle('closed'); const h = await f.createSyncAccessHandle(); h.close(); return 'opened'; },
      };
      onmessage = async (m) => postMessage(await say(() => steps[m.data[0]](m.data[1])));
    };
    const nest = () => { const inner = new Worker(URL.createObjectURL(new Blob(['(WORK)()']))); inner.onmessage = (m) => postMessage(m.data); onmessage = (m) => inner.postMessage(m.data); };
    window.step ??= (...message) => new Promise((ok) => { window.worker.onmessage = (m) => ok(m.data); window.worker.postMessage(message); setTimeout(() => ok('no answer in 8 s'), 8000); });
    window.startWorker ??= (nested) => {
      const plain = String(work);
      const code = nested ? '(' + String(nest).replace("'(WORK)()'", () => JSON.stringify('(' + plain + ')()')) + ')()' : '(' + plain + ')()';
      window.worker = new Worker(URL.createObjectURL(new Blob([code])));
    };
"""
MAIN = """
    const say = async (what) => { try { return String(await what()); } catch (e) { return String(e); } };
"""


def begin(name):
    """A new page, so that one case does not spoil the next one."""
    if UDID:
        simctl("terminate", UDID, "com.apple.mobilesafari")
        time.sleep(1)
        simctl("openurl", UDID, f"http://localhost:{PORT}/raw.html?n={name}")
    else:
        js(f"setTimeout(() => {{ location.href = '/raw.html?n={name}'; }}, 50)")
    end = time.time() + 60
    while time.time() < end:
        if js("return location.search", 5) == f"?n={name}":
            break
        time.sleep(0.5)
    js("window.mark = 1; return 1")


def is_alive():
    """The mark is gone when the page was taken down and loaded again."""
    mark = js("return window.mark ?? 'loaded again'", 12)
    return "alive" if mark == 1 else f"DOWN ({mark})"


def case(name, prepare, steps):
    """After a step that takes the page down the rest is done in a new page."""
    while steps:
        begin(name)
        began = time.strftime("%Y-%m-%d %H:%M:%S")
        tell(name, "start:", js(prepare))
        time.sleep(1)
        stop_files()
        time.sleep(2)
        while steps:
            title, code = steps.pop(0)
            answer, state = js(code, 15), is_alive()
            tell(name, title, "->", answer, "|", state)
            if state != "alive":
                why(began)
                break


def in_worker(*names):
    return [(name, f"{WORKER} return await window.step('{name}', 6);") for name in names]


if __name__ == "__main__":
    simctl("openurl", UDID, f"http://localhost:{PORT}/raw.html?n=first")
    js("return 1", 120)
    case("main", MAIN + """
        window.root = await navigator.storage.getDirectory();
        window.folder = await root.getDirectoryHandle('raw', {create: true});
        window.file = await folder.getFileHandle('main', {create: true});
        const began = performance.now(); for (let i = 0; i < 50; i++) await root.getDirectoryHandle('raw');
        return 'ms for a look at a folder: ' + (performance.now() - began) / 50;""", [
        ("folder in the root", MAIN + "return await say(() => root.getDirectoryHandle('raw'));"),
        ("file in a folder", MAIN + "return await say(() => folder.getFileHandle('main'));"),
        ("read a file", MAIN + "return await say(() => file.getFile());"),
        ("the root again", MAIN + "return await say(async () => (await navigator.storage.getDirectory()).getDirectoryHandle('raw'));"),
        ("the old folder after that", MAIN + "return await say(() => folder.getFileHandle('main'));"),
    ])
    case("closed", f"{WORKER} window.startWorker(false); return await window.step('start', false);", in_worker("sync", "find", "create", "remove", "again", "sync"))
    case("nested", f"{WORKER} window.startWorker(true); return await window.step('start', false);", in_worker("sync", "find", "create", "remove", "again", "sync"))
    case("open", f"{WORKER} window.startWorker(false); return await window.step('start', true);", in_worker("size", "read", "write", "flush", "grow", "truncate", "close", "sync", "again"))
    case("open-nested", f"{WORKER} window.startWorker(true); return await window.step('start', true);", in_worker("size", "read", "write", "flush", "grow", "truncate", "close", "sync", "again"))
    # What the app could do about it: leave the old worker alone or stop it, and start another.
    another = f"{WORKER} window.startWorker(true); return await window.step('start', false);"
    case("another-worker", f"{WORKER} window.startWorker(true); return await window.step('start', true);", [
        ("another worker, the old one is left alone", another), *in_worker("sync", "create", "remove")])
    case("stopped-worker", f"{WORKER} window.startWorker(true); return await window.step('start', true);", [
        ("stop the old worker", "window.worker.terminate(); return 'stopped';"),
        ("another worker", another), *in_worker("sync", "create", "remove")])
    case("open-then-reload", f"{WORKER} window.startWorker(true); return await window.step('start', true);", [
        ("load the page again", "setTimeout(() => location.reload(), 50); return 'loading';")])
    reports()
