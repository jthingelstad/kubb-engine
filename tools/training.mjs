// The training drills' evidence (docs/TRAINING.md "The evidence"): plays every answer of every
// call and writes training/evidence.lua. Run it (`make training`) when a head drill's set-up
// changes and with every new major.minor, since the physics or the computer may have moved;
// tests/lua/session/test_training.lua fails until it has been.
//   node tools/training.mjs [--turns 80] [--jobs 4] [--out training/evidence.lua] [--only <drill>.<step>.<choice>]
import { execFile } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { createEngine } from '../tests/node/wasm.mjs';
import { root } from './bundle.mjs';

const self = fileURLToPath(import.meta.url);
const opt = { turns: 80, jobs: 4, out: 'training/evidence.lua', only: null, one: null };
for (let i = 2; i < process.argv.length; i += 2) {
  const k = process.argv[i].slice(2);
  if (!(k in opt) || process.argv[i + 1] === undefined) throw new Error(`unknown argument ${process.argv[i]}`);
  opt[k] = ['turns', 'jobs'].includes(k) ? Number(process.argv[i + 1]) : process.argv[i + 1];
}

const engine = () => createEngine({ extra: { 'tools/training': fs.readFileSync(path.join(root, 'tools/training.lua'), 'utf8') } });

if (opt.one) {
  const e = await engine();
  e.call('useTune', { name: 'pointer' });
  const [id, step, choice] = opt.one.split('.');
  console.log(await e.lua.doString(`return trainingEvidence("${id}", "${step}", "${choice}", ${opt.turns})`));
  process.exit(0);
}

const e = await engine();
const list = JSON.parse(await e.lua.doString(`
  local out = {}
  for _, d in ipairs(tw.training.list) do for _, st in ipairs(tw.training.STEPS) do for _, c in ipairs(d.choices or {}) do
    out[#out + 1] = d.id .. "." .. st .. "." .. c.id
  end end end
  return tw.web.json.encode(out)`)).filter((k) => !opt.only || k === opt.only);
const { match } = e.call('engineVersion');
const signature = await e.lua.doString('return tw.training.signature()');

const got = {};
const queue = [...list];
const run = promisify(execFile);
await Promise.all(Array.from({ length: opt.jobs }, async () => {
  for (let k; (k = queue.shift());) {
    const { stdout } = await run(process.execPath, [self, '--one', k, '--turns', String(opt.turns)], { maxBuffer: 1 << 24 });
    const r = (got[k] = JSON.parse(stdout));
    console.log(`${k.padEnd(24)} batons ${r.batons.toFixed(2)} +- ${r.ci.toFixed(2)} | first takes ${r.takes.toFixed(2)} | shows ${r.shows} | king early ${r.king} of ${opt.turns}`);
  }
}));
if (opt.only) process.exit(0);

const num = (v) => (Number.isInteger(v) ? String(v) : String(v));
const lua = (v) => (typeof v === 'object' ? `{ ${Object.keys(v).sort().map((k) => `${k} = ${lua(v[k])}`).join(', ')} }`
  : typeof v === 'string' ? JSON.stringify(v) : typeof v === 'number' ? num(v) : String(v));
let out = `-- What each answer to a training call is worth, measured (docs/TRAINING.md "The evidence").
-- Written by \`make training\` (tools/training.mjs); never edited by hand. batons: the mean a Pro
-- team took to clear, 7 when it did not, +- ci (95%), over \`turns\` seeded turns; takes: kubbs the
-- first baton took; shows: what the baton kept for WATCH takes, the commonest first baton.
import "core/tw"
tw.training = tw.training or {}
tw.training.evidence = {
	match = "${match}", signature = "${signature}",
	drills = {
`;
const drills = {};
for (const k of list) {
  const [id, step, choice] = k.split('.');
  ((drills[id] ??= {})[step] ??= {})[choice] = got[k];
}
for (const [id, steps] of Object.entries(drills)) {
  out += `\t\t${id} = {\n`;
  for (const [step, choices] of Object.entries(steps)) {
    out += `\t\t\t${step} = {\n`;
    for (const [choice, r] of Object.entries(choices)) {
      out += `\t\t\t\t${choice} = { batons = ${r.batons.toFixed(2)}, ci = ${r.ci.toFixed(2)}, takes = ${r.takes.toFixed(2)}, turns = ${r.turns}, shows = ${r.shows},\n`
        + `\t\t\t\t\taim = ${lua(r.aim)},\n\t\t\t\t\tlaunch = ${lua(r.launch)} },\n`;
    }
    out += '\t\t\t},\n';
  }
  out += '\t\t},\n';
}
fs.writeFileSync(path.resolve(root, opt.out), `${out}\t},\n}\n`);
console.log(`training: ${list.length} answers -> ${opt.out}`);
