// The golden hashes (docs/DETERMINISM.md): tests/golden/drive.lua's matches played
// under wasmoon, the reference platform, with the hash after every action.
//   node tests/golden/golden.mjs --check            fail unless they match hashes.json exactly
//   node tests/golden/golden.mjs --write            rewrite hashes.json (`make golden`: deliberate;
//                                                   refused unless the version rule allows it)
//   node tests/golden/golden.mjs --compare <file>   how many actions another run (native.lua) agrees on
//   node tests/golden/golden.mjs --check --shard i/n   CI's shard i of n: its matches by name
//                                                   (tests/ci/golden-seconds.json balances them),
//                                                   each in a fresh Lua state; no version rule
//   node tests/golden/golden.mjs --rule             the version rule alone, played nothing (CI
//                                                   runs it once beside the shards)
//   node tests/golden/golden.mjs --as v3.3.2        does Kubb play as that release did? A snapshot
//                                                   names its engine's major.minor, so a new minor
//                                                   moves every hash; this plays under the release's
//                                                   own name and compares with its corpus
// --check alone plays every match in one state, in order, as the corpus was written; the
// shards play each match in a state of its own, so together they show that no match's hashes
// depend on the matches before it (tests/node/golden-order.test.mjs plays some out of order).
// --check and --write apply the version rule (tests/golden/rule.mjs, docs/VERSIONING.md): a hash that moves
// needs a higher major.minor than the base the change is made from.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { createEngine } from '../node/wasm.mjs';
import { bundleLua } from '../../tools/bundle.mjs';
import { readBase, diffCorpus, resultDifference, writeDecision, baseError, corpusVersionError, generatedTables, staleTables } from './rule.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const corpusPath = path.join(here, 'hashes.json');
const repo = path.resolve(here, '..', '..');

const driver = () => ({ 'tests/golden/drive': fs.readFileSync(path.join(here, 'drive.lua'), 'utf8') });

export async function playAll({ sources } = {}) {
  const e = await createEngine({ sources, extra: driver() });
  const version = e.call('engineVersion').version;
  const json = await e.lua.doString(`
    local out = {}
    for i, m in ipairs(tw.golden.matches()) do out[i] = tw.golden.play(m) end
    return tw.web.json.encode({ matches = out })`);
  return { version, tune: 'pointer', ...JSON.parse(json) };
}

// The driver's match names, in order, and the engine's version, from a state that plays
// nothing.
export async function matchNames() {
  const e = await createEngine({ extra: driver() });
  const version = e.call('engineVersion').version;
  const names = JSON.parse(await e.lua.doString(`
    local out = {}
    for i, m in ipairs(tw.golden.matches()) do out[i] = m.name end
    return tw.web.json.encode(out)`));
  e.lua.global.close();
  return { version, names };
}

// The named matches, in the order given, all in one state (fresh: true, each in a state of
// its own). Returns them as playAll's corpus does.
export async function playNamed(names, { fresh = false } = {}) {
  const extra = driver();
  let e = null;
  const matches = [];
  let version;
  for (const name of names) {
    if (!e || fresh) {
      if (e) e.lua.global.close();
      e = await createEngine({ extra });
      version = e.call('engineVersion').version;
    }
    const json = await e.lua.doString(`
      for _, m in ipairs(tw.golden.matches()) do
        if m.name == ${JSON.stringify(name)} then return tw.web.json.encode(tw.golden.play(m)) end
      end
      error("golden: no match named " .. ${JSON.stringify(name)})`);
    matches.push(JSON.parse(json));
  }
  if (e) e.lua.global.close();
  return { version, tune: 'pointer', matches };
}

// CI's golden shards: every match name in exactly one of n, balanced by the seconds a match
// took (tests/ci/golden-seconds.json; a stale or missing estimate changes the balance only,
// never membership). Longest first onto the lightest shard, ties by name.
export function goldenShards(names, n, seconds = JSON.parse(fs.readFileSync(path.join(repo, 'tests/ci/golden-seconds.json'), 'utf8'))) {
  const weight = (name) => seconds[name] ?? 5;
  const shards = Array.from({ length: n }, () => ({ load: 0, names: [] }));
  const order = [...names].sort((a, b) => weight(b) - weight(a) || (a < b ? -1 : a > b ? 1 : 0));
  for (const name of order) {
    const g = shards.reduce((a, b) => (a.load <= b.load ? a : b));
    g.names.push(name);
    g.load += weight(name);
  }
  // each shard plays its matches in corpus order
  return shards.map((g) => names.filter((x) => g.names.includes(x)));
}

function parseShard(s) {
  const m = /^(\d+)\/(\d+)$/.exec(s || '');
  if (!m || +m[1] < 1 || +m[1] > +m[2]) throw new Error(`golden: a shard is i/n with 1 <= i <= n, not ${s}`);
  return [+m[1], +m[2]];
}

// The version rule against the base (rule.mjs), for --check and --rule. Exits on a failure.
function checkRule(want, version) {
  const base = readBase(repo);
  if (base.error) { console.error(base.error); process.exit(1); }
  if (base.missing) console.log(`golden: notice: ${base.missing}, so the version rule against the base was not checked`);
  else if (!base.corpus) console.log(`golden: notice: ${base.label} has no golden corpus; the version rule against it was not checked`);
  else {
    const diff = diffCorpus(base.corpus, want);
    const err = baseError({ engine: version, base, diff });
    if (err) { console.error(err); process.exit(1); }
    const stale = staleTables({ engine: version, moved: diff.moved, tables: generatedTables(repo) });
    if (stale) console.log(stale);
    console.log(`golden: the version rule holds against ${base.label} (engine ${base.version} there, ${version} here)`);
  }
}

// The first difference between two corpora, and how many actions agree.
export function compare(want, have) {
  let actions = 0, agree = 0, prefix = 0, first = null, result = null;
  const n = Math.max(want.matches.length, have.matches.length);
  for (let i = 0; i < n; i++) {
    const w = want.matches[i], h = have.matches[i];
    if (!w || !h) { first ??= `match ${i + 1} is in one corpus only`; continue; }
    result ??= resultDifference(w, h);
    if (w.start !== h.start) first ??= `${w.name}: the starting hash`;
    const len = Math.max(w.actions.length, h.actions.length);
    let together = w.start === h.start;
    for (let j = 0; j < len; j++) {
      actions++;
      const same = w.actions[j] && h.actions[j] && w.actions[j].hash === h.actions[j].hash && w.actions[j].type === h.actions[j].type;
      if (same) agree++;
      else first ??= `${w.name}: action ${j + 1}`;
      together = together && same;
      if (together) prefix++;
    }
  }
  return { actions, agree, prefix, first, result };
}

// One action a line, so a diff of the corpus shows where a change moved the hashes.
function format(corpus) {
  const { matches, ...head } = corpus;
  const lines = Object.entries(head).map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)},`);
  const ms = matches.map((m) => {
    const { actions, ...rest } = m;
    const acts = actions.map((a) => `      ${JSON.stringify(a)}`).join(',\n');
    return `    {\n      ${JSON.stringify(rest).slice(1, -1)},\n      "actions": [\n${acts.replace(/^      /gm, '        ')}\n      ]\n    }`;
  });
  return `{\n${lines.join('\n')}\n  "matches": [\n${ms.join(',\n')}\n  ]\n}\n`;
}

async function main() {
  const [mode, file] = process.argv.slice(2);
  if (mode === '--compare') {
    const want = JSON.parse(fs.readFileSync(corpusPath, 'utf8'));
    const r = compare(want, JSON.parse(fs.readFileSync(file, 'utf8')));
    console.log(`${r.agree} of ${r.actions} actions agree (${r.prefix} before each match first differs)${r.first ? `; first difference: ${r.first}` : ''}`);
    if (r.result) console.log(`first result difference: ${r.result}`);
    return;
  }
  const shardAt = process.argv.indexOf('--shard');
  if (mode === '--rule' || (mode === '--check' && shardAt > 0)) {
    const want = JSON.parse(fs.readFileSync(corpusPath, 'utf8'));
    const { version, names } = await matchNames();
    const tooNew = corpusVersionError(want.version, version);
    if (tooNew) { console.error(tooNew); process.exit(1); }
    const recorded = want.matches.map((m) => m.name);
    if (JSON.stringify(names) !== JSON.stringify(recorded)) {
      console.error(`golden: the driver's matches (${names.length}) are not the corpus's (${recorded.length}), name for name and in order.\n` +
        'Adding or removing a match is `make golden` (docs/VERSIONING.md).');
      process.exit(1);
    }
    if (mode === '--rule') {
      checkRule(want, version);
      return;
    }
    const [i, n] = parseShard(process.argv[shardAt + 1]);
    const shards = goldenShards(names, n);
    const mine = shards[i - 1];
    if (!mine.length) { console.error(`golden: shard ${i}/${n} has no matches`); process.exit(1); }
    const t0 = performance.now();
    const have = await playNamed(mine, { fresh: true });
    const secs = ((performance.now() - t0) / 1000).toFixed(1);
    const r = compare({ matches: want.matches.filter((m) => mine.includes(m.name)) }, have);
    if (r.first || r.actions !== r.agree) {
      console.error(`golden: shard ${i}/${n}: ${r.agree} of ${r.actions} actions agree; first difference: ${r.first}.\n` +
        'This change is not hash-neutral: it needs a minor version bump and `make golden` (docs/VERSIONING.md).');
      process.exit(1);
    }
    if (r.result) {
      console.error(`golden: match result differs: ${r.result}. Review the change before running make golden.`);
      process.exit(1);
    }
    console.log(`golden: shard ${i}/${n}: ${mine.length} of ${names.length} matches, ${r.actions} actions, every hash and result as recorded, each match in a fresh state (${secs} s)`);
    console.log(`  ${mine.join(' ')}`);
    return;
  }
  if (mode === '--as') {
    const ref = process.argv[3];
    const show = (file) => execFileSync('git', ['show', `${ref}:${file}`], { cwd: repo, encoding: 'utf8', maxBuffer: 1 << 28 });
    const want = JSON.parse(show('tests/golden/hashes.json'));
    const have = await playAll({ sources: { ...bundleLua(), version: show('version.lua') } });
    const r = compare(want, have);
    if (r.first || r.actions !== r.agree || r.result) {
      console.error(`golden: not as ${ref}: ${r.agree} of ${r.actions} actions agree; first difference: ${r.first || r.result}`);
      process.exit(1);
    }
    console.log(`golden: Kubb plays as ${ref}: ${have.matches.length} matches, ${r.actions} actions, every hash and result`);
    return;
  }
  const t0 = performance.now();
  const corpus = await playAll();
  const secs = ((performance.now() - t0) / 1000).toFixed(1);
  const total = corpus.matches.reduce((s, m) => s + m.actions.length, 0);
  if (mode === '--write') {
    const want = JSON.parse(fs.readFileSync(corpusPath, 'utf8'));
    const base = readBase(repo);
    if (base.error) { console.error(base.error); process.exit(1); }
    if (base.missing) console.log(`golden: notice: ${base.missing}; the corpus's own version (${want.version}) stands for the base`);
    const diff = diffCorpus(want, corpus);
    const d = writeDecision({ engine: corpus.version, corpusVersion: want.version, base: base.version ? base : null, diff });
    if (!d.write) {
      if (d.refused) { console.error(d.message); process.exit(1); }
      console.log(d.message);
      return;
    }
    if (d.message) console.log(d.message);
    const stale = staleTables({ engine: corpus.version, moved: diff.moved, tables: generatedTables(repo) });
    if (stale) console.log(stale);
    if (d.keepVersion) corpus.version = want.version;
    fs.writeFileSync(corpusPath, format(corpus));
    console.log(`golden: wrote ${corpus.matches.length} matches, ${total} actions, version ${corpus.version} (${secs} s)`);
  } else if (mode === '--check') {
    const want = JSON.parse(fs.readFileSync(corpusPath, 'utf8'));
    const tooNew = corpusVersionError(want.version, corpus.version);
    if (tooNew) { console.error(tooNew); process.exit(1); }
    const r = compare(want, corpus);
    if (r.first || r.actions !== r.agree) {
      console.error(`golden: ${r.agree} of ${r.actions} actions agree; first difference: ${r.first}.\n` +
        'This change is not hash-neutral: it needs a minor version bump and `make golden` (docs/VERSIONING.md).');
      process.exit(1);
    }
    if (r.result) {
      console.error(`golden: match result differs: ${r.result}. Review the change before running make golden.`);
      process.exit(1);
    }
    console.log(`golden: ${corpus.matches.length} matches, ${total} actions, every hash and result as recorded (${secs} s)`);
    checkRule(want, corpus.version);
  } else {
    console.error('usage: node tests/golden/golden.mjs --check [--shard i/n] | --rule | --write | --compare <file> | --as <tag>');
    process.exit(2);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main();
