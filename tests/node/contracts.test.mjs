import { test } from 'node:test';
import { readFileSync } from 'node:fs';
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
  // Captured on engine 3.2 under Wasmoon (the raise recaptured on 3.3.0, whose computer
  // aims a drill at its landing). Seed 4006 keeps the ten rulings of the 3.0.3
  // fixture and the same three automatic raises. Compare the captured embedded
  // view as well as the paths that should agree with it, even when all paths change.
  const fixture = JSON.parse(readFileSync(new URL('../fixtures/session-contract.json', import.meta.url)));
  call('new', fixture.setup);
  for (const expected of fixture.rulings) {
    let f;
    for (let i = 0; i < 200 && !f?.action; i++) f = call('frame', { dt: 0.1, speed: 8 });
    assert.ok(f.action);
    const { flag, ruling } = f.recording.result;
    assert.equal(flag, expected.flag);
    assert.deepEqual(ruling, expected.ruling);
  }
  const hash = call('hash');
  const raw = call('frameView').need;
  assert.equal(raw.setup.settled.list[0].side, 'B');
  const { box } = fixture;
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
  const raised = expected.setup.settled.list[0];
  for (const [key, value] of Object.entries(fixture.raise)) assert.deepEqual(raised[key], value);
  assert.ok(call('cpuPlay', { slice: { steps: 1 } }).inFlight);
  assert.deepEqual(call('need'), { ...expected, inFlight: true });
  assert.deepEqual(call('view').need, expected);
  assert.deepEqual(call('apply', { type: 'resign' }),
    { ok: false, inFlight: true, why: fixture.refusal, need: expected });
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

test('a queued resignation preserves the bot’s throws and skips Played on both sides', async t => {
  const { call, text, lua } = await createEngine();
  t.after(() => lua.global.close());
  call('useTune', { name: 'pointer' });
  call('new', { mode: 'match', first: 'A', cpu: 'A', seed: 4001 });
  const start = text('snapshot');
  const log = [{ a: { type: 'resign', side: 'B' } }];
  assert.equal(call('apply', log[0].a).need.resignPending, 'B');
  for (let i = 0; i < 200 && call('need').kind !== 'over'; i++) {
    const frame = call('frame', { dt: 0.1, speed: 8 });
    if (frame.action) log.push({ a: frame.action });
  }
  const facts = call('badges.facts', { start, log, where: 'pitch', date: '2026-12-12' });
  assert.ok(facts.ok, facts.why);
  assert.deepEqual(facts.seats.map(s => [s.side, s.how, s.throws, s.result]),
    [['A', 'resigned', 2, 'won'], ['B', 'resigned', 0, 'lost']]);
  for (const seat of facts.seats) {
    const { badges } = call('badges.count', { matches: [seat] });
    assert.equal(badges.find(b => b.id === 'played').count, 0);
  }
});
