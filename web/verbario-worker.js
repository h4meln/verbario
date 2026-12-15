'use strict';
const base = self.registration.scope;
const prefix = 'verbario:' + base + ':';
const cacheName = prefix + new URL(self.location.href).searchParams.get('build');
const at = path => new URL(path, base).href;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    const lex = 'assets/assets/lexicon/';
    const response = await fetch(at(lex + 'manifest.json'), {cache: 'reload'});
    if (!response.ok) throw new Error('Catalogo non disponibile');
    const manifest = await response.json();
    const files = ['index.html','main.dart.js','flutter_bootstrap.js','manifest.json','favicon.png',
      'assets/FontManifest.json','assets/AssetManifest.bin','assets/AssetManifest.bin.json','assets/NOTICES',
      'assets/fonts/MaterialIcons-Regular.otf','assets/fonts/fallback/Roboto-Regular.ttf',
      'assets/assets/brand/gattino.png','assets/assets/fonts/DMSans.ttf','assets/assets/fonts/InstrumentSerif-Regular.ttf','assets/assets/fonts/InstrumentSerif-Italic.ttf',
      'assets/assets/fonts/InstrumentSerif-OFL.txt','assets/assets/fonts/DMSans-OFL.txt',
      'assets/assets/fonts/Lora.ttf','assets/assets/fonts/Lora-Italic.ttf','assets/assets/fonts/Lexend.ttf',
      'assets/assets/fonts/Lora-OFL.txt','assets/assets/fonts/Lexend-OFL.txt',
      'assets/assets/licenses/MultiWordNet.txt','assets/assets/licenses/WordNet.txt','assets/assets/licenses/CC-BY-SA-4.0.txt',
      'assets/packages/material_ui/shaders/ink_sparkle.frag','assets/shaders/ink_sparkle.frag','assets/shaders/stretch_effect.frag',
      'icons/Icon-192.png','icons/Icon-512.png','icons/Icon-maskable-192.png','icons/Icon-maskable-512.png',
      ...['','chromium/','webparagraph/'].flatMap(dir => ['js','wasm'].map(ext => 'canvaskit/' + dir + 'canvaskit.' + ext)),
      lex+'index.json',lex+'calendar.json',lex+'manifest.json'];
    for(let i=0;i<Math.ceil(manifest.total/manifest.shard);i++) files.push(lex+'part-'+i+'.json');
    for (const word of manifest.facsimiles || []) files.push('assets/assets/crusca/' + word + '.png');
    try {
      for(let i=0;i<files.length;i+=12) {
        await cache.addAll(files.slice(i,i+12).map(path => new Request(at(path), {cache:'reload'})));
      }
    } catch (error) {
      await caches.delete(cacheName);
      throw error;
    }
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    await Promise.all((await caches.keys()).filter(key => key.startsWith(prefix) && key !== cacheName).map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || !request.url.startsWith(base)) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    if(request.mode === 'navigate') {
      // A current shell lets the next build register its own atomic offline cache.
      try { return await fetch(request); } catch (_) { return await cache.match(at('index.html')) || Response.error(); }
    }
    if(new URL(request.url).pathname.endsWith('/flutter_bootstrap.js')) {
      try { return await fetch(request, {cache:'no-cache'}); } catch (_) {}
    }
    return await cache.match(request, {ignoreSearch:true}) || fetch(request);
  })());
});
