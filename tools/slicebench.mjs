// tools/slicebench.lua under wasmoon (pinned to 1.16.0, the web's Lua: the reference platform,
// docs/DETERMINISM.md), so the sliced path is timed where the web runs it. The engine's
// files are read from this checkout; the host's clock (__kubbClock) is performance.now, as
// a client gives it. A measuring tool: it changes nothing in the engine.
//
//   node tools/slicebench.mjs [--faithful] [--reps 3] [--budgets 2,4,8] [--parts physics,session] [--only ...]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { performance } from 'node:perf_hooks';
import { LuaFactory } from 'wasmoon';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..');

const lua = await new LuaFactory().createEngine();
lua.global.set('__read', (p) => {
  const f = path.isAbsolute(p) ? p : path.join(repo, p);
  return fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : undefined;
});
lua.global.set('__kubbClock', () => performance.now());
lua.global.set('__now', () => performance.now() / 1000);
lua.global.set('__args', process.argv.slice(2).join('\u0001'));
lua.global.set('__here', here);
await lua.doString(`
function loadfile(p)
  local s = __read(p)
  if not s then return nil, "cannot open " .. p end
  return load(s, "@" .. p)
end
function dofile(p) return assert(loadfile(p))() end
local imported = {}
function import(name)
  name = name:gsub("%.lua$", "")
  if imported[name] then return nil end
  imported[name] = true
  return assert(loadfile(name .. ".lua"))()
end
os.clock = __now
arg = { [0] = __here .. "/slicebench.lua" }
for a in (__args .. "\\1"):gmatch("([^\\1]*)\\1") do if a ~= "" then arg[#arg + 1] = a end end
`);
await lua.doString(`dofile(__here .. "/slicebench.lua")`);
