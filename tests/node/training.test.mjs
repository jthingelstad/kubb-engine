// The training drills under wasmoon through kubbCall, as a client plays them: each answer's
// kept baton still takes what the evidence says it takes (docs/TRAINING.md "The evidence"),
// sliced or whole, and the reference check holds the reasons to their sources.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { createEngine } from './wasm.mjs';
import { root } from '../../tools/bundle.mjs';
import { checkReference, trainingReasons } from '../../tools/refcheck.mjs';

test('what WATCH shows is what the evidence says it shows', async () => {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  assert.ok(e.call('engineVersion').features.includes('training'));
  const evidence = JSON.parse(await e.lua.doString('return tw.web.json.encode(tw.training.evidence.drills)'));
  let seen = 0;
  for (const [id, steps] of Object.entries(evidence)) {
    for (const [step, choices] of Object.entries(steps)) {
      const first = Object.keys(choices)[0];
      const v = e.call('new', { mode: 'practice', training: { id, step } });
      assert.deepEqual(v.need.training.batons, []);
      assert.equal(e.call('apply', { type: 'training', act: 'call', choice: first }).ok, true);
      const t = e.call('view').aim;
      const thrown = e.call('apply', { type: 'throw', seq: 0, how: 'baton', launch: { speed: 3, loft: 10, swivel: 1, tilt: 0, tumble: 0 },
        stance: t.thrower, target: { x: t.marker.x, y: t.marker.y } });
      assert.equal(thrown.need.training.phase, 'over');
      for (const [choice, r] of Object.entries(choices)) {
        const whole = e.call('apply', { type: 'training', act: 'watch', choice });
        assert.equal(whole.recording.result.down, r.shows, `${id}.${step}.${choice}`);
        let sliced = e.call('apply', { a: { type: 'training', act: 'watch', choice }, slice: { steps: 40 } });
        while (sliced.inFlight) sliced = e.call('advance', { steps: 400 });
        assert.deepEqual(sliced.recording.result, whole.recording.result);
        seen++;
      }
    }
  }
  assert.equal(seen, 9);
  e.lua.global.close();
});

test('a training reason is held to its source', () => {
  const real = path.join(root, 'training/reasons.lua');
  const ref = path.join(root, 'docs/reference');
  assert.deepEqual(checkReference(ref, { trainingLua: real }).problems, []);
  const text = fs.readFileSync(real, 'utf8');
  assert.equal(trainingReasons(text).length, 3);
  const dir = fs.mkdtempSync(path.join(process.env.TMPDIR || '/tmp', 'training-'));
  const file = path.join(dir, 'reasons.lua');
  const said = (from, to) => {
    fs.writeFileSync(file, text.replace(from, to));
    return checkReference(ref, { trainingLua: file }).problems.map((p) => p.msg).join('\n');
  };
  assert.match(said('#p1.17', '#p99.1'), /not an entry/);
  assert.match(said('kubbon.com/2018', 'example.com/2018'), /url is not the source's/);
  assert.match(said(/\t\twho = .*\n/, ''), /needs who/);
  fs.rmSync(dir, { recursive: true });
});
