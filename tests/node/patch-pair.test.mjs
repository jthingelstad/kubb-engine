// Two patches of one minor play one match (docs/VERSIONING.md "Playing together"): this
// engine and the last release that offered a person the middle baseline kubb, under wasmoon,
// each one's people throwing on their own engine at the kubb it offers them. Every action is
// sent to the other, which holds it to the live check, and the hashes are equal after each.
// The release is read from its tag. A checkout without the tag skips; CI fetches the tags.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createEngine } from './wasm.mjs';

const RELEASE = 'v4.0.8';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const git = (...args) => execFileSync('git', args, { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] });

function released() {
  let list;
  try { list = git('ls-tree', '-r', '--name-only', RELEASE).split('\n'); } catch { return null; }
  const out = {};
  for (const f of list) {
    if (/^(core|modes|pitch|session|tune)\/.*\.lua$/.test(f) || f === 'version.lua') out[f.slice(0, -4)] = git('show', `${RELEASE}:${f}`);
  }
  return out;
}

const sources = released();
if (!sources && process.env.CI) throw new Error(`${RELEASE} is not in this checkout`);
const skip = sources ? false : `${RELEASE} is not in this checkout`;

// The swing at the middle of the plan's band and its release, `over` bands past it.
function swing(plan, over) {
  const back = (plan.powerLo + plan.powerHi) / 2 + over * (plan.powerHi - plan.powerLo);
  const arms = [0, -5];
  for (let a = -5; a > -back;) arms.push(a = Math.max(-back, a - 400 / 60));
  for (let a = -back; a < plan.release;) arms.push(a = Math.min(plan.release, a + 2400 / 60));
  for (let i = 0; i < 6; i++) arms.push(plan.release);
  return arms;
}

const KEYS = { A: 'memberAsh01', B: 'memberRow02' };

async function match({ newer, cpu, seed, first }) {
  const now = await createEngine();
  const was = await createEngine({ sources });
  assert.equal(was.call('engineVersion').version, RELEASE.slice(1));
  const of = { A: newer === 'A' ? now : was, B: newer === 'A' ? was : now };
  const all = [now, was];
  for (const e of all) e.call('useTune', { name: 'pointer' });
  const team = (side, name, key) => (cpu === side ? {} : { [side]: { name, players: [{ name, key }] } });
  const setup = {
    mode: 'match', seed, first, surface: 'grass', wind: 'light', maxTurns: 3, raising: 'hand', ...(cpu ? { cpu } : {}),
    start: { year: 2026, month: 12, day: 22, hour: 10, min: 0 },
    teams: { ...team('A', 'Ash', KEYS.A), ...team('B', 'Rowan', KEYS.B) },
  };
  for (const e of all) e.call('new', setup);
  const host = cpu === 'A' ? KEYS.B : KEYS.A;
  const same = (what) => assert.equal(now.call('hash').hash, was.call('hash').hash, what);
  same('the start');
  const log = [], ends = { now: 0, was: 0 };
  let swings = 0;
  for (;;) {
    const need = now.call('need');
    assert.equal(was.call('need').kind, need.kind);
    if (need.kind === 'over') break;
    // who acts, on which engine: a side's person on theirs, the computer on the host's
    const e = need.cpu ? of[host === KEYS.A ? 'A' : 'B'] : of[need.side];
    const other = e === now ? was : now;
    let a;
    if (need.kind === 'throw' && need.cpu) {
      for (let i = 0; i < 2000 && !a; i++) a = e.call('frame', { dt: 1 / 60 }).action;
    } else if (need.kind === 'throw') {
      const { aim } = e.call('aim');
      if (need.setup.projectile === 'baton' && aim.marker.kind === 'base' && need.setup.n === 1) {
        assert.equal(Math.abs(aim.marker.x), e === now ? 2 : 0, 'the first of a turn at the baseline');
        ends[e === now ? 'now' : 'was']++;
      }
      other.call('showAim', { ...e.call('aimState') });
      for (const arm of [...swing(aim.plan, swings++ % 3 === 2 ? 1 : 0), undefined]) {
        a = e.call('frame', { dt: 1 / 60, arm }).action;
        if (a) break;
      }
    } else {
      a = need.kind === 'raise' ? { type: 'raise' } : { type: 'punish', x: need.cursor.x, y: need.cursor.y };
      assert.notEqual(e.call('apply', a).ok, false);
    }
    assert.ok(a, `an action for ${need.kind}`);
    const from = need.cpu ? host : KEYS[need.side];
    const r = other.call('applyFrom', { a, from, ctx: { host }, check: true });
    assert.notEqual(r.ok, false, `refused: ${r.refused} ${r.why}`);
    log.push({ a, from });
    same(`action ${log.length}`);
  }
  // a snapshot of either opens on the other, and the log rebuilds the match on both
  const last = now.call('hash').hash;
  for (const e of all) {
    const rb = e.call('rebuild', { setup, log, ctx: { host } });
    assert.ok(rb.ok, rb.why);
    assert.equal(rb.hash, last);
  }
  for (const e of all) e.lua.global.close();
  return { actions: log.length, ends };
}

for (const o of [
  { name: 'this engine throws first, the release answers', newer: 'A', seed: 41, first: 'A' },
  { name: 'the release throws first, this engine answers', newer: 'B', seed: 42, first: 'A', only: 'was' },
  { name: 'a person here against the computer, the release watching', newer: 'A', cpu: 'B', seed: 43, first: 'A', only: 'now' },
  { name: 'a person on the release against the computer, this engine watching', newer: 'B', cpu: 'B', seed: 44, first: 'A', only: 'was' },
]) {
  test(`${o.name}: one match, every hash the same`, { skip }, async () => {
    const r = await match(o);
    assert.ok(r.actions > 10, `${r.actions} actions`);
    assert.ok(r.ends[o.only ?? 'now'] >= 1, 'a first baton at the baseline was thrown');
  });
}
