// The engine's calls as data (engine.json "calls", since 3.3.1): every method kubbCall
// answers, { name, namespace?, since }, so a client can diff its wrappers against a release.
// The list comes from the engine itself (session/api.lua `tw.web.api.calls`, under wasmoon);
// `since` is the first release from which the call has answered without a break.
//
//   node tools/calls.mjs list        print the engine's calls as JSON (no since)
//   node tools/calls.mjs history     probe every v* tag for every call now listed and print
//                                    { name: since }
//   node tools/calls.mjs seed        write engine.json's calls with those since (how they were
//                                    seeded in 3.3.1; once: since never changes after)
//
// `make manifest` (tools/manifest.mjs write) keeps each listed call's `since` and gives a new
// call the engine's version; `make manifest-check` fails when engine.json's list is not the
// engine's, and holds the rule below.
//
// The rule (callsRule): within a major, the list only grows. Against the release the base
// contains (its newest v* tag, as tests/golden/rule.mjs finds it) and the base itself, every
// call there is here with the same `since`, unless this engine's major is higher. A major may
// remove calls (docs/VERSIONING.md).
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createEngine } from '../tests/node/wasm.mjs';
import { DIRS, TOP, root } from './bundle.mjs';
import { cmpVersion, parseVersion, newestRelease } from '../tests/golden/rule.mjs';

// The engine's calls from a module map (bundle.mjs's bundleLua shape; default this checkout).
async function ask(lua, sources) {
  const e = await createEngine(sources ? { sources } : {});
  try {
    return JSON.parse(await e.lua.doString(`return tw.web.json.encode(${lua})`));
  } finally {
    e.lua.global.close();
  }
}

export async function listCalls(sources) {
  const calls = await ask('tw.web.api.calls()', sources);
  return calls.map((c) => (c.namespace ? { name: c.name, namespace: c.namespace } : { name: c.name }));
}

// The game modes the bundle carries, by id: { id, rev, preview }.
export async function listModes() {
  const modes = await ask('tw.modes.offered()');
  return Array.isArray(modes) ? modes.map(({ id, rev, preview, games }) => ({ id, rev, preview,
    ...(Array.isArray(games) ? { games: games.map((g) => ({ id: g.id, version: g.version })) } : {}) })) : [];
}

function git(args) {
  try {
    return execFileSync('git', args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 1 << 28 });
  } catch { return null; }
}

// A tag's (or any commit's) module map, read through git (with room/, the pitch's folder
// before 0.13).
export function sourcesAt(ref) {
  const out = {};
  const files = (git(['ls-tree', '-r', '--name-only', ref]) || '').split('\n')
    .filter((f) => f.endsWith('.lua') && (TOP.includes(f) || [...DIRS, 'room'].includes(f.split('/')[0]) && (f.split('/').length === 2 || f.startsWith('modes/'))));
  for (const f of files) out[f.slice(0, -4)] = git(['show', `${ref}:${f}`]);
  return out;
}

// Whether each named call answers in an engine: called with an argument that is not JSON, a
// call that exists fails decoding it (or on its own terms) and one that does not says
// "unknown call", so nothing runs. A namespace that decodes before it looks the name up
// (wood.<name>) answers that way for any name: there a sentinel name tells, and its calls are
// probed with {} instead (wood's calls are pure reads).
export async function probe(sources, names) {
  const e = await createEngine({ sources });
  try {
    const unknown = (name, arg) => {
      const r = JSON.parse(e.text(name, arg));
      return !!(r && typeof r === 'object' && typeof r.error === 'string' && r.error.startsWith('unknown call'));
    };
    const argFor = new Map();
    const arg = (name) => {
      const dot = name.indexOf('.');
      const ns = dot < 0 ? '' : name.slice(0, dot);
      if (!argFor.has(ns)) {
        const sentinel = (ns ? `${ns}.` : '') + 'zzzNoSuchCall';
        if (unknown(sentinel, '{not json')) argFor.set(ns, '{not json');
        else if (unknown(sentinel, '{}')) argFor.set(ns, '{}');
        else throw new Error(`probe: ${sentinel} answered`);
      }
      return argFor.get(ns);
    };
    return Object.fromEntries(names.map((n) => [n, !unknown(n, arg(n))]));
  } finally {
    e.lua.global.close();
  }
}

// { name: since } for the named calls, over every v* tag (oldest first): the first tag of the
// last unbroken run up to the newest; `current` for a call no tag has.
export async function history(names, current) {
  const tags = (git(['tag', '-l', 'v*', '--sort=v:refname']) || '').split('\n').filter((t) => /^v\d+\.\d+\.\d+$/.test(t));
  const since = Object.fromEntries(names.map((n) => [n, null]));
  for (const tag of tags) {
    let have;
    try { have = await probe(sourcesAt(tag), names); } catch (err) {
      console.error(`calls: ${tag} would not load (${String(err.message || err).split('\n')[0]}); counted as answering none`);
      have = {};
    }
    for (const n of names) {
      if (have[n]) since[n] ??= tag.slice(1);
      else since[n] = null;
    }
  }
  for (const n of names) since[n] ??= current;
  return since;
}

const key = (c) => c.name;

// `release`: the newest release `there` contains. A call it does not answer is newer than it, so
// a since at or before it is an error on an unreleased base, and may be put right.
export function tooEarly(c, release) {
  return !!release && Array.isArray(release.calls) && cmpVersion(c.since, release.version) <= 0
    && !release.calls.some((x) => key(x) === key(c));
}

// The rule: problems with `here` ({ version, calls }) against `there` ({ label, version,
// calls }); [] when it holds or `here` is a higher major.
export function callsRule(here, there, release) {
  if (!there || !Array.isArray(there.calls)) return [];
  if (parseVersion(here.version)[0] > parseVersion(there.version)[0]) return [];
  const have = new Map(here.calls.map((c) => [key(c), c]));
  const bad = [];
  for (const c of there.calls) {
    const h = have.get(key(c));
    if (!h) bad.push(`${c.name} is in ${there.label} (${there.version}) but not here: a call is removed only with a major (docs/VERSIONING.md)`);
    else if (h.since !== c.since && !(tooEarly(c, release) && !tooEarly(h, release))) bad.push(`${c.name}: since ${h.since} here, ${c.since} in ${there.label}; a call's since never changes`);
    else if ((h.namespace ?? null) !== (c.namespace ?? null)) bad.push(`${c.name}: its namespace changed against ${there.label}`);
  }
  return bad;
}

// engine.json's calls for a version: `listed` from the engine, `before` engine.json's current
// calls (their since kept), a new call since `version`.
export function withSince(listed, before, version) {
  const was = new Map((before || []).map((c) => [key(c), c.since]));
  return listed.map((c) => ({ ...c, since: was.get(key(c)) ?? version }));
}

// What a check compares against: the base commit (GOLDEN_BASE, else the merge-base with
// origin/main) and the newest release it contains, each { label, version, calls } or null.
export function baseManifests(env = process.env) {
  let ref = null, label = null;
  const given = (env.GOLDEN_BASE || '').trim();
  if (given) { ref = (git(['rev-parse', '--verify', '--quiet', `${given}^{commit}`]) || '').trim() || null; label = given; }
  else if (git(['rev-parse', '--verify', '--quiet', 'origin/main^{commit}'])) {
    ref = (git(['merge-base', 'HEAD', 'origin/main']) || '').trim() || null;
    label = 'the merge-base with origin/main';
  }
  const read = (r, l) => {
    const text = git(['show', `${r}:engine.json`]);
    if (!text) return null;
    const m = JSON.parse(text);
    return { label: l, version: m.version, calls: m.calls };
  };
  const base = ref ? read(ref, `${label} (${ref.slice(0, 7)})`) : null;
  const rel = newestRelease(ref || 'HEAD', root);
  const release = rel ? read(rel.tag, rel.tag) : null;
  return { base, release, missing: ref ? null : 'no GOLDEN_BASE and no origin/main' };
}

async function main() {
  const mode = process.argv[2];
  if (mode === 'list') {
    console.log(JSON.stringify(await listCalls(), null, 2));
  } else if (mode === 'history') {
    const listed = await listCalls();
    const { version } = JSON.parse(fs.readFileSync(path.join(root, 'engine.json'), 'utf8'));
    console.log(JSON.stringify(await history(listed.map(key), version), null, 2));
  } else if (mode === 'seed') {
    const file = path.join(root, 'engine.json');
    const m = JSON.parse(fs.readFileSync(file, 'utf8'));
    const listed = await listCalls();
    const since = await history(listed.map(key), m.version);
    m.calls = listed.map((c) => ({ ...c, since: since[c.name] }));
    fs.writeFileSync(file, JSON.stringify(m, null, 2) + '\n');
    console.log(`engine.json: ${m.calls.length} calls seeded from ${Object.keys(since).length} probes over the v* tags`);
  } else {
    console.error('usage: node tools/calls.mjs list | history | seed');
    process.exit(2);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main();
