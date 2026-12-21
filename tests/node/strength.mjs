// The strength gate (docs/notes/gym.md "The strength gate"): the computer's levels in order.
// Each adjacent pair of beginner, club and pro plays a fixed set of seeds against each other
// with the Gym's versus (tools/gym/versus.mjs: every seed both ways round, desktop Lua in
// worker processes, so no tune is loaded in this process), and the stronger level's score
// must stay at or above a floor. (Until 2.1.1 a third pair held a child against the Kid
// computer by the Kid rules; Kid mode left the engine then.)
//
// Fixed seeds and a fixed turn limit: on one platform the same engine gives the same
// result every run, so the gate never fails by chance. The floors sit well under the
// measured scores so a change of platform (desktop Lua's libm) or an ordinary tuning change
// does not trip them, and a real inversion of the levels does.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseSpec, versusRun } from '../../tools/gym/versus.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

// The pairs, the stronger first, and the floor on its paired score over GATE.n seeds.
// Measured again on engine 1.7.0 (the computer's tilt apart from its shake at every level), the
// same way: club v beginner 100.0% (600 of 600), pro v club 99.5% (98.9 to 100.0), the child v
// the Kid computer 86.0% (83.3 to 88.7); on the gate's 40 seeds 100.0%, 100.0%, 85.0%. The
// floors stand.
// Measured on engine 1.5.0 (desktop Lua 5.4, macOS), grass, seed 1, turn limit 40, 300
// seeds (600 games): club v beginner 100.0% (600 of 600; beginner now faces a club that throws
// square, and both know field.king), pro v club 98.7% (97.8 to 99.6), the child v the Kid
// computer (Kid rules) 85.8% (83.0 to 88.6). On the gate's own 40 seeds (the first 40 of
// those): 100.0%, 100.0%, 81.3%. The floors stand: each is still well under its measurement
// and over what an inversion would give. (1.4.1: 100.0%, 98.8%, 83.8%; on 40 seeds 100.0%,
// 97.5%, 87.5%.)
export const PAIRS = [
  { a: 'level=club', b: 'level=beginner', floor: 0.9 },
  { a: 'level=pro', b: 'level=club', floor: 0.85 },
];
export const GATE = { n: 40, seed: 1, maxturns: 40 };

const jobs = Math.max(2, Math.min(8, (os.availableParallelism?.() || os.cpus().length)));

// Since 1.7.0 the Gym plays the web's and the iPhone's pieces and hand by default (the faithful
// set, tools/pieces.lua); the Playdate's levels are the core's, so each pair is gated on both.
// Measured on the faithful pieces (300 seeds): club v beginner 100.0%, pro v club 99.3% (98.7 to
// 100.0), the child v the Kid computer 88.3% (85.7 to 91.0); the core's are 1.7.0's above.
// One entry point per pair on the faithful pieces (strength.test.mjs, strength-pro.test.mjs,
// each a CI runner of its own: tests/ci/shard.mjs) and one for both pairs on the core's
// (strength-core.test.mjs, shorter, sharded with the rest).
export function checkStrength(pair, cores = [false]) {
  assert.equal(PAIRS.length, 2, 'add one strength test entry point per pair');
  const p = PAIRS[pair];
  for (const core of cores) {
    test(`${p.a} beats ${p.b}${core ? ', the core\'s pieces' : ''}: at least ${(p.floor * 100).toFixed(0)}%`, async () => {
      const o = {
        ...GATE, jobs, probe: 0, sets: [], core,
        model: path.join(root, 'tools', 'gym', 'human-model.json'),
      };
      const r = await versusRun(o, parseSpec(p.a, 'A'), parseSpec(p.b, 'B'), 'Grass');
      const T = r.tally;
      assert.equal(T.seeds, GATE.n);
      const got = `${(T.paired.v * 100).toFixed(1)}% (A ${T.A}, B ${T.B}, turn limit ${T.limit} of ${T.games})`;
      assert.ok(T.paired.v >= p.floor, `${p.a} against ${p.b}: ${got}, under the floor ${(p.floor * 100).toFixed(0)}%. ` +
        'A level no longer beats the one below it as it did; re-measure with the command in docs/notes/gym.md "The strength gate".');
    });
  }
}
