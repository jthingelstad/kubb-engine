// The Kubb Gym's search (docs/notes/gym.md "The search"): the computer's choices tried one
// at a time against the best found so far, in fast games (match.lua --fast).
//   make native
//   nice node tools/gym/search.mjs --levels pro,club --hours 9 --jobs 6 --out build/gym/search
// Each candidate plays `--try` seeds both ways round. One that looks better plays `--prove`
// fresh seeds, and is kept only if it wins those too (99 in 100 sure). What is kept joins
// the best, and the next candidate has to beat that. Every result is a line of
// <out>/log.jsonl, so a run that stops goes on where it was. It changes nothing in the
// engine: what it keeps is a finding, to be watched and built as a play
// (docs/notes/computer-player.md "How a play gets in").
import { appendFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join, resolve } from 'node:path';
import { parseSpec, fastVersus } from './versus.mjs';

const P = 'cpu.tune.', H = 'autothrow.tune.';
// Choices only. The hand (how well a level throws) is not here: a better hand always wins.
export const SPACE = {
  pro: [
    [`${H}inkast.pro.corner`, [0]], ['raise', ['apart', 'together', 'away', 'toward']],
    [`${P}line.pro`, [0]], [`${P}line.carry`, [0.5, 1.5, 2.5]], [`${P}line.hitHalf`, [0.04, 0.05, 0.08]],
    [`${P}line.reach`, [0.3, 1]], [`${P}line.weigh`, [0]], [`${P}depth.pro`, [0]],
    [`${P}depth.gap`, [0, 0.02, 0.07, 0.1]], [`${P}depth.run`, [2, 3, 5, 6]], [`${P}depth.back`, [0.1, 0.2]],
    [`${P}depth.front`, [4.05, 4.25, 4.4, 4.6]], [`${H}basketX`, [1.3, 1.6, 1.75, 2.05]],
    [`${H}inkast.pro.basketY`, [4.15, 4.45, 4.7]], [`${H}laneHalf`, [0.05, 0.09]], [`${H}laneDeep`, [0.4, 0.8]],
    [`${H}minRange`, [0.5, 1]], [`${H}inkast.pro.spin`, [0, 2]], [`${P}drive.pro`, [0]],
  ],
  club: [
    ['raise', ['par', 'together', 'away', 'toward']], [`${P}line.club`, [1]], [`${P}depth.club`, [1]],
    [`${H}inkast.club.row`, [0]], [`${H}inkast.club.rowPast`, [0, 0.07, 0.25, 0.4]], [`${H}inkast.club.rowCap`, [0]],
    [`${H}inkast.club.basketY`, [4.25, 4.35, 4.6, 4.8]], [`${H}rowStep`, [0.06, 0.09, 0.12]],
    [`${H}basketX`, [1.3, 1.6, 1.75, 2.05]], [`${H}laneHalf`, [0.05, 0.09]], [`${H}laneDeep`, [0.4, 0.8]],
    [`${H}minRange`, [0.5, 1]], [`${H}inkast.club.spin`, [0, 2]], [`${P}drive.club`, [0]],
  ],
};

export const specOf = (level, best) => [`level=${level}`, ...Object.entries(best).map(([k, v]) => `${k}=${v}`)].join(';');
// how sure: the paired share's distance from even, in standard errors. The error is never
// taken as under half a pair in all the seeds: pairs that all went one way measure none.
export const sure = t => (t.paired.v - 0.5) / Math.max(t.paired.se, 0.5 / t.seeds);
export const keeps = t => sure(t) > 2.33;
export const looksBetter = t => sure(t) > 1;

async function main(argv) {
  const get = (k, d) => { const i = argv.indexOf(`--${k}`); return i < 0 ? d : argv[i + 1]; };
  const o = { jobs: Number(get('jobs', 6)), seed: Number(get('seed', 20270101)), maxturns: 40 };
  const tryN = Number(get('try', 1500)), proveN = Number(get('prove', 10000));
  const out = resolve(get('out', 'build/gym/search')), log = join(out, 'log.jsonl');
  const until = Date.now() + Number(get('hours', 9)) * 3600e3;
  mkdirSync(out, { recursive: true });
  const done = existsSync(log) ? readFileSync(log, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)) : [];
  const levels = get('levels', 'pro,club').split(',');
  const best = {};
  // proving seeds are used once: each proof starts where the last ended
  let fresh = 1 + done.reduce((n, d) => n + (d.proof ? d.proof.seeds : 0), 0);
  for (const lv of levels) { best[lv] = {}; for (const d of done) if (d.level === lv && d.kept) best[lv][d.path] = d.value; }
  const row = t => ({ seeds: t.seeds, won: +(100 * t.paired.v).toFixed(2), sure: +sure(t).toFixed(2), limit: t.limit });
  for (let pass = 1; Date.now() < until; pass++) {
    let played = 0;
    for (const level of levels) for (const [path, values] of SPACE[level]) for (const value of values) {
      if (Date.now() >= until) return;
      if (best[level][path] === value) continue;
      const against = specOf(level, best[level]);
      if (done.some(d => d.level === level && d.path === path && d.value === value && d.against === against)) continue;
      const A = parseSpec(specOf(level, { ...best[level], [path]: value }), 'A'), B = parseSpec(against, 'B');
      played++;
      const rec = { level, path, value, against, pass };
      const t = await fastVersus({ ...o, seed: o.seed + pass, n: tryN }, A, B);
      rec.tried = row(t);
      if (looksBetter(t)) {
        const p = await fastVersus({ ...o, seed: o.seed + 5000, n: proveN, from: fresh }, A, B);
        fresh += proveN;
        rec.proof = row(p);
        if (keeps(p)) { rec.kept = true; best[level][path] = value; }
      }
      rec.at = new Date().toISOString();
      done.push(rec);
      appendFileSync(log, `${JSON.stringify(rec)}\n`);
      console.log(`${level} ${path}=${value}: ${rec.tried.won}%${rec.proof ? `, then ${rec.proof.won}% of fresh games${rec.kept ? ': KEPT' : ''}` : ''}`);
    }
    if (!played) return;
  }
}
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main(process.argv.slice(2));
