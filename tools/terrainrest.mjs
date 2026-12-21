// node tools/terrainrest.mjs [match seed (1038)] [first side (A)] [scene (beach)]
// Use --json after the scene for per-throw diagnostics. The completion reason
// is captured before the session can move or put back any pieces.
import fs from 'node:fs';
import { createEngine } from '../tests/node/wasm.mjs';

if (process.argv[2] === '--fixtures') {
  const engine = await createEngine();
  try {
    const cases = fs.readFileSync(new URL('../tests/fixtures/terrain-rest.lua', import.meta.url), 'utf8');
    await engine.lua.doString(cases);
    console.log('All six Beach and Mars fixtures settled naturally.');
  } finally {
    engine.lua.global.close();
  }
  process.exit(0);
}

const seed = Number(process.argv[2] ?? 1038);
const first = process.argv[3] ?? 'A';
if (!Number.isSafeInteger(seed) || !['A', 'B'].includes(first)) {
  throw new Error('Pass an integer match seed and first side A or B.');
}
const scene = process.argv[4] ?? 'beach';
const driver = fs.readFileSync(new URL('../tests/golden/drive.lua', import.meta.url), 'utf8');
const engine = await createEngine({ extra: { 'tests/golden/drive': driver } });
engine.lua.global.set('__seed', seed);
engine.lua.global.set('__first', first);
engine.lua.global.set('__scene', scene);
try {
  const json = await engine.lua.doString(`
    tw.web.session.useTune("pointer")
    local spec
    for _, m in ipairs(tw.golden.matches()) do if m.name == "m33-beach" then spec = m end end
    spec.opts.seed, spec.opts.first, spec.opts.maxTurns = __seed, __first, 40
    assert(tw.scenes.known(__scene), "unknown scene")
    local venue = tw.scenes.get(__scene)
    spec.opts.scene, spec.opts.surface, spec.opts.set = __scene, venue.surface, venue.set
    local count, caps, samples = 0, {}, {}
    local advance = tw.playback.advance
    tw.playback.advance = function(pb, ...)
      local was = pb.done
      local steps = advance(pb, ...)
      if pb.done and not was then
        count = count + 1
        local why = assert(pb.completion, "missing completion reason")
        assert(why == "rest" or why == "deadline", "unknown completion reason")
        samples[count] = { reason = why, kind = pb.w.projectile.kind,
          steps = pb.steps, seconds = pb.w.time, frames = pb.frames,
          contacts = pb.contactsMax, awake = pb.awakeMax }
        for _, b in ipairs(pb.w.bodies) do
          if b.awake then
            caps[#caps + 1] = { throw = count, id = b.id, time = pb.w.time,
              speed = math.sqrt(b.vx^2 + b.vy^2 + b.vz^2), spin = math.sqrt(b.wx^2 + b.wy^2 + b.wz^2) }
          end
        end
      end
      return steps
    end
    local result = tw.golden.playMatch(spec, 1/60, {})
    local throws = 0
    for _, a in ipairs(result.actions) do if a.type == "throw" then throws = throws + 1 end end
    assert(throws == count, "recordings and accepted throws disagree")
    return tw.web.json.encode { throws = throws, samples = samples, stillAwake = caps, hash = result.actions[#result.actions].hash }
  `);
  const result = JSON.parse(json);
  const byKind = {};
  let capped = 0;
  for (const sample of result.samples) {
    const group = byKind[sample.kind] ??= { rest: 0, deadline: 0, steps: 0, seconds: 0, maxSteps: 0 };
    group[sample.reason]++;
    if (sample.reason === 'deadline') capped++;
    group.steps += sample.steps;
    group.seconds += sample.seconds;
    group.maxSteps = Math.max(group.maxSteps, sample.steps);
  }
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ scene, seed, first, capped, byKind, ...result }));
  } else {
    console.log(`${scene} seed ${seed}, first ${first}: ${capped}/${result.throws} capped throws, final ${result.hash}`);
    console.table(byKind);
    if (capped) console.log(JSON.stringify(result.stillAwake));
  }
  if (capped) process.exitCode = 1;
} finally {
  engine.lua.global.close();
}
