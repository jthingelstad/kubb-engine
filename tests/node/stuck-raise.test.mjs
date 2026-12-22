// Made-up games whose last throw left a kubb that could not be raised, under wasmoon (the
// reference platform). A program threw them, both sides, from seeded launches at the baseline;
// no person's match is among them. The fault: a kubb laid beside a baseline kubb, judged in, then moved clear of the
// baseline kubb put back to where neither end stood in bounds (core/match clearPutBack). With
// raising automatic that throw was an error; by hand nobody had a legal action. The log holds
// the throws; the raises between them are the side's own choice. tests/lua/session/
// test_raisable.lua throws many more.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createEngine } from './wasm.mjs';
import { checkGame, loadPkKubbScore } from './notation-gate.mjs';

const games = JSON.parse(readFileSync(new URL('../fixtures/stuck-raise.json', import.meta.url)));
const engine = await createEngine();
engine.call('useTune', { name: 'pointer' });

function begin(seed, raising) {
  const team = (name, player) => ({ name, players: [{ name: player, level: 'club' }] });
  engine.call('new', {
    mode: 'match', seed, raising, cpu: [], first: 'A', opening: '2-4-6', surface: 'grass', set: 'classic', wind: 'off',
    start: { year: 2026, month: 1, day: 1, hour: 12, min: 0 }, teams: { A: team('A', 'Ann'), B: team('B', 'Bo') },
  });
}

// Every kubb lying, raised with the side's own choice; each must have one. Returns the need after.
function raiseAll(what) {
  let need = engine.call('need');
  while (need.kind === 'raise') {
    assert.ok(need.choices.length > 0, `${what}: ${need.kubb} has no end to be raised on`);
    assert.ok(engine.call('apply', { type: 'raise', kubb: need.kubb }).ok);
    need = engine.call('need');
  }
  return need;
}

for (const { found, seed, log } of games) {
  for (const raising of ['auto', 'hand']) {
    test(`found on ${found}, seed ${seed}, raising ${raising}: the match goes on`, () => {
      begin(seed, raising);
      log.forEach((a, i) => {
        const need = raiseAll(`before throw ${i}`);
        assert.equal(need.kind, 'throw');
        assert.ok(engine.call('apply', a).ok, `throw ${i}`);
      });
      assert.equal(raiseAll('after the last throw').kind, 'throw');
      assert.equal(engine.call('need').setup.projectile, 'baton');
      // and a restore keeps it: the spot is on the edge of what can be raised
      const snap = engine.text('snapshot'), { hash } = engine.call('hash');
      engine.call('restore', { snap });
      assert.equal(engine.call('hash').hash, hash);
    });
  }
}

test('a saved match already stuck ends when either side resigns, in a file the notation reads', async () => {
  const pk = await loadPkKubbScore();
  begin(games[0].seed, 'hand');
  for (const a of games[0].log) assert.ok(engine.call('apply', a).ok);
  const stuck = JSON.parse(engine.text('snapshot'));
  const { kubb } = engine.call('need');
  // where the release it was found on left the kubb: past the line, across the pitch
  Object.assign(stuck.save.game.kubbs[kubb].pose, { y: 8.2, angle: 0 });
  for (const side of ['A', 'B']) {
    engine.call('restore', { snap: JSON.stringify(stuck) });
    assert.deepEqual(engine.call('need').choices, []);
    assert.ok(engine.call('apply', { type: 'resign', side }).ok);
    const { kind, winner } = engine.call('need');
    assert.equal(kind, 'over');
    assert.equal(winner.winner, side === 'A' ? 'B' : 'A');
    const { errors } = checkGame(engine.call('sheet').text, pk);
    assert.deepEqual(errors, []);
  }
});
