// tools/lint.mjs's own reading of a source. What the checker finds is held by the
// planted mistakes each `make lint` must report (tests/fixtures/lint/planted.lua).
import test from 'node:test';
import assert from 'node:assert/strict';
import { codeOnly, moduleNames, onModule, unknownMethods } from '../../tools/lint.mjs';

test('comments and strings are blanked, line by line', () => {
  const src = 'a = "x:y()" -- b:c()\n--[[ d:e()\nf ]] g = [[h:i()]] .. \'j\\\'k:l()\'';
  const out = codeOnly(src);
  assert.equal(out.length, src.length);
  assert.equal(out.split('\n').length, 3);
  assert.doesNotMatch(out, /:/);
  assert.match(out, /g = /);
});

test('a local names a module only when set to a plain tw path', () => {
  const names = moduleNames('local plan, w = tw.plan, tw.world.new {}\nlocal t = tw.plan.tune\nlocal n = 3');
  assert.deepEqual([...names].sort(), ['plan', 't', 'tw']);
});

test('a field is a module\'s only from the start of its path', () => {
  const names = new Set(['tw', 'plan']);
  const at = (line) => onModule(line, line.lastIndexOf('.') + 1, names);
  assert.ok(at('x = tw.plan.solve'));
  assert.ok(at('plan.solve'));
  assert.ok(!at('s.plan.solve'));
  assert.ok(!at('list[1].solve'));
});

test('a method nobody defines is found with its line', () => {
  const found = unknownMethods({
    'a.lua': 'function A:go() end\nA.stop = go\nlocal t = { rest = 1 }',
    'b.lua': 'a:go()\na:stop()\na:rest()\n("x"):format(1)\n-- a:nope()\na:og()',
  });
  assert.deepEqual(found, [{ file: 'b.lua', line: 6, name: 'og' }]);
});
