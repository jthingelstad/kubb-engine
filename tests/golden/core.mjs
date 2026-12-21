// The core's golden hashes (docs/DETERMINISM.md): tests/golden/coredrive.lua's matches, the
// core's defaults with no tune (what the Playdate plays, since it vendors core/ alone),
// played under wasmoon, the reference platform, with a hash after every throw. The main
// corpus (golden.mjs) plays through the session on the web's and the iPhone's tune; this one
// holds the other path to the same version rule (tests/golden/rule.mjs, docs/VERSIONING.md).
//   node tests/golden/core.mjs --check   fail unless they match core-hashes.json exactly, and
//                                        hold the version rule against the base
//   node tests/golden/core.mjs --write   rewrite core-hashes.json (`make golden`; refused
//                                        unless the version rule allows it)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { LuaFactory } from 'wasmoon';
import { bundleLua } from '../../tools/bundle.mjs';
import { compare } from './golden.mjs';
import { readBase, diffCorpus, writeDecision, baseError, corpusVersionError } from './rule.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..', '..');
const FILE = 'tests/golden/core-hashes.json';
const corpusPath = path.join(repo, FILE);

// The core alone and the driver, behind the same import shim a client uses; version.lua is
// loaded only for the engine's version, after the matches, so it can change nothing they do.
export async function playCore() {
  const sources = { ...bundleLua(), 'tests/golden/coredrive': fs.readFileSync(path.join(here, 'coredrive.lua'), 'utf8') };
  const lua = await new LuaFactory().createEngine();
  try {
    lua.global.set('__kubbSource', (name) => (Object.hasOwn(sources, name) ? sources[name] : undefined));
    const json = await lua.doString(`
      local imported = {}
      function import(name)
        name = name:gsub("%.lua$", "")
        if imported[name] then return nil end
        if not name:match("^core/") and name ~= "tests/golden/coredrive" and name ~= "version" then
          error("core golden: " .. name .. " is not the core", 2)
        end
        imported[name] = true
        local s = __kubbSource(name)
        if not s then error("import: no module " .. name, 2) end
        return assert(load(s, "@" .. name))()
      end
      import "tests/golden/coredrive"
      local out = {}
      for i, m in ipairs(tw.golden.core.matches()) do
        local r = tw.golden.core.play(m)
        out[i] = { name = r.name, start = r.start, actions = r.actions, winner = r.winner, turns = r.turns }
      end
      import "version"
      local function enc(v)
        local t = type(v)
        if t == "string" then return string.format("%q", v) end
        if t == "number" or t == "boolean" then return tostring(v) end
        if v[1] ~= nil or next(v) == nil then
          local parts = {}
          for i, x in ipairs(v) do parts[i] = enc(x) end
          return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys)
        local parts = {}
        for i, k in ipairs(keys) do parts[i] = string.format("%q", k) .. ":" .. enc(v[k]) end
        return "{" .. table.concat(parts, ",") .. "}"
      end
      return enc({ version = tw.engine.version, matches = out })`);
    const r = JSON.parse(json);
    return { version: r.version, tune: 'core', matches: r.matches };
  } finally {
    lua.global.close();
  }
}

function format(corpus) {
  const { matches, ...head } = corpus;
  const lines = Object.entries(head).map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)},`);
  const ms = matches.map((m) => {
    const { actions, ...rest } = m;
    const acts = actions.map((a) => `        ${JSON.stringify({ hash: a.hash, type: a.type })}`).join(',\n');
    return `    {\n      ${JSON.stringify(rest).slice(1, -1)},\n      "actions": [\n${acts}\n      ]\n    }`;
  });
  return `{\n${lines.join('\n')}\n  "matches": [\n${ms.join(',\n')}\n  ]\n}\n`;
}

async function main() {
  const mode = process.argv[2];
  const t0 = performance.now();
  const corpus = await playCore();
  const secs = ((performance.now() - t0) / 1000).toFixed(1);
  const total = corpus.matches.reduce((s, m) => s + m.actions.length, 0);
  const want = fs.existsSync(corpusPath) ? JSON.parse(fs.readFileSync(corpusPath, 'utf8')) : null;
  const base = readBase(repo, process.env, FILE);
  if (base.error) { console.error(base.error); process.exit(1); }
  if (mode === '--write') {
    if (base.missing) console.log(`golden core: notice: ${base.missing}`);
    // against the file it rewrites (as golden.mjs does): a corpus left from an experiment, or
    // none at all, is rewritten whatever the base holds; the base only sets the version rule
    const prior = want ?? { version: corpus.version, tune: 'core', matches: [] };
    const d = writeDecision({ engine: corpus.version, corpusVersion: prior.version, base: base.version ? base : null,
      diff: diffCorpus(prior, corpus), file: FILE });
    // what the engine plays is the base's own corpus again (an experiment reverted): restore it
    const fromBase = base.corpus ? diffCorpus(base.corpus, corpus) : null;
    if (d.refused && fromBase && !fromBase.moved && !fromBase.removed.length) {
      corpus.version = base.corpus.version;
      fs.writeFileSync(corpusPath, format(corpus));
      console.log(`golden core: ${FILE} differed from what the engine plays, which is ${base.label}'s corpus: restored it (${total} throws)`);
      return;
    }
    if (!d.write) {
      if (d.refused) { console.error(d.message.replace('`make golden`', '`make golden-core`')); process.exit(1); }
      console.log(d.message);
      return;
    }
    if (d.message) console.log(d.message);
    if (d.keepVersion && want) corpus.version = want.version;
    fs.writeFileSync(corpusPath, format(corpus));
    console.log(`golden core: wrote ${corpus.matches.length} matches, ${total} throws, version ${corpus.version} (${secs} s)`);
  } else if (mode === '--check') {
    if (!want) { console.error(`golden core: no ${FILE}; \`make golden-core\` writes it`); process.exit(1); }
    const tooNew = corpusVersionError(want.version, corpus.version, FILE);
    if (tooNew) { console.error(tooNew); process.exit(1); }
    const r = compare(want, corpus);
    if (r.first || r.actions !== r.agree) {
      console.error(`golden core: ${r.agree} of ${r.actions} throws agree; first difference: ${r.first}.\n` +
        'The core\'s defaults (what the Playdate plays) changed: that needs a minor version bump and `make golden-core` ' +
        '(docs/VERSIONING.md), decided on purpose.');
      process.exit(1);
    }
    if (r.result) { console.error(`golden core: match result differs: ${r.result}.`); process.exit(1); }
    console.log(`golden core: ${corpus.matches.length} matches, ${total} throws, every hash and result as recorded (${secs} s)`);
    if (base.missing) console.log(`golden core: notice: ${base.missing}, so the version rule against the base was not checked`);
    else if (!base.corpus) console.log(`golden core: notice: ${base.label} has no ${FILE}; the version rule against it was not checked`);
    else {
      const err = baseError({ engine: corpus.version, base, diff: diffCorpus(base.corpus, want), file: FILE });
      if (err) { console.error(err); process.exit(1); }
      console.log(`golden core: the version rule holds against ${base.label} (engine ${base.version} there, ${corpus.version} here)`);
    }
  } else {
    console.error('usage: node tests/golden/core.mjs --check | --write');
    process.exit(2);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main();
