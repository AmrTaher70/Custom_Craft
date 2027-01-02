// Serves the built page of main.dart with its pictures, and keeps what it
// makes: node serve.mjs <build/web> <folder for the results>
import { createServer } from 'node:http';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';

const [, , site, results] = process.argv;
const art = new URL('./art/', import.meta.url).pathname;
mkdirSync(results, { recursive: true });
const types = { js: 'text/javascript', html: 'text/html', json: 'application/json', wasm: 'application/wasm' };

createServer(async (request, response) => {
  const path = decodeURIComponent(new URL(request.url, 'http://x').pathname);
  if (request.method === 'POST') {
    const parts = [];
    for await (const part of request) parts.push(part);
    writeFileSync(join(results, basename(path)), Buffer.concat(parts));
    console.log(basename(path));
    return response.end();
  }
  const file = path.startsWith('/art/')
    ? join(art, basename(path))
    : join(site, join('/', path === '/' ? 'index.html' : path));
  try {
    const bytes = readFileSync(file);
    response.writeHead(200, {
      'Content-Type': types[file.split('.').pop()] ?? 'application/octet-stream',
    });
    response.end(bytes);
  } catch {
    response.writeHead(404).end();
  }
}).listen(8151, '127.0.0.1');
