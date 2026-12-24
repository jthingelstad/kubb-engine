// CI's shards (.github/workflows/validate.yml): a suite's test files, balanced across N shards, so a new file is picked up by itself and lands in exactly one.
// Locally `make test-session` and `make test-wasm` run the same files in one go.
//   node tests/ci/shard.mjs files  <suite> <i>/<n>          the files of shard i (1-based)
//   node tests/ci/shard.mjs run    <suite> <i>/<n> [--jobs J]  run them, J at a time
//   node tests/ci/shard.mjs verify <suite> <n>              every file in exactly one shard
// Suites: session (each file under $LUA, a process of its own) and node (`node --test`,
// under wasmoon; LUA passed through as `make test-wasm` does).
import { execFileSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { availableParallelism } from 'node:os';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const LUA = process.env.LUA || 'lua5.4';
const SECONDS = JSON.parse(fs.readFileSync(path.join(root, 'tests/ci/session-seconds.json')));

// Session files longer than a shard's fair share, run in parts, each a process with every nth
// test (tests/lua/run.lua TEST_PART). Only for a file whose tests stand alone.
const PARTS = {
  'tests/lua/session/test_mode_speed_shuffle.lua': 3,
  'tests/lua/session/test_mode_shared.lua': 5,
};

// Make expands the same globs it passes to the local test runners.
const SUITES = ['session', 'node'];

export function suiteFiles(suite) {
  const listing = execFileSync('make', ['--no-print-directory', '-s', `list-${suite}-tests`], {
    cwd: root, encoding: 'utf8',
  });
  const files = listing.trimEnd().split('\n').filter(Boolean).sort();
  for (const f of files) {
    if (!fs.statSync(path.join(root, f), { throwIfNoEntry: false })?.isFile())
      throw new Error(`test file missing: ${f}`);
  }
  if (suite !== 'session') return files;
  for (const f of Object.keys(PARTS)) if (!files.includes(f)) throw new Error(`PARTS names a file not in the suite: ${f}`);
  return files.flatMap(f => PARTS[f] ? Array.from({ length: PARTS[f] }, (_, k) => `${f}#${k + 1}/${PARTS[f]}`) : [f]);
}

export function shardFiles(suite, i, n, files = suiteFiles(suite)) {
  if (suite === 'session') {
    // Measured on Actions. A stale estimate changes order only, never membership.
    const weight = f => SECONDS[f] || 3;
    const groups = Array.from({length: n}, () => ({load: 0, files: []}));
    for (const f of [...files].sort((a,b) => weight(b) - weight(a))) {
      const g = groups.reduce((a,b) => a.load <= b.load ? a : b);
      g.files.push(f);
      g.load += weight(f);
    }
    return groups[i - 1].files;
  }
  // The strength gate launches a full pool of native game workers. Give it a
  // runner of its own so it does not compete with the Wasmoon tests for cores.
  if (suite === 'node' && n > 1) {
    const pro = 'tests/node/strength-pro.test.mjs';
    if (n >= 4) {
      if (!files.includes(pro)) throw new Error('pro strength gate missing from the Node suite');
      if (i === n) return [pro];
      files = files.filter(f => f !== pro);
      n -= 1;
    }
    const strength = 'tests/node/strength.test.mjs';
    if (!files.includes(strength)) throw new Error('strength gate missing from the Node suite');
    if (i === n) return [strength];
    files = files.filter(file => file !== strength);
    n -= 1;
  }
  return files.filter((_, k) => k % n === i - 1);
}

function parseShard(s) {
  const m = /^(\d+)\/(\d+)$/.exec(s || '');
  if (!m || +m[1] < 1 || +m[1] > +m[2]) throw new Error(`a shard is i/n with 1 <= i <= n, not ${s}`);
  return [+m[1], +m[2]];
}

function verify(suite, n) {
  const problems = [];
  const all = suiteFiles(suite);
  if (!all.length) problems.push(`the ${suite} suite has no files`);
  const seen = new Map();
  for (let i = 1; i <= n; i++) for (const f of shardFiles(suite, i, n, all)) seen.set(f, (seen.get(f) || 0) + 1);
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
      const [file, part = '1/1'] = f.split('#');
      const r = await runOne(LUA, ['tests/lua/run.lua', file], { TEST_PART: part });
      const ok = r.code === 0;
      // tests/ci/session-seconds.json balances the shards: say when it no longer does
      const planned = SECONDS[f] || 3;
      if (gh && r.secs > 60 && r.secs > 2 * planned)
        console.log(`::warning file=tests/ci/session-seconds.json::${f} took ${Math.round(r.secs)} s, planned as ${planned}`);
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
  if (!SUITES.includes(suite)) { console.error(`shard: the suite is ${SUITES.join(' or ')}`); return 2; }
  if (cmd === 'verify') return verify(suite, Number(shard));
  const [i, n] = parseShard(shard);
  const files = shardFiles(suite, i, n);
  if (cmd === 'files') { console.log(files.join('\n')); return 0; }
  if (cmd !== 'run') { console.error('shard: files | run | verify'); return 2; }
  const j = rest.indexOf('--jobs');
  const jobs = j >= 0 ? Number(rest[j + 1]) : availableParallelism();
  if (!Number.isSafeInteger(jobs) || jobs < 1) { console.error('shard: --jobs requires a positive integer'); return 2; }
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
