'use strict';

// Keeps the files of the app in the browser, so that it opens without a
// network. The records of the farm are not here, they are in the database.
//
// Files of a new version are saved next to the old ones. The new version is
// used when the app is closed and opened again, so the two are never mixed.

// Hashes of the files by path. tool/offline_files.dart puts them here after a
// build. Without a build nothing is kept.
const files = {};

const scope = self.registration.scope;
const key = (path) => `${scope}${path}?${encodeURIComponent(files[path])}`;

self.addEventListener('install', (event) => event.waitUntil(save()));
self.addEventListener('activate', (event) => event.waitUntil(clean()));

self.addEventListener('fetch', (event) => {
  const {method, url} = event.request;
  if (method !== 'GET' || !url.startsWith(scope)) return;
  const path = url.slice(scope.length).replace(/[?#].*/, '') || 'index.html';
  if (Object.hasOwn(files, path)) event.respondWith(answer(event.request, path));
});

async function answer(request, path) {
  const cache = await caches.open('app');
  return (await cache.match(key(path))) ?? fetch(request);
}

/** Loads what is not saved yet. What is saved stays if the network breaks. */
async function save() {
  const cache = await caches.open('app');
  const saved = new Set((await cache.keys()).map((request) => request.url));
  const missing = Object.keys(files).filter((path) => !saved.has(key(path)));
  await Promise.all(
    missing.map(async (path) => {
      // With `integrity` a file of another version is an error. This happens
      // when the site is updated right now, and the browser tries again later.
      const response = await fetch(path, {cache: 'no-cache', integrity: files[path]});
      await cache.put(key(path), response);
    }),
  );
}

/** Removes files of old versions. */
async function clean() {
  // The next version is already saving its files. It will clean up itself.
  if (self.registration.installing) return;
  const cache = await caches.open('app');
  const needed = new Set(Object.keys(files).map(key));
  for (const request of await cache.keys()) {
    if (!needed.has(request.url)) await cache.delete(request);
  }
}
