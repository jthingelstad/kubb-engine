// The sliced path against the unsliced one, under wasmoon (tests/slices/drive.lua; docs/SESSION.md
// "Sliced throws"). Each mode plays in a worker of its own (the unsliced reference, one
// step a slice, a zero budget, random budgets); every action's hash and every recording's
// digest must be the reference's, and the reference's hashes the golden corpus's
// (tests/golden/hashes.json).
//
//   node tests/slices/equivalence.mjs                 the sample (`make test`)
//   node tests/slices/equivalence.mjs --all           every golden match (`make slices-all`)
//   node tests/slices/equivalence.mjs --matches m01-grass-off-A,...  [--modes one,zero]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { performance } from 'node:perf_hooks';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..', '..');

// The sample: a computer match, a person's short batons, the throw to go (a tie, then
// against the computer with cpuPlay and raising by hand), and the checked and rebuilt match.
export const SAMPLE = ['m01-grass-off-A', 'm13-grass-off-A-near', 'm22-grid-off-togo-tie',
  'm23-sand-light-togo-cpuplay-anyorder', 'm28-grass-light-A-checked-rebuilt', 'm32-night', 'm34-beach'];
const MODES = ['one', 'zero', 'random'];

async function play(mode, names) {
  const { createEngine } = await import('../node/wasm.mjs');
  const extra = {
    'tests/golden/drive': fs.readFileSync(path.join(repo, 'tests/golden/drive.lua'), 'utf8'),
    'tests/slices/drive': fs.readFileSync(path.join(here, 'drive.lua'), 'utf8'),
  };
  const e = await createEngine({ extra });
  e.lua.global.set('__kubbClock', () => performance.now());
  e.lua.global.set('__names', names ? JSON.stringify(names) : '');
  const t0 = performance.now();
  const text = await e.lua.doString(`
    local names = __names ~= "" and tw.web.json.decode(__names) or nil
    local out = tw.slices.play("${mode}", names)
    return tw.web.json.encode({ matches = out, slices = tw.slices.slices, jobs = tw.slices.jobs,
      probes = tw.slices.probes, held = tw.slices.held })`);
  return { mode, secs: (performance.now() - t0) / 1000, ...JSON.parse(text) };
}

if (!isMainThread) {
  parentPort.postMessage(await play(workerData.mode, workerData.names));
} else {
  const args = process.argv.slice(2);
  let names = SAMPLE, modes = MODES;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--all') names = null;
    else if (args[i] === '--matches') names = args[++i].split(',');
    else if (args[i] === '--modes') modes = args[++i].split(',');
    else throw new Error(`unknown argument ${args[i]}`);
  }
  const golden = JSON.parse(fs.readFileSync(path.join(repo, 'tests/golden/hashes.json'), 'utf8'));
  const byName = new Map(golden.matches.map((m) => [m.name, m]));
  // The Lua driver skips record mode because there are no simulated throws to slice.
  const eligible = golden.matches.map(m => m.name).filter(n => n !== 'm27-record-game');
  const expected = names ? eligible.filter(n => names.includes(n)) : eligible;
  if (!expected.length || (names && expected.length !== names.length))
    throw new Error(`invalid slice selection: expected unique simulated matches, got ${JSON.stringify(names)}`);
  if (!modes.every(m => MODES.includes(m)) || new Set(modes).size !== modes.length)
    throw new Error(`invalid slice modes: ${JSON.stringify(modes)}`);
  const run = (mode) => new Promise((resolve, reject) => {
    const w = new Worker(fileURLToPath(import.meta.url), { workerData: { mode, names } });
    w.once('message', resolve);
    w.once('error', reject);
  });
  const [ref, ...rest] = await Promise.all(['ref', ...modes].map(run));
  for (const r of [ref, ...rest]) {
    if (r.matches.length !== expected.length || r.matches.some((m, i) => m.name !== expected[i]))
      throw new Error(`slices ${r.mode}: did not run the selected matches in corpus order`);
  }
  let fail = 0, actions = 0, recordings = 0;
  for (const m of ref.matches) {
    const g = byName.get(m.name);
    const gh = g.actions.map((a) => `${a.type} ${a.hash}`);
    if (g.start !== m.start || JSON.stringify(gh) !== JSON.stringify(m.hashes)) {
      console.error(`slices: ${m.name}: the reference is not the golden corpus`); fail++;
    }
    actions += m.hashes.length; recordings += m.digests.length;
  }
  for (const r of rest) {
    for (const [i, m] of r.matches.entries()) {
      const w = ref.matches[i];
      if (m.start !== w.start) { console.error(`slices ${r.mode}: ${m.name}: the start differs`); fail++; }
      const n = Math.max(m.hashes.length, w.hashes.length);
      for (let j = 0; j < n; j++) {
        if (m.hashes[j] !== w.hashes[j]) {
          console.error(`slices ${r.mode}: ${m.name}: action ${j + 1}: ${m.hashes[j]} against ${w.hashes[j]}`); fail++; break;
        }
      }
      const k = Math.max(m.digests.length, w.digests.length);
      for (let j = 0; j < k; j++) {
        if (m.digests[j] !== w.digests[j]) {
          console.error(`slices ${r.mode}: ${m.name}: recording ${j + 1}: ${m.digests[j]} against ${w.digests[j]}`); fail++; break;
        }
      }
    }
    console.log(`slices ${r.mode}: ${r.matches.length} matches, ${r.jobs} jobs in ${r.slices} slices, ${r.probes} probes in flight (${r.held} held), ${r.secs.toFixed(1)} s`);
  }
  console.log(`slices: reference ${ref.matches.length} matches, ${actions} actions, ${recordings} recordings, ${ref.secs.toFixed(1)} s`);
  if (fail) { console.error(`slices: ${fail} differences`); process.exit(1); }
  console.log('slices: every hash and recording as the unsliced path');
}
