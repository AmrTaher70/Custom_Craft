// Keeps the app on the device, so that only the first visit downloads it.
//
// tool/web_cache.dart fills in FILES after a build: the path of each file and
// the start of its SHA-256. Without that the page never starts this worker.
//
// Each file is stored under its path and hash. A new version of the app only
// downloads the files that changed, and never mixes with the old one.
const FILES = {};

// What the app needs to start. The browser gets one of the two engines.
const engine =
  typeof ImageDecoder !== 'undefined' && Intl.v8BreakIterator && Intl.Segmenter
    ? 'canvaskit/chromium/'
    : 'canvaskit/';
const START = [
  'flutter_bootstrap.js',
  'main.dart.js',
  engine + 'canvaskit.js',
  engine + 'canvaskit.wasm',
];

// What people are likely to open next. Downloaded once the app is idle.
const LATER =
  /^(main\.dart\.js_|assets\/assets\/(models|fabrics|catalog|images\/(products|intro))\/|assets\/assets\/fonts\/Gabarito|assets\/packages\/scene3d\/)/;

// Hands out smaller copies of these files, see tool/compress_web.mjs.
const COPIES = `https://custom-craft-ai.custom-craft.workers.dev/app/${location.search.slice(1)}/`;
const HAS_COPY = /^(main\.dart\.js|canvaskit\/(chromium\/)?canvaskit\.)/;

const CACHE = 'custom-craft';
const scope = new URL(self.registration.scope);
const keyOf = (path) => new URL(`${path}?${FILES[path]}`, scope).href;

async function hashOf(bytes) {
  const hash = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(hash, 0, 8), (byte) =>
    byte.toString(16).padStart(2, '0')).join('');
}

async function download(path) {
  // 'no-cache' asks the server whether the browser's own copy is still right.
  const answer = await fetch(new URL(path, scope), { cache: 'no-cache' });
  if (!answer.ok) throw new Error(`${path}: ${answer.status}`);
  return answer;
}

// Stores what the server answered, but only when it belongs to this version.
async function put(path, answer) {
  const bytes = await answer.arrayBuffer();
  if ((await hashOf(bytes)) !== FILES[path]) {
    throw new Error(`${path} belongs to another version`);
  }
  const cache = await caches.open(CACHE);
  await cache.put(
    keyOf(path),
    new Response(bytes, {
      headers: { 'content-type': answer.headers.get('content-type') ?? '' },
    }),
  );
}

async function store(path) {
  const cache = await caches.open(CACHE);
  if (await cache.match(keyOf(path))) return;
  if (HAS_COPY.test(path)) {
    try {
      return await put(path, await fetch(COPIES + path));
    } catch {
      // The app's own host has it as well.
    }
  }
  await put(path, await download(path));
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    Promise.all(START.filter((path) => path in FILES).map(store))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    const wanted = new Set(Object.keys(FILES).map(keyOf));
    for (const request of await cache.keys()) {
      if (!wanted.has(request.url)) await cache.delete(request);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('message', (event) => {
  if (event.data !== 'store the rest') return;
  event.waitUntil((async () => {
    for (const path of Object.keys(FILES)) {
      if (LATER.test(path)) await store(path).catch(() => {});
    }
  })());
});

// The page itself comes from the server, so that a new version is noticed.
// Without a connection, or with a very slow one, the stored page opens.
async function page() {
  const cache = await caches.open(CACHE);
  const key = new URL('index.html', scope).href + '?page';
  const fresh = download('').then(async (answer) => {
    await cache.put(key, answer.clone());
    return answer;
  });
  const stored = await cache.match(key);
  if (!stored) return fresh;
  const tooLate = new Promise((resolve) => setTimeout(resolve, 3000, stored));
  return Promise.race([fresh.catch(() => stored), tooLate]);
}

async function file(path, request) {
  const cache = await caches.open(CACHE);
  const stored = await cache.match(keyOf(path));
  if (stored) return stored;
  const answer = await fetch(request);
  if (answer.status === 200) {
    put(path, answer.clone()).catch(() => {});
  }
  return answer;
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== 'GET' || !url.href.startsWith(scope.href)) return;
  const path = decodeURIComponent(url.pathname.slice(scope.pathname.length));
  if (request.mode === 'navigate') {
    if (path === '' || path === 'index.html') event.respondWith(page());
  } else if (path in FILES && !request.headers.has('range')) {
    event.respondWith(file(path, request));
  }
});
