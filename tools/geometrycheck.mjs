// Run the study under the web math library from the engine root.
import {readFileSync} from 'node:fs';
import {createEngine} from '../tests/node/wasm.mjs';
import {bundleLua} from './bundle.mjs';
const [model, mode, flag, ...extra] = process.argv.slice(2);
if (!['control','rounded','development'].includes(model) ||
    !['groups','sweep','ticks','drive','contacts','player','flat','drops','spin','matches','terrain','resume','rulings'].includes(mode) ||
    (flag !== undefined && !(flag === '--held-out' && mode === 'drops') &&
      !(flag === '--paired' && mode === 'matches') &&
      !(flag === '--hundred' && mode === 'rulings') &&
      !(flag === '--legacy-masses' && mode === 'sweep' && model === 'development')) || extra.length) {
  throw Error('node tools/geometrycheck.mjs control|rounded|development groups|sweep|ticks|drive|contacts|player|flat|drops|spin|matches|terrain|resume|rulings [--held-out (drops) | --legacy-masses (development sweep) | --paired (matches) | --hundred (rulings)]');
}
const sources = bundleLua();
for (const name of ['tools/development-profile','tools/fieldaim','tests/fixtures/terrain-rest','tests/lua/session/helpers']) {
  sources[name] = readFileSync(name + '.lua','utf8');
}
const {lua} = await createEngine({sources});
try {
  const src = readFileSync('tools/geometrycheck.lua','utf8');
  const args = ['pointer',model,mode,flag].filter(Boolean).map(value => JSON.stringify(value));
  await lua.doString('local arg={' + args.join(',') + '}\n' + src.slice(src.indexOf('import "core/')));
} finally {
  lua.global.close();
}
