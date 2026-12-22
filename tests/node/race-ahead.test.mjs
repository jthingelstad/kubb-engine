// Computers' throws worked out ahead in slices (4.0.12; docs/SESSION.md "Throws worked out
// ahead") on the reference platform: King Race's recorded golden matches, and a Kubb 99 game,
// played by `frame { slice }`, come out action for action and hash for hash.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createEngine } from './wasm.mjs';
import { read } from '../golden/modes.mjs';

// The race of `opts` by frames of 50 ms: { hashes: ['throw <hash>'], over }.
async function byFrames(opts, slice, till = Infinity) {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  e.call('new', { mode: 'match', cpu: 'both', ...opts, variant: 'speed' });
  e.call('setControl', { sides: [], cpu: true });
  const hashes = [];
  let out;
  for (let now = 0; now <= till; now += 50) {
    out = e.call('frame', { dt: 0.05, now, slice: slice?.() });
    out.actions.forEach((a, i) => hashes.push(`${a.type}${a.act === 'close' ? ' close' : ''} ${out.hashes[i]}`));
    if (out.over) break;
  }
  e.lua.global.close();
  return { hashes, over: out.need.title };
}

const sizes = { '3 steps': () => ({ steps: 3 }), '500 steps': () => ({ steps: 500 }) };

for (const [name, slice] of Object.entries(sizes)) {
  test(`King Race's recorded matches in slices of ${name}`, async () => {
    for (const m of read('speed').matches) {
      const got = await byFrames(m.opts, slice);
      assert.deepEqual(got.hashes, m.actions, m.name);
      assert.equal(got.over, m.over);
    }
  });
}

test('a Kubb 99 game of eight computers in slices is the game played whole', async () => {
  const players = Array.from({ length: 8 }, (_, i) => ({ name: `Bot ${'ABCDEFGH'[i]}`, level: 'club', cpu: true }));
  const opts = {
    game: 'many', seed: 77, start: { year: 2026, month: 12, day: 21, hour: 12, min: 0 }, scene: 'speedway',
    teams: { A: { name: 'Bot A', players: [{ name: 'Bot A' }] }, B: { name: 'Bot B', players: [{ name: 'Bot B' }] } },
    variantOptions: { players },
  };
  const whole = await byFrames(opts, null, 45000);
  assert.ok(whole.hashes.length > 40);
  let n = 0;
  const got = await byFrames(opts, () => ({ steps: [1, 700, 40, 2500][n++ % 4] }), 45000);
  assert.ok(got.hashes.length >= whole.hashes.length - 3, 'at most the last few still wait');
  assert.deepEqual(got.hashes, whole.hashes.slice(0, got.hashes.length));
});
