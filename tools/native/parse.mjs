// A small Lua 5.4 parser: the engine's own files, not every program. It gives a plain tree
// (every node has `t`, its kind, and `line`) that tools/native/emit.mjs turns into C.
const KEYWORDS = new Set(['and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'goto', 'if', 'in',
  'local', 'nil', 'not', 'or', 'repeat', 'return', 'then', 'true', 'until', 'while']);
const OPS = ['...', '<<', '>>', '//', '==', '~=', '<=', '>=', '::', '..', '+', '-', '*', '/', '%', '^', '#', '&', '~',
  '|', '<', '>', '=', '(', ')', '{', '}', '[', ']', ';', ':', ',', '.'];

export function lex(src) {
  const out = [];
  let i = 0, line = 1;
  const count = (s) => { for (const c of s) if (c === '\n') line++; };
  while (i < src.length) {
    const c = src[i];
    if (c === '\n') { line++; i++; continue; }
    if (/\s/.test(c)) { i++; continue; }
    if (src.startsWith('--', i)) {
      const long = /^--\[(=*)\[/.exec(src.slice(i, i + 12));
      if (long) {
        const end = src.indexOf(`]${long[1]}]`, i);
        count(src.slice(i, end));
        i = end + long[1].length + 2;
      } else { while (i < src.length && src[i] !== '\n') i++; }
      continue;
    }
    if (/[A-Za-z_]/.test(c)) {
      const m = /^\w+/.exec(src.slice(i, i + 80))[0];
      out.push({ k: KEYWORDS.has(m) ? m : 'name', v: m, line });
      i += m.length;
      continue;
    }
    if (/[0-9]/.test(c) || (c === '.' && /[0-9]/.test(src[i + 1] ?? ''))) {
      const m = /^(0[xX][0-9a-fA-F]+|[0-9]*\.?[0-9]*([eE][+-]?[0-9]+)?)/.exec(src.slice(i, i + 60))[0];
      out.push({ k: 'num', v: m, line, int: /^(0[xX][0-9a-fA-F]+|[0-9]+)$/.test(m) });
      i += m.length;
      continue;
    }
    if (c === '"' || c === "'") {
      let j = i + 1;
      while (src[j] !== c) j += src[j] === '\\' ? 2 : 1;
      out.push({ k: 'str', v: src.slice(i + 1, j), line });
      i = j + 1;
      continue;
    }
    if (src.startsWith('[[', i)) {
      const end = src.indexOf(']]', i);
      out.push({ k: 'str', v: src.slice(i + 2, end), line });
      count(src.slice(i, end));
      i = end + 2;
      continue;
    }
    const op = OPS.find((o) => src.startsWith(o, i));
    if (!op) throw new Error(`line ${line}: ${JSON.stringify(c)}`);
    out.push({ k: op, v: op, line });
    i += op.length;
  }
  out.push({ k: 'eof', v: '', line });
  return out;
}

const BIN = { or: [1, 1], and: [2, 2], '<': [3, 3], '>': [3, 3], '<=': [3, 3], '>=': [3, 3], '~=': [3, 3], '==': [3, 3],
  '|': [4, 4], '~': [5, 5], '&': [6, 6], '<<': [7, 7], '>>': [7, 7], '..': [9, 8], '+': [10, 10], '-': [10, 10],
  '*': [11, 11], '/': [11, 11], '//': [11, 11], '%': [11, 11], '^': [14, 13] };
const UNARY = 12;

export function parse(src, file = '?') {
  const toks = lex(src);
  let p = 0;
  const at = (k) => toks[p].k === k;
  const line = () => toks[p].line;
  const fail = (what) => { throw new Error(`${file}:${line()}: expected ${what}, found ${toks[p].v || toks[p].k}`); };
  const take = (k) => (at(k) ? toks[p++] : fail(k));
  const skip = (k) => at(k) && (p++, true);

  function block() {
    const body = [];
    for (;;) {
      if (['end', 'else', 'elseif', 'until', 'eof'].includes(toks[p].k)) return body;
      if (at('return')) {
        const ln = line(); p++;
        const args = ['end', 'else', 'elseif', 'until', 'eof', ';'].includes(toks[p].k) ? [] : exprs();
        skip(';');
        body.push({ t: 'Return', args, line: ln });
        return body;
      }
      const s = statement();
      if (s) body.push(s);
    }
  }
  function names() {
    const out = [];
    do {
      const n = take('name').v;
      if (skip('<')) { take('name'); take('>'); }
      out.push(n);
    } while (skip(','));
    return out;
  }
  function statement() {
    const ln = line();
    if (skip(';')) return null;
    if (skip('break')) return { t: 'Break', line: ln };
    if (skip('goto')) return { t: 'Goto', name: take('name').v, line: ln };
    if (skip('::')) { const name = take('name').v; take('::'); return { t: 'Label', name, line: ln }; }
    if (skip('do')) { const body = block(); take('end'); return { t: 'Do', body, line: ln }; }
    if (skip('while')) { const test = expr(); take('do'); const body = block(); take('end'); return { t: 'While', test, body, line: ln }; }
    if (skip('repeat')) { const body = block(); take('until'); return { t: 'Repeat', body, test: expr(), line: ln }; }
    if (skip('if')) {
      const arms = [];
      let test = expr(); take('then');
      arms.push({ test, body: block() });
      let other = null;
      for (;;) {
        if (skip('elseif')) { test = expr(); take('then'); arms.push({ test, body: block() }); }
        else if (skip('else')) { other = block(); take('end'); break; }
        else { take('end'); break; }
      }
      return { t: 'If', arms, other, line: ln };
    }
    if (skip('for')) {
      const ns = names();
      if (skip('=')) {
        const from = expr(); take(','); const to = expr(); const step = skip(',') ? expr() : null;
        take('do'); const body = block(); take('end');
        return { t: 'For', name: ns[0], from, to, step, body, line: ln };
      }
      take('in'); const iter = exprs(); take('do'); const body = block(); take('end');
      return { t: 'ForIn', names: ns, iter, body, line: ln };
    }
    if (skip('function')) {
      let target = { t: 'Name', name: take('name').v, line: ln };
      while (skip('.')) target = { t: 'Index', base: target, key: { t: 'Str', v: take('name').v }, line: ln };
      return { t: 'Assign', targets: [target], values: [func(ln)], line: ln };
    }
    if (skip('local')) {
      if (skip('function')) { const name = take('name').v; return { t: 'LocalFunction', name, fn: func(ln), line: ln }; }
      const ns = names();
      return { t: 'Local', names: ns, values: skip('=') ? exprs() : [], line: ln };
    }
    const e = suffixed();
    if (at('=') || at(',')) {
      const targets = [e];
      while (skip(',')) targets.push(suffixed());
      take('=');
      return { t: 'Assign', targets, values: exprs(), line: ln };
    }
    if (e.t !== 'Call') fail('a statement');
    return { t: 'CallStat', call: e, line: ln };
  }
  function func(ln) {
    take('(');
    const params = [];
    let vararg = false;
    while (!at(')')) { if (skip('...')) vararg = true; else params.push(take('name').v); if (!skip(',')) break; }
    take(')');
    const body = block();
    const end = line();
    take('end');
    return { t: 'Function', params, vararg, body, line: ln, end };
  }
  function exprs() { const out = [expr()]; while (skip(',')) out.push(expr()); return out; }
  function table() {
    const ln = line(); take('{');
    const items = [];
    while (!at('}')) {
      if (at('name') && toks[p + 1].k === '=') { const key = { t: 'Str', v: take('name').v }; p++; items.push({ key, value: expr() }); }
      else if (skip('[')) { const key = expr(); take(']'); take('='); items.push({ key, value: expr() }); }
      else items.push({ key: null, value: expr() });
      if (!skip(',') && !skip(';')) break;
    }
    take('}');
    return { t: 'Table', items, line: ln };
  }
  function suffixed() {
    const ln = line();
    let e;
    if (skip('(')) { e = { t: 'Paren', e: expr(), line: ln }; take(')'); } else e = { t: 'Name', name: take('name').v, line: ln };
    for (;;) {
      const l2 = line();
      if (skip('.')) e = { t: 'Index', base: e, key: { t: 'Str', v: take('name').v }, line: l2 };
      else if (skip('[')) { const key = expr(); take(']'); e = { t: 'Index', base: e, key, line: l2 }; }
      else if (skip(':')) { const name = take('name').v; e = { t: 'Call', fn: e, method: name, args: callArgs(), line: l2 }; }
      else if (at('(') || at('{') || at('str')) e = { t: 'Call', fn: e, args: callArgs(), line: l2 };
      else return e;
    }
  }
  function callArgs() {
    if (at('str')) return [{ t: 'Str', v: toks[p++].v }];
    if (at('{')) return [table()];
    take('(');
    const args = at(')') ? [] : exprs();
    take(')');
    return args;
  }
  function simple() {
    const ln = line();
    if (at('num')) { const n = toks[p++]; return { t: 'Num', v: n.v, int: n.int, line: ln }; }
    if (at('str')) return { t: 'Str', v: toks[p++].v, line: ln };
    if (skip('nil')) return { t: 'Nil', line: ln };
    if (skip('true')) return { t: 'Bool', v: true, line: ln };
    if (skip('false')) return { t: 'Bool', v: false, line: ln };
    if (skip('...')) return { t: 'Vararg', line: ln };
    if (at('{')) return table();
    if (skip('function')) return func(ln);
    return suffixed();
  }
  function expr(limit = 0) {
    const ln = line();
    let left;
    const op1 = toks[p].k;
    if (op1 === 'not' || op1 === '-' || op1 === '#' || op1 === '~') { p++; left = { t: 'Un', op: op1, e: expr(UNARY), line: ln }; } else left = simple();
    for (;;) {
      const op = toks[p].k, pr = BIN[op];
      if (!pr || pr[0] <= limit) return left;
      const l2 = line(); p++;
      left = { t: 'Bin', op, a: left, b: expr(pr[1]), line: l2 };
    }
  }
  const body = block();
  take('eof');
  return body;
}

// Calls f(node, parent) on every node under n.
export function walk(n, f, parent = null) {
  if (Array.isArray(n)) { for (const x of n) walk(x, f, parent); return; }
  if (!n || typeof n !== 'object') return;
  if (n.t) f(n, parent);
  for (const k of Object.keys(n)) if (typeof n[k] === 'object') walk(n[k], f, n.t ? n : parent);
}
