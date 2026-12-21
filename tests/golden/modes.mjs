// The golden hashes of the game modes (docs/MODES.md "Preview revisions"), apart from Kubb's
// corpus: for each mode with a file here, whole computer matches under wasmoon, the reference
// platform, with the hash after every action.
//   tests/golden/modes/<id>.json   { id, rev, engine, matches: [{ name, opts, start, actions, over }] }
//   node tests/golden/modes.mjs --check [id]   fail unless every hash is as recorded
//   node tests/golden/modes.mjs --write [id]   play them again and record
// A file's `opts` are its matches: to add one, add { name, opts } and write. A mode is pinned to
// its `rev`, so --write refuses to move a hash while neither the mode's rev nor the engine's
// major.minor has gone up (an older client could be playing the same match).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createEngine } from '../node/wasm.mjs';

const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), 'modes');
const line = (version) => version.split('.').slice(0, 2).join('.');

export function modeIds() {
  return fs.readdirSync(dir).filter((f) => f.endsWith('.json')).map((f) => f.slice(0, -5)).sort();
}
export const read = (id) => JSON.parse(fs.readFileSync(path.join(dir, `${id}.json`), 'utf8'));

export async function play(id, matches) {
  const e = await createEngine();
  const version = e.call('engineVersion').version;
  const def = e.call('modes').modes.find((m) => m.id === id);
  if (!def) throw new Error(`golden: the engine has no mode ${id}`);
  const out = [];
  for (const { name, opts } of matches) {
    e.call('useTune', { name: 'pointer' });
    e.call('new', { mode: 'match', cpu: 'both', ...opts, variant: id });
    const start = e.call('hash').hash;
    const { steps, need } = e.call('cpuPlay', {});
    if (need.kind !== 'over') throw new Error(`golden: ${id} ${name} did not end`);
    out.push({ name, opts, start, over: need.title, actions: steps.map((s) => `${s.a.type} ${s.h}`) });
  }
  e.lua.global.close();
  return { id, rev: def.rev, engine: line(version), matches: out };
}

// The first difference between a recorded corpus and one played now, or null.
export function difference(want, have) {
  if (want.rev !== have.rev) return `recorded at rev ${want.rev}, the mode is at rev ${have.rev}`;
  for (const [i, w] of want.matches.entries()) {
    const h = have.matches[i];
    if (w.start !== h.start) return `${w.name}: the starting hash`;
    const n = Math.max(w.actions.length, h.actions.length);
    for (let j = 0; j < n; j++) if (w.actions[j] !== h.actions[j]) return `${w.name}: action ${j + 1}`;
    if (w.over !== h.over) return `${w.name}: the result`;
  }
  return null;
}

async function main() {
  const [how, only] = process.argv.slice(2);
  for (const id of only ? [only] : modeIds()) {
    const want = read(id);
    const have = await play(id, want.matches);
    const recorded = { ...want, matches: want.matches.filter((m) => m.actions) };
    const old = recorded.matches.map((m) => m.name);
    const diff = difference(recorded, { ...have, matches: have.matches.filter((m) => old.includes(m.name)) });
    if (how === '--write') {
      if (diff && old.length && have.rev <= want.rev && have.engine === want.engine) {
        console.error(`golden: ${id} moved (${diff}) at the same rev ${want.rev}: raise the mode's rev first`);
        process.exitCode = 1;
        continue;
      }
      fs.writeFileSync(path.join(dir, `${id}.json`), `${JSON.stringify(have, null, 1)}\n`);
      console.log(`golden: wrote ${id}, rev ${have.rev}, ${have.matches.length} matches`);
    } else if (diff) {
      console.error(`golden: ${id}: ${diff}. Raise the mode's rev, then node tests/golden/modes.mjs --write ${id}`);
      process.exitCode = 1;
    } else console.log(`golden: ${id}, rev ${have.rev}: every hash as recorded`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main();
