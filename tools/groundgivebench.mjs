// Measure a whole ordinary session throw in the client's Wasmoon runtime.
import { readFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';
import { createEngine } from '../tests/node/wasm.mjs';

const [mode = 'on', scene = 'day', kind = 'baton'] = process.argv.slice(2);
if (!['on', 'off'].includes(mode) || !['day', 'beach'].includes(scene) || !['baton', 'inkast'].includes(kind)) {
  throw new Error('Usage: node tools/groundgivebench.mjs [on|off] [day|beach] [baton|inkast]');
}
const { lua } = await createEngine();
try {
  for (const [key, value] of Object.entries({ mode, scene, kind, now: () => performance.now() })) {
    lua.global.set(key, value);
  }
  await lua.doString(readFileSync(new URL('./groundgivebench.lua', import.meta.url), 'utf8'));
} finally {
  lua.global.close();
}
