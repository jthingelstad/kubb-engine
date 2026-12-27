// engine.json: the engine's name and version, where its parts came from, a sha256 for
// every engine Lua file (core/, pitch/, session/, tune/ and version.lua, keyed by their path
// from the repository root) and the sha256 of the bundle tools/bundle.mjs writes.
// Clients vendor a tagged release byte for byte and check their copy against these.
// Since 3.3.1 also `calls`: every method kubbCall answers, { name, namespace?, since }
// (tools/calls.mjs), which only grows within a major. Since 4.0.0 `modes`: the game modes in the
// bundle, { id, rev, preview, games? [{ id, version }] } (docs/MODES.md).
//   node tools/manifest.mjs write   rewrite the hashes and the calls (name, version, sources and
//                                   each listed call's since kept; a new call's since is the version)
//   node tools/manifest.mjs check   fail if a file, the bundle, version.lua or the calls disagree, if
//                                   a call of the base or its release is gone within a major, or if
//                                   the version is above that release's and CHANGELOG.md or
//                                   docs/CLIENTS.md has no section for it (releaseNotes)
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { root, engineFiles, bundleText } from './bundle.mjs';
import { listCalls, listModes, tooEarly, withSince, callsRule, baseManifests } from './calls.mjs';
import { cmpVersion } from '../tests/golden/rule.mjs';
import { builtFrom as cHash } from './native/built-from.mjs';
import { builtFrom, ENGINE } from '../native/web/runtime.mjs';

const manifestPath = path.join(root, 'engine.json');
const sha = (f) => createHash('sha256').update(fs.readFileSync(path.join(root, f))).digest('hex');
const hashes = () => Object.fromEntries(engineFiles().map((f) => [f, sha(f)]));
// The physics in C (docs/NATIVE.md): a client that builds it takes these too.
const WEB = ['native/web/kubb.wasm', 'native/web/runtime.d.mts', 'native/web/runtime.mjs'];
const nativeHashes = () => Object.fromEntries([...fs.readdirSync(path.join(root, 'native')).filter((f) => /^phys.*\.[ch]$/.test(f)).sort().map((f) => `native/${f}`), ...WEB].map((f) => [f, sha(f)]));
const read = () => JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const luaVersion = () => {
  const m = fs.readFileSync(path.join(root, 'version.lua'), 'utf8').match(/local VERSION <const> = "([^"]+)"/);
  return m && m[1];
};

// The release gate: a version above the newest release the base contains needs its notes,
// a `## X.Y.Z` section in CHANGELOG.md and in docs/CLIENTS.md (AGENTS.md "Versions"). Returns
// the problems, [] when the version is no newer or both sections are there.
export function releaseNotes(version, released, read = (f) => fs.readFileSync(path.join(root, f), 'utf8')) {
  if (!released || cmpVersion(version, released) <= 0) return [];
  const esc = version.replace(/\./g, '\\.');
  const bad = [];
  if (!new RegExp(`^## ${esc}( \\(|\\s*$)`, 'm').test(read('CHANGELOG.md'))) {
    bad.push(`CHANGELOG.md has no "## ${version} (date)" section; ${version} is above the newest release, ${released}`);
  }
  if (!new RegExp(`^## ${esc}\\s*$`, 'm').test(read('docs/CLIENTS.md'))) {
    bad.push(`docs/CLIENTS.md has no "## ${version}" section saying what a client does to take it (nothing, if so)`);
  }
  return bad;
}

async function main(mode) {
  if (mode === 'write') {
    const m = read();
    m.files = hashes();
    m.native = nativeHashes();
    m.bundle = { sha256: bundleText().sha256 };
    m.calls = withSince(await listCalls(), m.calls, m.version);
    m.modes = await listModes();
    fs.writeFileSync(manifestPath, JSON.stringify(m, null, 2) + '\n');
    console.log(`engine.json: ${Object.keys(m.files).length} files hashed, bundle ${m.bundle.sha256}, ${m.calls.length} calls`);
  } else if (mode === 'check') {
    const m = read();
    const want = m.files || {};
    const have = hashes();
    const bad = [];
    for (const f of Object.keys(want)) if (!(f in have)) bad.push(`${f} is in engine.json but not in the engine`);
    for (const f of Object.keys(have)) {
      if (!(f in want)) bad.push(`${f} is in the engine but not in engine.json`);
      else if (want[f] !== have[f]) bad.push(`${f} does not match its hash`);
    }
    if (JSON.stringify(m.native) !== JSON.stringify(nativeHashes())) bad.push('native/ does not match its hashes');
    if (builtFrom(new WebAssembly.Module(fs.readFileSync(path.join(root, WEB[0])))) !== cHash()) {
      bad.push(`${WEB[0]} was built from other C: run tools/native/web.sh`);
    }
    if (ENGINE !== m.version) bad.push(`native/web/runtime.mjs says ENGINE ${ENGINE}, engine.json ${m.version}`);
    if (!m.bundle || m.bundle.sha256 !== bundleText().sha256) bad.push('the bundle does not match its hash');
    if (luaVersion() !== m.version) bad.push(`version.lua says ${luaVersion()}, engine.json ${m.version}`);
    if (!/^\d+\.\d+\.\d+$/.test(m.version || '')) bad.push(`version ${m.version} is not major.minor.patch`);
    const modes = await listModes();
    if (JSON.stringify(m.modes) !== JSON.stringify(modes)) {
      bad.push(`the game modes are ${JSON.stringify(modes)}, engine.json has ${JSON.stringify(m.modes)}`);
    }
    // the calls: the engine's own list, each with a since no newer than the engine
    const listed = await listCalls();
    const calls = Array.isArray(m.calls) ? m.calls : [];
    const named = (c) => `${c.name}${c.namespace ? ` (${c.namespace})` : ''}`;
    const inJson = new Set(calls.map(named));
    const inEngine = new Set(listed.map(named));
    for (const c of listed) if (!inJson.has(named(c))) bad.push(`the call ${c.name} is in the engine but not in engine.json's calls`);
    for (const c of calls) {
      if (!inEngine.has(named(c))) bad.push(`the call ${c.name} is in engine.json's calls but the engine does not answer it`);
      if (!/^\d+\.\d+\.\d+$/.test(c.since || '') || (/^\d+\.\d+\.\d+$/.test(m.version || '') && cmpVersion(c.since, m.version) > 0)) {
        bad.push(`the call ${c.name}: since ${c.since} is not a version at or before ${m.version}`);
      }
    }
    if (bad.length) {
      console.error('engine.json does not match the engine (run node tools/manifest.mjs write if the change is intended):\n  ' + bad.join('\n  '));
      process.exit(1);
    }
    console.log(`engine.json matches the engine (${m.name} ${m.version}, ${Object.keys(have).length} files, the bundle and ${calls.length} calls)`);
    // the calls only grow within a major, against the base and the release it contains
    const { base, release, missing } = baseManifests();
    if (missing) console.log(`engine.json: notice: ${missing}, so the calls were not compared with a base`);
    const rule = calls.filter((c) => tooEarly(c, release))
      .map((c) => `${c.name}: since ${c.since}, but ${release.label} (${release.version}) does not answer it`);
    for (const there of [release, base]) {
      if (!there) continue;
      if (!Array.isArray(there.calls)) { console.log(`engine.json: notice: ${there.label} lists no calls (before 3.3.1); not compared`); continue; }
      const problems = callsRule({ version: m.version, calls }, there, release);
      rule.push(...problems);
      if (!problems.length) console.log(`engine.json: every call of ${there.label} (${there.version}, ${there.calls.length}) is here, its since kept`);
    }
    if (rule.length) {
      console.error('engine.json: the calls only grow within a major (tools/calls.mjs, docs/VERSIONING.md):\n  ' + [...new Set(rule)].join('\n  '));
      process.exit(1);
    }
    if (!release) console.log('engine.json: notice: no release tag reachable from the base, so the release notes were not required');
    else {
      const notes = releaseNotes(m.version, release.version);
      if (notes.length) {
        console.error('engine.json: a version above the newest release needs its notes:\n  ' + notes.join('\n  '));
        process.exit(1);
      }
      if (cmpVersion(m.version, release.version) > 0) console.log(`engine.json: ${m.version} is above ${release.label}, and CHANGELOG.md and docs/CLIENTS.md have its sections`);
    }
  } else {
    console.error('usage: node tools/manifest.mjs write | check');
    process.exit(2);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main(process.argv[2]);
