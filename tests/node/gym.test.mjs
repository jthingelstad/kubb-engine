// The Kubb Gym's compare and replay commands (tools/gym.mjs): pure functions, no matches played.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { compareCards, reproOf, refEngineDir } from '../../tools/gym.mjs';
import { readFileSync } from 'node:fs';
import { addGameText, analyzer, anomaliesOf, blankGames } from '../../tools/gym/score.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

// a scorecard with one configuration whose every game lasted `turns` turns
function card(turns, n = 40) {
  return {
    configs: [{ name: 'cpu club' }],
    results: { 'cpu club': { 'g.turns': { t: 'm', n, s: turns * n, q: turns * turns * n } } },
  };
}

test('compare reports a change with no noise on either side', () => {
  const rows = compareCards(card(2), card(3));
  assert.equal(rows.length, 1);
  assert.equal(rows[0].key, 'g.turns');
  assert.equal(rows[0].z, Infinity);
  assert.equal(compareCards(card(3), card(2))[0].z, -Infinity);
});

test('compare keeps the same constant as no change', () => {
  assert.equal(compareCards(card(2), card(2)).length, 0);
});

test('a replay command carries every option that shapes the simulation', () => {
  const o = { seed: 7, maxturns: 12, sets: ['plan.levels.pro.nervesDeg=0.3', 'world.tune.x=1'],
    model: path.join(root, 'build', 'my-model.json'), engine: '/elsewhere/engine' };
  const cmd = reproOf(o, { thrower: 'human', level: 'club', surface: 'Sand' }, { m: 3, t: 9 });
  for (const part of ['--thrower human', '--level club', '--surface Sand', '--seed 7', '--maxturns 12',
    '--model build/my-model.json', '--set plan.levels.pro.nervesDeg=0.3', '--set world.tune.x=1',
    '--engine /elsewhere/engine', '--repro 3:9'])
    assert.ok(cmd.includes(part), `${part} in ${cmd}`);
  // the computer has no model
  assert.ok(!reproOf(o, { thrower: 'cpu', level: 'pro', surface: 'Grass' }, { m: 1, t: 1 }).includes('--model'));
});

test('a compared git ref keeps its engine when the scorecards are kept', () => {
  const sha = '0123456789abcdef0123';
  assert.equal(refEngineDir(sha, {}), null);
  for (const o of [{ json: 'out.json' }, { keep: true }])
    assert.equal(refEngineDir(sha, o), path.join(root, 'build', 'gym', 'engine-0123456789'));
});

test('a throw is unsettled only when its own engine ran out of time', () => {
  const kinds = f => anomaliesOf({ k: 'baton', f: { hits: [], rest: 15, ...f } }).map(a => a.kind);
  assert.ok(!kinds({}).includes('unsettled'));
  assert.ok(kinds({ timedOut: true }).includes('unsettled'));
});

test('a winning king shot and an unthrown X are two batons available after clearing', async () => {
  const analyze = await analyzer();
  const text = readFileSync(path.join(root, 'tests/fixtures/games/2026-11-20-1942-jamie-v-playdate.txt'), 'utf8');
  for (const [last, count] of [['X', 1], ['j:-', 0]]) {
    const score = blankGames();
    addGameText(score, analyze, text.trimEnd().replace(/ X$/, ' ' + last));
    assert.equal(score['g.kingReach'].k, 1);
    assert.equal(score['g.kingTwo'].n, 1);
    assert.equal(score['g.kingTwo'].k, count);
  }
});
