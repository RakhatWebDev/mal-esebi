'use strict';

const assert = require('node:assert');
const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {after, afterEach, before, beforeEach, test} = require('node:test');
const {chromium} = require('playwright-core');

const {Site} = require('./site.js');

const app = path.join(__dirname, '..');
let browser, context, folder, site;

before(async () => (browser = await chromium.launch({channel: 'chrome'})));
after(() => browser.close());

beforeEach(async () => {
  folder = fs.mkdtempSync(path.join(os.tmpdir(), 'site-'));
  context = await browser.newContext();
  site = new Site(folder);
  await site.start();
});
afterEach(async () => {
  await context.close();
  await site.stop();
  fs.rmSync(folder, {recursive: true});
});

/** Puts a version of a small site where the real one is after a build. */
function publish(files) {
  for (const [name, content] of Object.entries(files)) {
    fs.writeFileSync(path.join(folder, name), content);
  }
  fs.copyFileSync(path.join(app, 'web/service_worker.js'), path.join(folder, 'service_worker.js'));
  execFileSync('dart', ['run', 'tool/offline_files.dart', folder], {cwd: app});
}

const index = `<script src="main.js"></script>
<script>navigator.serviceWorker.register('service_worker.js')</script>`;
const main = (version) => `document.title = '${version}'`;

async function open() {
  const page = await context.newPage();
  await page.goto(site.url);
  return page;
}

/** Waits until the browser has done all it can with the last version. */
const settled = (page) =>
  page.evaluate(async () => {
    const registration = await navigator.serviceWorker.ready;
    await registration.update().catch(() => {});
    while (registration.installing) await new Promise((later) => setTimeout(later, 20));
  });

test('opens without a network', async () => {
  publish({'index.html': index, 'main.js': main('one')});
  await settled(await open());
  await site.stop();
  assert.equal(await (await open()).title(), 'one');
});

test('a new version comes when the app is opened again', async () => {
  publish({'index.html': index, 'main.js': main('one'), 'big.wasm': 'big'});
  const page = await open();
  await settled(page);
  await page.reload(); // The first page was loaded without the worker.
  site.sent = [];

  publish({'main.js': main('two')});
  await settled(page);
  assert.deepEqual(site.sent, ['service_worker.js', 'main.js']);
  await page.reload();
  assert.equal(await page.title(), 'one', 'the old version is still open');

  await page.close();
  await site.stop();
  assert.equal(await (await open()).title(), 'two');
});

test('files of two versions are not mixed', async () => {
  publish({'index.html': index, 'main.js': main('one')});
  const page = await open();
  await settled(page);
  await page.reload();

  // The list is of the second version, the file is already of the third.
  publish({'main.js': main('two')});
  fs.writeFileSync(path.join(folder, 'main.js'), main('three'));
  await settled(page);
  await page.close();
  assert.equal(await (await open()).title(), 'one');
});
