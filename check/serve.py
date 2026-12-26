"""serve.py <dir> <port>: static files with the headers of the real site."""
import functools
import http.server
import sys


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


    def do_GET(self):
        if self.path not in ("/", "/index.html"):
            return super().do_GET()
        with open(self.directory + "/index.html") as file:
            page = file.read().replace("<head>", "<head>" + SPY, 1).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.send_header("Content-Length", str(len(page)))
        self.end_headers()
        self.wfile.write(page)


SPY = """<script>
window.said = [];
for (const kind of ['log', 'warn', 'error', 'info', 'debug']) {
  const old = console[kind];
  console[kind] = (...a) => { said.push(kind + ': ' + a.map(String).join(' ').slice(0, 600)); old.apply(console, a); };
}
addEventListener('error', (e) => said.push('error event: ' + (e.message || e.target?.src)), true);
addEventListener('unhandledrejection', (e) => said.push('rejection: ' + (e.reason?.stack || e.reason)));
</script>"""

handler = functools.partial(Handler, directory=sys.argv[1])
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), handler).serve_forever()
