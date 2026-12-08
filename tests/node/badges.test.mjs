// Badges under wasmoon, the reference platform (session/badges.lua, session/badgefacts.lua;
// docs/BADGES.md; since 2.1.0), loaded from the bundle as the api and every client load
// it: a match played through the session's calls, its facts from kubbCall("badges.facts")
// the same in two Lua states and in agreement with the match, then counted; and the
// first-Monday season rule.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createEngine } from './wasm.mjs';

const SETUP = {
  seed: 12,
  cpu: 'both',
  computer: 'pro',
  raising: 'auto',
  start: { year: 2027, month: 1, day: 5, hour: 19, min: 0 },
  teams: {
    A: { name: 'North', players: [{ name: 'Alex' }, { name: 'Kim' }] },
    B: { name: 'South', players: [{ name: 'Sam' }] },
  },
};

async function engine() {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  return e;
}

// The match as a pitch keeps it: options, the hash at the start, each action and the hash after it.
function record(e) {
  e.call('new', { ...SETUP, mode: 'match' });
  const h0 = e.call('hash').hash;
  const log = [];
  for (let guard = 0; guard < 50; guard++) {
    const r = e.call('cpuPlay', {});
    for (const st of r.steps) log.push({ a: st.a, h: st.h });
    if (r.need.kind === 'over') return { setup: SETUP, h0, log };
  }
  throw new Error('the match did not end');
}

test('a match\'s facts are the same in every Lua state, and count', async () => {
  const one = await engine();
  const d = { ...record(one), date: '2027-01-05', where: 'pitch' };
  const view = one.call('view');
  const a = one.text('badges.facts', JSON.stringify(d));
  const two = await engine();
  const b = two.text('badges.facts', JSON.stringify(d));
  assert.equal(a, b, 'the same facts from the same inputs');
  const f = JSON.parse(a);
  assert.equal(f.ok, true, f.why);
  assert.equal(f.match.season, '2027-01');
  assert.equal(f.seats.length, 3);
  assert.ok(f.seats.every((s) => s.bot && s.level === 'pro'), 'every seat a Pro bot');
  const winner = f.match.winner;
  assert.ok(winner === 'A' || winner === 'B');
  if (view.over && view.over.winner) assert.equal(view.over.winner.winner, winner);
  for (const s of f.seats) {
    assert.equal(s.result, s.side === winner ? 'won' : 'lost');
    assert.equal(s.fieldPerThrow.reduce((n, c, i) => n + c * (i + 1), 0), s.field);
  }
  // bots earn nothing; the same seat as a person's would
  assert.equal(one.call('badges.count', { matches: f.seats }).levels, 0);
  const person = f.seats.map((s) => ({ ...s, bot: false }));
  const c = one.call('badges.count', { matches: [person[0]] });
  assert.equal(c.badges.find((x) => x.id === 'played').level, 'beginner');
  const diff = one.call('badges.diff', { before: { badges: [] }, after: c });
  assert.ok(diff.changes.some((x) => x.id === 'played' && x.to === 'beginner'));
  one.lua.global.close();
  two.lua.global.close();
});

test('seasons, the adornment and the list through the door', async () => {
  const e = await engine();
  assert.equal(e.call('badges.season', { date: '2027-01-03' }).season, '2026-12');
  assert.equal(e.call('badges.season', { date: '2027-01-04' }).season, '2027-01');
  assert.deepEqual(e.call('badges.season', { season: '2026-12' }), {
    ok: true,
    season: '2026-12',
    start: '2026-12-07',
    ends: '2027-01-03',
  });
  assert.equal(e.call('badges.adornment', { levels: 30 }).step, 2);
  const list = e.call('badges.list');
  assert.ok(list.badges.length >= 20);
  assert.deepEqual(list.levels, ['beginner', 'club', 'pro']);
  assert.throws(() => e.call('badges.nope'), /unknown call badges\.nope/);
  e.lua.global.close();
});
