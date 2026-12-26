"""watched_site.py <site url or folder> [<port>]: serves a copy of the web app
with spy.js in it and prints what its pages tell about themselves."""
import base64
import concurrent.futures
import functools
import hashlib
import http.server
import json
import os
import pathlib
import re
import shutil
import sys
import tempfile
import threading
import time
import urllib.request

began = time.time()
lines = []
states = []


def copy_site(source):
    """Its service worker knows all the files."""
    site = pathlib.Path(tempfile.mkdtemp())

    def get(path):
        if source.startswith("http"):
            with urllib.request.urlopen(f"{source}/{path}", timeout=60) as response:
                return response.read()
        return (pathlib.Path(source) / path).read_bytes()

    def copy(path):
        (site / path).parent.mkdir(parents=True, exist_ok=True)
        (site / path).write_bytes(get(path))

    worker = get("service_worker.js").decode()
    files = json.loads(re.search(r"const files = (\{.*?\});", worker, re.S)[1])
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        list(pool.map(copy, files))
        # The home screen shows an icon, it is not needed without a network.
        icons = json.loads((site / "manifest.json").read_text())["icons"]
        list(pool.map(copy, [icon["src"] for icon in icons]))
    for name in ("spy.js", "plain.html", "raw.html"):
        shutil.copy(pathlib.Path(__file__).with_name(name), site / name)
    with open(site / "spy.js", "a") as spy:
        spy.write(pathlib.Path(__file__).with_name("remote.js").read_text())
    if os.environ.get("SLOW_FRAMES"):
        # While there is a cursor the app draws all the time, which is too much
        # for a simulator without a graphics card.
        with open(site / "spy.js", "a") as spy:
            spy.write("(() => { const real = requestAnimationFrame.bind(window);"
                      " window.requestAnimationFrame = (f) => setTimeout(() => real(f), 110); })();\n")

    def change(path, old, new):
        nonlocal worker
        text = (site / path).read_text()
        assert old in text
        text = text.replace(old, new, 1)
        (site / path).write_text(text)
        hashed = "sha256-" + base64.b64encode(hashlib.sha256(text.encode()).digest()).decode()
        worker = worker.replace(files[path], hashed)

    change("index.html", "<head>", '<head><script src="/spy.js"></script>')
    # From the home screen it opens at the weighing, too.
    change("manifest.json", '"start_url": "."', '"start_url": "./?n=h#/weigh"')
    (site / "service_worker.js").write_text(worker)
    print("copied", len(files), "files", flush=True)
    return site


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "public, max-age=0, must-revalidate")
        super().end_headers()

    def body(self):
        return self.rfile.read(int(self.headers["Content-Length"]))

    def reply(self, body=b"{}"):
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        text = self.body().decode()
        for line in text.splitlines():
            lines.append(line)
            print(f"[{time.time() - began:6.1f}] {line}", flush=True)
        if self.path == "/state":  # They may come in another order.
            page, ms, state = text.split(" ", 2)
            state = {**json.loads(state), "page": page, "ms": int(ms)}
            if not states or states[-1]["page"] != page or states[-1]["ms"] < state["ms"]:
                states.append(state)
        self.reply()

    def log_message(self, *_):
        pass


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, *_):  # Safari drops connections when it is closed.
        pass


def serve(source, port, handler=Handler):
    server = Server(("127.0.0.1", port), functools.partial(handler, directory=str(copy_site(source))))
    threading.Thread(target=server.serve_forever, daemon=True).start()


if __name__ == "__main__":
    serve(sys.argv[1], int(sys.argv[2]))
    threading.Event().wait()
