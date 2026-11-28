// A shared match you do not have to trust (1.5.0; docs/SESSION.md "A shared match you do
// not have to trust") under wasmoon, the reference platform, from the bundle as a client
// loads it: applyFrom between two Lua states, rebuild and a head it does or does not
// verify, the snapshot that names its engine, the blind throw to go between two states,
// reasons, and the commitment's SHA-256 against Node's own.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { createEngine } from './wasm.mjs';

const START = { year: 2026, month: 11, day: 28, hour: 10, min: 0 };
const ANN = 'memberAnn01', BO = 'memberBo002';
const SALT_A = 'a1'.repeat(16), SALT_B = 'b2'.repeat(16);

async function engine() {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  return e;
}

function swingArms(back, stop) {
  const arms = [0, -5];
  for (let a = -5; a > -back;) { a = Math.max(-back, a - 400 / 60); arms.push(a); }
  for (let a = -back; a < stop;) { a = Math.min(stop, a + 2400 / 60); arms.push(a); }
  for (let i = 0; i < 8; i++) arms.push(stop);
  return arms;
}

// A swing on the dial at the plan's power (over bands past its middle) and release.
function dial(e, over = 0) {
  const p = e.call('aim').aim.plan;
  const back = (p.powerLo + p.powerHi) / 2 + over * (p.powerHi - p.powerLo);
  let o;
  for (const arm of swingArms(back, Math.max(1, p.release))) {
    o = e.call('frame', { dt: 1 / 60, arm });
    if (o.action || o.held) return o;
  }
  return e.call('frame', { dt: 1 / 60 });
}

const setup = (o = {}) => ({
  seed: o.seed ?? 21, start: START, maxTurns: o.maxTurns ?? 4, cpu: o.cpu, togo: o.togo, togoBlind: o.blind,
  teams: o.cpu
    ? { A: { name: 'Oak', players: [{ name: 'Ash', key: ANN }] } }
    : { A: { name: 'Oak', players: [{ name: 'Ash', key: ANN }] }, B: { name: 'Elm', players: [{ name: 'Rowan', key: BO }] } },
});

// The actor's next action and who sends it (the computer's: the host, ANN), applied there.
function next(x) {
  const n = x.call('need');
  if (n.kind === 'over') return null;
  if (n.kind === 'throw') {
    let o;
    if (n.cpu) { for (let i = 0; i < 5000 && !o?.action; i++) o = x.call('frame', { dt: 1 / 60 }); }
    else o = dial(x);
    assert.ok(o.action, 'a throw');
    return { a: o.action, from: n.cpu ? ANN : n.setup.thrower.key };
  }
  const a = n.kind === 'raise' ? { type: 'raise' } : { type: 'punish', x: n.cursor.x, y: n.cursor.y };
  x.call('apply', a);
  return { a, from: n.side === 'A' ? ANN : BO };
}

test('applyFrom: the other side refused, honest play checked live and in step, a forged throw refused', async () => {
  const x = await engine(), y = await engine();
  x.call('new', { ...setup({ cpu: 'B', seed: 9 }), mode: 'match' });
  y.call('new', { ...setup({ cpu: 'B', seed: 9 }), mode: 'match' });
  const ctx = { host: ANN };
  const log = [];
  let refusedOther = false, forgedRefused = false, cpuChecked = 0;
  const t0 = performance.now();
  for (let guard = 0; guard < 600; guard++) {
    const e = next(x);
    if (!e) break;
    if (e.a.type === 'throw' && !refusedOther) {
      // a stranger, and the other side, sending it
      assert.equal(y.call('applyFrom', { a: e.a, from: 'watcher0001', ctx, check: true }).why, 'not a player of this match');
      refusedOther = true;
    }
    if (e.a.type === 'throw' && e.from === ANN && e.a.scripted && !forgedRefused) {
      const f = structuredClone(e.a);
      f.launch.speed *= 1.1;
      const r = y.call('applyFrom', { a: f, from: ANN, ctx, check: true });
      assert.equal(r.ok, false);
      assert.equal(r.refused, 'computer');
      forgedRefused = true;
    }
    if (e.a.scripted) cpuChecked++;
    const r = y.call('applyFrom', { a: e.a, from: e.from, ctx, check: true });
    assert.equal(r.ok, true, `action ${log.length}: ${r.why}`);
    assert.equal(y.call('hash').hash, x.call('hash').hash);
    log.push({ a: e.a, from: e.from, h: x.call('hash').hash });
  }
  const ms = performance.now() - t0;
  assert.equal(x.call('need').kind, 'over');
  assert.ok(refusedOther && forgedRefused);
  console.log(`      ${log.length} actions through applyFrom with the check under wasmoon (${cpuChecked} the computer's), ${(ms / log.length).toFixed(1)} ms each with the actor's play`);
  // the rebuild from the setup and the log: the head verified, a forged head not
  const head = { h: x.call('hash').hash, snap: x.text('snapshot') };
  const rb = y.call('rebuild', { setup: setup({ cpu: 'B', seed: 9 }), log, ctx, head });
  assert.equal(rb.ok, true, rb.why);
  assert.equal(rb.verified, true);
  assert.equal(rb.hash, head.h);
  const d = JSON.parse(head.snap);
  d.save.game.winner = d.save.game.winner === 'A' ? 'B' : 'A';
  const forged = JSON.stringify(d);
  const rf = y.call('rebuild', { setup: setup({ cpu: 'B', seed: 9 }), log, ctx, head: { h: 'ffffffff', snap: forged } });
  assert.equal(rf.verified, false);
  // a log with a throw sent by the wrong member: out of step at it
  const bad = structuredClone(log);
  const k = bad.findIndex((e) => e.from === ANN && !e.a.scripted && e.a.type === 'throw');
  bad[k].from = BO;
  const ro = y.call('rebuild', { setup: setup({ cpu: 'B', seed: 9 }), log: bad, ctx });
  assert.equal(ro.outOfStep, true);
  assert.equal(ro.refusedAt, k);
  assert.equal(ro.hash, k > 0 ? log[k - 1].h : ro.hash);
});

test('the snapshot names its engine; restore refuses another match engine, version 1 and a forged board', async () => {
  const e = await engine();
  e.call('new', { ...setup(), mode: 'match' });
  const snap = e.text('snapshot');
  const d = JSON.parse(snap);
  const ev = e.call('engineVersion');
  assert.deepEqual(d.engine, { match: ev.match, name: 'kubb-engine' });
  assert.equal(d.v, 2);
  const refused = (x, re) => {
    const out = JSON.parse(e.text('restore', JSON.stringify({ snap: JSON.stringify(x), names: 'check', strict: true })));
    assert.ok(out.error, 'refused');
    assert.match(out.error, re);
  };
  refused({ ...d, v: 1, engine: undefined }, /engine 1\.4 or older/);
  refused({ ...d, engine: { name: 'kubb-engine', match: '1.4' } }, /restore it on 1\.4/);
  const board = structuredClone(d);
  for (const id of ['b1', 'b2', 'b3', 'b4', 'b5']) board.save.game.kubbs[id].where = 'out';
  refused(board, /base kubb b/);
  refused({ ...d, junk: true }, /never writes/);
  const ok = JSON.parse(e.text('restore', JSON.stringify({ snap, strict: true }))); // (its names are typed, not generated)
  assert.ok(!ok.error, ok.error);
  assert.equal(e.text('snapshot'), snap);
});

test('the blind throw to go between two states: commit, then reveal; a lie refused; in step', async () => {
  const a = await engine(), b = await engine();
  const o = { ...setup({ togo: true, blind: true, seed: 31 }), mode: 'match' };
  a.call('new', o);
  b.call('new', o);
  a.call('setControl', { sides: ['A'], cpu: true });
  b.call('setControl', { sides: ['B'], cpu: false });
  const ctx = { host: ANN };
  const ha = dial(a);
  assert.equal(ha.action, undefined, 'a blind release sends nothing');
  assert.equal(ha.held.side, 'A');
  const sa = a.call('togoSeal', { salt: SALT_A });
  assert.equal(sa.ok, true);
  assert.equal(b.call('applyFrom', { a: sa.action, from: ANN, ctx }).ok, true);
  const hb = dial(b, 1);
  assert.equal(hb.held.side, 'B');
  const sb = b.call('togoSeal', { salt: SALT_B });
  assert.equal(a.call('applyFrom', { a: sb.action, from: BO, ctx }).ok, true);
  assert.deepEqual(a.call('need').reveal, ['A']);
  assert.deepEqual(b.call('need').reveal, ['B']);
  // the commitment is SHA-256 over what the docs say, computed by Node too
  const want = createHash('sha256').update(`kubb-togo-commit-1|A|1|${SALT_A}|${sa.reveal.baton}`, 'utf8').digest('hex');
  assert.equal(sa.action.commit, want);
  // B's reveal sent by A, and A's baton bent: refused
  assert.equal(a.call('applyFrom', { a: sb.reveal, from: ANN, ctx: { host: BO } }).why, 'a baton to go for the other side');
  const bent = JSON.parse(sa.reveal.baton);
  bent.launch.speed *= 1.01;
  assert.equal(b.call('applyFrom', { a: { ...sa.reveal, baton: JSON.stringify(bent) }, from: ANN, ctx }).why, 'not the baton committed');
  for (const [e, r, from] of [[a, sb.reveal, BO], [b, sa.reveal, ANN], [a, sa.reveal, ANN], [b, sb.reveal, BO]]) {
    const out = e.call('applyFrom', { a: r, from, ctx, check: true });
    assert.equal(out.ok, true, out.why);
  }
  assert.equal(a.call('hash').hash, b.call('hash').hash);
  assert.notEqual(a.call('need').kind, 'togo');
});

test('reasons: the computer\'s play and sentence after its throw, nothing after a person\'s', async () => {
  const x = await engine();
  x.call('new', { ...setup({ cpu: 'B', seed: 9 }), mode: 'match' });
  let cpu = 0, plays = 0;
  for (let guard = 0; guard < 200; guard++) {
    const n = x.call('need');
    if (n.kind === 'over') break;
    next(x);
    const r = x.call('reasons');
    if (n.kind === 'throw' && n.cpu) {
      cpu++;
      assert.ok(r.kind === 'baton' || r.kind === 'toss');
      if (r.play) { plays++; assert.equal(typeof r.text, 'string'); }
    } else assert.deepEqual(r, {});
  }
  assert.ok(cpu > 3 && plays > 0);
  assert.equal(x.text('snapshot').includes('"play"'), false);
});

test('SHA-256 under wasmoon is the standard one', async () => {
  const e = await engine();
  for (const t of ['', 'abc', 'x'.repeat(55), 'y'.repeat(56), 'z'.repeat(64), 'é ✓ 漢字'.repeat(40)]) {
    const got = await e.lua.doString(`return tw.web.sha256(${JSON.stringify(t).replace(/\\u([0-9a-f]{4})/g, (m) => m)})`);
    assert.equal(got, createHash('sha256').update(t, 'utf8').digest('hex'), JSON.stringify(t).slice(0, 20));
  }
});
