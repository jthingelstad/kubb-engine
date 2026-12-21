// The version rule behind the golden hashes (docs/VERSIONING.md): a change that moves a
// golden hash needs a higher major.minor than the newest released engine it is changed
// from. golden.mjs applies it in three places:
//   - `--write` (`make golden`) writes only when no hash moved (a match only added) or the
//     engine's major.minor is higher than the release's; otherwise it refuses and writes
//     nothing.
//   - `--check` fails when the corpus claims a version newer than the engine.
//   - `--check` fails when the corpus's hashes differ from the base's while the engine's
//     major.minor is not higher than the release's.
// The release is the newest v* tag reachable from the base (readBase's `released`). So while
// main carries an unreleased minor (1.5.0 over v1.4.2) every pull request into it may move a
// hash, not only the first; once v1.5.0 is tagged a 1.5.x patch may not. A patch over a
// release never moves a hash, and a change may not take the engine's major.minor below the
// base's. With no tag reachable (a shallow checkout without its tags) the base's own
// version stands for the release: the stricter rule, never a looser one.
// The base is the engine this change is made from: $GOLDEN_BASE when it is set (CI on a pull
// request sets HEAD^1, the base branch's tip under GitHub's merge commit); else the
// merge-base of HEAD and origin/main; else the newest v* tag HEAD contains. With none of
// those (no git, a shallow checkout with no origin/main) the base check is skipped with a
// notice and `--write` falls back to the corpus's own version.
//
// The corpus's "version" is the engine that last moved a hash, not the newest engine the
// corpus passes on: a minor may add without moving a hash (1.4.0 left the 1.3.0 corpus as it
// was), and a patch never moves one. So a corpus older than the engine is normal.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { isDeepStrictEqual } from 'node:util';

export function parseVersion(v) {
  const m = /^(\d+)\.(\d+)\.(\d+)$/.exec(String(v ?? ''));
  if (!m) throw new Error(`golden: not a version: ${v}`);
  return m.slice(1).map(Number);
}

// < 0, 0 or > 0 as a is older than, the same as or newer than b; `parts` 2 compares
// major.minor only.
export function cmpVersion(a, b, parts = 3) {
  const x = parseVersion(a), y = parseVersion(b);
  for (let i = 0; i < parts; i++) if (x[i] !== y[i]) return x[i] - y[i];
  return 0;
}

export const minorOf = (v) => parseVersion(v).slice(0, 2).join('.');

// version.lua's text to its version string.
export function versionOfLua(text) {
  const m = /VERSION\s*<const>\s*=\s*"(\d+\.\d+\.\d+)"/.exec(text) || /"(\d+\.\d+\.\d+)"/.exec(text);
  if (!m) throw new Error('golden: no version in version.lua');
  return m[1];
}

// The result is pinned alongside the hashes. Only moving a hash needs a minor bump.
export function resultDifference(want, have) {
  for (const field of ['turns', 'winner']) {
    if (!isDeepStrictEqual(want[field], have[field])) {
      return `${want.name}: ${field} (recorded ${JSON.stringify(want[field])}, got ${JSON.stringify(have[field])})`;
    }
  }
  return null;
}

// Matches retired with a feature the engine no longer has, by name. Removing one of these
// moves no hash: every other match plays as recorded, and no client of the release can make
// the match any more (so two releases of one major.minor still agree on every match they
// share). Once only, by the owner's decision, never to make a change look hash-neutral:
//   m18, m19: the Kid matches. Kid mode left the engine in 2.1.1 (Jamie, 2026-12-09: "remove
//   kid mode from throwing wood entirely"); a 2.1.0 pitch never played a Kid match.
export const RETIRED = new Set(['m18-grass-off-A-near-kid', 'm19-sand-light-B-kid']);

// What moved from corpus `want` to corpus `have`, matched by name:
// `moved` the first match whose starting hash or any action differs (null when none), `added`
// and `removed` the names in one corpus only, `retired` the removed names RETIRED lists.
// Adding a match moves no hash; removing one is a change to what is pinned and counts as
// moved, unless it is retired.
export function diffCorpus(want, have) {
  const byName = (c) => new Map((c.matches || []).map((m) => [m.name, m]));
  const w = byName(want), h = byName(have);
  const added = [...h.keys()].filter((n) => !w.has(n));
  const gone = [...w.keys()].filter((n) => !h.has(n));
  const retired = gone.filter((n) => RETIRED.has(n));
  const removed = gone.filter((n) => !RETIRED.has(n));
  let moved = null, result = null;
  for (const [name, a] of w) {
    const b = h.get(name);
    if (!b) continue;
    result ??= resultDifference(a, b);
    if (a.start !== b.start) { moved = `${name}: the starting hash`; break; }
    const len = Math.max(a.actions.length, b.actions.length);
    for (let j = 0; j < len && !moved; j++) {
      const x = a.actions[j], y = b.actions[j];
      if (!x || !y || x.hash !== y.hash || x.type !== y.type) moved = `${name}: action ${j + 1}`;
    }
    if (moved) break;
  }
  if (!moved && removed.length) moved = `${removed[0]}: removed`;
  if (!moved && want.tune !== undefined && have.tune !== undefined && want.tune !== have.tune) moved = `the tune (${want.tune} to ${have.tune})`;
  return retired.length ? { moved, result, added, removed, retired } : { moved, result, added, removed };
}

// (b) A corpus may not claim an engine newer than the one checking it.
export function corpusVersionError(corpusVersion, engineVersion, file = 'hashes.json') {
  if (cmpVersion(corpusVersion, engineVersion) > 0) {
    return `golden: ${file} says it was written at ${corpusVersion}, newer than this engine (${engineVersion}). ` +
      `The corpus belongs to a later engine: bring version.lua up to it, or restore ${file} from the base.`;
  }
  return null;
}

// The version a moved hash must be above, and how to name it: the newest release reachable
// from the base (base.released, { tag, version }) when there is one, else the base's own.
export function releaseOf(base) {
  if (base.released) return { version: base.released.version, name: `the newest release reachable from it, ${base.released.tag}, is ${base.released.version}` };
  return { version: base.version, name: `no release tag is reachable from it, so the base's own version, ${base.version}, stands for the release` };
}

// A change that moves a hash may not take the engine's major.minor below the base's.
function belowBase(engine, base) {
  if (cmpVersion(engine, base.version, 2) >= 0) return null;
  return `the engine's major.minor (${engine}) is below the base's (${base.version}, ${base.label})`;
}

// (a) Whether `make golden` may write. `base` is { version, label, released? } or null;
// `corpusVersion` the version hashes.json says now. Returns { write, keepVersion, message }: write false with a
// message is a refusal (exit 1); keepVersion true when no hash moved, so the corpus keeps the
// version that last moved one.
export function writeDecision({ engine, corpusVersion, base, diff, file = 'hashes.json' }) {
  if (!diff.moved) {
    if (diff.result) return { write: true, keepVersion: true, message: `golden: no hash moved; updating the recorded results (first: ${diff.result})` };
    if (diff.retired?.length && !diff.added.length) return { write: true, keepVersion: true, message: `golden: no hash moved; ${diff.retired.length} retired match(es) dropped (${diff.retired.join(', ')})` };
    if (!diff.added.length) return { write: false, refused: false, message: `golden: no hash moved and no match added; ${file} left as it is` };
    return { write: true, keepVersion: true, message: `golden: no hash moved; ${diff.added.length} match(es) added (${diff.added.join(', ')})` };
  }
  const rel = base ? releaseOf(base) : null;
  const against = rel ? rel.version : corpusVersion;
  const from = base ? `the base (${base.label}) is ${base.version}; ${rel.name}` : `no base could be read, so the corpus's own version, ${corpusVersion}, stands for it`;
  const below = base && belowBase(engine, base);
  if (below) {
    return { write: false, refused: true,
      message: `golden: refused: this change moves a golden hash (first: ${diff.moved}), and ${below}. ${file} is unchanged.` };
  }
  if (cmpVersion(engine, against, 2) > 0) return { write: true, keepVersion: false, message: null };
  return {
    write: false, refused: true,
    message: `golden: refused: this change moves a golden hash (first: ${diff.moved}), and moving one needs a higher ` +
      `major.minor than the newest released engine it is made from. The engine is ${engine}; ${from}. ` +
      `Bump version.lua and engine.json to ${bumpMinor(against)} (a minor; docs/VERSIONING.md), then run \`make golden\` again. ` +
      `${file} is unchanged.`,
  };
}

// (c) The corpus against the base's: a hash that moved needs a higher major.minor than the
// newest release reachable from the base (the base's own version when none is), and no lower
// one than the base's.
export function baseError({ engine, base, diff, file = 'tests/golden/hashes.json' }) {
  if (!diff.moved) return null;
  const below = belowBase(engine, base);
  if (below) return `golden: ${file} moves a hash against ${base.label} (first: ${diff.moved}), but ${below}.`;
  const rel = releaseOf(base);
  if (cmpVersion(engine, rel.version, 2) > 0) return null;
  return `golden: ${file} moves a hash against ${base.label} (first: ${diff.moved}), but the engine's ` +
    `major.minor (${engine}) is not higher than the release's: ${rel.name}. A change that moves a golden hash needs a ` +
    `minor bump over the newest release (docs/VERSIONING.md): set version.lua and engine.json to ${bumpMinor(rel.version)}.`;
}

// The engine's generated tables (tune/*.lua whose header says `-- Generated at engine X.Y`,
// tune/fieldaim.lua): [{ file, minor }], sorted by file.
export function generatedTables(root) {
  const out = [];
  const dir = path.join(root, 'tune');
  for (const f of fs.readdirSync(dir).filter((f) => f.endsWith('.lua')).sort()) {
    const m = /^-- Generated at engine (\d+\.\d+)\b/m.exec(fs.readFileSync(path.join(dir, f), 'utf8'));
    if (m) out.push({ file: `tune/${f}`, minor: m[1] });
  }
  return out;
}

// A warning, or null: hashes moved (`moved`, diffCorpus's) at an engine whose major.minor is
// newer than a generated table's. The table measured the engine it was generated at; a change
// that moves hashes may change what it measured, so say so and name the tables. Not a failure:
// regenerating is itself a hash question for the person making the change.
export function staleTables({ engine, moved, tables }) {
  if (!moved) return null;
  const old = tables.filter((t) => cmpVersion(`${t.minor}.0`, `${minorOf(engine)}.0`, 2) < 0);
  if (!old.length) return null;
  return `golden: warning: hashes moved (first: ${moved}) at engine ${engine}, and ` +
    old.map((t) => `${t.file} was generated at engine ${t.minor}`).join(', ') +
    '. Check whether the change alters what it measured (its header says how it was made); regenerating it is a hash change of its own.';
}

export function bumpMinor(v) {
  const [a, b] = parseVersion(v);
  return `${a}.${b + 1}.0`;
}

function git(args, cwd) {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 1 << 26 }).trim();
  } catch { return null; }
}

// The newest v* tag (by version) reachable from commit `ref`: { tag, version }, or null when
// none is (no tags, or a shallow checkout whose history does not reach one).
export function newestRelease(ref, cwd) {
  const out = git(['tag', '--merged', ref, '--list', 'v*'], cwd);
  let best = null;
  for (const tag of (out || '').split('\n').map((t) => t.trim()).filter(Boolean)) {
    const v = tag.slice(1);
    if (!/^\d+\.\d+\.\d+$/.test(v)) continue;
    if (!best || cmpVersion(v, best.version) > 0) best = { tag, version: v };
  }
  return best;
}

// The base this change is made from, read from git at `cwd` (the repository root):
// { ref, label, version, released, corpus } (released: newestRelease of the base, or null;
// corpus null when the base has no corpus at `file`, tests/golden/hashes.json unless another
// is named), or { missing: why } when there is none. `env` is process.env or a stand-in.
export function readBase(cwd, env = process.env, file = 'tests/golden/hashes.json') {
  let ref = null, label = null;
  const given = (env.GOLDEN_BASE || '').trim();
  if (given) {
    ref = git(['rev-parse', '--verify', '--quiet', `${given}^{commit}`], cwd);
    if (!ref) return { error: `golden: GOLDEN_BASE is ${given}, which is not a commit here (in CI the checkout needs its history: fetch-depth 0)` };
    label = `${given} (${ref.slice(0, 7)})`;
  } else if (git(['rev-parse', '--verify', '--quiet', 'origin/main^{commit}'], cwd)) {
    ref = git(['merge-base', 'HEAD', 'origin/main'], cwd);
    if (ref) label = `the merge-base with origin/main (${ref.slice(0, 7)})`;
  }
  if (!ref) {
    const tag = git(['describe', '--tags', '--abbrev=0', '--match', 'v*', 'HEAD'], cwd);
    if (tag) { ref = git(['rev-parse', `${tag}^{commit}`], cwd); label = `tag ${tag}`; }
  }
  if (!ref) return { missing: 'no GOLDEN_BASE, no origin/main and no v* tag in this checkout' };
  const lua = git(['show', `${ref}:version.lua`], cwd);
  if (lua === null) return { missing: `${label} has no version.lua` };
  const text = git(['show', `${ref}:${file}`], cwd);
  return { ref, label, version: versionOfLua(lua), released: newestRelease(ref, cwd), corpus: text ? JSON.parse(text) : null };
}
