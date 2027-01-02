// The judge over many decisions (docs/notes/gym.md "The judge"): plays a level against
// itself, judges one decision in --nth every way it could have gone (tools/gym/judge.lua),
// and says what the level's choices cost and which plays would have been better, and where.
//   node tools/gym/judge.mjs --spec "level=club;..." --value <table> --n 200 --tries 24 --nth 60
//     [--kind toss|baton|raise|aims] [--seed 1] [--jobs 8] [--b "<the other team's spec>"] [--out build/gym/judge.jsonl]
//   node tools/gym/judge.mjs --read <file.jsonl>      the report again, from what a run wrote
import { readFileSync, writeFileSync } from 'node:fs';
import { runPool } from './pool.mjs';
import { parseSpec } from './versus.mjs';

const arg = process.argv.slice(2), get = (k, d) => { const i = arg.indexOf(`--${k}`); return i < 0 ? d : arg[i + 1]; };

const mean = a => a.reduce((x, y) => x + y, 0) / (a.length || 1);
const err = a => { const m = mean(a); return Math.sqrt(a.reduce((s, x) => s + (x - m) ** 2, 0) / Math.max(1, a.length - 1) / (a.length || 1)); };
const pct = x => `${x >= 0 ? '+' : ''}${(100 * x).toFixed(2)}`;
const line = (name, a) => `  ${name.padEnd(34)} ${pct(mean(a)).padStart(7)} ± ${(196 * err(a)).toFixed(2).padStart(5)}   (${a.length})`;

// An option's gain over the level's own, all its tries.
const gain = (d, o) => (o.a + o.b - d.options[0].a - d.options[0].b) / 2;
// The best option picked on one half of the tries and measured on the other, both ways.
export function best(d) {
  const pick = (h, g) => {
    let k = 0;
    for (let i = 1; i < d.options.length; i++) if (d.options[i][h] > d.options[k][h]) k = i;
    return d.options[k][g] - d.options[0][g];
  };
  return (pick('a', 'b') + pick('b', 'a')) / 2;
}

const group = (rows, key) => { const m = new Map(); for (const r of rows) { const k = key(r); if (k !== undefined) (m.get(k) || m.set(k, []).get(k)).push(r); } return [...m].sort(([a], [b]) => (a < b ? -1 : 1)); };
const label = o => (o.x !== undefined && o.keep === undefined && o.name === 'deep' ? `deep, ${o.y.toFixed(1)} m` : o.gap ? `${o.name}, ${o.gap} m` : o.name);

export function report(rows) {
  const out = [];
  const say = (title, ds) => {
    if (ds.length < 8) return;
    out.push('', `${title}: ${ds.length} decisions; choosing best would gain ${pct(mean(ds.map(best)))} ± ${(196 * err(ds.map(best))).toFixed(2)} points a decision`);
    const by = new Map();
    for (const d of ds) {
      const seen = new Map();
      for (const o of d.options.slice(1)) { const k = label(o); (seen.get(k) || seen.set(k, []).get(k)).push(gain(d, o)); }
      for (const [k, g] of seen) (by.get(k) || by.set(k, []).get(k)).push(mean(g));
    }
    for (const [k, g] of [...by].sort((a, b) => mean(b[1]) - mean(a[1]))) if (g.length >= 8) out.push(line(k, g));
  };
  const bat = rows.filter(r => r.kind === 'baton'), toss = rows.filter(r => r.kind === 'toss');
  say('Batons', bat);
  for (const [k, ds] of group(bat, d => { const f = +d.key.split('|')[1]; return f ? `Batons, ${f >= 4 ? '4 or more' : f} field kubbs` : 'Batons at base kubbs'; })) say(k, ds);
  const up = rows.filter(r => r.kind === 'raise');
  say('Kubbs to stand', up);
  for (const [k, ds] of group(up, d => `Kubbs to stand, ${d.of >= 7 ? '7 or more' : d.of}`)) say(k, ds);
  say('Inkasts', toss);
  for (const [k, ds] of group(toss.filter(d => d.n === 1), d => `First inkast of ${d.of >= 8 ? '8 or more' : d.of}`)) say(k, ds);
  say('Later inkasts', toss.filter(d => d.n > 1));
  return out.join('\n');
}

if (get('read')) {
  console.log(report(readFileSync(get('read'), 'utf8').trim().split('\n').map(x => JSON.parse(x))));
} else {
  const A = parseSpec(get('spec'), 'A'), B = parseSpec(get('b', get('spec')), 'B');
  const n = +get('n', 100), jobs = +get('jobs', 8), from = +get('from', 1), chunk = Math.max(1, Math.ceil(n / (jobs * 6)));
  const rows = [], tasks = [];
  for (let f = from; f < from + n; f += chunk) {
    tasks.push({ lines: x => { const j = JSON.parse(x); if (j.judged) rows.push(j); }, args: ['tools/gym/match.lua', '--fast', '--a', A.text, '--b', B.text,
      '--seed', get('seed', '1'), '--from', String(f), '--to', String(Math.min(from + n - 1, f + chunk - 1)), '--maxturns', '40',
      ...(get('kind') ? ['--judge-kind', get('kind')] : []), ...(get('any-ends') ? ['--any-ends', get('any-ends')] : []), ...(get('min-field') ? ['--min-field', get('min-field')] : []), '--judge', get('tries', '24'), '--every-nth', get('nth', '60'), '--value', get('value')] });
  }
  await runPool(tasks, jobs);
  rows.sort((a, b) => a.m - b.m || a.t - b.t);
  if (get('out')) writeFileSync(get('out'), rows.map(r => JSON.stringify(r)).join('\n') + '\n');
  console.log(get('kind') === 'aims' ? `${rows.length} positions` : report(rows));
}
