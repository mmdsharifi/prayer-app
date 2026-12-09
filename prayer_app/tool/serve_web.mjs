// Serves build/web under /prayer-app/ with gzip, mimicking GitHub Pages.
// Usage: node tool/serve_web.mjs [port] [latencyMs]
// latencyMs adds a delay per request to mimic a slow mobile link.
import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { extname, join, normalize } from 'node:path';
import { gzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../build/web/', import.meta.url));
// Dev-only: /dev/* serves the source tree (e.g. /dev/tool/scene_preview.html).
const srcRoot = fileURLToPath(new URL('../', import.meta.url));
const base = '/prayer-app/';
const port = Number(process.argv[2] ?? 5055);
const latency = Number(process.argv[3] ?? 0);
const types = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.otf': 'font/otf', '.bin': 'application/octet-stream',
  '.css': 'text/css', '.webmanifest': 'application/manifest+json',
};
const compressible = new Set(['.html', '.js', '.mjs', '.json', '.wasm', '.svg', '.ttf', '.otf', '.css', '.symbols', '']);

createServer(async (req, res) => {
  if (latency) await new Promise((r) => setTimeout(r, latency));
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/' ) { res.writeHead(302, { location: base }); return res.end(); }
  const dev = url.pathname.startsWith('/dev/');
  if (!dev && !url.pathname.startsWith(base)) { res.writeHead(404); return res.end(); }
  const top = dev ? srcRoot : root;
  let rel = decodeURIComponent(url.pathname.slice(dev ? 5 : base.length)) || 'index.html';
  let file = normalize(join(top, rel));
  if (!file.startsWith(top)) { res.writeHead(403); return res.end(); }
  try {
    if ((await stat(file)).isDirectory()) file = join(file, 'index.html');
    let body = await readFile(file);
    const ext = extname(file);
    const headers = { 'content-type': types[ext] ?? 'application/octet-stream', 'cache-control': 'no-cache' };
    if (compressible.has(ext) && /gzip/.test(req.headers['accept-encoding'] ?? '')) {
      body = gzipSync(body);
      headers['content-encoding'] = 'gzip';
    }
    res.writeHead(200, headers);
    res.end(body);
  } catch {
    res.writeHead(404);
    res.end('not found');
  }
}).listen(port, () => console.log(`serving ${root} at http://localhost:${port}${base}`));
