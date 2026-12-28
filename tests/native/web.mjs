// native/web/kubb.wasm, what the web and the pitch server run, held to the golden matches
// (docs/NATIVE.md "On the web"): every hash of tests/golden/hashes.json and of each mode's
// corpus, with the physics in C and, of a few matches, in Lua.
//   node tests/native/web.mjs [i/n] [--lua]   part i of n; --lua leaves the C out
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { bundleLua } from '../../tools/bundle.mjs';
import { openLua } from '../../native/web/runtime.mjs';
import { goldenShards } from '../golden/golden.mjs';
import { modeIds, read as readMode, difference } from '../golden/modes.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = (f) => fs.readFileSync(path.join(root, f), 'utf8');
const module = new WebAssembly.Module(fs.readFileSync(path.join(root, 'native/web/kubb.wasm')));
const [i, n] = (process.argv.slice(2).find((a) => /^\d+\/\d+$/.test(a)) ?? '1/1').split('/').map(Number);
const physics = !process.argv.includes('--lua');
const want = JSON.parse(read('tests/golden/hashes.json')).matches;
const names = goldenShards(want.map((m) => m.name), n)[i - 1];
const lua = await openLua(module, { physics });
lua.boot({ ...bundleLua(), 'tests/golden/drive': read('tests/golden/drive.lua') });
// Imported chunks can release their text. A late import still runs exactly once.
assert.equal(lua.run('return __kubbSources["session/api"] == nil'), 'true');
assert.equal(lua.run('return type(__kubbSources["tests/golden/drive"])'), 'string');
lua.run('import "tests/golden/drive"');
assert.equal(lua.run('return __kubbSources["tests/golden/drive"] == nil'), 'true');
lua.run('import "tests/golden/drive.lua"');
assert.equal(lua.run('return tostring(tw.world.native)'), String(physics));
if (physics && i === n) lua.run(read('tests/native/bridge.lua'));
let actions = 0;
const t0 = performance.now();
for (const name of names) {
  const got = JSON.parse(lua.run(`for _, m in ipairs(tw.golden.matches()) do
    if m.name == ${JSON.stringify(name)} then return tw.web.json.encode(tw.golden.play(m)) end end`));
  const m = want.find((x) => x.name === name);
  assert.deepEqual(got, m, name);
  actions += (m.hashes ?? m.actions ?? []).length;
}
// The modes' matches, dealt over the parts.
let k = 0;
for (const id of modeIds()) {
  const corpus = readMode(id);
  const mine = { ...corpus, matches: corpus.matches.filter(() => k++ % n === i - 1) };
  const have = { ...corpus, matches: mine.matches.map(({ name, version, opts }) => {
    const call = (method, args = {}) => JSON.parse(lua.call(method, JSON.stringify(args)));
    call('useTune', { name: 'pointer' });
    call('new', { mode: 'match', cpu: 'both', ...opts, variant: id });
    const start = call('hash').hash;
    const { steps, need } = call('cpuPlay');
    assert.equal(need.kind, 'over', `${id} ${name}`);
    actions += steps.length;
    return { name, version, opts, start, over: need.title, actions: steps.map((s) => `${s.a.type} ${s.h}`) };
  }) };
  assert.equal(difference(mine, have), null, id);
  names.push(...mine.matches.map((m) => `${id} ${m.name}`));
}
console.log(`web ${i}/${n}: ${names.length} matches, ${actions} actions as recorded, ${physics ? 'C' : 'Lua'}, ${((performance.now() - t0) / 1000).toFixed(1)} s, ${(lua.memory().total / 1048576).toFixed(0)} MB`);
lua.close();
