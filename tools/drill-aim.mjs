// Portable reference runner for the two field-only drill measurements.
// Run workers as separate processes. Keep stdout for the numeric table.
import { readFileSync } from 'node:fs';
import { createEngine } from '../tests/node/wasm.mjs';
import { developmentSources } from './development.mjs';

const [mode, surface, ...options] = process.argv.slice(2);
const check = mode === 'check';
if ((!check && mode !== 'measure') || !/^(grass|detail|sand|snow|foam|grid|regolith)$/.test(surface) ||
    options.length > (check ? 1 : 2) || options.some(x => !/^[1-9][0-9]*$/.test(x))) {
  throw Error('node tools/drill-aim.mjs measure SURFACE [INDEX WORKERS] | check SURFACE [COUNT]');
}
const file = check ? 'check-drill-aim.lua' : 'calibrate-drills.lua';
const source = readFileSync(new URL(file, import.meta.url), 'utf8');
const { lua } = await createEngine({ sources: developmentSources({field: true}) });
try {
  const args = [surface, ...options].map(x => JSON.stringify(x));
  await lua.doString('local arg={' + args.join(',') + '}\n' + source);
} finally {
  lua.global.close();
}
