// Run the study under the web math library from the engine root.
import {readFileSync} from 'node:fs';
import {createEngine} from '../tests/node/wasm.mjs';
const [model, mode] = process.argv.slice(2);
if (!['control','rounded'].includes(model) || !['groups','sweep','player','flat','drops','matches','terrain'].includes(mode)) {
  throw Error('node tools/geometrycheck.mjs control|rounded groups|sweep|player|flat|drops|matches|terrain');
}
const {lua} = await createEngine();
try {
  if (mode === 'terrain') {
    await lua.doString('tw.body.tune.rounded = ' + Number(model === 'rounded') + '\n' +
      readFileSync('tests/fixtures/terrain-rest.lua','utf8'));
    console.log('All six Beach and Mars fixtures settled naturally.');
  } else {
    const src = readFileSync('tools/geometrycheck.lua','utf8');
    await lua.doString('local arg={"pointer","'+model+'","'+mode+'"}\n' + src.slice(src.indexOf('import "core/')));
  }
} finally {
  lua.global.close();
}
