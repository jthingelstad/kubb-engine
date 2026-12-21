// The engine's calls as data (tools/calls.mjs, engine.json "calls", since 3.3.1): engine.json
// lists exactly what kubbCall answers, the list only grows within a major against the base and
// its release (callsRule), a call keeps its since, and the probe that seeded since tells a call
// that answers from one that does not. Stand-in lists here; the probe reads real tags.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { listCalls, callsRule, tooEarly, withSince, probe, sourcesAt } from '../../tools/calls.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'engine.json'), 'utf8'));

const there = { label: 'v3.3.1', version: '3.3.1', calls: [
  { name: 'new', since: '0.2.0' }, { name: 'pitch.join', namespace: 'pitch', since: '0.13.0' },
] };

test('within a major the calls only grow', () => {
  const grown = { version: '3.4.0', calls: [...there.calls, { name: 'later', since: '3.4.0' }] };
  assert.deepEqual(callsRule(grown, there), []);
  const gone = { version: '3.4.0', calls: [there.calls[0]] };
  assert.match(callsRule(gone, there)[0], /pitch\.join is in v3\.3\.1 \(3\.3\.1\) but not here/);
  const moved = { version: '3.3.2', calls: [{ name: 'new', since: '3.3.2' }, there.calls[1]] };
  assert.match(callsRule(moved, there)[0], /new: since 3\.3\.2 here, 0\.2\.0 in v3\.3\.1/);
  const renamed = { version: '3.3.2', calls: [there.calls[0], { name: 'pitch.join', since: '0.13.0' }] };
  assert.match(callsRule(renamed, there)[0], /namespace changed/);
  assert.deepEqual(callsRule({ version: '4.0.0', calls: [] }, there), [], 'a major may remove calls');
  assert.deepEqual(callsRule(gone, { label: 'v3.3.0', version: '3.3.0' }), [], 'a base without calls');
});

test('a since the release contradicts is an error, and may be put right', () => {
  const early = { name: 'later', since: '3.3.1' }, right = { name: 'later', since: '3.4.0' };
  assert.ok(tooEarly(early, there));
  assert.ok(!tooEarly(right, there) && !tooEarly(there.calls[0], there));
  const base = { label: 'main', version: '3.4.0', calls: [...there.calls, early] };
  assert.deepEqual(callsRule({ version: '3.4.0', calls: [...there.calls, right] }, base, there), []);
  assert.equal(callsRule({ version: '3.4.0', calls: [...there.calls, { name: 'later', since: '3.4.1' }] },
    { ...base, calls: [...there.calls, right] }, there).length, 1);
});

test('a listed call keeps its since; a new one takes the version', () => {
  const listed = [{ name: 'new' }, { name: 'brandNew' }];
  assert.deepEqual(withSince(listed, there.calls, '3.3.2'), [
    { name: 'new', since: '0.2.0' }, { name: 'brandNew', since: '3.3.2' },
  ]);
});

test("engine.json's calls are the engine's", async () => {
  const listed = await listCalls();
  assert.ok(listed.length > 150, `calls: ${listed.length}`);
  assert.deepEqual(manifest.calls.map(({ since, ...c }) => c), listed);
  for (const c of manifest.calls) assert.match(c.since, /^\d+\.\d+\.\d+$/, c.name);
  for (const ns of ['pitch', 'names', 'neighbours', 'record', 'wood', 'look', 'badges']) {
    assert.ok(listed.some((c) => c.namespace === ns), `namespace ${ns}`);
  }
  assert.ok(!listed.some((c) => c.namespace === 'room'), 'room. is an alias, not listed');
  assert.ok(listed.some((c) => c.name === 'snapshot'), 'snapshot, answered before the table');
});

test('the probe tells a call that answers from one that does not', async (t) => {
  const has = (tag) => { try { execFileSync('git', ['rev-parse', '--verify', '--quiet', tag], { cwd: root, stdio: 'ignore' }); return true; } catch { return false; } };
  if (!has('v3.2.0') || !has('v3.2.1')) { t.skip('needs the v3.2.0 and v3.2.1 tags'); return; }
  const names = ['banter', 'new', 'wood.geometry', 'wood.zzz', 'pitch.engineFor'];
  assert.deepEqual(await probe(sourcesAt('v3.2.0'), names),
    { banter: false, new: true, 'wood.geometry': true, 'wood.zzz': false, 'pitch.engineFor': true });
  assert.equal((await probe(sourcesAt('v3.2.1'), ['banter'])).banter, true);
});
