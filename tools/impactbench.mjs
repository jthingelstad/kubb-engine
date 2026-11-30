// tools/impactbench.lua under wasmoon (pinned to 1.16.0, the web's Lua: the reference
// platform, docs/DETERMINISM.md), so the physics step is timed where the web runs it.
// The same file and arguments as the Lua tool; the engine's files are read from this
// checkout (loadfile and dofile over Node's fs), and the clock is performance.now (the
// tool takes a clock call's own cost off each step). A measuring tool: it changes nothing
// in the engine.
//
//   node tools/impactbench.mjs [--reps 4] [--jitter 4] [--core | --pieces] [--set world.islands=4] ...
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { performance } from 'node:perf_hooks';
import { LuaFactory } from 'wasmoon';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..');
const script = path.join(here, 'impactbench.lua');

const lua = await new LuaFactory().createEngine();
lua.global.set('__read', (p) => {
  const f = path.isAbsolute(p) ? p : path.join(repo, p);
  return fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : undefined;
});
lua.global.set('__now', () => performance.now() / 1000);
lua.global.set('__args', process.argv.slice(2).join('\u0001'));
lua.global.set('__script', script);
await lua.doString(`
function loadfile(p)
  local s = __read(p)
  if not s then return nil, "cannot open " .. p end
  return load(s, "@" .. p)
end
function dofile(p) return assert(loadfile(p))() end
os.clock = __now
arg = { [0] = __script }
for a in (__args .. "\\1"):gmatch("([^\\1]*)\\1") do if a ~= "" then arg[#arg + 1] = a end end
`);
await lua.doString(`dofile(__script)`);
