// The physics as C, made from the Lua that is its source: core/world's step and everything it
// calls, statement by statement, with the same arithmetic in the same order. Only what the step
// needs is taken: setting a throw up and reading its result stay in Lua.
//
//   node tools/native/emit.mjs [--check] [--why]     writes native/phys_gen.h
//
// The types are worked out from the code (a number, an integer, a truth value, a pointer to a
// struct, an array), helped by tools/native/schema.mjs. nil is NIL, a NaN with its own payload.
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parse } from './parse.mjs';
import { STRUCTS, TABLES, ARRAYS, PARAMS, HAND, REVIEWED, CAPS } from './schema.mjs';

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const MODULES = ['quat', 'piece', 'body', 'roundcontact', 'collide', 'ground', 'world', 'playback'];
const ROOTS = ['world.step', 'world.hasAwakeBody', 'world.timeLimit'];

// ---- types
const NUM = { k: 'num' }, INT = { k: 'int' }, BOOL = { k: 'bool' }, NILT = { k: 'nil' }, STR = { k: 'str' };
const ptr = (s) => ({ k: 'ptr', s });
const named = (n) => ({ num: NUM, int: INT, bool: BOOL }[n] ?? ptr(n));
const arr = (e, cap) => ({ k: 'arr', e, cap });
const show = (t) => (!t ? '?' : t.k === 'ptr' ? t.s : t.k === 'arr' ? `${show(t.e)}[]` : t.k);
let where = '', lineNow = 0;
const warned = new Set();
const warn = (m) => { const s = `${where}: ${m}`; if (!warned.has(s)) { warned.add(s); console.error(s); } };
function join(a, b) {
  if (!a || a.k === 'nil') return b?.k ? (b.k === 'nil' && a ? a : b) : a;
  if (!b || b.k === 'nil') return a;
  if (a.k === b.k) {
    if (a.k === 'ptr' && a.s !== b.s && [a.s, b.s].sort().join() === 'Body,Frame') return ptr('Frame');
    if (a.k === 'ptr' && a.s !== b.s) warn(`${a.s} and ${b.s} meet`);
    if (a.k === 'arr') return a.cap === b.cap ? a : arr(join(a.e, b.e), undefined);
    return a;
  }
  if ((a.k === 'num' && b.k === 'int') || (a.k === 'int' && b.k === 'num')) return NUM;
  warn(`${show(a)} and ${show(b)} meet (line ${lineNow})`);
  return a;
}
const same = (a, b) => show(a) === show(b) && a?.cap === b?.cap;
const ROWS = { Points: 'Row', Lines: 'Row' };
function ctype(t) {
  if (!t) return 'double ';
  if (t.k === 'num' || t.k === 'nil') return 'double ';
  if (t.k === 'int') return 'int64_t ';
  if (t.k === 'bool' || t.k === 'str') return 'int ';
  if (t.k === 'arr') return `${ctype(t.e)}*`;
  return ROWS[t.s] ? 'Row *' : `${t.s} *`;
}

// ---- structs: the fields as they are met
const structs = {};
for (const [name, d] of Object.entries(STRUCTS)) {
  const f = {};
  for (const n of d.int ?? []) f[n] = { type: INT };
  for (const n of d.bool ?? []) f[n] = { type: BOOL };
  for (const [n, s] of Object.entries(d.ptr ?? {})) f[n] = s[0] === '&' ? { type: ptr(s.slice(1)), embed: true } : { type: named(s) };
  for (const [n, cap] of Object.entries(d.arr ?? {})) f[n] = { type: arr(NUM, cap) };
  for (const [n, [s, cap]] of Object.entries(d.parr ?? {})) f[n] = { type: arr(named(s), cap) };
  structs[name] = { fields: f, elem: d.elem && { type: named(d.elem[0]), cap: d.elem[1] } };
}
function field(s, name) {
  const st = structs[s];
  if (!st) { warn(`no struct ${s} for .${name}`); return { type: NUM }; }
  return (st.fields[name] ??= { type: NUM });
}

// ---- modules: what each file-level name is
const mods = {};
const scopes = {};
const mathMod = { e: 'mod', name: 'math', members: {} };
for (const n of ['sqrt', 'abs', 'max', 'min', 'sin', 'cos', 'rad', 'exp', 'floor', 'ceil', 'atan']) mathMod.members[n] = { e: 'cfn', name: n };
mathMod.members.huge = { e: 'const', c: 'HUGE_VAL', type: NUM };
mathMod.members.pi = { e: 'const', c: '3.141592653589793238462643383279502884', type: NUM };
const tableMod = { e: 'mod', name: 'table', members: { insert: { e: 'cfn', name: 'tinsert' } } };
const twMod = { e: 'mod', name: 'tw', members: mods };
const GLOBALS = { math: mathMod, tw: twMod, table: tableMod, ipairs: { e: 'cfn', name: 'ipairs' } };
const fns = [];
const ctx = [];       // the members of the context: { id, ent }
const ids = new Set();
function newId(base) { let id = base.replace(/\W/g, '_'), n = 2; while (ids.has(id)) id = `${base}_${n++}`; ids.add(id); return id; }

class Scope {
  constructor(up) { this.up = up; this.names = new Map(); }
  find(n) { for (let s = this; s; s = s.up) if (s.names.has(n)) return s.names.get(n); return null; }
}
const PURE = new Set(['sqrt']);
function literal(n) {   // a constant whose value no maths library decides
  if (n.t === 'Num') return true;
  if (n.t === 'Paren') return literal(n.e);
  if (n.t === 'Un') return n.op === '-' && literal(n.e);
  if (n.t === 'Bin') return '+-*/'.includes(n.op) && literal(n.a) && literal(n.b);
  if (n.t === 'Index' || n.t === 'Name') { const s = stat(n); return s?.e === 'const'; }
  if (n.t === 'Call') { const s = stat(n.fn); return s?.e === 'cfn' && PURE.has(s.name) && n.args.every(literal); }
  return false;
}
let mod;   // the module being read
function entity(value, name) {
  const full = `${mod.name}.${name}`;
  if (!value || value.t === 'Nil') return { e: 'var', id: null, name: full, type: undefined, init: null };
  if (value.t === 'Function') { const f = { m: mod.name, name: full, fn: value, scope: mod.scope }; fns.push(f); return { e: 'fn', f }; }
  const s = stat(value);
  if (s) return s;
  if (TABLES[full]) return { e: 'struct', id: null, name: full, type: ptr(TABLES[full]), init: value };
  if (value.t === 'Table') {
    if (ARRAYS[full] || value.items.length === 0 || value.items.every((i) => !i.key && i.value.t !== 'Table')) {
      const [t, cap] = ARRAYS[full] ?? ['num', full.startsWith('roundcontact') ? 'cand' : ['BX', 'BY', 'BZ', 'BR', 'SPD', 'WT'].includes(name) || /^O[VW]/.test(name) ? 'bodies' : 'contacts'];
      const small = value.items.length > 0 || /^(collide\.(P[12]|RF|LB|ID)|world\.(M|SUP))/.test(full);
      return { e: 'arr', id: null, name: full, type: arr(named(t), small ? 'small' : cap), init: value, members: {} };
    }
    const m = { e: 'mod', name: full, members: {} };
    for (const it of value.items) {
      if (!it.key) continue;
      const key = it.key.v;
      m.members[key] = entity(it.value, m.name === 'world.DRAG' || m.name === 'collide.C' ? key : `${name}_${key}`);
    }
    return m;
  }
  if (value.t === 'Bool') return { e: 'var', id: null, name: full, type: BOOL, init: value };
  if (literal(value)) return { e: 'const', name: full, node: value, scope: mod.scope, type: undefined };
  return { e: 'var', id: null, name: full, type: undefined, init: value };
}
function stat(n, scope = mod.scope) {
  if (n.t === 'Name') {
    const s = scope.find(n.name);
    if (s) return s.e ? s : null;
    return GLOBALS[n.name] ?? null;
  }
  if (n.t === 'Index' && n.key.t === 'Str') {
    const b = stat(n.base, scope);
    if (b?.members) return b.members[n.key.v] ?? null;
  }
  return null;
}
function become(old, now) { for (const k of Object.keys(old)) delete old[k]; Object.assign(old, now); return old; }
for (const name of MODULES) {
  const src = fs.readFileSync(path.join(repo, 'core', `${name}.lua`), 'utf8');
  mod = { name, scope: new Scope(null) };
  scopes[name] = mod.scope;
  for (const s of parse(src, `core/${name}.lua`)) {
    if (s.t === 'LocalFunction') { const e = entity(null, s.name); mod.scope.names.set(s.name, e); become(e, entity(s.fn, s.name)); }
    else if (s.t === 'Local') {
      const es = s.names.map((n, i) => entity(s.values[i], n));
      s.names.forEach((n, i) => mod.scope.names.set(n, es[i]));
    } else if (s.t === 'Assign') {
      s.targets.forEach((g, i) => {
        const v = s.values[i];
        if (!v) return;
        if (g.t === 'Name') { const old = mod.scope.find(g.name); if (old) become(old, entity(v, g.name)); return; }
        if (g.key.t !== 'Str') return;
        const b = stat(g.base);
        if (!b?.members) return;
        const label = b.name === 'world.contactGroups' ? `contactGroups.${g.key.v}` : g.key.v;
        const e = v.t === 'Call' ? { e: 'other' } : entity(v, label);
        if (b.name === 'tw') mods[g.key.v] = e; else b.members[g.key.v] = e;
      });
    }
  }
}
// `local contactGroups = {}` and `local friction = {}` are read as arrays; they also hold functions
const fnByName = new Map(fns.map((f) => [f.name, f]));

// These functions have C counterparts outside the generated step. Compare the
// parsed Lua before resolution adds links and types. Line moves and comments
// do not change the digest. Neither --check nor generation updates the pins.
const manual = [...Object.keys(HAND), 'ground.cell', 'world.completion', 'world.run', 'playback.record', 'playback.advance'];
let stale = false;
for (const name of manual) {
  const f = fnByName.get(name);
  if (!f) throw new Error(`missing Lua for the handwritten C: ${name}`);
  const tree = JSON.stringify(f.fn, (k, v) => k === 'line' || k === 'end' ? undefined : v);
  const digest = createHash('sha256').update(tree).digest('hex');
  if (REVIEWED[name] !== digest) {
    console.error(`${name} changed: reconcile the handwritten C, then update REVIEWED in tools/native/schema.mjs`);
    console.error(`  '${name}': '${digest}',`);
    stale = true;
  }
}
if (stale) process.exit(1);

// ---- symbols: every local gets one, so that a name used twice is two C variables
function resolve(f) {
  if (f.done) return;
  f.done = true;

  const used = new Map();
  const sym = (name) => { const k = used.get(name) ?? 0; used.set(name, k + 1); return { local: true, name: `${name}_${k || ''}`.replace(/_$/, k ? '' : '_'), type: undefined }; };
  f.params = f.fn.params.map((p) => sym(p));
  f.params.forEach((s, i) => { const t = PARAMS[f.name]?.[f.fn.params[i]]; if (t && !t.startsWith('mod:')) s.type = named(t); s.lua = f.fn.params[i]; if (f.fn.params[i] === 'P' && ['world', 'DRAG'].includes(f.name.split('.')[0]) && f.m === 'world') s.type = ptr('Prof'); });
  const top = new Scope(f.scope);
  f.fn.params.forEach((p, i) => { const m = PARAMS[f.name]?.[p]; if (m?.startsWith('mod:')) { const [a, b] = m.slice(4).split('.'); f.params[i].type = NILT; f.params[i].gone = true; top.names.set(p, mods[a].members[b]); } else top.names.set(p, f.params[i]); });
  let labels = [];
  let nLabel = 0;
  const E = (n, sc) => {
    if (!n) return;
    if (Array.isArray(n)) { n.forEach((x) => E(x, sc)); return; }
    if (n.t === 'Name') {
      const s = sc.find(n.name);
      n.sym = s?.local ? s : null;
      n.ent = s?.local ? null : s ?? GLOBALS[n.name] ?? null;
      return;
    }
    for (const k of ['a', 'b', 'e', 'base', 'fn', 'args']) if (n[k]) E(n[k], sc);
    if (n.t === 'Index') { if (n.key.t !== 'Str') E(n.key, sc); const b = n.base.ent; n.ent = b?.members && n.key.t === 'Str' ? b.members[n.key.v] ?? null : null; }
    if (n.t === 'Table') for (const i of n.items) { if (i.key) E(i.key, sc); E(i.value, sc); }
  };
  const B = (body, up) => {
    const sc = new Scope(up);
    const mine = {};
    for (const s of body) if (s.t === 'Label') mine[s.name] = s.c = `${s.name}_${++nLabel}`;
    labels.push(mine);
    for (const s of body) S(s, sc);
    labels.pop();
    return sc;
  };
  const S = (s, sc) => {
    const names = () => { s.syms = s.names.map((n) => { const y = sym(n); return y; }); s.names.forEach((n, i) => sc.names.set(n, s.syms[i])); };
    if (s.t === 'Local') { E(s.values, sc); names(); }
    else if (s.t === 'Assign') { E(s.values, sc); E(s.targets, sc); }
    else if (s.t === 'CallStat') E(s.call, sc);
    else if (s.t === 'Return') E(s.args, sc);
    else if (s.t === 'Do') B(s.body, sc);
    else if (s.t === 'While') { E(s.test, sc); B(s.body, sc); }
    else if (s.t === 'Repeat') E(s.test, B(s.body, sc));
    else if (s.t === 'If') { for (const a of s.arms) { E(a.test, sc); B(a.body, sc); } if (s.other) B(s.other, sc); }
    else if (s.t === 'For') { E(s.from, sc); E(s.to, sc); E(s.step, sc); const inner = new Scope(sc); s.sym = sym(s.name); inner.names.set(s.name, s.sym); B(s.body, inner); }
    else if (s.t === 'ForIn') { E(s.iter, sc); const inner = new Scope(sc); s.syms = s.names.map(sym); s.names.forEach((n, i) => inner.names.set(n, s.syms[i])); B(s.body, inner); }
    else if (s.t === 'Goto') { s.c = labels.findLast((l) => l[s.name])[s.name]; }
    else if (s.t !== 'Break' && s.t !== 'Label') throw new Error(`${f.name}:${s.line}: ${s.t}`);
  };
  B(f.fn.body, top);
}

// ---- inference
let changed = false;
const put = (o, t) => { const j = join(o.type, t); if (!same(j, o.type)) { o.type = j; changed = true; } };
const mark = (ent, w) => { if (ent && w && ent.e === 'const') { ent.e = 'var'; ent.id = null; ent.init = ent.node; changed = true; } };
function constType(n) { return n.t === 'Num' ? (n.int ? INT : NUM) : n.t === 'Un' ? constType(n.e) : n.t === 'Paren' ? constType(n.e) : n.t === 'Bin' && n.op !== '/' ? join(constType(n.a), constType(n.b)) : n.t === 'Index' || n.t === 'Name' ? entType(stat(n)) : NUM; }
function entType(e) {
  if (!e) return undefined;
  if (e.name === 'world.prof') return (e.type = ptr('Prof'));
  if (e.e === 'const' && !e.c) { mod = { name: e.name.split('.')[0], scope: e.scope }; return (e.type ??= constType(e.node)); }
  if (e.e === 'var' && e.init && !e.typed) { e.typed = true; if (e.init.t !== 'Bool') e.type = join(e.type, literal(e.init) ? constType(e.init) : NUM); }
  return e.type;
}
const reached = new Set();
const queue = [];
function reach(f) { if (!reached.has(f)) { reached.add(f); queue.push(f); if (HAND[f.name]) { const h = HAND[f.name]; f.hand = true; f.params = f.fn.params.map((p) => ({ name: p })); f.rets = h === 'void' ? [] : [].concat(h).map((t) => ({ type: named(t) })); } else { resolve(f); f.rets ??= []; } changed = true; } }
const PROF = (t) => t?.k === 'ptr' && t.s === 'Prof';
function callee(n) {
  const e = n.fn.ent;
  if (e?.e === 'fn') return e.f;
  return null;
}
// the types a list of expressions gives, a last call opened out
function typesOf(list, want = Infinity) {
  const out = [];
  list.forEach((x, i) => {
    if (i === list.length - 1 && x.t === 'Call') {
      const f = callee(x);
      T(x);
      if (f) { for (let k = 0; k < Math.max(1, f.rets.length); k++) out.push(f.rets[k]?.type ?? (f.rets.length ? undefined : NILT)); return; }
    }
    out.push(T(x));
  });
  if (want !== Infinity) while (out.length < want) out.push(NILT);
  return out;
}
function T(n) { return (n.type = type(n)); }
function type(n) {
  switch (n.t) {
    case 'Num': return n.int ? INT : NUM;
    case 'Str': return STR;
    case 'Nil': return NILT;
    case 'Bool': return n.v ? BOOL : { k: 'nil' };
    case 'Paren': return T(n.e);
    case 'Table': n.items.forEach((i) => T(i.value)); return NILT;
    case 'Name': return n.sym ? n.sym.type : entType(n.ent);
    case 'Un': { const t = T(n.e); return n.op === 'not' ? BOOL : n.op === '#' || n.op === '~' ? INT : t; }
    case 'Index': {
      if (n.ent) return entType(n.ent);
      const bent = n.base.ent;
      if (n.key.t !== 'Str') T(n.key);
      if (bent?.e === 'mod') { const m = Object.values(bent.members).filter((x) => ['arr', 'const', 'var'].includes(x.e)); return m.map(entType).reduce(join, undefined); }
      const b = T(n.base);
      if (!b || b.k === 'nil') return undefined;
      if (b.k === 'arr') { if (n.key.t === 'Str') warn(`.${n.key.v} of an array`); return b.e; }
      if (b.k !== 'ptr') { warn(`line ${n.line}: ${JSON.stringify(n.key.v ?? '[]')} of ${show(b)} ${n.base.name ?? n.base.key?.v}`); return undefined; }
      if (PROF(b)) return NUM;
      if (n.key.t === 'Str') return field(b.s, n.key.v).type;
      if (ROWS[b.s]) return ptr('Row');
      if (b.s === 'Row') return NUM;
      if (b.s === 'Rec' && ['K_A', 'K_B'].includes(n.key.name)) return ptr('Body');
      if (!structs[b.s].elem) { warn(`${b.s}[...]`); return NUM; }
      return structs[b.s].elem.type;
    }
    case 'Bin': {
      const a = T(n.a), b = T(n.b);
      if (['==', '~=', '<', '>', '<=', '>='].includes(n.op)) return BOOL;
      if (n.op === 'and') return PROF(a) ? NILT : a?.k === 'nil' ? b ?? a : a?.k === 'bool' || a?.k === 'ptr' || a?.k === 'arr' || a?.k === 'str' ? (b?.k === 'bool' || a.k !== 'bool' ? b : b) : b;
      if (n.op === 'or') return (a?.k === 'bool') !== (b?.k === 'bool') && a && b && a.k !== 'nil' && b.k !== 'nil' ? BOOL : join(a, b);   // a test
      if (n.op === '/' || n.op === '^') return NUM;
      if (['&', '|', '~', '<<', '>>'].includes(n.op)) return INT;
      if (!a || !b) return a ?? b;
      return a.k === 'int' && b.k === 'int' ? INT : NUM;
    }
    case 'Call': {
      if (n.fn.ent?.e === 'cfn') {
        const ts = n.args.map(T), name = n.fn.ent.name;
        if (name === 'floor' || name === 'ceil') return INT;
        if (name === 'max' || name === 'min') return typesOf(n.args).reduce((x, y) => (x?.k === 'int' && y?.k === 'int' ? INT : NUM));
        if (name === 'abs') return ts[0]?.k === 'int' ? INT : NUM;
        if (name === 'tinsert') return NILT;
        return NUM;
      }
      const f = callee(n);
      if (!f) {
        n.args.forEach(T);
        if (n.fn.t === 'Index' && ['clock', 'onContact', 'onGround'].includes(n.fn.key.v)) { T(n.fn.base); return n.fn.key.v === 'clock' ? NUM : NILT; }
        if (n.fn.sym?.name.startsWith('pc')) return NUM;
        warn(`line ${n.line}: a call to nothing known: ${n.fn.name ?? n.fn.key?.v}`);
        return undefined;
      }
      reach(f);
      const ts = typesOf(n.args);
      if (!f.hand) f.params.forEach((p, i) => { if (p.gone) return; if (ts[i] && !(PROF(p.type))) put(p, ts[i]); else if (!ts[i] && i >= ts.length) p.opt = true; });
      return f.rets[0]?.type ?? (f.rets.length ? undefined : NILT);
    }
    default: throw new Error(`${where}: ${n.t}`);
  }
}
function infer(f) {
  where = f.name;
  const target = (g, t) => {
    if (g.t === 'Name') { if (g.sym) put(g.sym, t); else { mark(g.ent, true); if (g.ent) { entType(g.ent); put(g.ent, t); } } return; }
    T(g);
    if (g.ent) { mark(g.ent, true); entType(g.ent); if (['var'].includes(g.ent.e)) put(g.ent, t); return; }
    const b = g.base.type;
    if (b?.k === 'ptr' && g.key.t === 'Str' && !PROF(b)) { const fl = field(b.s, g.key.v); if (!fl.embed) { const j = join(fl.type, t); if (!same(j, fl.type) && !(fl.type.k === 'int' && t?.k === 'num')) { fl.type = j; changed = true; } else if (fl.type.k === 'int' && t?.k === 'num') fl.fromNum = f.name; } }
  };
  const B = (body) => body.forEach(S);
  const S = (s) => {
    lineNow = s.line;
    if (s.t === 'Local') { const ts = typesOf(s.values, s.names.length); s.syms.forEach((y, i) => { if (ts[i]) put(y, ts[i]); }); }
    else if (s.t === 'Assign') { const ts = typesOf(s.values, s.targets.length); s.targets.forEach((g, i) => target(g, ts[i])); }
    else if (s.t === 'CallStat') T(s.call);
    else if (s.t === 'Return') { const ts = typesOf(s.args); ts.forEach((t, i) => { if (!f.rets[i]) { f.rets[i] = { type: undefined }; changed = true; } if (t) put(f.rets[i], t); }); }
    else if (s.t === 'Do') B(s.body);
    else if (s.t === 'While' || s.t === 'Repeat') { T(s.test); B(s.body); T(s.test); }
    else if (s.t === 'If') { for (const a of s.arms) { T(a.test); if (!PROF(a.test.type)) B(a.body); } if (s.other) B(s.other); }
    else if (s.t === 'For') { const a = T(s.from), z = T(s.to), st = s.step ? T(s.step) : INT; put(s.sym, a?.k === 'int' && st?.k === 'int' ? INT : NUM); void z; B(s.body); }
    else if (s.t === 'ForIn') { const t = T(s.iter[0].args[0]); put(s.syms[0], INT); if (t?.k === 'arr') put(s.syms[1], t.e); B(s.body); }
  };
  if (!f.hand) B(f.fn.body);
}
for (const r of ROOTS) reach(fnByName.get(r) ?? (() => { throw new Error(r); })());
for (const h of ['world.contactGroups.prepare', 'world.contactGroups.solve']) if (!fnByName.has(h)) console.error('no', h);
let rounds = 0;
do { changed = false; for (const f of [...reached]) infer(f); } while (changed && ++rounds < 60);

// ---- C
const cf = (n) => (n === 'static' ? 'stat' : n);
const twice = new Set(fns.map((f) => f.name).filter((n, i, all) => all.indexOf(n) !== i));
const cfn = (f) => f.name.replace(/\W/g, '_') + (twice.has(f.name) ? `_${f.fn.line}` : '');
const nilOf = (t) => (!t || t.k === 'num' || t.k === 'nil' ? 'NIL' : t.k === 'int' ? 'NILI' : t.k === 'bool' ? '0' : 'NULL');
function conv(c, from, to) {
  if (!to || !from) return c;
  if (from.k === 'nil') return nilOf(to);
  if (from.s === 'Body' && to.s === 'Frame') return `(Frame *)(${c})`;   // a body begins with its frame
  if (to.k === 'num' && from.k === 'int') return /^\d+$/.test(c) ? `${c}.0` : `(double)(${c})`;
  if (to.k === 'int' && from.k === 'num') return `(int64_t)(${c})`;
  if (to.k === 'bool' && from.k !== 'bool') return truth(c, from);
  if (to.k !== from.k && !(to.k === 'nil')) warn(`${show(from)} as ${show(to)}: ${c.slice(0, 60)}`);
  return c;
}
function truth(c, t) {
  if (PROF(t)) return '0';
  if (!t || t.k === 'nil') return '0';
  if (t.k === 'num') return `!isnil(${c})`;
  if (t.k === 'int') return `(${c}) != NILI`;
  if (t.k === 'str') return '1';
  if (t.k === 'arr') return `(${c}) != NULL`;
  return t.k === 'bool' ? c : `(${c}) != NULL`;
}
function entC(e) {
  if (e.e === 'const') { if (e.c) return e.c; mod = { name: e.name.split('.')[0], scope: e.scope }; return `(${constC(e.node)})`; }
  if (!e.id) { e.id = newId(e.name.replace('.', '_')); ctx.push(e); }
  return e.e === 'struct' ? `(&X->${e.id})` : `X->${e.id}`;
}
function constC(n) {
  if (n.t === 'Num') return n.v;
  if (n.t === 'Un') return `-${constC(n.e)}`;
  if (n.t === 'Paren') return `(${constC(n.e)})`;
  if (n.t === 'Bin') { const a = constC(n.a), b = constC(n.b); return n.op === '/' ? `((double)(${a}) / (double)(${b}))` : `(${a} ${n.op} ${b})`; }
  if (n.t === 'Call') { const s = stat(n.fn); return `${s.name === 'rad' ? 'lrad' : s.name}((double)(${n.args.map(constC).join(', ')}))`; }
  return entC(stat(n));
}
let tmp = 0;
const nonnil = (n) => { const x = n.t === 'Paren' ? n.e : n; return x.type?.k !== 'num' || x.t === 'Num' || x.t === 'Un' || (x.t === 'Bin' && !['and', 'or'].includes(x.op)) || (x.t === 'Bin' && x.op === 'or' && nonnil(x.b)) || (x.t === 'Call' && x.fn.ent?.e === 'cfn') || x.ent?.e === 'const'; };
function idx(n, cap) {
  const c = conv(X(n), n.type, INT);
  if (n.t === 'Num') return c;
  return cap ? `IDX(${c}, ${typeof cap === 'number' ? cap : `CAP_${cap}`})` : c;
}
function callC(n) {   // the C call itself: a struct when it gives more than one value
  const f = callee(n);
  const last = n.args.at(-1);
  const lf = last?.t === 'Call' ? callee(last) : null;
  const open = lf && lf.rets.length > 1 && n.args.length < f.params.length;
  const args = [];
  const ps = f.hand ? f.params.map((_, i) => ({ type: handParam(f, i) })) : f.params;
  let pre = '';
  const t = `t${++tmp}`;
  n.args.forEach((a, i) => {
    if (i >= ps.length) return;
    if (ps[i].gone) { args.push(null); return; }
    if (open && i === n.args.length - 1) { pre = `struct R_${cfn(lf)} ${t} = ${callC(a)}; `; lf.rets.forEach((r, k) => { if (i + k < ps.length) args.push(conv(`${t}.v${k + 1}`, r.type, ps[i + k].type)); }); } else args.push(conv(X(a), a.type, ps[i].type));
  });
  while (args.length < ps.length) args.push(nilOf(ps[args.length].type));
  const c = `${cfn(f)}(${['X', ...args.filter((a) => a !== null)].join(', ')})`;
  return pre ? `({ ${pre}${c}; })` : c;
}
const HANDPARAMS = { 'world.noteContact': ['World', 'Body', 'Body', 'num', 'num', 'num'], 'world.contactGroups.prepare': ['int'], 'ground.stuff': ['View', 'num', 'num'], 'world.manifoldFrame': ['Body'], 'world.setOff': ['World'], 'world.contactGroups.solve': ['int', 'int', 'int', 'WTune'] };
const handParam = (f, i) => named(HANDPARAMS[f.name][i]);
function X(n) {
  switch (n.t) {
    case 'Num': return n.v;
    case 'Str': return JSON.stringify(n.v);
    case 'Nil': return 'NIL';
    case 'Bool': return n.v ? '1' : '0';
    case 'Paren': return `(${X(n.e)})`;
    case 'Table': return 'NULL';
    case 'Name': return n.sym ? n.sym.name : entC(n.ent);
    case 'Un': {
      const c = X(n.e);
      if (n.op === 'not') return `!(${truth(c, n.e.type)})`;
      if (n.op === '#') return n.e.type.k === 'arr' ? `alen(${c})` : `(int64_t)(${c})[0].v[0]`;
      return `${n.op}(${c})`;
    }
    case 'Index': {
      if (n.ent) return entC(n.ent);
      const bent = n.base.ent;
      if (bent?.e === 'mod') { const [a, b] = [4, 8].map((k) => entC(bent.members[k])); return `(${X(n.key)} == 4 ? ${a} : ${b})`; }
      const b = X(n.base), t = n.base.type;
      if (!t) { warn(`line ${n.line}: .${n.key.v ?? n.key.name} of ${b}, whose type is not known`); return '0'; }
      if (t?.k === 'arr') return `${b}[${idx(n.key, t.cap)}]`;
      if (PROF(t)) return '0.0';
      if (n.key.t === 'Str') { const e = field(t.s, n.key.v); return e.embed ? `(&${b}->${cf(n.key.v)})` : `${b}->${cf(n.key.v)}`; }
      if (ROWS[t.s]) return `(&${b}[${idx(n.key)}])`;
      if (t.s === 'Rec' && n.type.k === 'ptr') return `${b}->${n.key.name === 'K_A' ? 'a' : 'b'}`;
      return `${b}->v[${idx(n.key, structs[t.s]?.elem?.cap)}]`;
    }
    case 'Bin': return bin(n);
    case 'Call': {
      const e = n.fn.ent;
      if (e?.e === 'cfn') {
        const a = n.args.map((x) => (e.name === 'tinsert' ? X(x) : conv(X(x), x.type, ['max', 'min', 'abs', 'floor', 'ceil'].includes(e.name) ? n.type.k === 'int' && !['floor', 'ceil'].includes(e.name) ? INT : NUM : NUM)));
        const i = n.type.k === 'int';
        if (e.name === 'max' || e.name === 'min') return a.reduce((x, y) => `${i ? 'i' : 'd'}${e.name}(${x}, ${y})`);
        if (e.name === 'abs') return i ? `llabs(${a[0]})` : `fabs(${a[0]})`;
        if (e.name === 'floor' || e.name === 'ceil') return n.args[0].type.k === 'int' ? X(n.args[0]) : `(int64_t)${e.name}(${a[0]})`;
        if (e.name === 'rad') return `lrad(${a[0]})`;
        if (e.name === 'atan') return `atan2(${a[0]}, ${a[1] ?? '1.0'})`;
        return `${e.name}(${a.join(', ')})`;
      }
      const f = callee(n);
      if (!f) {
        if (n.fn.key?.v === 'clock' || n.fn.sym) return '0.0';
        const types = n.fn.key.v === 'onContact' ? [NUM, ptr('Body'), ptr('Body'), NUM, NUM] : [NUM, ptr('Body'), NUM, NUM, NUM, NUM];
        return `ev_${n.fn.key.v}(X, ${n.args.map((a, i) => conv(X(a), a.type, types[i])).join(', ')})`;
      }
      return f.rets.length > 1 ? `${callC(n)}.v1` : callC(n);
    }
    default: throw new Error(n.t);
  }
}
function bin(n) {
  const { op } = n, a = n.a.type, b = n.b.type;
  if (op === 'and' || op === 'or') {
    if (n.type.k === 'bool') return `(${truth(X(n.a), a)} ${op === 'and' ? '&&' : '||'} ${truth(X(n.b), b)})`;
    if (op === 'and') return `(${truth(X(n.a), a)} ? ${conv(X(n.b), b, n.type)} : ${nilOf(n.type)})`;
    const x = n.a.t === 'Paren' ? n.a.e : n.a;
    if (x.t === 'Bin' && x.op === 'and' && nonnil(x.b) && (x.b.type?.k !== 'ptr')) return `(${truth(X(x.a), x.a.type)} ? ${conv(X(x.b), x.b.type, n.type)} : ${conv(X(n.b), b, n.type)})`;
    if (a?.k === 'nil') return conv(X(n.b), b, n.type);
    if (a.k === 'int') { if (x.t !== 'Bin' && x.t !== 'Index') return conv(X(n.a), a, n.type); if (n.type.k === 'num') warn(`line ${n.line}: an integer that may be nil`); }
    const t = `t${++tmp}`;
    return `({ ${ctype(n.type)}${t} = ${conv(X(n.a), a, n.type)}; ${truth(t, n.type)} ? ${t} : ${conv(X(n.b), b, n.type)}; })`;
  }
  const A = X(n.a), B = X(n.b);
  if (op === '==' || op === '~=') {
    const c = op === '==' ? '==' : '!=', no = op === '==' ? '' : '!';
    if (a?.k === 'nil' && b?.k === 'nil') return op === '==' ? '1' : '0';
    if (b?.k === 'nil' || a?.k === 'nil') { const [y, t] = b?.k === 'nil' ? [A, a] : [B, b]; if (t.k === 'num') return `${no}isnil(${y})`; if (t.k === 'bool') throw new Error(`${where}, line ${n.line}: a true or false compared with nil. The C has one value for false and nil: give two answers instead`); if (t.k === 'int') return `(${y} ${c} NILI)`; return `((${y}) ${c} NULL)`; }
    if (a.k === 'bool' && b.k === 'bool') return `(!(${A}) ${c} !(${B}))`;
    if (a.k !== b.k) { if (['num', 'int'].includes(a.k) && ['num', 'int'].includes(b.k)) return `(${conv(A, a, NUM)} ${c} ${conv(B, b, NUM)})`; warn(`line ${n.line}: ${show(a)} ${op} ${show(b)}`); return op === '==' ? '0' : '1'; }
    if (a.k === 'num' && !nonnil(n.a) && !nonnil(n.b)) return `${no}same(${A}, ${B})`;   // nil equals nil
    return `(${A} ${c} ${B})`;
  }
  const both = a?.k === 'int' && b?.k === 'int' && op !== '/' && op !== '^';
  const ty = both ? INT : NUM;
  if (['&', '|', '~', '<<', '>>'].includes(op)) {
    const [x, y] = [conv(A, a, INT), conv(B, b, INT)];
    if (op === '<<' || op === '>>') return `(int64_t)((uint64_t)(${x}) ${op} (${y}))`;
    return `(${x} ${op === '~' ? '^' : op} ${y})`;
  }
  const x = conv(A, a, ty), y = conv(B, b, ty);
  if (op === '^') return n.b.t === 'Num' && n.b.v === '2' ? `sq(${x})` : `pow(${x}, ${y})`;
  if (op === '%') return `${both ? 'i' : 'd'}mod(${x}, ${y})`;
  if (op === '//') return both ? `idiv(${x}, ${y})` : `floor(${x} / ${y})`;
  if (both && op === '*') return `(int64_t)((uint64_t)(${x}) * (uint64_t)(${y}))`;
  return `(${x} ${op} ${y})`;
}
function lval(g, v, from) {
  if (g.t === 'Name') { const o = g.sym ?? g.ent; return `${X(g)} = ${conv(v, from, o.type)};`; }
  if (g.base.type?.k === 'ptr' && g.key.t === 'Str' && !g.ent && field(g.base.type.s, g.key.v).embed) return '';
  return `${X(g)} = ${conv(v, from, g.ent ? g.ent.type : g.type)};`;
}
function emit(f) {
  where = f.name; tmp = 0;
  const out = [];
  let pad = '\t';
  const p = (s) => { if (s) out.push(pad + s); };
  const B = (body) => { const old = pad; pad += '\t'; body.forEach(S); pad = old; };
  const rets = f.rets;
  const nils = rets.length === 0 ? 'return;' : rets.length === 1 ? `return ${nilOf(rets[0].type)};` : `return (struct R_${cfn(f)}){ ${rets.map((r) => nilOf(r.type)).join(', ')} };`;
  // values: the C of each, with its type, for `want` places; a call that opens out goes to a temporary first
  const values = (list, want) => {
    const vs = [];
    list.forEach((x, i) => {
      const g = x.t === 'Call' ? callee(x) : null;
      if (i === list.length - 1 && g && g.rets.length > 1 && want > i + 1) {
        const t = `t${++tmp}`;
        p(`struct R_${cfn(g)} ${t} = ${callC(x)};`);
        g.rets.forEach((r, k) => vs.push([`${t}.v${k + 1}`, r.type]));
      } else vs.push([X(x), x.type]);
    });
    while (vs.length < want) vs.push(['NIL', NILT]);
    return vs;
  };
  const S = (s) => {
    if (s.t === 'Local') {
      if (s.syms.length === 1 && s.values.length === 1) { p(`${ctype(s.syms[0].type)}${s.syms[0].name} = ${conv(X(s.values[0]), s.values[0].type, s.syms[0].type)};`); return; }
      const v = values(s.values, s.syms.length);
      s.syms.forEach((y, i) => p(`${ctype(y.type)}${y.name} = ${conv(v[i][0], v[i][1], y.type)};`));
    } else if (s.t === 'Assign') {
      if (s.values[0].t === 'Table' && !s.values[0].items.some((i) => i.key?.v === 't')) return;   // made with the context
      if (s.values[0].t === 'Table') { const v = Object.fromEntries(s.values[0].items.map((i) => [i.key.v, X(i.value)])); p(`note_shield(X, w_, ${v.x}, ${v.y}, ${v.z});`); return; }
      if (s.targets.length === 1) { p(lval(s.targets[0], X(s.values[0]), s.values[0].type)); return; }
      p('{');
      const old = pad; pad += '\t';
      const v = values(s.values, s.targets.length);
      const simple = (c) => /^-?[\d.e-]+$|^NIL$|^t\d+\.v\d+$/.test(c);
      const held = s.targets.map((g, i) => { if (simple(v[i][0]) || v[i][1]?.k === 'nil') return v[i]; const t = `t${++tmp}`; p(`${ctype(v[i][1])}${t} = ${v[i][0]};`); return [t, v[i][1]]; });
      s.targets.forEach((g, i) => p(lval(g, held[i][0], held[i][1])));
      pad = old; p('}');
    } else if (s.t === 'CallStat') p(`${X(s.call).replace(/\.v1$/, '')};`);
    else if (s.t === 'Return') {
      if (!s.args.length || !rets.length) { if (s.args.length) p(`${X(s.args[0])};`); p(nils); return; }
      if (s.args.length === 1 && s.args[0].t === 'Call' && (!s.args[0].type || s.args[0].type.k === 'nil')) { p(`${X(s.args[0])};`); p(nils); return; }   // `return f()` where f gives nothing
      p('{'); const old = pad; pad += '\t';
      const v = values(s.args, rets.length);
      if (rets.length === 1) p(`return ${conv(v[0][0], v[0][1], rets[0].type)};`);
      else p(`return (struct R_${cfn(f)}){ ${rets.map((r, i) => conv(v[i][0], v[i][1], r.type)).join(', ')} };`);
      pad = old; p('}');
    } else if (s.t === 'Do') { p('{'); B(s.body); p('}'); }
    else if (s.t === 'While') { p(`while (${truth(X(s.test), s.test.type)}) {`); B(s.body); p('}'); }
    else if (s.t === 'Repeat') { p('for (;;) {'); B(s.body); pad += '\t'; p(`if (${truth(X(s.test), s.test.type)}) break;`); pad = pad.slice(1); p('}'); }
    else if (s.t === 'If') {
      const arms = s.arms.filter((a) => !PROF(a.test.type));
      arms.forEach((a, i) => { p(`${i ? '} else ' : ''}if (${truth(X(a.test), a.test.type)}) {`); B(a.body); });
      if (s.other) { p(arms.length ? '} else {' : '{'); B(s.other); }
      if (arms.length || s.other) p('}');
    } else if (s.t === 'For') {
      const down = s.step?.t === 'Un', y = s.sym.name, e = `e${++tmp}`;
      if (down && s.step.e.v !== '1') warn(`line ${s.line}: a loop's step`);
      const to = s.to.type?.k === 'num' ? `(int64_t)floor(${X(s.to)})` : X(s.to);
      p(`for (int64_t ${y} = ${conv(X(s.from), s.from.type, INT)}, ${e} = ${to}; ${y} ${down ? '>=' : '<='} ${e}; ${down ? `${y}--` : s.step ? `${y} += ${X(s.step)}` : `${y}++`}) {`); B(s.body); p('}');
    } else if (s.t === 'ForIn') {
      const [i, v] = s.syms, a = s.iter[0].args[0];
      p(`for (int64_t ${i.name} = 1; ${i.name} <= CAP_${a.type.cap} && !isnil(${X(a)}[${i.name}]); ${i.name}++) {`);
      pad += '\t'; p(`double ${v.name} = ${X(a)}[${i.name}];`); pad = pad.slice(1);
      B(s.body); p('}');
    } else if (s.t === 'Break') p('break;');
    else if (s.t === 'Goto') p(`goto ${s.c};`);
    else if (s.t === 'Label') p(`${s.c}: ;`);
  };
  f.fn.body.forEach(S);
  if (rets.length && f.fn.body.at(-1)?.t !== 'Return') p(nils);
  return `// core/${f.m}.lua:${f.fn.line} ${f.name}\n${proto(f)} {\n${out.join('\n')}\n}\n`;
}
const retC = (f) => (f.rets.length === 0 ? 'void ' : f.rets.length === 1 ? ctype(f.rets[0].type) : `struct R_${cfn(f)} `);
const proto = (f) => `static ${retC(f)}${cfn(f)}(${['Ctx *restrict X', ...f.params.filter((s) => !s.gone).map((s, i) => `${ctype(f.hand ? handParam(f, i) : s.type)}${s.name}`)].join(', ')})`;
const list = [...reached].sort((a, b) => MODULES.indexOf(a.m) - MODULES.indexOf(b.m) || a.fn.line - b.fn.line);
const bodies = list.filter((f) => !f.hand).map(emit);
if (process.argv.includes('--why')) for (const f of list) console.log(f.name, f.params.map((s) => `${s.name}:${show(s.type)}`).join(' '), '->', f.rets.map((r) => show(r.type)).join(','));
for (const n of ['world.loneFlight', 'world.epoch', 'collide.dt', 'collide.C.n']) void n;

// the file
const capOf = (c) => (typeof c === 'number' ? `${c}` : `CAP_${c}`);
const o = [];
o.push('// Made by tools/native/emit.mjs from core/*.lua: do not edit. `make native` makes it again.', '');
for (const [k, v] of Object.entries(CAPS)) o.push(`#ifndef CAP_${k}`, `#define CAP_${k} ${v}`, '#endif');
o.push('', 'typedef struct { double v[8]; } Row;');
const names = Object.keys(structs).filter((s) => !['Prof', 'Row'].includes(s));
for (const n of ['x', 'y', 'r', 'push']) field('Blast', n);
for (const n of ['t', 'x', 'y', 'z']) field('Note', n);
for (const s of names) o.push(`typedef struct ${s} ${s};`);
o.push('typedef struct Prof Prof;', 'typedef struct Ctx Ctx;');
const order = ['Frame', 'Pw', 'Lu', 'Mat', ...names.filter((s) => !['Frame', 'Pw', 'Lu', 'Mat', 'View'].includes(s))];
const decl = (t, n, embed) => (embed ? `${t.s} ${n};` : t.k === 'arr' ? `${ctype(t.e)}${n}[${capOf(t.cap)} + 1];` : `${ctype(t)}${n};`);
for (const s of order) {
  const st = structs[s];
  const fs_ = Object.entries(st.fields).sort((a, b) => (a[1].embed || a[1].type.k === 'arr') - (b[1].embed || b[1].type.k === 'arr'));
  o.push(`struct ${s} {`);
  const lead = ['Frame', 'Body'].includes(s) ? ['x', 'y', 'z', 'i11', 'i12', 'i13', 'i22', 'i23', 'i33'] : [];
  for (const n of lead) { field(s, n); o.push(`\tdouble ${n};`); }
  if (s === 'Rec') o.push('\tBody *a, *b;');
  for (const [n, f] of fs_) if (!lead.includes(n) && !(s === 'World' && n === 'bodies')) o.push(`\t${decl(f.type, cf(n), f.embed)}`);
  if (s === 'World') o.push('\tBody *bodies[CAP_bodies + 1];');
  if (st.elem) o.push(`\t${ctype(st.elem.type)}v[${capOf(st.elem.cap)} + 1];`);
  if (!fs_.length && !st.elem) o.push('\tint none;');
  o.push('};');
}
o.push('#include "phys_view.h"', 'struct Ctx {', '\tint fault;', '\tHandCtx hand;');
for (const e of ctx) if (e.e !== 'arr') o.push(`\t${decl(e.type ?? NUM, e.id, e.e === 'struct')}`);
for (const e of ctx) if (e.e === 'arr') o.push(`\t${decl(e.type, e.id)}`);
o.push('};', '#include "phys_base.h"', '');
o.push('static void ctx_init(Ctx *X) {');
for (const e of ctx) {
  const m = e.name.split('.')[0];
  mod = { name: m, scope: null };
  if (e.e === 'arr') { if (e.init?.items.length) e.init.items.forEach((it, i) => o.push(`\tX->${e.id}[${i + 1}] = ${initC(it.value, m)};`)); continue; }
  if (e.e === 'struct') continue;
  if (e.init) o.push(`\tX->${e.id} = ${initC(e.init, m)};`);
}
function initC(n, m) { mod = { name: m, scope: scopes[m] }; return n.t === 'Bool' ? (n.v ? '1' : '0') : constC(n); }
o.push('}', '');
for (const f of list) if (f.rets.length > 1) o.push(`struct R_${cfn(f)} { ${f.rets.map((r, i) => `${ctype(r.type)}v${i + 1};`).join(' ')} };`);
o.push('');
for (const f of list) o.push(`${proto(f)};`);
o.push('', '#include "phys_hand.h"', '', ...bodies);
// what the marshalling needs: each struct's plain fields by name
for (const s of ['Body', 'World', 'Frame', 'Crown', 'Surf', 'Tex', 'Law', 'Blast', 'WTune', 'BTune', 'CTune']) {
  o.push(`static const Fld F_${s}[] = {`);
  for (const [n, f] of Object.entries(structs[s].fields)) if (!f.embed && ['num', 'int', 'bool'].includes(f.type.k)) o.push(`\t{ "${n}", offsetof(${s}, ${cf(n)}), '${f.type.k[0]}' },`);
  o.push('\t{ NULL, 0, 0 }', '};');
}
const file = path.join(repo, 'native/phys_gen.h'), made = o.join('\n') + '\n';
if (warned.size) { console.error('the C cannot say what the Lua does there: see the lines above'); process.exit(1); }
if (process.argv.includes('--check')) {
  if (fs.readFileSync(file, 'utf8') !== made) { console.error('native/phys_gen.h is not what core/*.lua makes now: run `make native-gen`'); process.exit(1); }
  console.log('native/phys_gen.h is what core/*.lua makes');
} else {
  fs.writeFileSync(file, made);
  console.log(`native/phys_gen.h: ${list.length} functions, ${made.split('\n').length} lines`);
}
