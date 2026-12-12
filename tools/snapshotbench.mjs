// node tools/snapshotbench.mjs
// Compare the full wasmoon calls a host makes at two settled points in one game.
// No wall-clock threshold. Run on an idle machine for useful numbers.
import assert from 'node:assert/strict';
import { performance } from 'node:perf_hooks';
import { createEngine } from '../tests/node/wasm.mjs';

const { call, text, lua } = await createEngine();
const separate = () => ({ snap: text('snapshot'), ...call('hash') });
const paired = () => call('snapshotWithHash');
const samples = 120;
function measure(actions) {
  const expected = separate();
  assert.equal(expected.bytes, Buffer.byteLength(expected.snap));
  const timings = [[], []];
  for (let i = -20; i < samples; i++) {
    for (const k of i % 2 ? [1, 0] : [0, 1]) {
      const capture = k ? paired : separate;
      const start = performance.now();
      const result = capture();
      const elapsed = performance.now() - start;
      assert.deepEqual(result, expected);
      if (i >= 0) timings[k].push(elapsed);
    }
  }
  const [before, after] = timings.map(values => {
    values.sort((a, b) => a - b);
    return { median: (values[samples / 2 - 1] + values[samples / 2]) / 2, p95: values[Math.ceil(samples * 0.95) - 1] };
  });
  const ms = x => x.median.toFixed(3) + '/' + x.p95.toFixed(3);
  console.log(actions + ' actions, ' + expected.bytes + ' bytes, hash ' + expected.hash +
    ' | median/p95 ms  separate ' + ms(before) + '  paired ' + ms(after) +
    '  median change ' + (100 * (after.median / before.median - 1)).toFixed(1) + '%');
}

try {
  call('useTune', { name: 'pointer' });
  call('new', { mode: 'match', cpu: 'both', seed: 4001, first: 'A', surface: 'grass',
    wind: 'off', maxTurns: 14, start: { year: 2026, month: 11, day: 22, hour: 12, min: 0 } });
  let actions = 0;
  for (let i = 0; i < 20000 && actions < 120; i++) {
    if (!call('frame', { dt: 0.1, speed: 8 }).action) continue;
    actions++;
    if (actions === 10 || actions === 120) measure(actions);
  }
  assert.equal(actions, 120, 'expected the long match checkpoint');
} finally {
  lua.global.close();
}
