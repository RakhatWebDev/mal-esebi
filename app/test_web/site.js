'use strict';

const crypto = require('node:crypto');
const fs = require('node:fs');
const http = require('node:http');
const path = require('node:path');

const types = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.wasm': 'application/wasm',
};

/** Serves the files of `folder` with the headers of the real site. */
class Site {
  constructor(folder) {
    this.folder = folder;
    /** Paths of the files that were sent, without the ones not changed. */
    this.sent = [];
  }

  async start(port = 0) {
    const headers = Object.fromEntries(
      require('../../vercel.json').headers[0].headers.map((h) => [h.key, h.value]),
    );
    this.server = http.createServer((request, response) => {
      const name = new URL(request.url, 'http://site').pathname.slice(1) || 'index.html';
      let file;
      try {
        file = fs.readFileSync(path.join(this.folder, name));
      } catch {
        return response.writeHead(404).end();
      }
      const etag = `"${crypto.createHash('sha1').update(file).digest('hex')}"`;
      if (request.headers['if-none-match'] === etag) return response.writeHead(304, headers).end();
      this.sent.push(name);
      response.writeHead(200, {
        ...headers,
        'cache-control': 'public, max-age=0, must-revalidate',
        'content-type': types[path.extname(name)] ?? 'application/octet-stream',
        etag,
      });
      response.end(file);
    });
    await new Promise((ready) => this.server.listen(port, '127.0.0.1', ready));
    this.port = this.server.address().port;
    this.url = `http://localhost:${this.port}/`;
  }

  /** Nothing answers after this, like without a network. */
  async stop() {
    if (!this.server.listening) return;
    this.server.closeAllConnections();
    await new Promise((closed) => this.server.close(closed));
  }
}

module.exports = {Site};
