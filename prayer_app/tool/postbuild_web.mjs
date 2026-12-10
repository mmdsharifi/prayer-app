// Run after `flutter build web`: stamps build/web/sw.js with a content-hash
// version and the list of files to precache for offline use.
// Usage: node tool/postbuild_web.mjs
import { createHash } from 'node:crypto';
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../build/web/', import.meta.url));

// Not precached here: engine/app builds (the worker picks the variant this
// browser uses at install time),
// debug symbols, Flutter's disabled worker, and build bookkeeping. Data packs
// (packs/) are downloaded only when the user asks for them (spec 000 HDT-05).
const skip = (p) =>
  p.startsWith('canvaskit/') ||
  p.startsWith('packs/') ||
  /^main\.dart\.(js|wasm|mjs)$/.test(p) ||
  p.endsWith('.symbols') ||
  p.endsWith('.map') ||
  ['sw.js', 'flutter_service_worker.js', '.last_build_id', 'assets/NOTICES'].includes(p);

async function walk(dir) {
  const out = [];
  for (const e of await readdir(dir, { withFileTypes: true })) {
    const full = join(dir, e.name);
    if (e.isDirectory()) out.push(...(await walk(full)));
    else out.push(relative(root, full).split(sep).join('/'));
  }
  return out;
}

const files = (await walk(root)).sort();
const hash = createHash('sha256');
for (const f of files) {
  if (f === 'sw.js') continue;
  hash.update(f);
  hash.update(await readFile(join(root, f)));
}
const version = hash.digest('hex').slice(0, 12);
const precache = ['./', ...files.filter((f) => !skip(f))];

const swPath = join(root, 'sw.js');
let sw = await readFile(swPath, 'utf8');
if (!sw.includes('__BUILD_VERSION__')) throw new Error('sw.js already stamped or missing placeholders');
sw = sw.replace('__BUILD_VERSION__', version).replace('__PRECACHE_LIST__', JSON.stringify(precache, null, 0))
  .replace('__HAS_WASM__', String(files.includes('main.dart.wasm')));
await writeFile(swPath, sw);
console.log(`sw.js stamped: version ${version}, ${precache.length} files precached, wasm=${files.includes('main.dart.wasm')}`);
