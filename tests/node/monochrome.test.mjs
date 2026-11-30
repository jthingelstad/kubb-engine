// The trial uses the core's simpler pieces only in Black & White. Keep one
// default world alive while stepping the other to catch a global tune leak.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createEngine } from './wasm.mjs';

const prepare = `
  local W = tw.world
  function trialWorld(scene, surface)
    local w = W.new{scene=scene, surface=surface, stakes=false, fixtures=false,
      pieces={{id="target", kind="kubb", x=.12, y=4}}}
    local b = W.launchBaton(w,.1,0,.005,14,8.1,31,3,"baton")
    return w, b
  end
  function testRecord(w)
    local b, k = w.byId.baton, w.byId.target
    return tw.web.json.encode({t=w.time, throw={b.x,b.y,b.z,b.qw,b.qx,b.qy,b.qz,b.m,b.rim,b.dragK},
      target={k.x,k.y,k.z,k.qw,k.qx,k.qy,k.qz,k.m,k.bevel,k.toppled}})
  end
`;

test('Black & White uses the core set on each surface while a Park throw keeps its own set', async () => {
  const simple = await createEngine(), trial = await createEngine(), ordinary = await createEngine();
  try {
    trial.call('useTune', { name: 'monochrome' });
    ordinary.call('useTune', { name: 'pointer' });
    for (const e of [simple,trial,ordinary]) await e.lua.doString(prepare);
    for (const surface of ['grass','sand','snow']) {
      for (const e of [simple,trial,ordinary]) e.lua.global.set('surface', surface);
      const refs = await Promise.all([simple, ordinary].map((e, i) =>
        e.lua.doString(`local w = trialWorld("${i ? 'day' : 'bw'}", ${i ? '"grass"' : 'surface'})
          tw.world.run(w)
          return testRecord(w)`)));
      const pair = JSON.parse(await trial.lua.doString(`
        local a,b = trialWorld("bw",surface),trialWorld("day","grass")
        while not tw.world.isAtRest(a) or not tw.world.isAtRest(b) do
          if not tw.world.isAtRest(a) then tw.world.step(a) end
          if not tw.world.isAtRest(b) then tw.world.step(b) end
        end
        return tw.web.json.encode({testRecord(a),testRecord(b)})
      `));
      assert.deepEqual(pair,refs);
      assert.equal(JSON.parse(pair[0]).throw[7], .25);
      assert.equal(JSON.parse(pair[1]).throw[7], .32);
      const aim = `
        local law = tw.scenes.get("bw").law
        local out = {}
        for _,spin in ipairs({-44,0,22,66}) do
          local d = tw.drill.solveAt(.4,6.2,0,40,{},0,surface,spin,law)
          out[#out+1] = {d.land, d.speed, d.swivel, d.T}
        end
        return tw.web.json.encode(out)`;
      assert.equal(await trial.lua.doString(aim), await simple.lua.doString(aim));
    }
  } finally { for(const e of [simple,trial,ordinary]) e.lua.global.close(); }
});
