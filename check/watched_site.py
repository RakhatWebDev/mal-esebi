"""watched_site.py <site url or folder> <port>: serves a copy of the web app with
spy.js in it, prints what the pages tell about themselves."""
import base64
import concurrent.futures
import functools
import hashlib
import http.server
import json
import pathlib
import re
import shutil
import sys
import tempfile
import time
import urllib.request

source, port = sys.argv[1], int(sys.argv[2])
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
shutil.copy(pathlib.Path(__file__).with_name("spy.js"), site / "spy.js")
index = (site / "index.html").read_text().replace("<head>", '<head><script src="/spy.js"></script>', 1)
assert "spy.js" in index
(site / "index.html").write_text(index)
new = "sha256-" + base64.b64encode(hashlib.sha256(index.encode()).digest()).decode()
(site / "service_worker.js").write_text(worker.replace(files["index.html"], new))
print("copied", len(files), "files", flush=True)
began = time.time()


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "public, max-age=0, must-revalidate")
        super().end_headers()

    def do_POST(self):
        text = self.rfile.read(int(self.headers["Content-Length"])).decode()
        for line in text.splitlines():
            print(f"[{time.time() - began:6.1f}] {line}", flush=True)
        self.send_response(204)
        self.end_headers()

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=str(site))).serve_forever()
