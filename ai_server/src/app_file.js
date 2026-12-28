// Where the web app is. Its build also puts smaller copies of the largest files
// there, see tool/compress_web.mjs.
const COPIES = 'https://amrtaher70.github.io/Custom_Craft/br/';

const TYPES = { js: 'text/javascript; charset=utf-8', wasm: 'application/wasm' };

/**
 * GET /app/<version>/<path>  gives a file of the web app.
 *
 * The app's own host compresses files less well, and is further away from many
 * people. Anything else than these files is not found here.
 */
export async function appFile(request, ctx) {
  const [, version, path, type] =
    new URL(request.url).pathname.match(
      /^\/app\/([0-9a-f]{12})\/((?:main\.dart|canvaskit\/)[\w./]*\.(js|wasm))$/,
    ) ?? [];
  const headers = { 'Access-Control-Allow-Origin': '*' };
  if (!version || path.includes('..')) {
    return new Response(null, { status: 404, headers });
  }
  if (request.method !== 'GET') return new Response(null, { status: 405, headers });

  const source = `${COPIES}${version}/${path}.br`;
  const cache = caches.default;
  let copy = await cache.match(source);
  if (!copy) {
    copy = await fetch(source);
    if (!copy.ok) {
      return new Response(null, {
        status: 404,
        headers: { ...headers, 'Cache-Control': 'no-store' },
      });
    }
    copy = new Response(copy.body, {
      headers: { 'Cache-Control': 'public, max-age=31536000' },
    });
    ctx.waitUntil(cache.put(source, copy.clone()));
  }
  return new Response(copy.body, {
    encodeBody: 'manual',
    headers: {
      ...headers,
      'Content-Type': TYPES[type],
      'Content-Encoding': 'br',
      // The version is part of the address, so a file never changes.
      'Cache-Control': 'public, max-age=31536000, immutable, no-transform',
      Vary: 'Accept-Encoding',
    },
  });
}
