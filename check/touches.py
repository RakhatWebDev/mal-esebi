"""touches.py: touches the screen of the simulator, as a person does. fingers/ asks
this server what to touch, touch.sh starts it."""
import http.server
import json
import queue
import subprocess
import sys
import threading

commands, answers = queue.Queue(), queue.Queue()
connected = threading.Event()
is_fake = not sys.argv[1]  # Without a simulator the script itself can be tried.


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def reply(self, body=b"{}"):
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        connected.set()
        try:
            self.reply(json.dumps(commands.get(timeout=20)).encode())
        except queue.Empty:
            self.reply()

    def do_POST(self):
        answers.put(self.rfile.read(int(self.headers["Content-Length"])))
        self.reply()

    def log_message(self, *_):
        pass


def ask(**command):
    if is_fake:
        return b'{"pressed": "fake"}'
    commands.put(command)
    return answers.get(timeout=240)


def touch(*names, limit=10):
    """The first of these names on the screen."""
    pressed = json.loads(ask(do="press", names=names, limit=limit))["pressed"]
    print("  touched", names, "->", pressed or "NOTHING", flush=True)
    return bool(pressed)


def tree():
    """What there is to touch."""
    for line in json.loads(ask(do="tree")).get("text", "").splitlines():
        if "label: " in line or "identifier: " in line:
            print("   |", line.strip()[:220], flush=True)


def begin(limit=600):
    if is_fake:
        return True
    threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", 8127), Handler).serve_forever, daemon=True).start()
    subprocess.Popen(["bash", "check/touch.sh"])
    return connected.wait(limit)
