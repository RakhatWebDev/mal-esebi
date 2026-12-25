{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  // The same engine in all browsers, so that the service worker knows which one
  // to keep. The smaller one for Chrome would not work on an iPhone.
  config: {canvasKitVariant: 'full'},
});

// The first start is slow enough, the files are saved after it.
addEventListener('flutter-first-frame', async () => {
  document.getElementById('loading').remove();
  try {
    const registration = await navigator.serviceWorker.register('service_worker.js');
    // An app on the home screen can stay open for days, and the browser looks
    // for a new version only when a page is loaded.
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) registration.update().catch(() => {});
    });
  } catch (error) {
    // The app works, but not without a network.
    console.warn(error);
  }
}, {once: true});
