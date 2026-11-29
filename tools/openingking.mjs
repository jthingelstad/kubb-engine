// Compare the opening batons and the reply after the first inkasts through the
// same public session calls as the iPhone pitch tests. Each case starts a new match.
// node tools/openingking.mjs [engine-checkout] [number-of-seeds] [first-seed]
// KING_TRIALS=1 includes one JSON row per throw; KING_CASE=<name> runs one case.
import assert from 'node:assert/strict';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { bundleLua } from './bundle.mjs';
import { createEngine } from '../tests/node/wasm.mjs';

const [checkout, countArg = '64', firstArg = '1'] = process.argv.slice(2);
const count = Number(countArg),
  first = Number(firstArg);
assert.ok(Number.isSafeInteger(count) && count > 0 && Number.isSafeInteger(first) && first >= 1);
const sources = checkout
  ? (await import(pathToFileURL(path.resolve(checkout, 'tools/bundle.mjs')).href)).bundleLua()
  : bundleLua();
const e = await createEngine({ sources });
const version = e.call('engineVersion').version;
e.call('useTune', { name: 'pointer' });

const cases = [
  { name: 'default', reply: true },
  { name: 'baseline', x: 0, y: 8, centre: true },
  { name: 'king', x: 0, y: 4, centre: true },
  { name: 'besideKing', x: 0.5, y: 4, centre: true },
  { name: 'iOSCorner', x: 2, y: 8, snap: true, reply: true },
  { name: 'stepAside', reply: true, stepAside: true }
];

// Honest.swift, swing(): read the first frame's two band midpoints, move back
// at 400 deg/s, move forward at 2400 deg/s, then lift. No launch is supplied.
function swing() {
  const dt = 1 / 60;
  const frame = (arm) => e.call('frame', { dt, arm });
  const { dial } = frame(0);
  const back = (dial.powerLo + dial.powerHi) / 2;
  const stop = (dial.releaseLo + dial.releaseHi) / 2;
  let a = -5,
    out = frame(a);
  while (a > -back) {
    a = Math.max(-back, a - 400 * dt);
    out = frame(a);
  }
  while (!out.action && a < stop) {
    a = Math.min(stop, a + 2400 * dt);
    out = frame(a);
  }
  for (let i = 0; !out.action && i < 4; i++) out = frame();
  assert.equal(out.action?.scripted, false);
  assert.equal(out.recording.input, 'pointer');
  return out;
}

// Recorded COM height when first crossing the king's y=4 plane. A piece
// stopped short may have no crossing. This diagnostic is not a collision test.
function crossing(rec) {
  const { poses } = rec.bodies.find((b) => b.thrown),
    k = rec.poseScale;
  for (let i = 7; i < poses.length; i += 7) {
    const oldY = poses[i - 6],
      newY = poses[i + 1];
    if (oldY < 4 * k && newY >= 4 * k) {
      const u = (4 * k - oldY) / (newY - oldY);
      return (poses[i - 5] + u * (poses[i + 2] - poses[i - 5])) / k;
    }
  }
  return null;
}

function trial(config, seed) {
  e.call('new', {
    mode: 'match',
    scene: 'day',
    surface: 'grass',
    wind: 'off',
    rules: 'standard',
    opening: '2-4-6',
    togo: 'off',
    first: 'A',
    raising: 'auto',
    seed,
    start: { year: 2026, month: 11, day: 29, hour: 10, min: 0 }
  });
  const rows = [];
  for (let i = 0; i < 32; i++) {
    const before = e.call('need');
    if (before.kind === 'over') break;
    const side = before.side;
    if (rows.some((r) => r.side === 'B') && side === 'A') break;
    if (side === 'B' && !config.reply) break;
    assert.equal(before.kind, 'throw');
    // honestThrow restores the current state before setting its side's control.
    const restored = JSON.parse(e.text('restore', e.text('snapshot')));
    assert.ok(!restored.error, restored.error);
    e.call('setControl', { sides: [side], cpu: false });
    if (side === 'A') assert.equal(before.setup.kingShot, false);
    if (config.x != null && before.setup.projectile === 'baton' && !before.setup.kingShot)
      e.call('setTarget', { x: config.x, y: config.y, snap: config.snap ?? false });
    if (config.stepAside && side === 'B' && before.setup.projectile === 'baton')
      e.call('setStance', { x: 1.5, y: 0 });
    if (config.centre) e.call('setStance', { x: 0, y: 0 });
    const { action, recording: rec } = swing();
    const after = e.call('need'),
      ruling = rec.result.ruling?.code;
    const directContact = rec.timeline.contacts.some(
      (c) =>
        (c.idA === rec.projectile.id && c.idB === 'king') ||
        (c.idB === rec.projectile.id && c.idA === 'king')
    );
    const touch = rec.timeline.touches.some((t) => t.id === 'king');
    const fall = rec.result.toppled.includes('king');
    const earlyLoss =
      ruling === 'kingEarly' &&
      after.winner?.winner === (side === 'A' ? 'B' : 'A') &&
      after.kind === 'over';
    const win = ruling === 'kingWin' && after.winner?.winner === side && after.kind === 'over';
    assert.ok(!fall || earlyLoss || win, 'a fallen king has a recorded adjudication');
    const row = {
      side,
      launchLegal: rec.launch.legal,
      n: before.setup.n,
      projectile: rec.projectile.kind,
      ruling,
      marker: [action.target.x, action.target.y],
      stance: [action.stance.x, action.stance.y],
      loft: rec.launch.loft,
      crossingZ: crossing(rec),
      directContact,
      anyContact: touch,
      fall,
      earlyLoss,
      win
    };
    rows.push(row);
    if (process.env.KING_TRIALS === '1')
      console.log(JSON.stringify({ version, seed, case: config.name, ...row }));
  }
  assert.ok(rows.length < 32, 'the first two sides finish');
  return rows;
}

try {
  const selected = cases.filter((c) => !process.env.KING_CASE || c.name === process.env.KING_CASE);
  assert.ok(selected.length, 'unknown KING_CASE');
  for (const config of selected) {
    const runs = Array.from({ length: count }, (_, i) => trial(config, first + i));
    const flags = (rows) =>
      Object.fromEntries(
        ['directContact', 'anyContact', 'fall', 'earlyLoss', 'win'].map((k) => [
          k,
          rows.filter((r) => r.some((row) => row[k])).length
        ])
      );
    const a = runs.map((r) => r.filter((row) => row.side === 'A'));
    const b = runs.map((r) => r.filter((row) => row.side === 'B'));
    const openers = runs.map((r) => r[0]);
    const range = (v) =>
      v.length ? [Math.min(...v), Math.max(...v)].map((n) => Number(n.toFixed(3))) : null;
    console.log(
      JSON.stringify({
        version,
        case: config.name,
        seeds: [first, first + count - 1],
        matches: count,
        openingThrows: a.reduce((n, r) => n + r.length, 0),
        firstBaton: flags(openers.map((r) => [r])),
        firstTurn: flags(a),
        ...(b.some((r) => r.length)
          ? {
              reply: {
                matches: b.filter((r) => r.length).length,
                byKubb: flags(b.map((r) => r.filter((t) => t.projectile === 'kubb'))),
                byBaton: flags(b.map((r) => r.filter((t) => t.projectile === 'baton')))
              }
            }
          : {}),
        firstMarker: [...new Set(openers.map((r) => r.marker.join(',')))],
        firstStance: [...new Set(openers.map((r) => r.stance.join(',')))],
        firstLoft: range(openers.map((r) => r.loft)),
        firstCrossingZ: range(openers.map((r) => r.crossingZ).filter((z) => z != null))
      })
    );
  }
} finally {
  e.lua.global.close();
}
