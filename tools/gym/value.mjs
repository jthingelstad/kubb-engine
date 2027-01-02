// What a position is worth (docs/notes/gym.md "Position values"): plays a level against
// itself, notes every position met and who won, and writes the chance the team about to
// throw wins from each. One game in ten is held back and says how good the table is.
//   node tools/gym/value.mjs --level pro --n 5000 [--seed 1] [--jobs 6] --out build/gym/value-pro.lua
// (--mix "a=1;b=2|c=3" also plays the level against itself with those numbers changed, a side at a
// time, in half the games: positions the level never leaves by itself are then known too.)
// (--spec "level=pro;..." plays the level with other numbers; one with
// ahead=N needs --value, the table its team reads. --n games. The table is read by tools/gym/position.lua position.value.)
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';
import { parseSpec, fastVersus } from './versus.mjs';

export const LEAN = 25;   // position.lua's position.lean

export function count(table, keys, won) {
  for (const k of keys) {
    const e = table.get(k) || table.set(k, [0, 0]).get(k);
    e[0]++; if (won) e[1]++;
  }
}
// as position.value: each key leans on the coarser one under it
export function valueOf(table, keys) {
  let v;
  for (let i = keys.length - 1; i >= 0; i--) {
    const e = table.get(keys[i]);
    if (e) v = v === undefined ? e[1] / e[0] : (e[1] + v * LEAN) / (e[0] + LEAN);
  }
  return v;
}

export async function build({ level, spec = `level=${level}`, mix = [], n, seed = 1, jobs = 6, surface = 'Grass', value }) {
  const table = new Map(), held = [];
  const S = parseSpec(spec, 'A');
  const see = g => {
    if (!g.winner || g.limit) return;
    const list = g.pos.map(x => [x[0] === g.winner, x.slice(1).split(' ')]);
    if (g.m % 10 === 0) held.push(list); else for (const [won, keys] of list) count(table, keys, won);
  };
  const play = (A, n, seed, swaps) => fastVersus({ n, seed, jobs, maxturns: 40, swaps, ...(value && { value: resolve(value) }) }, A, S, surface, see);
  // both teams play alike: one game a seed
  const t = await play(S, mix.length ? Math.ceil(n / 2) : n, seed, [0]);
  for (const [i, m] of mix.entries()) t.games += (await play(parseSpec(`${spec};${m}`, 'A'), Math.ceil(n / 4 / mix.length), seed + 100000 * (i + 1), [0, 1])).games;
  let positions = 0, sq = 0, flat = 0;
  const bins = Array.from({ length: 10 }, () => [0, 0, 0]);
  for (const g of held) for (const [won, keys] of g) {
    const v = valueOf(table, keys) ?? 0.5, y = won ? 1 : 0;
    positions++; sq += (v - y) ** 2; flat += (0.5 - y) ** 2;
    const b = bins[Math.min(9, Math.floor(v * 10))]; b[0]++; b[1] += v; b[2] += y;
  }
  return { table, games: t.games, held: { games: held.length, positions, error: sq / positions, blind: flat / positions,
    bins: bins.filter(b => b[0]).map(([k, v, y]) => ({ n: k, said: v / k, won: y / k })) } };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const a = process.argv.slice(2), get = (k, d) => { const i = a.indexOf(`--${k}`); return i < 0 ? d : a[i + 1]; };
  const level = get('level', 'pro'), out = get('out');
  const r = await build({ level, spec: get('spec', `level=${level}`), mix: get('mix', '').split('|').filter(Boolean), n: Number(get('n', 2000)), seed: Number(get('seed', 1)), jobs: Number(get('jobs', 6)), value: get('value') });
  console.log(`${level}: ${r.games} games, ${r.table.size} keys; held back ${r.held.games} games, ${r.held.positions} positions: `
    + `squared error ${r.held.error.toFixed(4)} (knowing nothing ${r.held.blind.toFixed(4)})`);
  for (const b of r.held.bins) console.log(`  said ${(100 * b.said).toFixed(0)}%, won ${(100 * b.won).toFixed(0)}% (${b.n})`);
  if (out) {
    const rows = [...r.table].filter(([, e]) => e[0] >= 3).sort(([x], [y]) => (x < y ? -1 : 1));
    writeFileSync(out, `-- tools/gym/value.mjs: ${level}, ${r.games} games\nreturn {\n${rows.map(([k, e]) => `["${k}"]={${e[0]},${e[1]}},`).join('\n')}\n}\n`);
  }
}
