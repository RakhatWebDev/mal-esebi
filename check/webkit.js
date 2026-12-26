// The herd saved by the old build must be there in the new one, in the engine
// of Safari. usage: node webkit.js <old build> <new build>
const {webkit, devices} = require('playwright');
const fs = require('fs'), os = require('os'), path = require('path');
const {Site} = require('../app/test_web/site.js');
const texts = JSON.parse(fs.readFileSync(path.join(__dirname, '../app/lib/l10n/app_ru.arb')));
const [oldBuild, newBuild] = process.argv.slice(2);
const {defaultBrowserType, ...phone} = devices['iPhone 15 Pro'];

const storage = (page) => page.evaluate(async () => {
  const files = [];
  const walk = async (folder, at) => { for await (const [n, h] of folder.entries()) h.kind === 'directory' ? await walk(h, `${at}${n}/`) : files.push(`${at}${n}`); };
  await navigator.storage.getDirectory().then((root) => walk(root, '')).catch((e) => files.push(String(e)));
  return JSON.stringify({files, idb: (await indexedDB.databases()).map((d) => d.name), app: (await (await fetch('main.dart.js')).text()).length, shared: typeof SharedWorker});
});

(async () => {
  const site = new Site(oldBuild);
  await site.start();
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'webkit-'));
  const open = async (title) => {
    const context = await webkit.launchPersistentContext(folder, {...phone, locale: 'ru-RU'});
    const page = context.pages()[0] ?? (await context.newPage());
    page.on('console', (m) => m.type() === 'error' && console.log('   console', m.text().slice(0, 300)));
    page.on('pageerror', (e) => console.log('   pageerror', String(e.stack).slice(0, 500)));
    const begin = Date.now();
    await page.goto(site.url);
    await page.waitForFunction(() => document.querySelector('flutter-view') && !document.getElementById('loading'), null, {timeout: 40000});
    console.log(`== ${title}: first frame after ${Date.now() - begin} ms`);
    await page.locator('flt-semantics-placeholder').dispatchEvent('click');
    return [context, page];
  };
  const button = (page, name) => page.getByRole('button', {name});
  const herd = async (page) => (await button(page, texts.todayExamplesDelete).waitFor({timeout: 15000}).then(() => 'the herd is there', () => 'NO HERD'));

  let [context, page] = await open('old build');
  await button(page, texts.emptyAddExamples).click();
  console.log(await herd(page), await storage(page));
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.waitForTimeout(2000);
  await context.close();

  site.folder = newBuild;
  for (const title of ['the new one is loaded', 'new build', 'new build again', 'new build once more']) {
    [context, page] = await open(title);
    console.log(await herd(page), await storage(page));
    await page.waitForTimeout(4000);
    await context.close();
  }

  console.log('== private window of the new build');
  const browser = await webkit.launch();
  page = await (await browser.newContext({...phone, locale: 'ru-RU'})).newPage();
  await page.goto(site.url);
  await page.waitForFunction(() => document.querySelector('flutter-view') && !document.getElementById('loading'), null, {timeout: 40000});
  await page.locator('flt-semantics-placeholder').dispatchEvent('click');
  await page.waitForTimeout(1500);
  console.log((await page.locator('flt-semantics').allInnerTexts()).map((s) => s.replace(/\s+/g, ' ').trim()).filter((s) => s && s.length < 300).slice(0, 6).join(' | '));
  await browser.close();
  await site.stop();
})().catch((e) => { console.error('FAILED', e); process.exit(1); });
