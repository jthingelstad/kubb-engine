// Offline build only. Both hosts load the same source bytes. No vendor or
// release file is changed, and there is no runtime option in a saved match.
import {createHash} from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import {bundleLua,root} from './bundle.mjs';

const sources = bundleLua();
const dir = path.join(root,'build','development');
const sha = text => createHash('sha256').update(text).digest('hex');
const manifest = JSON.parse(fs.readFileSync(path.join(root,'engine.json'),'utf8'));
sources['tune/pointer'] += `
-- Local development build. The touch tune also applies this tune.
local apply = tune.apply
function tune.apply()
    apply()
    tw.plan.tune.flatHand = 1
    tw.body.tune.rounded = 1
    tw.world.tune.contactOnPressure = 1
    tw.web.throw.tune.fixedAimHeight = true
end
`;
if (process.argv.includes('--field')) {
  sources['session/session'] += '\n' + fs.readFileSync(path.join(root,'tools/field-practice.lua'),'utf8');
}
manifest.files = {};
for (const [name,source] of Object.entries(sources)) {
  const file = path.join(dir, name+'.lua');
  fs.mkdirSync(path.dirname(file),{recursive:true});
  fs.writeFileSync(file,source);
  manifest.files[name+'.lua'] = sha(source);
}
const bundle = JSON.stringify(sources);
manifest.bundle = {sha256:sha(bundle)};
fs.writeFileSync(path.join(dir,'engine.json'),JSON.stringify(manifest,null,2)+'\n');
fs.writeFileSync(path.join(dir,'sources.json'),bundle);
console.log('Offline development bundle',dir,manifest.bundle.sha256);
