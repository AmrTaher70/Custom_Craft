// Makes smaller copies of the files that the web app needs first. The Worker in
// ai_server hands them out. Run this after tool/web_cache.dart:
//
//   node tool/compress_web.mjs [build/web]
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { promisify } from 'node:util';
import { brotliCompress, constants } from 'node:zlib';

const site = process.argv[2] ?? 'build/web';
const page = await readFile(join(site, 'index.html'), 'utf8');
const version = page.match(/const VERSION = '(\w+)'/)?.[1];
if (!version) throw new Error('Run tool/web_cache.dart first.');

const files = [
  ...(await readdir(site)).filter((name) => /^main\.dart\.js(_\d+\.part\.js)?$/.test(name)),
  ...['', 'chromium/'].flatMap((engine) =>
    ['js', 'wasm'].map((type) => `canvaskit/${engine}canvaskit.${type}`)),
];
await Promise.all(
  files.map(async (path) => {
    const bytes = await readFile(join(site, path));
    const small = await promisify(brotliCompress)(bytes, {
      params: {
        [constants.BROTLI_PARAM_QUALITY]: 11,
        [constants.BROTLI_PARAM_LGWIN]: 24,
        [constants.BROTLI_PARAM_SIZE_HINT]: bytes.length,
      },
    });
    const copy = join(site, 'br', version, `${path}.br`);
    await mkdir(dirname(copy), { recursive: true });
    await writeFile(copy, small);
    console.log(path, bytes.length >> 10, 'KB, now', small.length >> 10, 'KB');
  }),
);
