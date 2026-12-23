// The golden hashes of the game modes (docs/MODES.md "Preview revisions"), apart from Kubb's
// corpus: for each mode with a file here, whole computer matches under wasmoon, the reference
// platform, with the hash after every action.
//   tests/golden/modes/<id>.json   { id, engine, matches: [{ name, version, opts, start, actions, over }] }
//   node tests/golden/modes.mjs --check [id]   fail unless every hash is as recorded
//   node tests/golden/modes.mjs --write [id]   play them again and record
// A file's `opts` are its matches: to add one, add { name, opts } and write. Each match has the
// version of the game it plays (the engine's `modes`: "2", or "1.3" for a game with a rules
// number of its own), and --write refuses to move a match's hash while neither that version nor
// the engine's major.minor has gone up (an older client could be playing the same match).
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
  const versionOf = (game) => (def.games?.find((g) => g.id === game) ?? def).version;
  const out = [];
  for (const { name, opts } of matches) {
    e.call('useTune', { name: 'pointer' });
    e.call('new', { mode: 'match', cpu: 'both', ...opts, variant: id });
    const start = e.call('hash').hash;
    const { steps, need } = e.call('cpuPlay', {});
    if (need.kind !== 'over') throw new Error(`golden: ${id} ${name} did not end`);
    out.push({ name, version: versionOf(opts.game), opts, start, over: need.title,
      actions: steps.map((s) => `${s.a.type} ${s.h}`) });
  }
  e.lua.global.close();
  return { id, engine: line(version), matches: out };
}

// What of a match moved between the one recorded and the one played now, or null.
function moved(w, h) {
  if (w.start !== h.start) return 'the starting hash';
  const n = Math.max(w.actions.length, h.actions.length);
  for (let j = 0; j < n; j++) if (w.actions[j] !== h.actions[j]) return `action ${j + 1}`;
  return w.over !== h.over ? 'the result' : null;
}

// The first difference between a recorded corpus and one played now, or null.
export function difference(want, have) {
  for (const [i, w] of want.matches.entries()) {
    const h = have.matches[i];
    if (!w.actions) return `${w.name}: not recorded yet`;
    if (w.version !== h.version) return `${w.name}: recorded at version ${w.version}, the game is at ${h.version}`;
    const what = moved(w, h);
    if (what) return `${w.name}: ${what}`;
  }
  return null;
}

const above = (a, b) => {
  const [x, y] = [a, b].map((v) => v.split('.').map(Number));
  return x[0] !== y[0] ? x[0] > y[0] : (x[1] ?? 0) > (y[1] ?? 0);
};

// Why the matches played now may not be recorded over those there, or null: a hash moved and
// neither its game's version nor the engine's major.minor has gone up.
export function refusal(want, have) {
  if (want.engine !== have.engine) return null;
  for (const [i, w] of want.matches.entries()) {
    const h = have.matches[i];
    const what = w.actions && moved(w, h);
    if (what && !above(h.version, w.version)) return `${w.name} moved (${what}) at the same version ${w.version}`;
  }
  return null;
}

async function main() {
  const [how, only] = process.argv.slice(2);
  for (const id of only ? [only] : modeIds()) {
    const want = read(id);
    const have = await play(id, want.matches);
    if (how === '--write') {
      const no = refusal(want, have);
      if (no) {
        console.error(`golden: ${id}: ${no}: raise the game's version first (docs/MODES.md)`);
        process.exitCode = 1;
        continue;
      }
      fs.writeFileSync(path.join(dir, `${id}.json`), `${JSON.stringify(have, null, 1)}\n`);
      console.log(`golden: wrote ${id}, ${have.matches.length} matches`);
      continue;
    }
    const diff = difference(want, have);
    if (diff) {
      console.error(`golden: ${id}: ${diff}. Raise the game's version, then node tests/golden/modes.mjs --write ${id}`);
      process.exitCode = 1;
    } else console.log(`golden: ${id}: every hash as recorded`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main();
