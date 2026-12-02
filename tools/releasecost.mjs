// Measure a whole ordinary session throw in the client's Wasmoon runtime.
import { readFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';
import { createEngine } from '../tests/node/wasm.mjs';

// node tools/releasecost.mjs [scene] [baton|king|inkast]: one ordinary dial release in a
// seeded match (seed 77): the opening baton at a base kubb, an opening baton aimed at the
// king, or the first inkast. Times the release (world build, the throw to rest, playback)
// and its replay from the snapshot before it.
const [scene = 'day', kind = 'baton'] = process.argv.slice(2);
if (!['baton', 'king', 'inkast'].includes(kind)) {
  throw new Error('Usage: node tools/releasecost.mjs [scene id] [baton|king|inkast]');
}
const { lua } = await createEngine();
try {
  for (const [key, value] of Object.entries({ scene, kind, now: () => performance.now() })) {
    lua.global.set(key, value);
  }
  await lua.doString(readFileSync(new URL('./releasecost.lua', import.meta.url), 'utf8'));
} finally {
  lua.global.close();
}
