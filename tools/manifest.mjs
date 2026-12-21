// engine.json: the engine's name and version, where its parts came from, a sha256 for
// every engine Lua file (core/, pitch/, session/, tune/ and version.lua, keyed by their path
// from the repository root) and the sha256 of the bundle tools/bundle.mjs writes.
// Clients vendor a tagged release byte for byte and check their copy against these.
// Since 3.3.1 also `calls`: every method kubbCall answers, { name, namespace?, since }
// (tools/calls.mjs), which only grows within a major.
//   node tools/manifest.mjs write   rewrite the hashes and the calls (name, version, sources and
//                                   each listed call's since kept; a new call's since is the version)
//   node tools/manifest.mjs check   fail if a file, the bundle, version.lua or the calls disagree, or
//                                   a call of the base or its release is gone within a major
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { root, engineFiles, bundleText } from './bundle.mjs';
import { listCalls, withSince, callsRule, baseManifests } from './calls.mjs';
import { cmpVersion } from '../tests/golden/rule.mjs';

const manifestPath = path.join(root, 'engine.json');
const sha = (f) => createHash('sha256').update(fs.readFileSync(path.join(root, f))).digest('hex');
const hashes = () => Object.fromEntries(engineFiles().map((f) => [f, sha(f)]));
const read = () => JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const luaVersion = () => {
  const m = fs.readFileSync(path.join(root, 'version.lua'), 'utf8').match(/local VERSION <const> = "([^"]+)"/);
  return m && m[1];
};

const mode = process.argv[2];
if (mode === 'write') {
  const m = read();
  m.files = hashes();
  m.bundle = { sha256: bundleText().sha256 };
  m.calls = withSince(await listCalls(), m.calls, m.version);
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
  if (!m.bundle || m.bundle.sha256 !== bundleText().sha256) bad.push('the bundle does not match its hash');
  if (luaVersion() !== m.version) bad.push(`version.lua says ${luaVersion()}, engine.json ${m.version}`);
  if (!/^\d+\.\d+\.\d+$/.test(m.version || '')) bad.push(`version ${m.version} is not major.minor.patch`);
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
  const rule = [];
  for (const there of [release, base]) {
    if (!there) continue;
    if (!Array.isArray(there.calls)) { console.log(`engine.json: notice: ${there.label} lists no calls (before 3.3.1); not compared`); continue; }
    const problems = callsRule({ version: m.version, calls }, there);
    rule.push(...problems);
    if (!problems.length) console.log(`engine.json: every call of ${there.label} (${there.version}, ${there.calls.length}) is here, its since kept`);
  }
  if (rule.length) {
    console.error('engine.json: the calls only grow within a major (tools/calls.mjs, docs/VERSIONING.md):\n  ' + [...new Set(rule)].join('\n  '));
    process.exit(1);
  }
} else {
  console.error('usage: node tools/manifest.mjs write | check');
  process.exit(2);
}
