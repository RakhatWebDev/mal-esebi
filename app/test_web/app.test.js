'use strict';

const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const {test} = require('node:test');
const {chromium} = require('playwright-core');

const {Site} = require('./site.js');

const app = path.join(__dirname, '..');
const texts = JSON.parse(fs.readFileSync(path.join(app, 'lib/l10n/app_ru.arb')));

/** Opens the app in a browser of its own. Needs a build: `make build-web`. */
async function start(t) {
  const site = new Site(path.join(app, 'build/web'));
  await site.start();
  t.after(() => site.stop());
  const browser = await chromium.launch({channel: 'chrome'});
  t.after(() => browser.close());
  const context = await browser.newContext({locale: 'ru-RU', viewport: {width: 393, height: 852}});

  /** `before` runs in the page first, every time it is loaded. */
  const open = async (before) => {
    const page = await context.newPage();
    if (before) await page.addInitScript(before);
    await page.goto(site.url);
    await showButtons(page);
    return page;
  };
  return {site, context, open};
}

/** Flutter draws on a canvas, its buttons are in the page for screen readers. */
const showButtons = (page) => page.locator('flt-semantics-placeholder').dispatchEvent('click');
const button = (page, name) => page.getByRole('button', {name});

async function addExamples(page) {
  await button(page, texts.emptyAddExamples).click();
  await button(page, texts.todayExamplesDelete).waitFor();
}

test('the herd is there without a network', async (t) => {
  const {site, context, open} = await start(t);
  const elsewhere = [];
  context.on('request', (request) => {
    const url = request.url();
    if (url.startsWith('http') && !url.startsWith(site.url)) elsewhere.push(url);
  });

  let page = await open();
  await addExamples(page);
  assert.equal(await page.evaluate(() => crossOriginIsolated), true);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.close();
  await site.stop();

  page = await open();
  await button(page, texts.todayExamplesDelete).waitFor();
  assert.deepEqual(elsewhere, [], 'the app does not need other sites');
});

// The worker of the database can see the herd, and a browser may fail to start
// it. In both tests it works again when the page is loaded once more.
for (const [name, title, breakWorker] of [
  [
    'no empty herd opens when the database does not start',
    texts.openFailedTitle,
    () => {
      if (sessionStorage.loaded) return;
      sessionStorage.loaded = true;
      const Real = Worker;
      window.Worker = function () {
        return new Real('no-such-file.js');
      };
    },
  ],
  [
    'the app does not wait for the database in silence',
    texts.openSlowTitle,
    () => {
      if (sessionStorage.loaded) return;
      sessionStorage.loaded = true;
      const Real = Worker;
      window.Worker = function () {
        return new Real(URL.createObjectURL(new Blob([''])));
      };
    },
  ],
]) {
  test(name, async (t) => {
    const {open} = await start(t);
    let page = await open();
    await addExamples(page);
    await page.close();

    page = await open(breakWorker);
    await page.getByText(title).waitFor();
    const databases = await page.evaluate(() => indexedDB.databases());
    assert.ok(!databases.some((database) => database.name === 'mal_esebi'));

    const loaded = page.waitForEvent('load');
    await button(page, texts.openFailedRetry).click();
    await loaded;
    await showButtons(page);
    await button(page, texts.todayExamplesDelete).waitFor();
  });
}

// Safari has `navigator.standalone` only on iPhones and iPads: false in a tab,
// true in an app from the Home Screen.
test('only the browser of an iPhone sends to the Home Screen', async (t) => {
  const {open} = await start(t);
  const standalone = (value) => `Object.defineProperty(navigator, 'standalone', {value: ${value}})`;

  let page = await open(standalone(false));
  await page.getByText(texts.homeScreenTitle).waitFor();
  for (const before of [standalone(true), undefined]) {
    page = await open(before);
    await button(page, texts.emptyAddExamples).waitFor();
    assert.equal(await page.getByText(texts.homeScreenTitle).count(), 0);
  }
});
