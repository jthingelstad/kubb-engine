// Run the existing marker calibration in the browser's reference Lua runtime.
// From the engine checkout: node tools/courtaim.mjs grass (or check night).
import fs from 'node:fs/promises';
import { LuaFactory } from 'wasmoon';
import { bundleLua } from './bundle.mjs';

const factory = new LuaFactory();
for (const [name, source] of Object.entries(bundleLua())) {
  if (name.startsWith('core/') || name.startsWith('tune/')) {
    await factory.mountFile(name + '.lua', source);
  }
}
for (const name of ['pieces.lua', 'courtaim.lua']) {
  await factory.mountFile('tools/' + name, await fs.readFile(new URL(name, import.meta.url), 'utf8'));
}
const lua = await factory.createEngine();
try {
  lua.global.set('aimArgs', process.argv.slice(2).join(' '));
  await lua.doString(`
    arg = { [0] = 'tools/courtaim.lua' }
    for a in aimArgs:gmatch('%S+') do arg[#arg + 1] = a end
    dofile(arg[0])
  `);
} finally {
  lua.global.close();
}
