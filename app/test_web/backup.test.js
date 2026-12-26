'use strict';

const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const {after, before, test} = require('node:test');
const {chromium} = require('playwright-core');

const {Site} = require('./site.js');

const app = path.join(__dirname, '..');
const texts = JSON.parse(fs.readFileSync(path.join(app, 'lib/l10n/app_ru.arb')));

/** As many as in `lib/domain/examples.dart`. */
const examples = 10;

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

/** A phone with nothing saved yet. `script` runs in it before the app. */
async function newPhone(t, script) {
  const context = await browser.newContext({
    locale: 'ru-RU',
    // High enough for all the settings: the page has only the buttons in view.
    viewport: {width: 393, height: 2000},
  });
  t.after(() => context.close());
  if (script) await context.addInitScript(script);
  const page = await context.newPage();
  await page.goto(site.url);
  // Flutter draws on a canvas, its buttons are in the page for screen readers.
  await page.locator('flt-semantics-placeholder').dispatchEvent('click');
  return page;
}

const press = (page, name) => page.getByRole('button', {name, exact: true}).click();
const see = (page, text) => page.getByText(text).first().waitFor();

async function herd(page) {
  await press(page, texts.back);
  await press(page, texts.tabHerd);
  const rows = page.getByRole('button', {name: '№'});
  await rows.nth(examples - 1).waitFor();
  return rows.evaluateAll((all) => all.map((row) => row.ariaLabel ?? row.textContent));
}

async function phoneWithHerd(t, script) {
  const page = await newPhone(t, script);
  await press(page, texts.emptyAddExamples);
  await see(page, `${texts.todayTotal} ${examples}`);
  await press(page, texts.settingsTitle);
  return page;
}

async function download(page, button) {
  const [file] = await Promise.all([page.waitForEvent('download'), press(page, button)]);
  return {name: file.suggestedFilename(), bytes: fs.readFileSync(await file.path())};
}

async function restore(page, file) {
  const [chooser] = await Promise.all([
    page.waitForEvent('filechooser'),
    press(page, texts.settingsRestore),
  ]);
  await chooser.setFiles({mimeType: 'application/json', name: file.name, buffer: file.bytes});
}

test('a copy of one phone brings the same herd to another', async (t) => {
  const old = await phoneWithHerd(t);
  await see(old, texts.settingsBackupNever);
  const copy = await download(old, texts.settingsBackup);
  assert.match(copy.name, /^mal-esebi-\d{4}-\d\d-\d\d\.json$/);
  await see(old, texts.doneBackupDownloaded);
  await see(old, texts.settingsBackupLast.split('{')[0]);

  const phone = await newPhone(t);
  await press(phone, texts.settingsTitle);
  await restore(phone, {name: copy.name, bytes: copy.bytes.subarray(0, copy.bytes.length / 2)});
  await see(phone, texts.errorBackupDamaged);
  await restore(phone, copy);
  await see(phone, texts.settingsRestoreConfirm);
  await press(phone, texts.settingsRestoreAction);
  await see(phone, texts.doneRestored.split('{')[0]);

  assert.deepEqual(await herd(phone), await herd(old));
  // It is on the phone, not only on the screen.
  await phone.reload();
  await phone.locator('flt-semantics-placeholder').dispatchEvent('click');
  await phone.getByRole('button', {name: '№'}).first().waitFor();
});

test('the herd is saved for Excel', async (t) => {
  const page = await phoneWithHerd(t);
  const excel = await download(page, texts.settingsExport);
  assert.match(excel.name, /^mal-esebi-.*\.xlsx$/);
  assert.equal(excel.bytes.subarray(0, 2).toString(), 'PK');
  const csv = await download(page, texts.settingsExportCsv);
  assert.match(csv.name, /^mal-esebi-.*\.csv$/);
  assert.match(csv.bytes.toString(), /^\ufeffБирка;/);
});

/** Chrome on a computer has no «Поделиться», so the phone is played here. */
function sharing(answer) {
  return `
    window.shared = [];
    navigator.canShare = ({files}) => files.length === 1;
    navigator.share = async ({files: [file]}) => {
      window.shared.push({name: file.name, type: file.type, size: (await file.text()).length});
      ${answer}
    };`;
}

const shared = (page) => page.evaluate(() => window.shared);

test('a phone that can share is asked to', async (t) => {
  const page = await phoneWithHerd(t, sharing(''));
  page.on('download', () => assert.fail('a file was downloaded too'));
  await press(page, texts.settingsBackup);
  await see(page, texts.doneBackup);
  const [file] = await shared(page);
  assert.match(file.name, /^mal-esebi-.*\.json$/);
  assert.equal(file.type, 'application/json');
  assert.ok(file.size > 1000);
});

test('closing «Поделиться» or a second tap leaves everything as it was', async (t) => {
  const page = await phoneWithHerd(t, sharing("throw new DOMException('', window.reason);"));
  page.on('download', () => assert.fail('a file was downloaded'));
  // Safari refuses the second call while the first one is open.
  for (const [i, reason] of ['AbortError', 'InvalidStateError'].entries()) {
    await page.evaluate((reason) => (window.reason = reason), reason);
    await press(page, texts.settingsBackup);
    await page.waitForFunction((count) => window.shared.length === count, i + 1);
    await see(page, texts.settingsBackupNever);
    await page.getByRole('button', {name: texts.settingsBackup, exact: true}).waitFor();
  }
});

test('a file that Chrome does not share is downloaded', async (t) => {
  const page = await phoneWithHerd(t, sharing("throw new DOMException('', 'NotAllowedError');"));
  await download(page, texts.settingsBackup);
  assert.equal((await shared(page)).length, 1);
});

test('asks for another tap when the browser forgot the first', async (t) => {
  const page = await phoneWithHerd(
    t,
    `${sharing('')}
    Object.defineProperty(navigator, 'userActivation', {get: () => ({isActive: window.isTapped})});`,
  );
  await press(page, texts.settingsBackup);
  await see(page, texts.exportReady);
  assert.deepEqual(await shared(page), []);
  await page.evaluate(() => (window.isTapped = true));
  await press(page, texts.exportSend);
  await see(page, texts.doneBackup);
  assert.equal((await shared(page)).length, 1);
});
