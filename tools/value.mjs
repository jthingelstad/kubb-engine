// The value table (core/value, core/valuedata; docs/notes/computer-player.md "Value"): what
// a position is worth to each level, counted from the level's own Gym matches, and checked
// against the table counted from the scored tournament games (tools/batonvalue.mjs).
//
//   node tools/value.mjs [--n 300] [--seed 1] [--levels beginner,club,pro] [--jobs 4]
//       [--maxturns 40] [--write] [--real dir] [--keep dir] [--set path=value ...]
//       [--engine dir] (the engine's Lua from another tree, as tools/gym/match.lua takes it)
//       [--logs dir] (count the matches a --keep run left in dir instead of playing them)
//       [--faithful] (the faithful pieces, tune/faithful.lua and tune/faithfulplan.lua, as
//       tools/gym/match.lua --faithful applies them; the data file says which set it holds)
//   (make value)
//
// Plays --n matches a level, the computer against itself (tools/gym/match.lua --plain
// --value: no forensics, one line per baton with the position before and after it as
// core/value reads it), then for every (adv, n, g) the outcomes of one field baton, the base
// and king rates, and prints:
//   - the engine's own chain by n (tools/batonvalue.mjs over the same matches' game files,
//     with its bootstrap intervals), beside the real games' (all teams and the level's tier:
//     pro the top third, club and beginner the low third) and Hodges' 2014 table;
//   - the table's E(adv, n, g) by grouping, the base kubb and the king.
// --write puts the table in core/valuedata.lua (then `make manifest`). The planner is switched
// off as shipped, so the matches are the shipped computer's; --set plays them with a tune
// number changed (a regenerated table after the physics moves is `make value` again).
//
// Thin states. A state's outcomes are shrunk toward its n's outcomes over every grouping
// (ALPHA pseudo-batons), those toward the n's over both lines, and a state no baton reached
// borrows the nearest smaller n's (kubbs taken capped at n). So every state has outcomes and
// a state with few batons leans on its neighbours; the counts are printed beside it.
// A measuring tool: the engine changes only when --write is given.
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync, mkdtempSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { runPool } from './gym/pool.mjs';
import * as bv from './batonvalue.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const NMAX = 10, G = 3;
const ALPHA = 10;   // pseudo-batons a state's outcomes are shrunk toward its neighbours' by
const PRUNE = 0.001; // outcomes rarer than this are dropped (the rest renormalised)

function parse(argv) {
  const o = { n: 300, seed: 1, levels: ['beginner', 'club', 'pro'], jobs: Math.max(1, Math.min(4, availableParallelism())),
    maxturns: 40, sets: [], write: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i], v = argv[i + 1];
    if (a === '--n') { o.n = Number(v); i++; }
    else if (a === '--seed') { o.seed = Number(v); i++; }
    else if (a === '--levels') { o.levels = v.split(','); i++; }
    else if (a === '--jobs') { o.jobs = Number(v); i++; }
    else if (a === '--maxturns') { o.maxturns = Number(v); i++; }
    else if (a === '--write') o.write = true;
    else if (a === '--real') { o.real = v; i++; }
    else if (a === '--keep') { o.keep = v; i++; }
    else if (a === '--set') { o.sets.push(v); i++; }
    else if (a === '--engine') { o.engine = resolve(v); i++; }
    else if (a === '--logs') { o.logs = resolve(v); i++; }
    else if (a === '--faithful') o.faithful = true;
    else throw new Error(`value: unknown option ${a}`);
  }
  if (!o.real) {
    const env = process.env.PK_KUBB_SCORE;
    for (const d of [env && join(env, 'games'), resolve(root, '..', 'pk-kubb-score', 'games'), resolve(root, '..', '..', 'pk-kubb-score', 'games')]) {
      if (d && existsSync(d)) { o.real = d; break; }
    }
  }
  return o;
}

const sidx = (adv, n, g) => (adv * (NMAX + 1) + n) * G + g + 1;

// ---------- counting ----------

function blank() {
  return { matches: 0, batons: 0, field: new Map(), king: [0, 0], base: [[0, 0, 0], [0, 0, 0]] };
}

function addLine(c, line) {
  const v = line.trim().split(/\s+/).map(Number);
  if (v.length < 11 || v.some(x => Number.isNaN(x))) return;
  const [adv, n, g, b, , kingShot, n2, g2, b2, kingDown, legal] = v;
  c.batons++;
  // a king shot that toppled the king illegally is forfeit and the king stood back up
  // (Game:throwBaton): an attempt, not a success
  if (kingShot) { c.king[0]++; if (kingDown && legal) c.king[1]++; return; }
  if (n > 0) {
    const key = sidx(adv, Math.min(n, NMAX), g);
    if (!c.field.has(key)) c.field.set(key, new Map());
    const m = c.field.get(key);
    const out = kingDown ? '-1,0' : `${Math.min(n2, NMAX)},${n2 <= 1 ? 0 : g2}`;
    m.set(out, (m.get(out) || 0) + 1);
  } else if (b > 0) {
    const t = c.base[adv];
    t[0]++;
    if (kingDown) t[2]++; else if (b2 < b) t[1]++;
  }
}

// ---------- the outcomes of every state, shrunk toward its neighbours ----------

const norm = m => {
  let t = 0;
  for (const v of m.values()) t += v;
  const o = new Map();
  if (t > 0) for (const [k, v] of m) o.set(k, v / t);
  return [o, t];
};
const mix = (counts, total, prior, alpha) => {
  const o = new Map();
  for (const [k, v] of counts) o.set(k, (o.get(k) || 0) + v / (total + alpha));
  for (const [k, v] of prior) o.set(k, (o.get(k) || 0) + alpha * v / (total + alpha));
  return o;
};
const sum = maps => {
  const o = new Map();
  for (const m of maps) if (m) for (const [k, v] of m) o.set(k, (o.get(k) || 0) + v);
  return o;
};

// n's outcomes moved to n: kubbs taken kept, capped at n
function shiftTo(dist, from, n) {
  const o = new Map();
  for (const [k, p] of dist) {
    const [n2, g2] = k.split(',').map(Number);
    let key;
    if (n2 < 0) key = '-1,0';
    else {
      const m = Math.max(0, n - (from - n2));
      key = `${m},${m <= 1 ? 0 : g2}`;
    }
    o.set(key, (o.get(key) || 0) + p);
  }
  return o;
}

function outcomes(c) {
  const field = {}, info = {};
  const byN = []; // [adv][n] pooled over g
  for (let adv = 0; adv <= 1; adv++) {
    byN[adv] = [];
    for (let n = 1; n <= NMAX; n++) byN[adv][n] = sum([0, 1, 2].map(g => c.field.get(sidx(adv, n, g))));
  }
  let lastBoth = null, lastN = 0;
  for (let n = 1; n <= NMAX; n++) {
    const both = sum([byN[0][n], byN[1][n]]);
    let [pBoth, tBoth] = norm(both);
    if (tBoth === 0) {
      if (!lastBoth) pBoth = new Map([[`${n - 1},0`, 0.8], [`${n},0`, 0.2]]); // nothing at all yet: a guess
      else pBoth = shiftTo(lastBoth, lastN, n);
    } else if (lastBoth && tBoth < ALPHA * 3) {
      pBoth = mix(both, tBoth, shiftTo(lastBoth, lastN, n), ALPHA);
    }
    lastBoth = pBoth; lastN = n;
    for (let adv = 0; adv <= 1; adv++) {
      const [, tN] = norm(byN[adv][n]);
      const pN = mix(byN[adv][n], tN, pBoth, ALPHA);
      for (let g = 0; g < G; g++) {
        const m = c.field.get(sidx(adv, n, g)) || new Map();
        const [, t] = norm(m);
        let p = mix(m, t, pN, ALPHA);
        // drop the rare ones, renormalise
        let keep = 0;
        for (const [k, v] of p) if (v < PRUNE) p.delete(k); else keep += v;
        for (const [k, v] of p) p.set(k, v / keep);
        field[sidx(adv, n, g)] = p;
        info[sidx(adv, n, g)] = t;
      }
    }
  }
  return { field, info };
}

// The chain E(adv, n, g) as core/value solves it (for the printout).
function chain(field) {
  const E = {};
  for (let s = 1; s <= 2 * (NMAX + 1) * G; s++) E[s] = 0;
  for (let it = 0; it < 40; it++) {
    for (let adv = 0; adv <= 1; adv++) for (let n = 1; n <= NMAX; n++) for (let g = 0; g < G; g++) {
      const s = sidx(adv, n, g);
      let stay = 0, e = 1;
      for (const [k, p] of field[s]) {
        const [n2, g2] = k.split(',').map(Number);
        const s2 = n2 < 0 ? s : sidx(adv, n2, g2);
        if (n2 === 0) continue;
        if (s2 === s) stay += p; else e += p * E[s2];
      }
      E[s] = stay < 0.999 ? e / (1 - stay) : 99;
    }
  }
  return E;
}

// ---------- the data file ----------

const r4 = v => Number(v.toFixed(4));

function luaLevel(name, c, o) {
  const L = [];
  const base = c.base.map(t => (t[0] ? t[1] / t[0] : 0));
  const baseKing = c.base.map(t => (t[0] ? t[2] / t[0] : 0));
  const king = c.king[0] ? c.king[1] / c.king[0] : 0.5;
  L.push(`\t\t${name} = { matches = ${c.matches}, batons = ${c.batons},`);
  L.push(`\t\t\tking = ${r4(king)}, base = { ${base.map(r4).join(', ')} }, baseKing = { ${baseKing.map(r4).join(', ')} },`);
  L.push(`\t\t\t-- counts: king ${c.king[1]} of ${c.king[0]}; base from the baseline ${c.base[0][1]} of ${c.base[0][0]}, from an advantage line ${c.base[1][1]} of ${c.base[1][0]}`);
  L.push('\t\t\tfield = {');
  for (let adv = 0; adv <= 1; adv++) for (let n = 1; n <= NMAX; n++) for (let g = 0; g < G; g++) {
    const s = sidx(adv, n, g);
    const items = [...o.field[s]].map(([k, p]) => [...k.split(',').map(Number), r4(p)])
      .sort((a, b) => b[0] - a[0] || a[1] - b[1]);
    L.push(`\t\t\t\t[${s}] = { ${items.map(x => x.join(', ')).join(', ')} }, -- adv ${adv} n ${n} g ${g}: ${o.info[s]} batons`);
  }
  L.push('\t\t\t},');
  L.push('\t\t},');
  return L.join('\n');
}

function writeData(opt, counts, outs, engine) {
  const L = [];
  L.push('-- The value table\'s data (core/value): generated by tools/value.mjs (`make value`); do not edit.');
  L.push(`-- ${opt.n} matches a level, the computer against itself, seed ${opt.seed}, grass, turn limit ${opt.maxturns}, engine ${engine}, ${opt.faithful ? 'the faithful pieces (--faithful)' : "the core's default pieces"}${opt.sets.length ? `, --set ${opt.sets.join(' ')}` : ''}.`);
  L.push('-- field[state]: one field baton\'s outcomes from state (adv, n, g) (value.sidx), as');
  L.push('-- n\', g\', p triples; n\' = -1 is the king toppled early. base: the chance a base baton');
  L.push('-- topples a base kubb, from the baseline and from an advantage line; baseKing: that it');
  L.push('-- topples the king; king: that a king shot does.');
  L.push('import "core/tw"');
  L.push('');
  L.push('tw.valuedata = {');
  L.push(`\tformat = 1, seed = ${opt.seed}, matches = ${opt.n}, pieces = "${opt.faithful ? 'faithful' : 'default'}",`);
  L.push('\tlevels = {');
  for (const lv of opt.levels) L.push(luaLevel(lv, counts[lv], outs[lv]));
  L.push('\t},');
  L.push('}');
  writeFileSync(join(root, 'core', 'valuedata.lua'), L.join('\n') + '\n');
}

// ---------- printing ----------

const f2 = v => (v === null || v === undefined || !Number.isFinite(v) ? '-' : v.toFixed(2));
const iv = x => (!x || x.E === null ? '-' : x.lo === null ? f2(x.E) : `${f2(x.E)} (${f2(x.lo)}-${f2(x.hi)})`);
const TIER = { pro: 'top', club: 'low', beginner: 'low', kid: 'low' };

function report(opt, lv, c, o, gymRep, realRep) {
  const E = chain(o.field);
  const out = [];
  const tier = TIER[lv];
  out.push('', `== ${lv}: ${c.matches} matches, ${c.batons} batons`);
  for (const [adv, side] of [[0, 'line'], [1, 'adv']]) {
    out.push('', `Clearing n field kubbs ${adv ? 'from an advantage line' : 'from the baseline'} (chain; 95% from resampled games)`);
    out.push(`${'n'.padStart(3)}  ${'engine (Gym)'.padEnd(18)}${'batons'.padStart(7)}  ${`real ${tier}`.padEnd(18)}  ${'real all'.padEnd(18)}${'Hodges'.padStart(7)}   table E by g: apart / some / grouped (batons at g)`);
    for (let n = 1; n <= NMAX; n++) {
      const gr = gymRep?.splits.all.field[side].find(r => r.n === n);
      const rt = realRep?.splits[tier]?.field[side].find(r => r.n === n);
      const ra = realRep?.splits.all.field[side].find(r => r.n === n);
      const hod = bv.HODGES.field[side][n];
      const tab = [0, 1, 2].map(g => `${f2(E[sidx(adv, n, g)])}`).join(' / ');
      const cnt = [0, 1, 2].map(g => o.info[sidx(adv, n, g)]).join('/');
      out.push(`${String(n).padStart(3)}  ${iv(gr?.chain).padEnd(18)}${String(gr?.chain.batons ?? 0).padStart(7)}  ${iv(rt?.chain).padEnd(18)}  ${iv(ra?.chain).padEnd(18)}${f2(hod).padStart(7)}   ${tab} (${cnt})`);
    }
  }
  const b = c.base.map(t => (t[0] ? t[1] / t[0] : null));
  out.push('');
  for (const [adv, side] of [[0, 'line'], [1, 'adv']]) {
    const gb = gymRep?.splits.all.base[side], rb = realRep?.splits[tier]?.base[side], ra = realRep?.splits.all.base[side];
    out.push(`  base kubb ${adv ? 'from an advantage line' : 'from 8 m'}: engine ${iv(gb)} batons a kubb (hit ${b[adv] === null ? '-' : (100 * b[adv]).toFixed(1)}% of ${c.base[adv][0]}); real ${tier} ${iv(rb)}, all ${iv(ra)}; Hodges ${f2(bv.HODGES.base[side])}`);
  }
  out.push(`  the king: engine ${iv(gymRep?.splits.all.king)} (${c.king[1]} of ${c.king[0]}); real ${tier} ${iv(realRep?.splits[tier]?.king)}, all ${iv(realRep?.splits.all.king)}; Hodges 1.20`);
  return out.join('\n');
}

// ---------- main ----------

async function main() {
  const opt = parse(process.argv.slice(2));
  const lua = process.env.LUA || 'lua5.4';
  const work = opt.logs || (opt.keep ? resolve(opt.keep) : mkdtempSync(join(tmpdir(), 'kubb-value-')));
  mkdirSync(work, { recursive: true });
  const tasks = [];
  const chunk = Math.max(1, Math.ceil(opt.n / (opt.jobs * 3)));
  for (const lv of opt.logs ? [] : opt.levels) {
    const dir = join(work, lv);
    mkdirSync(dir, { recursive: true });
    for (let a = 1; a <= opt.n; a += chunk) {
      const b = Math.min(opt.n, a + chunk - 1);
      const args = ['tools/gym/match.lua', '--out', dir, '--plain', '--value', join(dir, `value-${a}-${b}.txt`), '--level', lv,
        '--seed', String(opt.seed), '--from', String(a), '--to', String(b), '--maxturns', String(opt.maxturns)];
      for (const s of opt.sets) args.push('--set', s);
      if (opt.engine) args.push('--engine', opt.engine);
      args.push(opt.faithful ? '--faithful' : '--core');
      tasks.push({ cmd: lua, args });
    }
  }
  const t0 = Date.now();
  await runPool(tasks, opt.jobs, (d, t) => process.stderr.write(`\rvalue: ${d}/${t} workers`));
  process.stderr.write('\n');
  const counts = {}, outs = {};
  const realRep = opt.real ? await bv.run(opt.real, { tiers: true, boot: 400 }) : null;
  const engine = (readFileSync(join(root, 'version.lua'), 'utf8').match(/"(\d+\.\d+\.\d+)"/) || [])[1] || '?';
  const lines = [`Value table: ${opt.n} matches a level, seed ${opt.seed}, ${((Date.now() - t0) / 1000).toFixed(0)} s on ${opt.jobs} processes; real games: ${realRep ? `${realRep.games.read} (${opt.real ? 'pk-kubb-score' : ''})` : 'none'}`];
  for (const lv of opt.levels) {
    const c = blank();
    const dir = join(work, lv);
    for (const f of readdirSync(dir).filter(f => f.startsWith('value-'))) {
      for (const line of readFileSync(join(dir, f), 'utf8').split('\n')) {
        if (line.startsWith('end ')) c.matches++;
        else if (line.trim()) addLine(c, line);
      }
    }
    counts[lv] = c;
    outs[lv] = outcomes(c);
    const gymRep = await bv.run(join(dir, 'games'), { boot: 400 });
    lines.push(report(opt, lv, c, outs[lv], gymRep, realRep));
  }
  console.log(lines.join('\n'));
  if (opt.write) {
    writeData(opt, counts, outs, engine);
    console.log('\nwrote core/valuedata.lua (now: make manifest)');
  }
  if (!opt.keep && !opt.logs) rmSync(work, { recursive: true, force: true });
}

main().catch(e => { console.error(e.message || e); process.exit(1); });
