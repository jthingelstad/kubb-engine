import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { createEngine } from './wasm.mjs';

test('one-metre group contacts and peak energies on the reference runtime', async () => {
  const source = readFileSync(new URL('../../tools/groupimpact.lua', import.meta.url), 'utf8');
  const expected = readFileSync(new URL('../fixtures/groupimpact.csv', import.meta.url), 'utf8');
  const { lua } = await createEngine();
  try {
    const rows = await lua.doString('local arg = {"pointer", "return"}\n' + source);
    assert.equal(rows.split('\n').length, 30);
    assert.equal(rows + '\n', expected);
    assert.equal(await lua.doString('return tw.world.tune.islands'), 8);
    assert.equal(await lua.doString('return tw.world.tune.islandSub'), 0.5);
  } finally {
    lua.global.close();
  }
});
