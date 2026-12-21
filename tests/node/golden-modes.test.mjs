// Each game mode's own golden matches (tests/golden/modes.mjs), apart from Kubb's corpus.
import test from 'node:test';
import assert from 'node:assert/strict';
import { modeIds, read, play, difference } from '../golden/modes.mjs';

for (const id of modeIds()) {
  test(`the ${id} mode plays its golden matches hash for hash`, async () => {
    const want = read(id);
    assert.equal(difference(want, await play(id, want.matches)), null);
  });
}
