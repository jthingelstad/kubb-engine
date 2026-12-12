import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createEngine } from './wasm.mjs';

test('slice selections cannot silently skip cases', () => {
  for (const name of ['m01-grass-off-off-A', '', 'm01-grass-off-A,typo',
    'm01-grass-off-A,m01-grass-off-A', 'm27-record-game']) {
    const r = spawnSync(process.execPath, ['tests/slices/equivalence.mjs', '--matches', name, '--modes', 'one'],
      { encoding: 'utf8' });
    assert.notEqual(r.status, 0, name);
    assert.match(r.stderr, /invalid slice selection/);
  }
});

test('decoding limits apply before dispatch and preserve a throw in progress', async t => {
  const { call, text, lua } = await createEngine();
  t.after(() => lua.global.close());
  call('useTune', { name: 'pointer' });
  call('new', { mode: 'match', cpu: 'both', seed: 4001 });
  const start = text('snapshot');
  const wrap = depth => '{"v":' + '['.repeat(depth - 1) + 'null' + ']'.repeat(depth - 1) + '}';
  for (const method of ['engineVersion', 'pitch.constants']) {
    assert.equal(JSON.parse(text(method, wrap(64))).error, undefined);
    assert.match(JSON.parse(text(method, wrap(65))).error, /nested too deep/);
  }
  const deep = '{"a":'.repeat(65) + '0' + '}'.repeat(65);
  assert.throws(() => call('restore', { snap: deep }), /nested too deep/);
  assert.equal(text('snapshot'), start);
  let f;
  for (let i = 0; i < 200 && !f?.action; i++)
    f = call('frame', { dt: 0.1, speed: 8, slice: { steps: 1 } });
  assert.ok(f.inFlight);
  assert.throws(() => call('snapshotWithHash'), /in flight/i);
  assert.match(JSON.parse(text('restore', deep)).error, /nested too deep/);
  assert.ok(call('flight').inFlight);
  assert.ok(call('finish').recording);
  const hash = call('hash');
  text('restore', start);
  call('apply', f.action);
  assert.deepEqual(call('hash'), hash);
});

test('Played excludes both seats after a resignation without changing the result', async t => {
  const { call, text, lua } = await createEngine();
  t.after(() => lua.global.close());
  call('useTune', { name: 'pointer' });
  const counts = matches => Object.fromEntries(call('badges.count', { matches }).badges.map(b => [b.id, b.count]));
  for (const where of ['device', 'pitch']) {
    call('new', { mode: 'match', first: 'A' });
    const facts = call('badges.facts', { start: text('snapshot'), log: [{ a: { type: 'resign', side: 'A' } }],
      where, date: '2026-12-12' });
    assert.ok(facts.ok, facts.why);
    assert.equal(facts.seats.length, 2);
    for (const seat of facts.seats) {
      assert.equal(seat.throws, 0);
      assert.equal(counts([seat]).played, 0);
      assert.equal(counts([seat]).winner, seat.side === 'B' ? 1 : 0);
    }
    const win = { where, result: 'won' };
    const c = counts([win, facts.seats[0], { ...win, how: 'king' },
      { where, result: 'lost', how: 'king toppled early' }]);
    assert.equal(c.played, 3);
    assert.equal(c.winStreak, 1);
  }
});

test('standalone, embedded and held needs agree on automatic raises in every view', async t => {
  const { call, lua } = await createEngine();
  t.after(() => lua.global.close());
  call('useTune', { name: 'pointer' });
  call('new', { mode: 'match', cpu: 'both', seed: 4001, first: 'A', wind: 'off' });
  for (let n = 0; n < 10; n++) {
    let f;
    for (let i = 0; i < 200 && !f?.action; i++) f = call('frame', { dt: 0.1, speed: 8 });
    assert.ok(f.action);
  }
  const hash = call('hash');
  const raw = call('frameView').need;
  assert.equal(raw.setup.settled.list[0].side, 'B');
  const box = { left: 0, top: 0, right: 960, bottom: 540 };
  for (const side of ['A', 'B', 'wide']) {
    if (side === 'wide') call('setWide', { box });
    else call('setView', { side, box });
    const expected = call('view').need;
    assert.equal(expected.setup.settled.list[0].frame, side === 'B' ? 'B' : 'world');
    assert.deepEqual(call('need'), expected);
    assert.deepEqual(call('setControl', { cpu: true, sides: ['A', 'B'] }), expected);
    assert.deepEqual(call('frameView').need, raw);
    assert.deepEqual(call('hash'), hash);
  }
  const expected = call('view').need;
  assert.ok(call('cpuPlay', { slice: { steps: 1 } }).inFlight);
  assert.deepEqual(call('need'), { ...expected, inFlight: true });
  assert.deepEqual(call('view').need, expected);
  assert.deepEqual(call('apply', { type: 'resign' }).need, expected);
  assert.deepEqual(call('frameView').need, raw);
});

test('snapshotWithHash captures exactly one canonical state across actions and restore', async t => {
  const { call, text, lua } = await createEngine();
  t.after(() => lua.global.close());
  assert.ok(call('engineVersion').features.includes('snapshotWithHash'));
  call('useTune', { name: 'pointer' });
  call('new', { mode: 'match', first: 'A', seed: 4001, cpu: 'both' });
  function capture() {
    const snap = text('snapshot');
    const hash = call('hash');
    assert.equal(hash.bytes, Buffer.byteLength(snap));
    assert.deepEqual(call('snapshotWithHash'), { snap, ...hash });
    return snap;
  }
  const start = capture();
  let f;
  for (let i = 0; i < 200 && !f?.action; i++) f = call('frame', { dt: 0.1, speed: 8 });
  assert.ok(f.action);
  assert.notEqual(capture(), start);
  call('restore', { snap: start });
  assert.equal(capture(), start);
});
