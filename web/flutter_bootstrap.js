{{flutter_js}}
{{flutter_build_config}}

const buildVersion = {{flutter_service_worker_version}};
const here = new URL('./', document.baseURI);
_flutter.loader.load({config: {canvasKitBaseUrl: new URL('canvaskit/', here).href}});
if ('serviceWorker' in navigator && buildVersion) {
  window.addEventListener('flutter-first-frame', () => {
    const script = new URL('verbario-worker.js', here);
    script.searchParams.set('build', buildVersion);
    navigator.serviceWorker.register(script).catch(() => {
      // The online reader also works where site storage is disabled.
    });
  }, {once: true});
}
