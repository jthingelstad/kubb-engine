// The engine's linter and type checker (`make lint`, CI's `lint` job): finds the slips a test
// only finds by running the line. It fails on
//   - a global nobody defines (a misspelled local), anywhere;
//   - a field an engine module does not have, anywhere: tw.world.stpe(), plan.tune.aimHieght,
//     through `tw` or a local that names a module (`local plan = tw.plan`, `local t = plan.tune`),
//     and one written to a module's settings (plan.tune.aimHieght = 1) that the module never reads;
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
// throwingwood-playdate's tools/lint.mjs began as this one: a fix to what they share belongs in both.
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

// What each name stands for, at each place in a file's code: resolve(name, at) is the whole path
// (`tw.plan.tune`) when the declaration of that name in force at offset `at` is a local set to a
// plain path below `base` (`local plan <const> = tw.plan`, `local t = plan.tune`), and null when it
// is an argument, a loop's variable or a local set to anything else. A declaration holds to the
// end of its block, by Lua's own rule.
export function resolver(code, base) {
  const declared = new Map();
  const add = (name, at, to) => {
    const d = { at, to, end: Infinity };
    if (!declared.has(name)) declared.set(name, []);
    declared.get(name).push(d);
    blocks.at(-1).push(d);
  };
  const resolve = (name, at) => {
    if (name === base) return base;
    return (declared.get(name) ?? []).findLast((d) => d.at < at && at < d.end)?.to ?? null;
  };
  const names = (list) => list.split(',').map((n) => n.replace(/<\w+>/, '').trim()).filter(Boolean);
  const blocks = [[]];
  const close = (at) => { if (blocks.length > 1) for (const d of blocks.pop()) d.end = at; };
  // `until`'s condition still sees its block's locals: the end of the line it closes on, all brackets
  // shut and no operator left open
  const conditionEnd = (from) => {
    for (const m of code.slice(from).matchAll(/\n/g)) {
      const cond = code.slice(from, from + m.index);
      const open = (cond.match(/[({[]/g) ?? []).length - (cond.match(/[)}\]]/g) ?? []).length;
      const goesOn = /(?:\b(?:and|or|not)|[-+*/%^#<>=~.,&|:])\s*$/.test(cond) || !cond.trim()
        || /^\s*(?:(?:and|or)\b|[-+*/%^<>=~.&|:)])/.test(code.slice(from + m.index));
      if (open <= 0 && !goesOn) return from + m.index;
    }
    return code.length;
  };
  let loop = false;     // a `for` or `while` opened the block its `do` belongs to
  const tokens = /\blocal\s+function\s+(\w+)\s*\(([^)]*)\)|\bfunction\b[^(\n]*\(([^)]*)\)|\bfor\s+([\w\s,]+?)\s*(?:=|\bin\b)|\blocal\s+(\w+(?:[ \t]*<\w+>)?(?:\s*,\s*\w+(?:[ \t]*<\w+>)?)*)(?=([ \t]*=[ \t]*)?([^\n]*))|\b(while|do|if|elseif|else|repeat|until|end)\b/g;
  for (const m of code.matchAll(tokens)) {
    const after = m.index + m[0].length - 1;
    if (m[5] !== undefined) {
      // in force after its values are read: `local t = t.tune` reads the t before it
      const text = m[6] ? m[7] : '';
      const stop = text.search(/;|\b(?:function|return|local|if|for|while|repeat|do|end|break|goto)\b/);
      const read = stop < 0 ? text : text.slice(0, stop);
      const values = read.split(',').map((v) => v.trim());
      const to = names(m[5]).map((n, i) => {
        const v = (values[i] ?? '').match(/^([A-Za-z_]\w*)((?:\.\w+)*)$/);
        const from = v && resolve(v[1], m.index);
        return [n, from ? from + v[2] : null];
      });
      for (const [n, path] of to) add(n, after + (m[6] ?? '').length + read.trimEnd().length, path);
    } else if (m[2] !== undefined || m[3] !== undefined) {
      if (m[1]) add(m[1], m.index, null);
      blocks.push([]);
      for (const n of names(m[2] ?? m[3])) add(n, after, null);
    } else if (m[4] !== undefined) {
      blocks.push([]);
      loop = true;
      for (const n of names(m[4])) add(n, after, null);
    } else if (m[8] === 'do' && loop) loop = false;
    else {
      if (m[8] === 'until') close(conditionEnd(m.index + m[0].length));
      if (['elseif', 'else', 'end'].includes(m[8])) close(m.index);
      if (!['until', 'end'].includes(m[8])) blocks.push([]);
      if (m[8] === 'while') loop = true;
    }
  }
  return resolve;
}

// The whole path of the module's field at offset `at` (tw.a.b.<here>, plan.tune.<here>), or null
// when it is not read from a module.
export function modulePath(code, at, resolve) {
  const m = code.slice(Math.max(0, at - 200), at).match(/(?<![\w.:\])])([A-Za-z_]\w*)((?:\.\w+)*\.)$/);
  const from = m && resolve(m[1], at);
  return from ? from + m[2] + code.slice(at).match(/^\w*/)[0] : null;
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

// Does a module's own source read this setting (tw.drill.tune.measuredAim: does drill.lua, or a
// file in drill/)? One without a default is only known by that.
export function readsSetting(sources, whole) {
  const [module, , name] = whole.split('.').slice(-3);
  const read = new RegExp(`\\.${name}\\b(?!\\s*=(?!=))`);
  return Object.entries(sources).some(([f, src]) => new RegExp(`/${module}(\\.lua$|/)`).test(f) && read.test(codeOnly(src)));
}

// Which of the checker's findings are failures. `sources`: the engine's.
function failures(found, read, engine, sources) {
  const files = new Map();
  const at = (f) => {
    if (!files.has(f)) {
      const code = codeOnly(read(f));
      const starts = [0];
      for (const m of code.matchAll(/\n/g)) starts.push(m.index + 1);
      files.set(f, { code, starts, resolve: resolver(code, 'tw') });
    }
    return files.get(f);
  };
  return found.filter((d) => {
    if (d.code === 'undefined-global') return true;
    if (d.code === 'redundant-parameter') return engine(d.file);
    if (d.code !== 'undefined-field' && d.code !== 'inject-field') return false;
    const f = at(d.file);
    const whole = modulePath(f.code, f.starts[d.line - 1] + d.col, f.resolve);
    if (whole === null || d.code === 'undefined-field') return whole !== null;
    // written to a module's settings (tw.tune is the tune/ folder's table, not one of those)
    return /^tw\.\w.*\.tune\.\w+$/.test(whole) && !readsSetting(sources, whole);
  });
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

    const engine = Object.fromEntries(engineFiles().map((f) => [f, read(f)]));
    const planted = read(PLANTED);
    const want = planted.split('\n').flatMap((l, i) => (l.includes('-- PLANTED') ? [i + 1] : []));
    const got = new Set([
      ...failures(plantedFound, () => planted, () => true, engine).map((d) => d.line),
      ...unknownMethods({ [PLANTED]: planted }).map((d) => d.line),
    ]);
    const wrong = [...want.filter((l) => !got.has(l)).map((l) => `${PLANTED}:${l}: a planted mistake was not found`),
      ...[...got].filter((l) => !want.includes(l)).map((l) => `${PLANTED}:${l}: reported, and nothing is wrong there`)];

    const bad = [
      ...failures(found.filter((d) => d.file !== PLANTED), read, isEngine, engine),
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
