// Offline build only. Both hosts load the same source bytes. No vendor or
// release file is changed, and there is no runtime option in a saved match.
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { bundleLua, root } from './bundle.mjs';

const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const sha = text => createHash('sha256').update(text).digest('hex');

export function developmentSources({ field = false } = {}) {
  const sources = bundleLua();
  sources['tools/fieldaim'] = read('tools/fieldaim.lua');
  const profile = read('tools/development-profile.lua');
  sources['tune/pointer'] += `
-- Local development build. The touch tune also applies this tune.
local apply = tune.apply
function tune.apply()
    apply()
${profile.trimEnd().replace(/^/gm, '    ')}
end
`;
  if (field) sources['session/session'] += '\n' + read('tools/field-practice.lua');
  return sources;
}

function main() {
  const sources = developmentSources({ field: process.argv.includes('--field') });
  const dir = path.join(root, 'build', 'development');
  const manifest = JSON.parse(read('engine.json'));
  manifest.files = {};
  for (const [name, source] of Object.entries(sources)) {
    const file = path.join(dir, name + '.lua');
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, source);
    manifest.files[name + '.lua'] = sha(source);
  }
  const bundle = JSON.stringify(sources);
  manifest.bundle = { sha256: sha(bundle) };
  fs.writeFileSync(path.join(dir, 'engine.json'), JSON.stringify(manifest, null, 2) + '\n');
  fs.writeFileSync(path.join(dir, 'sources.json'), bundle);
  console.log('Offline development bundle', dir, manifest.bundle.sha256);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
