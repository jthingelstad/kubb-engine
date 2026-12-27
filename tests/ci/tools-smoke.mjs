// Every tool docs/AGENT-REFERENCE.md names, run once at its smallest input, so a tool that
// no test loads cannot rot unseen (CI's `tools` job; locally `make tools-smoke`).
//
//   node tests/ci/tools-smoke.mjs [--list] [name ...]
//
// It first checks that every tool the reference names (a `tools/<path>`, or a backticked
// name with a tools/<name>.lua or .mjs beside it) has a run below or a line in ELSEWHERE
// saying which check already runs it. Then each run: the command, its exit status (0 unless
// the entry says otherwise) and its seconds. Outputs go to a temporary folder and are
// thrown away; nothing here measures anything, it only proves each tool still starts,
// loads the engine and finishes.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const LUA = process.env.LUA || 'lua5.4';
const NODE = process.execPath;

// name: what the reference calls it; run: argv (OUT is the run's own temporary folder),
// then: a second argv run after it in the same folder. The slowest
// first, so the side-by-side runs end together.
const RUNS = [
  { name: 'columnprobe', run: [LUA, 'tools/columnprobe.lua', '--only', 'col6-0.002'] },
  { name: 'slicebench', run: [NODE, 'tools/slicebench.mjs', '--reps', '1', '--budgets', '2', '--parts', 'session'] },
  { name: 'physbench', run: [LUA, 'tools/physbench.lua', 'beach'] },
  { name: 'clusters', run: [LUA, 'tools/clusters.lua', '--n', '1'] },
  { name: 'trustcheck', run: [LUA, 'tools/trustcheck.lua', '--golden', '1', '--matches', '1', '--hands', '1'] },
  { name: 'terrainrest', run: [NODE, 'tools/terrainrest.mjs'] },
  { name: 'impactbench', run: [NODE, 'tools/impactbench.mjs', '--reps', '1', '--jitter', '1'] },
  { name: 'meterprobe', run: [LUA, 'tools/meterprobe.lua', '--n', '4', '--ranges', '4'] },
  { name: 'handprobe', run: [LUA, 'tools/handprobe.lua', '--n', '4'] },
  { name: 'aimprobe', run: [LUA, 'tools/aimprobe.lua', '--n', '2', '--ranges', '4'] },
  { name: 'arrivalprobe', run: [LUA, 'tools/arrivalprobe.lua', '--n', '1', '--layouts', 'lone',
    '--speeds', '6', '--step', '90', '--phases', '1', '--weights', 'engine'] },
  { name: 'kingtrap', run: [LUA, 'tools/kingtrap.lua', '--seeds', '1', '--scenes', 'day'] },
  { name: 'driveprobe', run: [LUA, 'tools/driveprobe.lua', '--n', '2', '--pos', 'group1'] },
  { name: 'impactbench', run: [LUA, 'tools/impactbench.lua', '--reps', '1'] },
  { name: 'releasecost', run: [NODE, 'tools/releasecost.mjs'] },
  { name: 'heliprobe', run: [LUA, 'tools/heliprobe.lua', '--n', '2', '--throws', '2'] },
  { name: 'batonvalue', run: [NODE, 'tools/batonvalue.mjs', 'tests/fixtures/batonvalue'] },
  { name: 'calls', run: [NODE, 'tools/calls.mjs', 'list'] },
  { name: 'physfuzz', run: [LUA, 'tools/physfuzz.lua', '--n', '2'] },
  { name: 'realtiers', run: [NODE, 'tools/realtiers.mjs', 'tests/fixtures/games'] },
  { name: 'realgames', run: [NODE, 'tools/realgames.mjs', 'tests/fixtures/games', 'tests/fixtures/games'] },
  // the Lua halves; the MuJoCo half (mjsim.py, compare.py) needs mujoco, which CI does not install
  { name: 'mjref', run: [LUA, 'tools/mjref/export.lua', 'OUT'],
    then: [LUA, 'tools/mjref/ours.lua', 'OUT', '--only', 'drop-kubb-'] },
  // not named in the reference, but cited by others: core/throwplan.lua's comment and the
  // Playdate repo (its recorder's traces)
  { name: 'spinwall', run: [LUA, 'tools/spinwall.lua', '--quick'] },
  { name: 'replay_traces', run: [LUA, 'tools/replay_traces.lua', 'tests/fixtures/traces/sample.jsonl'] },
  // measures a mode; cited by its folder's README (modes/power)
  { name: 'powergames', run: [LUA, 'tools/powergames.lua', '--n', '1', '--level', 'pro'] },
  // with no key it must stop at setup (exit 2) and never reach the network
  { name: 'watch', run: [NODE, 'tools/watch.mjs', 'aaaaaaaaaaa', '--kind', 'lesson'], status: 2,
    env: { GEMINI_API_KEY: '' } },
];

// tools the reference names that another check already runs whole
const ELSEWHERE = {
  gym: 'CI gym jobs (node tools/gym.mjs --quick)',
  recordgames: 'make test-node (the notation gate)',
  pieces: 'a module every run above loads',
  lint: 'CI lint job (make lint)',
  types: 'CI lint job (make lint)',
  'gym/human-model.json': 'data, read by the gym',
};

export function namedTools(doc, root = ROOT) {
  const names = new Set();
  for (const m of doc.matchAll(/tools\/([A-Za-z0-9_\/.-]+)/g)) {
    names.add(m[1].replace(/\.(lua|mjs)$/, '').replace(/\/$/, ''));
  }
  for (const m of doc.matchAll(/`([a-z][a-z0-9-]*)`/g)) {
    if (['lua', 'mjs'].some((x) => fs.existsSync(path.join(root, 'tools', `${m[1]}.${x}`)))) names.add(m[1]);
  }
  return [...names].sort();
}

export function uncovered(names) {
  const run = new Set(RUNS.map((r) => r.name));
  return names.filter((n) => !run.has(n) && !(n in ELSEWHERE));
}

async function main(argv) {
  const doc = fs.readFileSync(path.join(ROOT, 'docs/AGENT-REFERENCE.md'), 'utf8');
  const names = namedTools(doc);
  const missing = uncovered(names);
  if (missing.length) {
    console.error(`tools-smoke: docs/AGENT-REFERENCE.md names ${missing.join(', ')}, which nothing here runs`);
    return 1;
  }
  if (argv.includes('--list')) {
    for (const n of names) console.log(n in ELSEWHERE ? `${n}: ${ELSEWHERE[n]}` : n);
    return 0;
  }
  const only = argv.filter((a) => !a.startsWith('--'));
  const runs = RUNS.filter((r) => !only.length || only.includes(r.name));
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'tools-smoke-'));
  const t0 = Date.now();
  // side by side on the machine's cores, the longest first; each prints in list order
  const results = new Array(runs.length);
  let next = 0;
  async function worker() {
    while (next < runs.length) {
      const i = next++;
      results[i] = await runOne(runs[i], out);
    }
  }
  try {
    await Promise.all(Array.from({ length: Math.min(runs.length, os.availableParallelism()) }, worker));
  } finally {
    fs.rmSync(out, { recursive: true, force: true });
  }
  let bad = 0;
  for (const r of results) {
    console.log(`${r.ok ? 'ok  ' : 'FAIL'} ${r.seconds.toFixed(1).padStart(6)} s  ${r.shown}`);
    if (!r.ok) {
      bad++;
      console.log(`  exit ${r.status}${r.signal ? ` (${r.signal})` : ''}, wanted ${r.want}`);
      console.log(r.output.trim().split('\n').slice(-12).map((l) => `  ${l}`).join('\n'));
    }
  }
  console.log(`tools-smoke: ${bad ? `${bad} failed` : 'every tool ran'} (${((Date.now() - t0) / 1000).toFixed(0)} s`
    + ` on ${os.availableParallelism()} cores; ${Object.keys(ELSEWHERE).length} run elsewhere: --list)`);
  return bad ? 1 : 0;
}

async function runOne(r, root) {
  const out = fs.mkdtempSync(path.join(root, 'run-'));
  const t = Date.now();
  const shown = [];
  let res;
  for (const cmd of [r.run, r.then].filter(Boolean)) {
    res = await runCmd(cmd, r, out);
    shown.push(res.shown);
    if (!res.ok) break;
  }
  return { ...res, shown: shown.join(' && '), seconds: (Date.now() - t) / 1000 };
}

function runCmd(cmd, r, out) {
  const argvR = cmd.map((a) => (a === 'OUT' ? out : a));
  const shown = argvR.map((a) => (a === out ? '<tmp>' : a)).join(' ').replace(NODE, 'node');
  const want = cmd === r.run ? r.status ?? 0 : 0;
  return new Promise((resolve) => {
    const p = spawn(argvR[0], argvR.slice(1), { cwd: ROOT, env: { ...process.env, ...(r.env || {}) },
      timeout: 300_000 });
    let output = '';
    const keep = (d) => { output = (output + d).slice(-20000); };
    p.stdout.on('data', keep);
    p.stderr.on('data', keep);
    p.on('error', (e) => { output += String(e); });
    p.on('close', (status, signal) => resolve({ ok: status === want, status, signal, want, shown, output }));
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2));
}
