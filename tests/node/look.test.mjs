// A served look is paint only (docs/SESSION.md "Look", since 1.13.12): under wasmoon, the
// reference platform, golden matches played with every colour of the look changed give
// every hash and result in tests/golden/hashes.json, as they do with the bundled look. A
// sample, for CI's time: every scene the corpus plays (Techno, Court, Mars, Camping,
// Beach), the record game, a throw to go and plain matches on grass and snow
// (LOOK_GOLDEN=all plays all of them). And no module outside the paint reads the tables a
// look changes.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createEngine } from './wasm.mjs';
import { compare } from '../golden/golden.mjs';
import { engineFiles, root } from '../../tools/bundle.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const golden = path.join(here, '..', 'golden');
const SAMPLE = /^m(01|06|16|22|27|30|31|32|33|34)-/;

// Every colour in a part of a look turned to another, every alpha moved.
function recolour(v, key = '') {
  if (Array.isArray(v)) return v.map((x) => recolour(x, key));
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, recolour(x, k)]));
  }
  if (typeof v !== 'number' || key === 'gridEvery') return v;
  if (key.endsWith('Alpha') || key === 'reflect') return v > 0.5 ? 0.1 : 0.9;
  return Number.isInteger(v) && v > 1 ? v ^ 0x5a5a5a : v;
}

test('the golden matches give every hash with a served look', async () => {
  const drive = fs.readFileSync(path.join(golden, 'drive.lua'), 'utf8');
  const e = await createEngine({ extra: { 'tests/golden/drive': drive } });
  const bundled = e.call('look.doc');
  const { hash, format, ...parts } = bundled;
  const over = recolour(parts);
  // band edges stay where they were (only colours and alphas move)
  for (const id of Object.keys(over.sets)) over.sets[id].bands = parts.sets[id].bands.map(([a, b, rgb]) => [a, b, rgb ^ 0x5a5a5a]);
  // the field lines must still read on the recoloured pitch (1.13.13, look.check refuses a
  // look whose lines do not): each scene takes white or black lines, whichever is allowed
  for (const [id, scene] of Object.entries(over.scenes)) {
    if (!scene.ground || scene.ground.line === undefined) continue;
    for (const line of [0xffffff, 0x000000]) {
      scene.ground.line = line;
      if (e.call('look.make', { over: { scenes: { [id]: { ground: scene.ground } } } }).ok) break;
    }
  }
  const made = e.call('look.make', { over });
  assert.equal(made.ok, true, made.why);
  const applied = e.call('look.apply', { look: JSON.stringify(made.look) });
  assert.equal(applied.ok, true, applied.why);
  assert.notEqual(applied.hash, hash);
  assert.equal(e.call('wood.palette', { scene: 'day' }).palette.ground.pitch, bundled.scenes.day.ground.pitch ^ 0x5a5a5a);
  const all = process.env.LOOK_GOLDEN === 'all';
  e.lua.global.set('__lookSample', (name) => all || SAMPLE.test(name));
  const json = await e.lua.doString(`
    local out = {}
    for _, m in ipairs(tw.golden.matches()) do
      if __lookSample(m.name) then out[#out + 1] = tw.golden.play(m) end
    end
    return tw.web.json.encode({ matches = out })`);
  const want = JSON.parse(fs.readFileSync(path.join(golden, 'hashes.json'), 'utf8'));
  want.matches = want.matches.filter((m) => all || SAMPLE.test(m.name));
  assert.equal(want.matches.length, all ? 34 : 10, 'the sample is in the corpus');
  const r = compare(want, JSON.parse(json));
  assert.equal(r.first, null, `under a served look: ${r.first}`);
  assert.equal(r.agree, r.actions);
  assert.equal(r.result, null);
  assert.equal(e.call('look.doc').hash, applied.hash, 'the look stayed in force throughout');
  e.lua.global.close();
});

// Only the paint reads the paint: core/palette's tables and core/wood's paint are read in
// core/wood (wood.paint), and served by session/look and session/api's wood calls.
test('nothing outside the paint reads the tables a look changes', () => {
  const READERS = new Set(['core/palette.lua', 'core/wood.lua', 'session/look.lua', 'session/api.lua']);
  const paint = /tw\.palette|\bpalette\.(scenes|of)\b|\bwood\.(sets|WOOD|MARS_WOOD|CROWN|neon|night)\b/;
  for (const f of engineFiles()) {
    if (READERS.has(f)) continue;
    const text = fs.readFileSync(path.join(root, f), 'utf8');
    assert.doesNotMatch(text, paint, `${f} reads the look`);
  }
});
