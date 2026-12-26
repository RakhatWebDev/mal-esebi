'use strict';

const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const {test} = require('node:test');
const {chromium} = require('playwright-core');

const {Site} = require('./site.js');

const app = path.join(__dirname, '..');
const texts = JSON.parse(fs.readFileSync(path.join(app, 'lib/l10n/app_ru.arb')));

// Needs a build: `make build-web`.
test('the herd is there without a network', async (t) => {
  const site = new Site(path.join(app, 'build/web'));
  await site.start();
  t.after(() => site.stop());
  const browser = await chromium.launch({channel: 'chrome'});
  t.after(() => browser.close());
  const context = await browser.newContext({locale: 'ru-RU', viewport: {width: 393, height: 852}});
  const elsewhere = [];
  context.on('request', (request) => {
    const url = request.url();
    if (url.startsWith('http') && !url.startsWith(site.url)) elsewhere.push(url);
  });

  const open = async () => {
    const page = await context.newPage();
    await page.goto(site.url);
    // Flutter draws on a canvas, its buttons are in the page for screen readers.
    await page.locator('flt-semantics-placeholder').dispatchEvent('click');
    return page;
  };
  const button = (page, name) => page.getByRole('button', {name});

  let page = await open();
  await button(page, texts.emptyAddExamples).click();
  await button(page, texts.todayExamplesDelete).waitFor();
  assert.equal(await page.evaluate(() => crossOriginIsolated), true);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.close();
  await site.stop();

  page = await open();
  await button(page, texts.todayExamplesDelete).waitFor();
  assert.deepEqual(elsewhere, [], 'the app does not need other sites');
});
