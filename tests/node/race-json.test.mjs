// A race through the browser (4.0.4): under wasmoon, its actions are carried as JavaScript
// carries them (JSON.parse then JSON.stringify, which writes a whole float such as 22.0 as
// 22), then checked as another browser checks them (applyFrom), rebuilt (rebuild) and
// verified as the service verifies a finished game (modeFacts with verify). A person's
// throws come from a pointer swing through `frame`, as the web makes them. A changed throw
// and a changed time are still refused.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createEngine } from './wasm.mjs';

const START = { year: 2026, month: 12, day: 21, hour: 12, min: 0 };
const WHOLE_FLOAT = /"(?:loft|tilt|swivel|speed|tumble|tip)":-?\d+\.0[,}]/;

function swingArms(back, stop) {
  const arms = [0, -5];
  for (let a = -5; a > -back;) { a = Math.max(-back, a - 400 / 60); arms.push(a); }
  for (let a = -back; a < stop;) { a = Math.min(stop, a + 2400 / 60); arms.push(a); }
  for (let i = 0; i < 6; i++) arms.push(stop);
  return arms;
}

async function browser() {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  return e;
}

// One browser's player: swings whenever its lane may throw. Returns the frame's actions
// as the raw text Lua wrote and as JavaScript reads it.
function player(e, lane, k0) {
  let arms = [], k = k0;
  return (now) => {
    const need = e.call('need');
    if (need.kind === 'throw' && arms.length === 0 && now >= need.variant.lanes[lane].known) {
      arms = swingArms(55 + (k % 4) * 10, 25 + (k % 5) * 6); k++;
    }
    // a swing goes a pointer's frame at a time; between swings a tenth of a second will do
    const swinging = arms.length > 0;
    const a = { dt: swinging ? 1 / 60 : 0.1, now };
    if (swinging) a.arm = arms.shift();
    const raw = e.text('frame', JSON.stringify(a));
    const f = JSON.parse(raw);
    if (f && f.error) throw new Error(`frame: ${f.error}`);
    return { raw, actions: f.actions || [], step: arms.length > 0 || swinging ? 1000 / 60 : 100 };
  };
}

// The checks every finished race must pass: another browser takes every action (applyFrom),
// a rebuild takes the log, and modeFacts with verify agrees with the host.
async function checkRace({ start, log, snap, hash, ctx, winner }) {
  const other = await browser();
  try {
    other.text('restore', start);
    other.call('setControl', { lanes: [], cpu: false, me: 'watcher' });
    log.forEach((e, i) => {
      const x = other.call('applyFrom', { a: e.a, from: e.from, ctx, check: true });
      assert.ok(x.ok, `action ${i} (${e.a.lane} ${e.a.type}): ${x.why}`);
    });
    assert.equal(other.call('hash').hash, hash, 'the other browser ends where the host did');
    const rb = other.call('rebuild', { start, log, ctx, check: true });
    assert.ok(rb.ok, `rebuild: ${rb.why} at ${rb.refusedAt}`);
    assert.equal(rb.hash, hash);
    const f = other.call('modeFacts', { start, log: log.map((e) => ({ a: e.a })), snap, verify: true });
    assert.ok(f.ok, `modeFacts: ${f.step} ${f.why}`);
    assert.equal(f.winner ?? null, winner ?? null);
    return other;
  } catch (err) {
    other.lua.global.close();
    throw err;
  }
}

// A copy of the log with entry i's action changed by fn.
function forged(log, i, fn) {
  const out = JSON.parse(JSON.stringify(log));
  fn(out[i].a);
  return out;
}

function refused(e, { start, log, snap, ctx }, words) {
  const f = e.call('modeFacts', { start, log: log.map((x) => ({ a: x.a })), snap, verify: true });
  assert.equal(f.ok, false, `modeFacts took a forged log (${words})`);
  const rb = e.call('rebuild', { start, log, ctx, check: true });
  assert.equal(rb.ok, false, `rebuild took a forged log (${words})`);
  assert.equal(typeof rb.refusedAt, 'number', `rebuild refused nothing (${words})`);
}

test('a race against the computer passes after JavaScript, and a forged one does not', async () => {
  const host = await browser();
  try {
    host.call('new', { mode: 'match', variant: 'speed', seed: 5, start: START, cpu: ['B'],
      teams: { A: { name: 'Alex', players: [{ name: 'Alex', key: 'm1' }] }, B: { name: 'Club Bot', players: [{ name: 'Club Bot', level: 'club', cpu: true, key: 'cpu:1' }] } } });
    const start = host.text('snapshot');
    host.call('setControl', { lanes: ['A'], cpu: true, me: 'm1' });
    const play = player(host, 'A', 0);
    const log = [];
    let raws = '';
    let now = 0;
    for (let i = 0; i < 60 * 400 && host.call('need').kind !== 'over'; i++) {
      const { raw, actions, step } = play(now);
      now += step;
      raws += raw;
      for (const a of JSON.parse(JSON.stringify(actions))) log.push({ a, from: 'm1' });
    }
    const need = host.call('need');
    assert.equal(need.kind, 'over');
    assert.ok(WHOLE_FLOAT.test(raws), 'some action had a whole float, or this proves nothing');
    assert.ok(log.some((e) => e.a.lane === 'A' && e.a.type === 'throw'));
    assert.ok(log.some((e) => e.a.lane === 'B' && e.a.type === 'throw'));
    const race = { start, log, snap: host.text('snapshot'), hash: host.call('hash').hash,
      ctx: { host: 'm1' }, winner: need.variant.winner };
    const other = await checkRace(race);
    try {
      const cpu = log.findIndex((e) => e.a.lane === 'B' && e.a.type === 'throw');
      const me = log.findIndex((e) => e.a.lane === 'A' && e.a.type === 'throw');
      refused(other, { ...race, log: forged(log, cpu, (a) => { a.launch.speed += 1e-9; }) }, "the computer's throw");
      refused(other, { ...race, log: forged(log, cpu, (a) => { a.t += 1; }) }, "the computer's time");
      refused(other, { ...race, log: forged(log, me, (a) => { a.launch.speed += 0.5; }) }, "a person's throw");
      // the computer's throw changed is refused live too, naming the field
      other.text('restore', start);
      other.call('setControl', { lanes: [], cpu: false, me: 'watcher' });
      const bad = forged(log, cpu, (a) => { a.launch.speed += 1e-9; });
      for (let i = 0; i < cpu; i++) assert.ok(other.call('applyFrom', { a: bad[i].a, from: 'm1', ctx: race.ctx, check: true }).ok);
      const x = other.call('applyFrom', { a: bad[cpu].a, from: 'm1', ctx: race.ctx, check: true });
      assert.equal(x.ok, false);
      assert.match(x.why, /not the computer's own action: launch\.speed/);
    } finally {
      other.lua.global.close();
    }
  } finally {
    host.lua.global.close();
  }
});

// (the test's swings are not aimed to win, so the race ends the way a person leaving ends one)
test('a race between two people, each in their own browser, passes after JavaScript', async () => {
  const one = await browser(), two = await browser();
  try {
    const opts = { mode: 'match', variant: 'speed', seed: 8, start: START,
      teams: { A: { name: 'Alex', players: [{ name: 'Alex', key: 'm1' }] }, B: { name: 'Sam', players: [{ name: 'Sam', key: 'm2' }] } } };
    one.call('new', opts);
    const start = one.text('snapshot');
    two.text('restore', start);
    one.call('setControl', { lanes: ['A'], cpu: true, me: 'm1' });   // the host
    two.call('setControl', { lanes: ['B'], cpu: false, me: 'm2' });
    const ctx = { host: 'm1' };
    const pa = player(one, 'A', 0), pb = player(two, 'B', 3);
    const log = [];
    let raws = '';
    let now = 0;
    for (let i = 0; i < 60 * 400 && one.call('need').kind !== 'over'; i++) {
      // each browser's actions reach the other as JSON; the clock goes at the busier one's pace
      let step = 100;
      for (const [theirs, from, p] of [[two, 'm1', pa], [one, 'm2', pb]]) {
        const out = p(now);
        const { raw, actions } = out;
        step = Math.min(step, out.step);
        raws += raw;
        for (const a of JSON.parse(JSON.stringify(actions))) {
          log.push({ a, from });
          const x = theirs.call('applyFrom', { a, from, ctx, check: true });
          assert.ok(x.ok, `${from}'s ${a.type} in lane ${a.lane}: ${x.why}`);
        }
      }
      now += step;
      // after six throws each, Alex leaves between throws: the race ends, Sam the last left
      const thrown = (L) => log.filter((e) => e.a.lane === L && e.a.type === 'throw').length;
      const n = one.call('need');
      if (thrown('A') >= 6 && thrown('B') >= 6 && n.kind === 'throw' && step === 100) {
        const leave = { type: 'variant', act: 'leave', lane: 'A', t: Math.max(Math.round(now), n.variant.lanes.A.clock) };
        const x = one.call('apply', leave);
        assert.ok(x.ok, `leave: ${x.why}`);
        const a = JSON.parse(JSON.stringify(leave));
        log.push({ a, from: 'm1' });
        assert.ok(two.call('applyFrom', { a, from: 'm1', ctx, check: true }).ok);
        // the host closes the race when it sees it over (its next frame's actions)
        const f = JSON.parse(one.text('frame', JSON.stringify({ dt: 0.1, now })));
        for (const c of JSON.parse(JSON.stringify(f.actions || []))) {
          log.push({ a: c, from: 'm1' });
          assert.ok(two.call('applyFrom', { a: c, from: 'm1', ctx, check: true }).ok);
        }
      }
    }
    const need = one.call('need');
    assert.equal(need.kind, 'over');
    assert.equal(need.variant.winner, 'B');
    assert.equal(need.variant.how, 'last');
    assert.equal(two.call('hash').hash, one.call('hash').hash, 'both browsers end in one race');
    assert.ok(WHOLE_FLOAT.test(raws), 'some action had a whole float, or this proves nothing');
    const race = { start, log, snap: one.text('snapshot'), hash: one.call('hash').hash, ctx, winner: need.variant.winner };
    const other = await checkRace(race);
    try {
      const b = log.findIndex((e) => e.a.lane === 'B' && e.a.type === 'throw');
      refused(other, { ...race, log: forged(log, b, (a) => { a.launch.speed += 0.5; }) }, "a person's throw");
      refused(other, { ...race, log: forged(log, b, (a) => { a.t += 700; }) }, "a person's time");
    } finally {
      other.lua.global.close();
    }
  } finally {
    one.lua.global.close();
    two.lua.global.close();
  }
});
