// The sha256 of everything native/web/kubb.wasm is built from here: the C and its build script.
// tools/native/web.sh compiles it in; tools/manifest.mjs reads it back out of the file.
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');

export function builtFrom() {
  const files = fs.readdirSync(path.join(root, 'native')).filter((f) => /^(phys.*\.[ch]|web\.c)$/.test(f)).sort()
    .map((f) => `native/${f}`);
  const h = createHash('sha256');
  for (const f of [...files, 'tools/native/web.sh']) h.update(f).update('\0').update(fs.readFileSync(path.join(root, f)));
  return h.digest('hex');
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) console.log(builtFrom());
