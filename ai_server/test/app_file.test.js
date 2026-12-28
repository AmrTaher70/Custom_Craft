import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';

import { appFile } from '../src/app_file.js';

const VERSION = '0123456789ab';
const originalFetch = globalThis.fetch;
let asked, stored;

beforeEach(() => {
  asked = [];
  stored = new Map();
  globalThis.fetch = async (address) => {
    asked.push(address);
    return address.endsWith('/main.dart.js.br')
      ? new Response('small')
      : new Response('no', { status: 404 });
  };
  globalThis.caches = {
    default: {
      match: async (key) => stored.get(key)?.clone(),
      put: async (key, response) => stored.set(key, response),
    },
  };
});
afterEach(() => {
  globalThis.fetch = originalFetch;
});

async function get(path, method = 'GET') {
  const waiting = [];
  const response = await appFile(
    new Request(`https://server.example${path}`, { method }),
    { waitUntil: (promise) => waiting.push(promise) },
  );
  await Promise.all(waiting);
  return response;
}

test('a file of the app comes small, and is fetched once', async () => {
  for (let i = 0; i < 2; i++) {
    const response = await get(`/app/${VERSION}/main.dart.js`);
    assert.equal(response.status, 200);
    assert.equal(response.headers.get('Content-Encoding'), 'br');
    assert.match(response.headers.get('Content-Type'), /javascript/);
    assert.match(response.headers.get('Cache-Control'), /immutable/);
    assert.equal(await response.text(), 'small');
  }
  assert.deepEqual(asked, [
    `https://amrtaher70.github.io/Custom_Craft/br/${VERSION}/main.dart.js.br`,
  ]);
});

test('a version that is not online is not remembered', async () => {
  const response = await get(`/app/${VERSION}/canvaskit/canvaskit.wasm`);
  assert.equal(response.status, 404);
  assert.equal(response.headers.get('Cache-Control'), 'no-store');
  assert.equal(stored.size, 0);
});

test('nothing else can be fetched through the server', async () => {
  for (const path of [
    `/app/${VERSION}/index.html`,
    `/app/${VERSION}/assets/secret.js`,
    `/app/${VERSION}/canvaskit/..%2f..%2fmain.js`,
    `/app/${VERSION}/canvaskit/a..b.js`,
    '/app/latest/main.dart.js',
    '/app/',
  ]) {
    assert.equal((await get(path)).status, 404, path);
  }
  assert.equal((await get(`/app/${VERSION}/main.dart.js`, 'POST')).status, 405);
  assert.deepEqual(asked, []);
});
