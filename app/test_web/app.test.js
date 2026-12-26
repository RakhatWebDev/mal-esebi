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
async function start(t, chromeOptions = []) {
  const site = new Site(path.join(app, 'build/web'));
  await site.start();
  t.after(() => site.stop());
  const browser = await chromium.launch({channel: 'chrome', args: chromeOptions});
  t.after(() => browser.close());
  const context = await browser.newContext({locale: 'ru-RU', viewport: {width: 393, height: 852}});
  /** What was asked from other sites. */
  const elsewhere = [];
  context.on('request', (request) => {
    const url = request.url();
    if (url.startsWith('http') && !url.startsWith(site.url)) elsewhere.push(url);
  });

  /** `before` runs in the page first, every time it is loaded. */
  const open = async (before, arg) => {
    const page = await context.newPage();
    if (before) await page.addInitScript(before, arg);
    await page.goto(site.url);
    await showButtons(page);
    return page;
  };
  return {site, elsewhere, open};
}

/** Flutter draws on a canvas, its buttons are in the page for screen readers. */
const showButtons = (page) => page.locator('flt-semantics-placeholder').dispatchEvent('click');
const button = (page, name) => page.getByRole('button', {name});

/** They are saved one after another, this is shown after the last one. */
const allExamples = (page) => page.getByLabel(texts.todayExamples.replace('{count}', '10'));

async function addExamples(page) {
  await button(page, texts.emptyAddExamples).click();
  await button(page, texts.todayExamplesDelete).waitFor();
}

test('the herd is there without a network', async (t) => {
  const {site, elsewhere, open} = await start(t);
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

test('a tag is scanned without a network', async (t) => {
  // A drawing of a tag that hangs askew, no animal has this number.
  const tag = {inzh: 'KZL112345678', number: '12345678'};
  const {site, elsewhere, open} = await start(t, [
    '--use-fake-ui-for-media-stream',
    '--use-fake-device-for-media-stream',
    `--use-file-for-fake-video-capture=${path.join(__dirname, 'tag.mjpeg')}`,
  ]);
  let page = await open();
  await addExamples(page);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.close();
  await site.stop();

  page = await open(() => {
    const start = MediaDevices.prototype.getUserMedia;
    MediaDevices.prototype.getUserMedia = async function (wanted) {
      window.camera = await start.call(this, wanted);
      return window.camera;
    };
  });
  const cameraState = () => page.evaluate(() => camera.getVideoTracks()[0].readyState);
  await button(page, texts.tabHerd).click();
  await button(page, texts.scanTitle).click();
  await page.getByText(texts.scanNotFound).first().waitFor();
  assert.equal(await cameraState(), 'live');
  await button(page, texts.emptyAddOne).click();
  for (const [name, text] of [[texts.fieldTag, tag.number], [texts.fieldInzh, tag.inzh]]) {
    // The page has the text of a field only while the cursor is in it.
    await page.getByLabel(name, {exact: true}).click();
    await page.waitForFunction((text) => document.activeElement.value === text, text);
  }
  await page.waitForFunction(() => camera.getVideoTracks()[0].readyState === 'ended');
  assert.deepEqual(elsewhere, [], 'the scanner does not need other sites');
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

/** Opens the file of the herd, which nobody else can do until the returned worker is stopped. */
const takeFile = (page) =>
  page.evaluateHandle(async () => {
    const take = async () => {
      let folder = await navigator.storage.getDirectory();
      for (const name of ['drift_db', 'mal_esebi']) folder = await folder.getDirectoryHandle(name);
      const file = await folder.getFileHandle('database');
      while (!self.taken) {
        // Not while the app is reading.
        self.taken = await file.createSyncAccessHandle().catch(() => null);
      }
      postMessage('taken');
    };
    const worker = new Worker(URL.createObjectURL(new Blob([`(${take})()`])));
    await new Promise((taken) => {
      worker.onmessage = taken;
    });
    return worker;
  });

test('a save that failed does not stop the next ones', async (t) => {
  const {open} = await start(t);
  const page = await open();
  await button(page, texts.emptyAddExamples).waitFor();
  const thief = await takeFile(page);
  await button(page, texts.emptyAddExamples).click();
  await page.getByText(texts.errorUnknown).first().waitFor();
  await thief.evaluate((worker) => worker.terminate());
  await addExamples(page);
});

/**
 * iOS puts a tab that nobody sees to sleep. Here it falls asleep at the worst
 * moment, when it has just got the lock of the database.
 */
const sleepWhenHidden = (isSeen) => {
  window.isSeen = isSeen;
  Object.defineProperty(document, 'hidden', {get: () => !window.isSeen});
  Object.defineProperty(document, 'visibilityState', {
    get: () => (window.isSeen ? 'visible' : 'hidden'),
  });
  const request = LockManager.prototype.request;
  LockManager.prototype.request = function (name, ...rest) {
    const run = rest.pop();
    return request.call(this, name, ...rest, async (lock) => {
      while (!window.isSeen && name.startsWith('drift-db')) {
        await new Promise((wakeUp) => {
          document.addEventListener('visibilitychange', wakeUp, {once: true});
        });
      }
      return run(lock);
    });
  };
};

const setSeen = (page, isSeen) =>
  page.evaluate((isSeen) => {
    window.isSeen = isSeen;
    document.dispatchEvent(new Event('visibilitychange'));
  }, isSeen);

test('hidden tabs do not keep the herd from the others', async (t) => {
  const {open} = await start(t);
  const left = await open(sleepWhenHidden, true);
  await button(left, texts.emptyAddExamples).waitFor();
  await setSeen(left, false);
  const openedBehind = await open(sleepWhenHidden, false);

  const page = await open();
  await button(page, texts.emptyAddExamples).click();
  await allExamples(page).waitFor();

  // A hidden tab that has the lock would keep it.
  await page.waitForFunction(async () => {
    const {held, pending} = await navigator.locks.query();
    return ![...held, ...pending].some((lock) => lock.name.startsWith('drift-db'));
  });

  for (const hidden of [left, openedBehind]) {
    await setSeen(hidden, true);
    await allExamples(hidden).waitFor();
  }
});

// Whoever has pressed «Сохранить» may lock the phone at once.
test('saving goes on in a hidden tab', async (t) => {
  const {open} = await start(t);
  const saving = await open();
  await button(saving, texts.emptyAddExamples).click();
  await saving.evaluate(() => Object.defineProperty(document, 'hidden', {value: true}));

  await allExamples(await open()).waitFor();
});

/**
 * When an iPhone is short of memory, it stops the process that opens files for the
 * page and passes messages through its channels. What the page has got from it is
 * of no use then, and a message to a worker through an old channel takes the page
 * down. Everything that is asked for anew works. `loseFiles` does the same.
 */
const canLoseFiles = () => {
  const workers = [];
  window.Worker = class extends Worker {
    constructor(...args) {
      super(...args);
      workers.push(this);
    }
  };
  const got = new Set();
  const lost = new Set();
  window.MessageChannel = class extends MessageChannel {
    constructor() {
      super();
      got.add(this.port1);
    }
  };
  const {postMessage} = MessagePort.prototype;
  MessagePort.prototype.postMessage = function (...args) {
    if (lost.has(this)) location.reload();
    else postMessage.apply(this, args);
  };
  const {getDirectory} = StorageManager.prototype;
  StorageManager.prototype.getDirectory = async function () {
    const root = await getDirectory.call(this);
    got.add(root);
    return root;
  };
  const {getDirectoryHandle} = FileSystemDirectoryHandle.prototype;
  FileSystemDirectoryHandle.prototype.getDirectoryHandle = async function (...args) {
    if (lost.has(this)) throw new DOMException('Connection is lost', 'UnknownError');
    return getDirectoryHandle.apply(this, args);
  };
  window.loseFiles = () => {
    for (const worker of workers.splice(0)) worker.terminate();
    for (const one of got) lost.add(one);
    got.clear();
  };
};

test('the herd is opened again when the browser has lost its files', async (t) => {
  const {open} = await start(t);
  const page = await open(canLoseFiles);
  await button(page, texts.emptyAddExamples).waitFor();
  await page.evaluate(() => {
    window.isSame = true;
    loseFiles();
  });

  await button(page, texts.emptyAddExamples).click();
  await allExamples(page).waitFor();
  assert.ok(await page.evaluate(() => window.isSame), 'what is typed on the page must stay');
  await allExamples(await open()).waitFor();
});

test('a tab that lost its files while nobody saw it reads the herd again', async (t) => {
  const {open} = await start(t);
  const left = await open(canLoseFiles);
  await button(left, texts.emptyAddExamples).waitFor();
  const setHidden = (hidden) =>
    left.evaluate((value) => {
      Object.defineProperty(document, 'hidden', {value, configurable: true});
      document.dispatchEvent(new Event('visibilitychange'));
    }, hidden);
  await setHidden(true);

  const page = await open();
  await addExamples(page);
  await allExamples(page).waitFor();
  await left.evaluate(() => loseFiles());
  await setHidden(false);
  await allExamples(left).waitFor();
});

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
