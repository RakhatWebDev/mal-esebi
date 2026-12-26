'use strict';

// Keeps the files of the app in the browser, so that it opens without a
// network. The records of the farm are not here, they are in the database.
//
// Every version has its own cache. A new one is used when the app is closed and
// opened again, so the two are never mixed.

// Hashes of the files by path. tool/offline_files.dart puts them here after a
// build. Without a build nothing is kept.
const files = {};

const scope = self.registration.scope;
const address = (path) => scope + (path === 'index.html' ? '' : path);
const version = hash(new TextEncoder().encode(JSON.stringify(files)));

self.addEventListener('install', (event) => {
  event.waitUntil(save());
  event.waitUntil(route(event));
});
// Safari starts a new version without `activate` when the phone stopped the app
// before it, so the app asks for the same every time it is opened.
self.addEventListener('activate', (event) => event.waitUntil(clean()));
self.addEventListener('message', (event) => event.waitUntil(clean()));

// Only for browsers without routes.
self.addEventListener('fetch', (event) => {
  const {method, url} = event.request;
  if (method !== 'GET' || !url.startsWith(scope)) return;
  const path = url.slice(scope.length).replace(/[?#].*/, '') || 'index.html';
  if (Object.hasOwn(files, path)) event.respondWith(answer(event.request, path));
});

async function answer(request, path) {
  const cache = await caches.open(await version);
  return (await cache.match(address(path))) ?? fetch(request);
}

/**
 * Lets the browser take the files from the cache by itself. Safari on iOS 27
 * may fail to start this worker after the phone stopped the app in the
 * background, and waits for it more than a minute.
 */
async function route(event) {
  const cacheName = await version;
  await event.addRoutes?.([
    ...Object.keys(files).map((path) => ({
      condition: {urlPattern: {pathname: new URL(address(path)).pathname, search: ''}},
      source: {cacheName},
    })),
    // Nor do requests to other sites wait for it.
    {condition: {not: {urlPattern: `${scope}*`}}, source: 'network'},
  ]);
}

/** Loads what is not saved yet. What is saved stays if the network breaks. */
async function save() {
  const cache = await caches.open(await version);
  const saved = new Set((await cache.keys()).map((request) => request.url));
  const missing = Object.keys(files).filter((path) => !saved.has(address(path)));
  await Promise.all(
    missing.map(async (path) => cache.put(address(path), (await unchanged(path)) ?? (await load(path)))),
  );
}

/** The file of another version, if it is the same. */
async function unchanged(path) {
  for (const name of await caches.keys()) {
    const file = await (await caches.open(name)).match(address(path));
    if (file && (await hash(await file.clone().arrayBuffer())) === files[path]) return file;
  }
}

// With `integrity` a file of another version is an error. This happens when the
// site is updated right now, and the browser tries again later.
const load = (path) => fetch(address(path), {cache: 'no-cache', integrity: files[path]});

/** Removes old versions. */
async function clean() {
  const names = await caches.keys();
  // The next version already has its files or is saving them. It will clean up.
  const {installing, waiting} = self.registration;
  if (installing || waiting) return;
  for (const name of names) if (name !== (await version)) await caches.delete(name);
}

/** As in the `integrity` attribute of HTML. */
async function hash(data) {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', data));
  return `sha256-${btoa(String.fromCharCode(...digest))}`;
}
