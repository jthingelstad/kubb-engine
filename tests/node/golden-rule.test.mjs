// The version rule behind the golden hashes (tests/golden/rule.mjs, docs/VERSIONING.md):
// `make golden` refuses to move a hash without a higher major.minor than the newest release
// reachable from the base, the check fails on a corpus newer than the engine and on hashes
// moved against the base without that bump, a pull request into a main that already carries
// an unreleased minor may move hashes again, and the released history (every v* tag against
// the one before) passes. Corpora
// here are small stand-ins and the git repositories are temporary: nothing touches the real
// tests/golden/hashes.json.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { compare } from '../golden/golden.mjs';
import {
  cmpVersion, minorOf, bumpMinor, versionOfLua, diffCorpus, corpusVersionError, writeDecision, baseError, readBase,
  newestRelease, releaseOf, generatedTables, staleTables,
} from '../golden/rule.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

const match = (name, start, ...hashes) => ({ name, start, actions: hashes.map((hash) => ({ hash, type: 'throw' })) });
const corpus = (version, ...matches) => ({ version, tune: 'pointer', matches });
const A = corpus('1.3.0', match('m01', 's1', 'a1', 'a2'), match('m02', 's2', 'b1'));

test('versions compare in full or by major.minor', () => {
  assert.ok(cmpVersion('1.4.1', '1.3.0') > 0);
  assert.ok(cmpVersion('1.10.0', '1.9.3') > 0);
  assert.equal(cmpVersion('1.4.1', '1.4.0', 2), 0);
  assert.ok(cmpVersion('2.0.0', '1.9.9', 2) > 0);
  assert.equal(minorOf('1.4.1'), '1.4');
  assert.equal(bumpMinor('1.4.1'), '1.5.0');
  assert.equal(versionOfLua('local VERSION <const> = "1.4.1"\n'), '1.4.1');
  assert.throws(() => cmpVersion('1.4', '1.4.0'), /not a version/);
});

test('a corpus diff tells a moved hash from an added match', () => {
  assert.deepEqual(diffCorpus(A, A), { moved: null, result: null, added: [], removed: [] });
  const added = corpus('1.3.0', ...A.matches, match('m03', 's3', 'c1'));
  assert.deepEqual(diffCorpus(A, added), { moved: null, result: null, added: ['m03'], removed: [] });
  assert.equal(diffCorpus(A, corpus('1.3.0', match('m01', 's1', 'a1', 'XX'), A.matches[1])).moved, 'm01: action 2');
  assert.equal(diffCorpus(A, corpus('1.3.0', match('m01', 'S!', 'a1', 'a2'), A.matches[1])).moved, 'm01: the starting hash');
  assert.equal(diffCorpus(A, corpus('1.3.0', match('m01', 's1', 'a1'), A.matches[1])).moved, 'm01: action 2');
  assert.equal(diffCorpus(A, corpus('1.3.0', A.matches[0])).moved, 'm02: removed');
  // the version field alone is not a hash
  assert.equal(diffCorpus(A, { ...A, version: '9.9.9' }).moved, null);
});

test('a retired match (RETIRED: 2.1.1, the Kid matches) is dropped without moving a hash; no other is', () => {
  const kid = match('m18-grass-off-A-near-kid', 'k1', 'k2');
  const withKid = corpus('2.1.0', A.matches[0], kid, A.matches[1]);
  const d = diffCorpus(withKid, A);
  assert.equal(d.moved, null);
  assert.deepEqual(d.retired, ['m18-grass-off-A-near-kid']);
  assert.deepEqual(d.removed, []);
  const w = writeDecision({ engine: '2.1.1', corpusVersion: '2.1.0', base: { version: '2.1.0', label: 'base', released: { tag: 'v2.1.0', version: '2.1.0' } }, diff: d });
  assert.equal(w.write, true);
  assert.equal(w.keepVersion, true);
  assert.equal(baseError({ engine: '2.1.1', base: { version: '2.1.0', label: 'base', released: { tag: 'v2.1.0', version: '2.1.0' } }, diff: d }), null);
  // any other match removed still counts as moved
  assert.equal(diffCorpus(withKid, corpus('2.1.0', A.matches[0], kid)).moved, 'm02: removed');
});

test('changed match results fail the golden comparison and can be refreshed at the same version', () => {
  const recorded = corpus('1.3.0', { ...match('m01', 's1', 'a1'), turns: 7, winner: { winner: 'B', hits: 12 } });
  const changed = structuredClone(recorded);
  const m = changed.matches[0];
  m.winner = { hits: 12, winner: 'B' };
  assert.equal(compare(recorded, changed).result, null);
  m.winner.hits = 10;
  assert.match(compare(recorded, changed).result, /m01: winner/);
  m.turns = 8;
  assert.match(compare(recorded, changed).result, /m01: turns/);
  assert.equal(compare(recorded, changed).first, null);
  const options = { engine: '1.3.0', corpusVersion: '1.3.0', base: null };
  const d = writeDecision({ ...options, diff: diffCorpus(recorded, changed) });
  assert.equal(d.write, true);
  assert.equal(d.keepVersion, true);
  m.actions[0].hash = 'different';
  assert.equal(writeDecision({ ...options, diff: diffCorpus(recorded, changed) }).refused, true);
});

test('the check fails on a corpus that claims a newer engine', () => {
  assert.equal(corpusVersionError('1.3.0', '1.4.1'), null); // 1.4.0 left the 1.3.0 corpus as it was
  assert.equal(corpusVersionError('1.4.1', '1.4.1'), null);
  assert.match(corpusVersionError('1.4.2', '1.4.1'), /newer than this engine/);
  assert.match(corpusVersionError('1.5.0', '1.4.1'), /newer than this engine \(1\.4\.1\)/);
});

test('make golden refuses to move a hash without a minor bump over the base', () => {
  const moved = { moved: 'm01: action 2', added: [], removed: [] };
  const base = { label: 'the merge-base with origin/main (abc1234)', version: '1.4.1' };
  // a patch on top of 1.4.1, though the corpus says 1.3.0: refused (1.4 is released)
  let d = writeDecision({ engine: '1.4.2', corpusVersion: '1.3.0', base, diff: moved });
  assert.equal(d.write, false);
  assert.equal(d.refused, true);
  assert.match(d.message, /refused[^]*m01: action 2[^]*1\.4\.2[^]*1\.4\.1[^]*1\.5\.0[^]*unchanged/);
  // the same minor as the base: refused
  assert.equal(writeDecision({ engine: '1.4.1', corpusVersion: '1.3.0', base, diff: moved }).refused, true);
  // a minor (or major) over the base: written, at the engine's version
  d = writeDecision({ engine: '1.5.0', corpusVersion: '1.3.0', base, diff: moved });
  assert.deepEqual([d.write, d.keepVersion], [true, false]);
  assert.equal(writeDecision({ engine: '2.0.0', corpusVersion: '1.3.0', base, diff: moved }).write, true);
  // written again later in the same pull request: the base is still 1.4.1, so it may
  assert.equal(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base, diff: moved }).write, true);
  // no base readable: the corpus's own version stands for it
  assert.equal(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base: null, diff: moved }).refused, true);
  assert.equal(writeDecision({ engine: '1.5.0', corpusVersion: '1.4.0', base: null, diff: moved }).write, true);
  assert.match(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base: null, diff: moved }).message, /no base could be read/);
});

test('make golden with nothing moved writes nothing, and adding a match keeps the version', () => {
  const base = { label: 'tag v1.4.1', version: '1.4.1' };
  let d = writeDecision({ engine: '1.4.1', corpusVersion: '1.3.0', base, diff: { moved: null, added: [], removed: [] } });
  assert.deepEqual([d.write, d.refused], [false, false]);
  assert.match(d.message, /left as it is/);
  d = writeDecision({ engine: '1.4.2', corpusVersion: '1.3.0', base, diff: { moved: null, added: ['m22'], removed: [] } });
  assert.deepEqual([d.write, d.keepVersion], [true, true]);
});

test('the check against the base: moved hashes need a higher major.minor', () => {
  const base = { label: 'HEAD^1 (abc1234)', version: '1.4.1' };
  const moved = { moved: 'm02: action 1', added: [], removed: [] };
  assert.match(baseError({ engine: '1.4.2', base, diff: moved }), /moves a hash against HEAD\^1[^]*not higher[^]*1\.5\.0/);
  assert.match(baseError({ engine: '1.4.1', base, diff: moved }), /not higher/);
  assert.equal(baseError({ engine: '1.5.0', base, diff: moved }), null);
  assert.equal(baseError({ engine: '1.4.2', base, diff: { moved: null, added: ['m22'], removed: [] } }), null);
});

test('an unreleased minor on main: every pull request into it may move a hash, a patch over a release may not', () => {
  const moved = { moved: 'm01: action 2', added: [], removed: [] };
  // main carries 1.5.0, not yet tagged; the newest release reachable is v1.4.2
  const open = { label: 'HEAD^1 (abc1234)', version: '1.5.0', released: { tag: 'v1.4.2', version: '1.4.2' } };
  assert.equal(baseError({ engine: '1.5.0', base: open, diff: moved }), null);
  assert.equal(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base: open, diff: moved }).write, true);
  // a later 1.5.x before the tag is still inside the unreleased minor
  assert.equal(baseError({ engine: '1.5.1', base: open, diff: moved }), null);
  // going below the base's major.minor is refused, even above the release
  const ahead = { label: 'HEAD^1 (abc1234)', version: '1.6.0', released: { tag: 'v1.4.2', version: '1.4.2' } };
  assert.match(baseError({ engine: '1.5.0', base: ahead, diff: moved }), /below the base's \(1\.6\.0/);
  assert.equal(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base: ahead, diff: moved }).refused, true);
  assert.match(writeDecision({ engine: '1.5.0', corpusVersion: '1.5.0', base: ahead, diff: moved }).message, /below the base's[^]*unchanged/);
  // once v1.5.0 is tagged, a patch over it never moves a hash
  const tagged = { label: 'HEAD^1 (def5678)', version: '1.5.0', released: { tag: 'v1.5.0', version: '1.5.0' } };
  assert.match(baseError({ engine: '1.5.1', base: tagged, diff: moved }), /not higher than the release's: the newest release reachable from it, v1\.5\.0[^]*1\.6\.0/);
  const d = writeDecision({ engine: '1.5.1', corpusVersion: '1.5.0', base: tagged, diff: moved });
  assert.equal(d.refused, true);
  assert.match(d.message, /v1\.5\.0[^]*1\.6\.0[^]*unchanged/);
  assert.equal(baseError({ engine: '1.6.0', base: tagged, diff: moved }), null);
  // nothing moved: no version needed, whatever the release
  assert.equal(baseError({ engine: '1.5.1', base: tagged, diff: { moved: null, added: ['m22'], removed: [] } }), null);
  // no release reachable (a shallow checkout without its tags): the base's own version stands
  // for it, the stricter rule
  const shallow = { label: 'HEAD^1 (abc1234)', version: '1.5.0', released: null };
  assert.match(releaseOf(shallow).name, /no release tag is reachable/);
  assert.match(baseError({ engine: '1.5.0', base: shallow, diff: moved }), /no release tag is reachable[^]*1\.6\.0/);
});

test('every release passes the rule against the one before it', (t) => {
  let tags;
  try {
    tags = execFileSync('git', ['tag', '--list', 'v*', '--sort=v:refname'], { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim().split('\n').filter(Boolean);
  } catch { tags = []; }
  if (tags.length < 2) { t.skip('no release tags in this checkout'); return; }
  const show = (ref, p) => {
    try { return execFileSync('git', ['show', `${ref}:${p}`], { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 1 << 26 }); } catch { return null; }
  };
  let prev = null, checked = 0;
  for (const tag of tags) {
    const text = show(tag, 'tests/golden/hashes.json');
    const lua = show(tag, 'version.lua');
    if (!text || !lua) continue;
    const c = JSON.parse(text), v = versionOfLua(lua);
    assert.equal(corpusVersionError(c.version, v), null, tag);
    if (prev) {
      assert.equal(baseError({ engine: v, base: { label: prev.tag, version: prev.v }, diff: diffCorpus(prev.c, c) }), null, `${prev.tag} to ${tag}`);
      checked++;
    }
    prev = { tag, v, c };
  }
  assert.ok(checked > 0);
});

// A temporary repository: main at 1.4.1 with a corpus, a branch on top.
function repo() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'golden-rule-'));
  const sh = (...a) => execFileSync('git', a, { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  const put = (version, c) => {
    fs.writeFileSync(path.join(dir, 'version.lua'), `local VERSION <const> = "${version}"\nreturn VERSION\n`);
    fs.mkdirSync(path.join(dir, 'tests', 'golden'), { recursive: true });
    fs.writeFileSync(path.join(dir, 'tests', 'golden', 'hashes.json'), JSON.stringify(c));
  };
  sh('init', '-q', '-b', 'main');
  sh('config', 'user.name', 'test');
  sh('config', 'user.email', 'test@invalid');
  sh('config', 'commit.gpgsign', 'false');
  put('1.4.1', A);
  sh('add', '.');
  sh('commit', '-q', '-m', 'base');
  return { dir, sh, put };
}

test('the base: GOLDEN_BASE, else the merge-base with origin/main, else the newest tag, else none', () => {
  const { dir, sh, put } = repo();
  try {
    assert.match(readBase(dir, {}).missing, /no GOLDEN_BASE, no origin\/main and no v\* tag/);
    sh('tag', 'v1.4.1');
    let b = readBase(dir, {});
    assert.deepEqual([b.label, b.version, b.corpus.version], ['tag v1.4.1', '1.4.1', '1.3.0']);
    // origin/main stands for the base branch; the branch moves on from it
    sh('update-ref', 'refs/remotes/origin/main', 'HEAD');
    sh('checkout', '-q', '-b', 'change');
    put('1.4.2', corpus('1.4.2', match('m01', 's1', 'a1', 'XX'), A.matches[1]));
    sh('commit', '-q', '-am', 'moves a hash');
    b = readBase(dir, {});
    assert.match(b.label, /merge-base with origin\/main/);
    assert.equal(b.version, '1.4.1');
    const here = JSON.parse(fs.readFileSync(path.join(dir, 'tests', 'golden', 'hashes.json'), 'utf8'));
    assert.match(baseError({ engine: '1.4.2', base: b, diff: diffCorpus(b.corpus, here) }), /not higher/);
    // GOLDEN_BASE wins (CI sets HEAD^1), and a GOLDEN_BASE that is no commit fails loudly
    b = readBase(dir, { GOLDEN_BASE: 'HEAD^1' });
    assert.deepEqual([b.version, b.label.startsWith('HEAD^1')], ['1.4.1', true]);
    assert.match(readBase(dir, { GOLDEN_BASE: 'no-such-ref' }).error, /not a commit/);
    // a base from before the corpus existed: no corpus to compare with
    sh('rm', '-q', 'tests/golden/hashes.json');
    sh('commit', '-q', '-m', 'no corpus');
    assert.equal(readBase(dir, { GOLDEN_BASE: 'HEAD' }).corpus, null);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('the release: the newest v* tag reachable from the base, through two pull requests into an unreleased minor', () => {
  const { dir, sh, put } = repo();
  const here = () => JSON.parse(fs.readFileSync(path.join(dir, 'tests', 'golden', 'hashes.json'), 'utf8'));
  try {
    assert.equal(newestRelease('HEAD', dir), null);
    sh('tag', 'v1.4.1');
    // the newest by version, not the nearest: v1.4.0 tagged later on the same commit changes nothing
    sh('tag', 'v1.4.0');
    sh('tag', 'vnext'); // not a version: ignored
    assert.deepEqual(newestRelease('HEAD', dir), { tag: 'v1.4.1', version: '1.4.1' });
    // a tag on a commit the base does not contain is not its release
    sh('checkout', '-q', '-b', 'elsewhere');
    put('9.0.0', corpus('9.0.0', match('m01', 'zz', 'a1', 'a2'), A.matches[1]));
    sh('commit', '-q', '-am', 'elsewhere');
    sh('tag', 'v9.0.0');
    sh('checkout', '-q', 'main');
    assert.deepEqual(newestRelease('HEAD', dir), { tag: 'v1.4.1', version: '1.4.1' });
    // the first pull request of 1.5.0 merges: main at 1.5.0, untagged, hashes moved
    put('1.5.0', corpus('1.5.0', match('m01', 's1', 'a1', 'P1'), A.matches[1]));
    sh('commit', '-q', '-am', '1.5.0, first pull request');
    sh('update-ref', 'refs/remotes/origin/main', 'HEAD');
    // the second pull request moves hashes again at 1.5.0
    sh('checkout', '-q', '-b', 'second');
    put('1.5.0', corpus('1.5.0', match('m01', 's1', 'a1', 'P2'), A.matches[1]));
    sh('commit', '-q', '-am', '1.5.0, second pull request');
    let b = readBase(dir, {});
    assert.deepEqual([b.version, b.released], ['1.5.0', { tag: 'v1.4.1', version: '1.4.1' }]);
    assert.ok(diffCorpus(b.corpus, here()).moved);
    assert.equal(baseError({ engine: '1.5.0', base: b, diff: diffCorpus(b.corpus, here()) }), null);
    // as CI reads it (GOLDEN_BASE HEAD^1 on a merge commit)
    b = readBase(dir, { GOLDEN_BASE: 'HEAD^1' });
    assert.deepEqual([b.version, b.released.tag], ['1.5.0', 'v1.4.1']);
    // 1.5.0 is released; a patch that moves a hash is refused
    sh('checkout', '-q', 'main');
    sh('tag', 'v1.5.0');
    sh('checkout', '-q', '-b', 'patch');
    put('1.5.1', corpus('1.5.1', match('m01', 's1', 'a1', 'P3'), A.matches[1]));
    sh('commit', '-q', '-am', '1.5.1 moves a hash');
    b = readBase(dir, {});
    assert.equal(b.released.tag, 'v1.5.0');
    assert.match(baseError({ engine: '1.5.1', base: b, diff: diffCorpus(b.corpus, here()) }), /v1\.5\.0[^]*1\.6\.0/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('a hash moved at a minor newer than a generated table warns, naming the table', () => {
  const tables = [{ file: 'tune/fieldaim.lua', minor: '3.2' }, { file: 'tune/newer.lua', minor: '3.4' }];
  assert.equal(staleTables({ engine: '3.4.0', moved: null, tables }), null, 'no hash moved: no warning');
  assert.equal(staleTables({ engine: '3.2.5', moved: 'm01: action 1', tables }), null, 'the same minor');
  const w = staleTables({ engine: '3.4.0', moved: 'm01: action 1', tables });
  assert.match(w, /^golden: warning: hashes moved \(first: m01: action 1\) at engine 3\.4\.0/);
  assert.match(w, /tune\/fieldaim\.lua was generated at engine 3\.2/);
  assert.doesNotMatch(w, /newer\.lua/);
  assert.match(staleTables({ engine: '10.0.0', moved: 'x', tables: [{ file: 't', minor: '9.12' }] }), /engine 9\.12/);
});

test("the engine's generated tables declare the minor they were generated at", () => {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
  const tables = generatedTables(root);
  assert.ok(tables.some((t) => t.file === 'tune/fieldaim.lua'), JSON.stringify(tables));
  for (const t of tables) assert.match(t.minor, /^\d+\.\d+$/, t.file);
});
