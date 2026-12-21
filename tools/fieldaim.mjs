// Build the development-only rest estimate from independent raw launches.
// Only the marker planner reads it. Never fit to scores or to a desired stop.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const dir = process.argv[2];
const spins = [0, 5.5, 11, 16.5, 22, 44, 66];
const lofts = [7, 17, 26, 32, 37, 42, 47, 52, 57];
const array = values => '{ ' + values.join(', ') + ' }';

function grid(name, samples, count) {
  const files = readdirSync(dir).filter(file => new RegExp('^' + name + '-[0-9]+$').test(file));
  const rows = new Map();
  const carries = new Set();
  for (const file of files.sort()) {
    for (const line of readFileSync(join(dir, file), 'utf8').trim().split('\n')) {
      const values = line.split(' ').map(Number);
      assert.ok(values.length === 5 && values.every(Number.isFinite), file);
      const [spin, loft, range, forward, lateral] = values;
      carries.add(range);
      const key = [Math.abs(spin), loft, range].join('/');
      const row = rows.get(key) ?? { left: 0, right: 0, slide: 0, roll: 0 };
      // In still air the reflected launch has the same forward motion and
      // opposite lateral motion. Sample both ways to reduce sampling noise.
      if (spin < 0) row.left++; else row.right++;
      row.slide += forward;
      row.roll += Math.sign(spin) * lateral;
      rows.set(key, row);
    }
  }
  const ranges = [...carries].sort((a,b) => a-b);
  assert.equal(ranges.length, count, name);
  assert.equal(rows.size, spins.length * lofts.length * ranges.length, name);
  for (const [key,row] of rows) {
    assert.equal(row.left, key.startsWith('0/') ? 0 : samples, name + ' left ' + key);
    assert.equal(row.right, samples, name + ' right ' + key);
  }
  return { rows, ranges };
}

const data = [];
function put(line) { data.push(line); }
// The header names the engine minor it was generated at (the golden check warns when
// hashes move at a later minor: tests/golden/rule.mjs staleTables), the command and the seeds.
const version = /VERSION\s*<const>\s*=\s*"(\d+)\.(\d+)\.\d+"/.exec(readFileSync(new URL('../version.lua', import.meta.url), 'utf8'));
assert.ok(version, 'no version in version.lua');
put(`-- Generated at engine ${version[1]}.${version[2]} (${new Date().toISOString().slice(0, 10)}) by tools/calibrate-drills.lua and tools/fieldaim.mjs:`);
put('--   lua5.4 tools/calibrate-drills.lua <surface> <k> <n> > <dir>/<surface>-<k>, for worker k of n,');
put('--   each surface (sand, snow, grid, foam, regolith; `detail` for grass), then');
put('--   node tools/fieldaim.mjs <dir> > tune/fieldaim.lua');
put('-- Pitch seeds 31000 + i (32000 + i on grass), 32 launches a cell (12 on grass).');
put('-- Columns give meters beyond carry and to the right, in the launch frame.');
put('-- Spins are planned magnitudes before the neutral wrist mapping.');
put('tw.tune.fieldaim = { bySurface = {');
for (const surface of ['grass', 'sand', 'snow', 'grid', 'foam', 'regolith']) {
  const fine = surface === 'grass';
  const {rows, ranges} = fine ? grid('detail',12,38) : grid(surface,32,8);
  put('\t' + surface + ' = {');
  put('\t\tslideSpins = ' + array(spins) + ',');
  put('\t\tslideR = ' + array(ranges) + ',');
  put('\t\tslideLofts = ' + array(lofts) + ',');
  for (const axis of ['slide', 'roll']) {
    put('\t\t' + axis + ' = { ' + surface + ' = {');
    for (const spin of spins) {
      put('\t\t\t{ -- ' + spin);
      for (const loft of lofts) {
        const values = ranges.map(range => {
          const row = rows.get([spin, loft, range].join('/'));
          return row[axis] / (row.right + row.left);
        });
        // Keep the local means on grass where changes of contact face
        // are resolved. On coarser surfaces blend each interior mean with
        // its neighbors, preserving the endpoints and any linear trend.
        const smooth = values.map((value, i) => {
          if (!fine && i > 0 && i < values.length - 1) {
            const f = (ranges[i] - ranges[i - 1]) / (ranges[i + 1] - ranges[i - 1]);
            value = 0.5 * (value + (1 - f) * values[i - 1] + f * values[i + 1]);
          }
          return Math.abs(value) < 0.0005 ? '0' : value.toFixed(3);
        });
        put('\t\t\t\t' + array(smooth) + ',');
      }
      put('\t\t\t},');
    }
    put('\t\t} },');
  }
  put('\t},');
}
put('} }');
console.log(data.join('\n'));
