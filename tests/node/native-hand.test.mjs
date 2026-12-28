// Exercise both entry points against a throwaway source tree. Neither may
// bless a Lua change by regenerating the header over a stale manual port.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { root } from '../../tools/bundle.mjs';

test('native generation requires review of handwritten functions', (t) => {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'kubb-manual-'));
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }));
  for (const dir of ['core', 'tools/native']) fs.cpSync(path.join(root, dir), path.join(cwd, dir), { recursive: true });
  const header = path.join(cwd, 'native/phys_gen.h');
  fs.mkdirSync(path.dirname(header));
  fs.copyFileSync(path.join(root, 'native/phys_gen.h'), header);
  const original = fs.readFileSync(header);
  const run = (...args) => spawnSync(process.execPath, ['tools/native/emit.mjs', ...args], { cwd, encoding: 'utf8' });
  const file = path.join(cwd, 'core/world.lua');
  const src = fs.readFileSync(file, 'utf8');
  fs.writeFileSync(file, src.replace('function world.setOff(w)', 'function world.setOff(w) -- unchanged'));
  const clean = run('--check');
  assert.equal(clean.status, 0, clean.stderr);
  fs.writeFileSync(file, src.replace('s.push *', '2 * s.push *'));
  for (const args of [[], ['--check']]) {
    const result = run(...args);
    assert.equal(result.status, 1);
    assert.match(result.stderr, /world\.setOff changed/);
    assert.deepEqual(fs.readFileSync(header), original);
  }
});
