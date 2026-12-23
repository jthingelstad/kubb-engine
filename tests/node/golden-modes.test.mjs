// Each game mode's own golden matches (tests/golden/modes.mjs), apart from Kubb's corpus.
import test from 'node:test';
import assert from 'node:assert/strict';
import { modeIds, read, play, difference, refusal } from '../golden/modes.mjs';

for (const id of modeIds()) {
  test(`the ${id} mode plays its golden matches hash for hash`, async () => {
    const want = read(id);
    assert.equal(difference(want, await play(id, want.matches)), null);
  });
}

test('a hash is recorded anew only when its own game has a higher version', () => {
  const m = (name, version, ...actions) => ({ name, version, opts: {}, start: 's', over: 'o', actions });
  const file = (engine, ...matches) => ({ id: 'x', engine, matches });
  const was = file('4.0', m('one', '1', 'a'), m('two', '1.3', 'b'));
  assert.equal(refusal(was, was), null);
  assert.match(refusal(was, file('4.0', m('one', '1', 'a'), m('two', '1.3', 'c'))), /^two moved .* version 1\.3$/);
  assert.equal(refusal(was, file('4.0', m('one', '1', 'a'), m('two', '1.4', 'c'))), null);
  assert.equal(refusal(was, file('4.0', m('one', '1', 'a'), m('two', '1.10', 'c'))), null);
  assert.match(refusal(was, file('4.0', m('one', '1', 'z'), m('two', '1.4', 'c'))), /^one moved/);
  assert.equal(refusal(was, file('4.1', m('one', '1', 'z'), m('two', '1.3', 'c'))), null);
  assert.equal(refusal(file('4.0', { name: 'new', opts: {} }), file('4.0', m('new', '1', 'a'))), null);
  assert.match(difference(was, file('4.0', m('one', '1', 'a'), m('two', '1.4', 'b'))), /recorded at version 1\.3/);
});
