// CI's shards (.github/workflows/validate.yml): a suite's test files, sorted, dealt round
// robin into N shards, so a new file is picked up by itself and lands in exactly one.
// Locally `make test-session` and `make test-wasm` run the same files in one go.
//   node tests/ci/shard.mjs files  <suite> <i>/<n>          the files of shard i (1-based)
//   node tests/ci/shard.mjs run    <suite> <i>/<n> [--jobs J]  run them, J at a time
//   node tests/ci/shard.mjs verify <suite> <n>              every file in exactly one shard,
//                                                           and the suite's globs are the Makefile's
// Suites: session (each file under $LUA, a process of its own) and node (`node --test`,
// under wasmoon; LUA passed through as `make test-wasm` does).
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { availableParallelism } from 'node:os';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const LUA = process.env.LUA || 'lua5.4';

// Each suite's globs must be the ones its Makefile target runs (verify checks).
const SUITES = {
  session: { target: 'test-session', globs: ['tests/lua/session/test_*.lua', 'tests/lua/session/direct/test_*.lua'] },
  node: { target: 'test-wasm', globs: ['tests/node/*.test.mjs'] },
};

function expand(glob) {
  const dir = path.dirname(glob);
  const re = new RegExp('^' + path.basename(glob).split('*').map((s) => s.replace(/[.+?^${}()|[\]\\]/g, '\\$&')).join('.*') + '$');
  return fs.readdirSync(path.join(root, dir)).filter((f) => re.test(f)).map((f) => `${dir}/${f}`);
}

export function suiteFiles(suite) {
  return [...new Set(SUITES[suite].globs.flatMap(expand))].sort();
}

export function shardFiles(suite, i, n) {
  let files = suiteFiles(suite);
  // The strength gate launches a full pool of native game workers. Give it a
  // runner of its own so it does not compete with the Wasmoon tests for cores.
  if (suite === 'node' && n > 1) {
    const strength = 'tests/node/strength.test.mjs';
    if (!files.includes(strength)) throw new Error('strength gate missing from the Node suite');
    if (i === n) return [strength];
    files = files.filter(file => file !== strength);
    n -= 1;
  }
  return files.filter((_, k) => k % n === i - 1);
}

function makefileGlobs(target) {
  const lines = fs.readFileSync(path.join(root, 'Makefile'), 'utf8').split('\n');
  const at = lines.findIndex((l) => l.startsWith(`${target}:`));
  if (at < 0) throw new Error(`no ${target} target in the Makefile`);
  const out = [];
  for (let k = at + 1; k < lines.length && lines[k].startsWith('\t'); k++)
    for (const m of lines[k].matchAll(/tests\/[^\s"']*\*[^\s"']*/g)) out.push(m[0]);
  return out.sort();
}

function parseShard(s) {
  const m = /^(\d+)\/(\d+)$/.exec(s || '');
  if (!m || +m[1] < 1 || +m[1] > +m[2]) throw new Error(`a shard is i/n with 1 <= i <= n, not ${s}`);
  return [+m[1], +m[2]];
}

function verify(suite, n) {
  const problems = [];
  const want = [...SUITES[suite].globs].sort(), make = makefileGlobs(SUITES[suite].target);
  if (JSON.stringify(want) !== JSON.stringify(make))
    problems.push(`the ${suite} suite's globs (${want.join(' ')}) are not make ${SUITES[suite].target}'s (${make.join(' ')})`);
  const all = suiteFiles(suite);
  if (!all.length) problems.push(`the ${suite} suite has no files`);
  const seen = new Map();
  for (let i = 1; i <= n; i++) for (const f of shardFiles(suite, i, n)) seen.set(f, (seen.get(f) || 0) + 1);
  for (const f of all) if (seen.get(f) !== 1) problems.push(`${f} runs in ${seen.get(f) || 0} shards`);
  for (const f of seen.keys()) if (!all.includes(f)) problems.push(`${f} is in a shard but not in the suite`);
  if (problems.length) { console.error(`shard verify ${suite}:\n  ${problems.join('\n  ')}`); return 1; }
  console.log(`shard verify ${suite}: ${all.length} files, each in exactly one of ${n} shards`);
  return 0;
}

function runOne(cmd, args, env) {
  return new Promise((resolve) => {
    const t0 = Date.now();
    const p = spawn(cmd, args, { cwd: root, env: { ...process.env, ...env } });
    let out = '';
    p.stdout.on('data', (d) => { out += d; });
    p.stderr.on('data', (d) => { out += d; });
    p.on('error', (e) => resolve({ code: 1, out: out + String(e), secs: (Date.now() - t0) / 1000 }));
    p.on('close', (code, signal) => resolve({ code: code ?? 1, signal, out, secs: (Date.now() - t0) / 1000 }));
  });
}

async function runSession(files, jobs) {
  const gh = !!process.env.GITHUB_ACTIONS;
  const failed = [];
  let next = 0;
  async function worker() {
    while (next < files.length) {
      const f = files[next++];
      const r = await runOne(LUA, ['tests/lua/run.lua', f]);
      const ok = r.code === 0;
      const head = `${ok ? 'PASS' : 'FAIL'} ${f} (${r.secs.toFixed(1)} s)${r.signal ? ` signal ${r.signal}` : ''}`;
      // a passing file's output folds away on GitHub; a failing one's stays open
      if (ok && gh) process.stdout.write(`::group::${head}\n${r.out}::endgroup::\n`);
      else process.stdout.write(`${head}\n${r.out}`);
      if (!ok) failed.push(f);
    }
  }
  await Promise.all(Array.from({ length: Math.min(jobs, files.length) }, worker));
  if (failed.length) { console.error(`\n${failed.length} of ${files.length} files failed:\n  ${failed.join('\n  ')}`); return 1; }
  console.log(`\n${files.length} files passed`);
  return 0;
}

async function main(argv) {
  const [cmd, suite, shard, ...rest] = argv;
  if (!SUITES[suite]) { console.error(`shard: the suite is ${Object.keys(SUITES).join(' or ')}`); return 2; }
  if (cmd === 'verify') return verify(suite, Number(shard));
  const [i, n] = parseShard(shard);
  const files = shardFiles(suite, i, n);
  if (cmd === 'files') { console.log(files.join('\n')); return 0; }
  if (cmd !== 'run') { console.error('shard: files | run | verify'); return 2; }
  const j = rest.indexOf('--jobs');
  const jobs = j >= 0 ? Number(rest[j + 1]) : availableParallelism();
  if (!files.length) { console.error(`shard ${suite} ${i}/${n}: no files`); return 1; }
  console.log(`shard ${suite} ${i}/${n}: ${files.length} files, ${jobs} at a time`);
  if (suite === 'session') return runSession(files, jobs);
  const r = await new Promise((resolve) => {
    const p = spawn(process.execPath, ['--test', `--test-concurrency=${jobs}`, ...files], { cwd: root, stdio: 'inherit', env: { ...process.env, LUA } });
    p.on('close', (code) => resolve(code ?? 1));
  });
  return r;
}

process.exitCode = await main(process.argv.slice(2));
