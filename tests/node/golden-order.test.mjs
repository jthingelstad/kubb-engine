// The golden matches do not depend on the matches played before them in the same Lua state
// (CI shards the corpus by match name and plays each shard's matches each in a fresh state,
// tests/golden/golden.mjs --shard). Here several short matches play in one state in the
// reverse of the corpus's order, and every hash and result must be the one recorded. The shards cover every match on its own; this covers matches
// following ones they never followed when the corpus was written.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { compare, playNamed, goldenShards } from '../golden/golden.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const want = JSON.parse(fs.readFileSync(path.join(root, 'tests/golden/hashes.json'), 'utf8'));
const seconds = JSON.parse(fs.readFileSync(path.join(root, 'tests/ci/golden-seconds.json'), 'utf8'));
const byName = new Map(want.matches.map((m) => [m.name, m]));

// the shortest few, a record-mode match among them, in reverse corpus order
const names = want.matches.map((m) => m.name);
const short = [...names].sort((a, b) => (seconds[a] ?? 5) - (seconds[b] ?? 5)).slice(0, 5);
const reversed = names.filter((n) => short.includes(n)).reverse();

function agree(have, what) {
  const r = compare({ matches: have.matches.map((m) => byName.get(m.name)) }, have);
  assert.equal(r.first, null, `${what}: first difference`);
  assert.equal(r.result, null, `${what}: result`);
  assert.equal(r.agree, r.actions, `${what}: actions agree`);
  assert.ok(r.actions > 20, `${what}: actions played ${r.actions}`);
}

test('short golden matches in one state, in reverse order, give the recorded hashes', async () => {
  assert.ok(reversed.length >= 4, `matches: ${reversed.join(' ')}`);
  agree(await playNamed(reversed), `one state: ${reversed.join(', ')}`);
});

test('each golden match is in exactly one golden shard', () => {
  for (const k of Object.keys(seconds)) assert.ok(byName.has(k), `${k} in tests/ci/golden-seconds.json is a golden match`);
  for (const n of [1, 2, 3, 4]) {
    const shards = goldenShards(names, n, seconds);
    assert.deepEqual(shards.flat().sort(), [...names].sort(), `${n} shards`);
    for (const s of shards) assert.ok(s.length > 0, `${n} shards: none empty`);
  }
});
