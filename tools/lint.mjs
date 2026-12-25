// The engine's linter and type checker (`make lint`, CI's `lint` job): finds the slips a test
// only finds by running the line. It fails on
//   - a global nobody defines (a misspelled local), anywhere;
//   - a field an engine module does not have, anywhere: tw.world.stpe(), plan.tune.aimHieght,
//     through `tw` or a local that names a module (`local plan = tw.plan`);
//   - more arguments than an engine function takes, in the engine's own files;
//   - a method no file defines (self:togoPrepair()), in the engine's own files.
// lua-language-server does the first three, on types tools/types.lua makes from the loaded
// engine; the last is worked out here. What it cannot know (a value that may be nil, the
// fields of a game's own tables) it does not report, so a finding is worth reading. Where a
// line means it, `---@diagnostic disable-line: undefined-field` says so.
//
//   node tools/lint.mjs            fail on any of these
//   node tools/lint.mjs --unused   also list locals nothing uses (never a failure)
//
// Each run also checks tests/fixtures/lint/planted.lua, whose mistakes are written on
// purpose, and fails unless every one is found: a checker that sees nothing must not pass.
// Needs lua-language-server (docs/AGENT-REFERENCE.md "The linter"); $LUA_LS names another copy.
import { execFile, execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { DIRS, TOP, engineFiles, root } from './bundle.mjs';

const LUA = process.env.LUA || 'lua5.4';
const LUA_LS = process.env.LUA_LS || 'lua-language-server';
const PLANTED = 'tests/fixtures/lint/planted.lua';
const isEngine = (f) => TOP.includes(f) || DIRS.includes(f.split('/')[0]);

// Lua source with every comment and every string's text blanked, line breaks kept.
export function codeOnly(src) {
  const blank = (s) => s.replace(/[^\n]/g, ' ');
  return src.replace(/--\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|\[(=*)\[[\s\S]*?\]\2\]|"(?:\\[\s\S]|[^"\\\n])*"|'(?:\\[\s\S]|[^'\\\n])*'/g,
    (s) => (s.startsWith('--') ? blank(s) : s[0] + blank(s.slice(1, -1)) + s.at(-1)));
}

// The names that stand for an engine module in a file: `tw`, and each local set to a plain
// tw.<path>.
export function moduleNames(code) {
  const names = new Set(['tw']);
  for (const m of code.matchAll(/\blocal ([\w, \t]+?)[ \t]*=[ \t]*(tw\.[^\n]*)/g)) {
    const values = m[2].split(',').map((v) => v.trim());
    m[1].split(',').forEach((n, i) => {
      if (/^tw(\.\w+)+$/.test(values[i] ?? '')) names.add(n.trim());
    });
  }
  return names;
}

// Is the field at column `col` of `line` read from a module: tw.a.b.<here>, plan.tune.<here>?
export function onModule(line, col, modules) {
  const m = line.slice(0, col).match(/(?<![\w.:\])])([A-Za-z_]\w*)(?:\.\w+)*\.$/);
  return Boolean(m && modules.has(m[1]));
}

const STRING_METHODS = ['byte', 'find', 'format', 'gmatch', 'gsub', 'len', 'lower', 'match', 'rep', 'reverse', 'sub', 'upper'];

// Method calls whose name no file gives to anything: [{ file, line, name }]. sources: { file: text }.
export function unknownMethods(sources) {
  const known = new Set(STRING_METHODS);
  const code = Object.entries(sources).map(([file, src]) => [file, codeOnly(src)]);
  for (const [, c] of code) {
    for (const m of c.matchAll(/\bfunction\s+[\w.]+[.:](\w+)\s*\(|[.{,;\s](\w+)\s*=(?!=)/g)) known.add(m[1] ?? m[2]);
  }
  const out = [];
  for (const [file, c] of code) {
    for (const m of c.matchAll(/(?<!:):(\w+)\s*[({"'[]/g)) {
      if (!known.has(m[1])) out.push({ file, line: c.slice(0, m.index).split('\n').length, name: m[1] });
    }
  }
  return out;
}

function checker(folder, level, configFile) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'kubb-lint-'));
  const out = path.join(tmp, 'found.json');
  const args = ['--check', folder, `--checklevel=${level}`, '--configpath', configFile,
    '--logpath', tmp, '--check_out_path', out];
  return new Promise((resolve, reject) => {
    execFile(LUA_LS, args, { maxBuffer: 1 << 28 }, (err, stdout) => {
      try {
        if (err?.code === 'ENOENT') throw new Error(`${LUA_LS} is not installed (docs/AGENT-REFERENCE.md "The linter")`);
        // it exits 1 when it finds something; with no findings it may write no file
        if (!/Diagnosis complete/.test(stdout)) throw new Error(`${LUA_LS} did not finish:\n${stdout.slice(-2000)}${err ?? ''}`);
        const found = fs.existsSync(out) ? JSON.parse(fs.readFileSync(out, 'utf8')) : {};
        resolve(Object.entries(found).flatMap(([uri, list]) => list.map((d) => ({
          file: path.relative(fs.realpathSync(folder), fs.realpathSync(fileURLToPath(uri))).split(path.sep).join('/'),
          line: d.range.start.line + 1, col: d.range.start.character,
          code: d.code, message: d.message.split('\n')[0],
        }))));
      } catch (e) { reject(e); } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
    });
  });
}

// Which of the checker's findings are failures.
function failures(found, read, engine) {
  const files = new Map();
  const at = (f) => {
    if (!files.has(f)) {
      const text = read(f);
      files.set(f, { lines: text.split('\n'), modules: moduleNames(codeOnly(text)) });
    }
    return files.get(f);
  };
  return found.filter((d) => d.code === 'undefined-global'
    || (d.code === 'redundant-parameter' && engine(d.file))
    || (d.code === 'undefined-field' && onModule(at(d.file).lines[d.line - 1], d.col, at(d.file).modules)));
}

const show = (d) => `${d.file}:${d.line}: ${d.message}`;

async function main(argv) {
  const typesDir = path.join(root, 'build/lua-types');
  fs.mkdirSync(typesDir, { recursive: true });
  const types = execFileSync(LUA, ['tools/types.lua', ...engineFiles()], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26 });
  fs.writeFileSync(path.join(typesDir, 'tw.lua'), types);

  // absolute paths, so the planted file's folder is held to the same settings
  const config = JSON.parse(fs.readFileSync(path.join(root, '.luarc.json'), 'utf8'));
  config['workspace.library'] = [typesDir];
  const work = fs.mkdtempSync(path.join(os.tmpdir(), 'kubb-lint-work-'));
  try {
    const configFile = path.join(work, 'config.json');
    fs.writeFileSync(configFile, JSON.stringify(config));
    const plantedDir = path.join(work, 'planted');
    fs.mkdirSync(plantedDir);
    fs.copyFileSync(path.join(root, PLANTED), path.join(plantedDir, 'planted.lua'));
    const unused = argv.includes('--unused');
    const [found, plantedFound] = await Promise.all([
      checker(root, unused ? 'Hint' : 'Information', configFile),
      checker(plantedDir, 'Information', configFile),
    ]);
    const read = (f) => fs.readFileSync(path.join(root, f), 'utf8');

    const planted = read(PLANTED);
    const want = planted.split('\n').flatMap((l, i) => (l.includes('-- PLANTED') ? [i + 1] : []));
    const got = new Set([
      ...failures(plantedFound, () => planted, () => true).map((d) => d.line),
      ...unknownMethods({ [PLANTED]: planted }).map((d) => d.line),
    ]);
    const wrong = [...want.filter((l) => !got.has(l)).map((l) => `${PLANTED}:${l}: a planted mistake was not found`),
      ...[...got].filter((l) => !want.includes(l)).map((l) => `${PLANTED}:${l}: reported, and nothing is wrong there`)];

    const engine = Object.fromEntries(engineFiles().map((f) => [f, read(f)]));
    const bad = [
      ...failures(found.filter((d) => d.file !== PLANTED), read, isEngine),
      ...unknownMethods(engine).map((d) => ({ ...d, message: `No file defines a method \`${d.name}\`.` })),
    ];
    if (unused) for (const d of found.filter((x) => x.code === 'unused-local' && x.file !== PLANTED)) console.log(`unused  ${show(d)}`);
    for (const l of [...wrong, ...bad.map(show)]) console.error(l);
    const count = wrong.length + bad.length;
    console.log(count ? `lint: ${count} to fix`
      : `lint: ${Object.keys(engine).length} engine files, the tests and the tools are clean; all ${want.length} planted mistakes found`);
    return count ? 1 : 0;
  } finally {
    fs.rmSync(work, { recursive: true, force: true });
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href) {
  process.exitCode = await main(process.argv.slice(2)).catch((e) => { console.error(`lint: ${e.message}`); return 2; });
}
