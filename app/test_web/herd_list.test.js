'use strict';

const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const {after, before, test} = require('node:test');
const {chromium} = require('playwright-core');

const {Site} = require('./site.js');

const app = path.join(__dirname, '..');
const texts = JSON.parse(fs.readFileSync(path.join(app, 'lib/l10n/app_ru.arb')));

let browser, site;
before(async () => {
  site = new Site(path.join(app, 'build/web'));
  await site.start();
  browser = await chromium.launch({channel: 'chrome'});
});
after(async () => {
  await browser.close();
  await site.stop();
});

const press = (page, name) => page.getByRole('button', {name, exact: true}).first().click();
const see = (page, text) => page.getByText(text).first().waitFor();

/** Opens the app; what was saved before is still there. */
async function open(page) {
  await page.goto(site.url);
  // Flutter draws on a canvas, its buttons are in the page for screen readers.
  await page.locator('flt-semantics-placeholder').dispatchEvent('click');
}

async function load(page, file) {
  const chooser = page.waitForEvent('filechooser');
  await press(page, texts.importChoose);
  await (await chooser).setFiles({name: 'list.csv', mimeType: 'text/csv', buffer: file});
}

test('a thousand animals from a list stay in the browser and are loaded once', async (t) => {
  const context = await browser.newContext({
    locale: 'ru-RU',
    // High enough for the whole page: it has only the buttons in view.
    viewport: {width: 393, height: 1600},
  });
  t.after(() => context.close());
  const page = await context.newPage();

  const rows = Array.from({length: 1000}, (_, i) => {
    const tag = String(1000 - i).padStart(4, '0');
    return `${tag};${i % 2 ? 'корова' : 'бык'};КРС;01.04.2020`;
  });
  const file = Buffer.from(['Бирка;Пол;Вид;Дата рождения', ...rows].join('\r\n'));

  await open(page);
  await press(page, texts.importTitle);
  await load(page, file);
  // The thousands are parted with a no-break space.
  await page.getByText(/^Новых: 1\s000$/).first().waitFor();
  await press(page, texts.importSubmit);
  await page.getByText(/Добавлено: 1\s000, дополнено: 0/).first().waitFor();

  await open(page);
  await press(page, texts.tabAdd);
  await press(page, texts.importTitle);
  await load(page, file);
  await see(page, texts.importNothing);
  assert.equal(await page.getByRole('button', {name: texts.importSubmit, exact: true}).count(), 0);
});
