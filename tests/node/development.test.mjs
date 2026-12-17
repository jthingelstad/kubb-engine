import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { bundleLua } from '../../tools/bundle.mjs';
import { developmentSources } from '../../tools/development.mjs';
import { createEngine } from './wasm.mjs';

// Actual timedSamples output for a centered power/release on the web.
// Keep the input fixed. Generating it from the current plan would hide
// any change in the power target, release bar or sample interpretation.
const stroke = JSON.parse(readFileSync(new URL('../fixtures/timed-blast.json', import.meta.url)));

test('offline candidates and the standard engine differ only by the practice fixture', () => {
  const expected = bundleLua();
  for (const field of [false, true]) {
    const actual = developmentSources({ field });
    if (field) expected['session/session'] += '\n' + readFileSync(new URL('../../tools/field-practice.lua', import.meta.url), 'utf8');
    assert.deepEqual(Object.keys(actual), Object.keys(expected));
    for (const name of Object.keys(expected)) assert.ok(actual[name] === expected[name], name);
  }
});

test('the arrival sweep switches physical masses even under the session tune', () => {
  for (const flags of [[], ['--core']]) {
    const result = execFileSync(process.env.LUA || 'lua5.4', [
      'tools/arrivalprobe.lua', ...flags, '--parts', 'sweep', '--speeds', '7',
      '--step', '90', '--phases', '1', '--layouts', 'lone', '--weights', 'real,engine,real',
    ], { encoding: 'utf8', cwd: new URL('../../', import.meta.url) });
    const [, first, core, again] = result.split(/\n weights /);
    assert.match(first, /^real: kubb 460 g, baton 320 g/);
    assert.match(core, /^engine: kubb 400 g, baton 250 g/);
    assert.equal(first.trim(), again.trim());
    assert.notEqual(first.match(/energy .+/)[0], core.match(/energy .+/)[0]);
  }
});

test('development group contacts follow the baton and respect the energy limit', () => {
  execFileSync(process.execPath, ['tools/geometrycheck.mjs', 'development', 'contacts'], {
    cwd: new URL('../../', import.meta.url),
  });
});

test('both client tunes play the same timed shot on the offline field', async t => {
  const sources = developmentSources({ field: true });
  let first;
  for (const name of ['pointer', 'touch']) {
    const { call, lua } = await createEngine({ sources });
    try {
      lua.global.set('__kubbClock', () => performance.now());
      call('useTune', { name });
      assert.ok(call('engineVersion').features.includes('pieceGeometry'));
      const geometry = call('wood.geometry');
      assert.ok(geometry.kubb.outline.length > 16);
      assert.deepEqual([geometry.kubb.mass,geometry.baton.mass,geometry.king.mass], [0.4,0.25,1.2]);
      await lua.doString(`
        for _,kind in ipairs{"kubb","baton"} do
          local ft = tw.flight.tune
          assert(tw.body.new(kind).m == ft.dragMass[kind])
          assert(ft.dragK[kind] == tw.tune.faithfulplan.dragFor(kind))
        end
      `);
      const { dial } = call('new', { mode: 'practice', surface: 'grass' });
      assert.equal(dial.deadDeg, 30);
      assert.equal(dial.timedStopMax, 180 - 1 / 1024);
      for (const deg of [0, -20, 20]) {
        call('setTilt', { deg });
        const { plan, rail } = call('aim').aim;
        assert.equal(rail.r1, 'FIELD 5');
        assert.ok(Math.abs(plan.dist - 1) < 1e-8);
        assert.equal(plan.flatBaton, true);
        assert.ok(Math.abs(plan.speed - 7) < 1e-6);
        // Compare the unsliced reference with single physics steps
        // and the web's 4 ms budget. Only the work schedule
        // can depend on the clock. Timings are diagnostic, never a gate.
        const slice = deg < 0 ? { steps: 1 } : deg > 0 ? { budgetMs: 4 } : null;
        let frame = call('frame', slice ? { ...stroke, slice } : stroke);
        if (slice) {
          while (frame.inFlight) frame = call('advance', slice);
          assert.equal(frame.flight.done, true);
          if (slice.steps) assert.ok(frame.flight.slices > 1);
          if (slice.budgetMs) {
            const { slices, totalMs, worstMs } = frame.flight;
            t.diagnostic(`${name} 1 m, ${slices} slices, ${totalMs.toFixed(1)} ms total, ${worstMs.toFixed(1)} ms longest`);
          }
        }
        const { action, recording } = frame;
        const { launch } = action;
        assert.equal(launch.tilt, deg);
        assert.equal(launch.tip, Math.PI / 2);
        assert.equal(launch.tumble, 0);
        // The same recorded backswing now slightly exceeds the target
        // after recomputing air drag for a 250 g baton. Keep the old taps.
        assert.ok(Math.abs(launch.speed - 7.00339947) < 1e-6);
        const { result, timeline } = recording;
        const hit = timeline.contacts[0];
        assert.equal(hit.idB, 'k1');
        assert.equal(hit.idA, 'baton');
        assert.ok(hit.t < timeline.batonLanding.t, 'baton must hit wood before turf');
        assert.ok(hit.t > 0 && hit.t < 1 / launch.speed);
        assert.equal(result.verdicts.release, 'ON TIME');
        assert.equal(result.verdicts.power, 'ON');
        // Replay regression for this specific layout and stroke.
        assert.deepEqual(result.toppled, ['k1', 'k2', 'k3', 'k4', 'k5']);
        assert.equal(call('aim').aim.rail.r1, 'FIELD 0');
        // TILT names a plane of rotation. There is no turn on this
        // launch, so even the later bounces must be identical.
        const shot = { timeline, toppled: result.toppled };
        first ??= shot;
        assert.deepEqual(shot, first);
        call('reset');
      }
      const { marker } = call('aim').aim;
      call('setArc', { deg: 165 });
      assert.equal(call('aim').aim.plan.flatBaton, true);
      call('setStance', { x: marker.x, y: marker.y - 1.8 });
      call('setArc', { deg: 7 });
      assert.equal(call('aim').aim.plan.flatBaton, false);
      call('setDrill', { on: true });
      assert.equal(call('aim').aim.plan.flatBaton, undefined);
      assert.match(call('aim').aim.rail.r1, /^\d+\.\d M$/);
      assert.equal(call('aim').aim.advText, undefined);
      call('setDrill', { on: false });
      assert.equal(call('aim').aim.rail.r1, 'FIELD 5');
    } finally {
      lua.global.close();
    }
  }
});

test('low gravity gives the longest returning drill enough time to settle', () => {
  execFileSync(process.execPath, ['tools/geometrycheck.mjs', 'development', 'terrain'], {
    cwd: new URL('../../', import.meta.url),
  });
});

test('both field tunes plan drills from measured surfaces and continuous signed spin', async () => {
  for (const name of ['pointer', 'touch']) {
    const { call, lua } = await createEngine({ sources: developmentSources({field: true}) });
    try {
      call('useTune', { name });
      await lua.doString(`
        local D = tw.drill
        local m = D.tune.measuredAim
        assert(m == tw.tune.fieldaim and m ~= tw.tune.drillaim and m.bySurface)
        assert(tw.autothrow.tune.sharedHand == 1 and tw.world.tune.contactMomentum == 1)
        assert(tw.world.tune.blockSplit == 1 and tw.world.tune.blockPatch == 1)
        assert(tw.world.surfaces.grass.impactStiffness > 0 and not tw.world.surfaces.grid.impactStiffness)
        assert(D.launchSpin(0) == 0 and D.launchSpin(-11) == -12.5)
        for _,surface in ipairs{"grass","sand","snow","grid","foam","regolith"} do
          local t = assert(m.bySurface[surface])
          assert(#t.slideR == (surface == "grass" and 38 or 8))
          for i,spin in ipairs(t.slideSpins) do
            for j,loft in ipairs(t.slideLofts) do
              for k,r in ipairs(t.slideR) do
                local ahead, right = t.slide[surface][i][j][k], t.roll[surface][i][j][k]
                assert(math.abs(D.slideFor(loft,surface,-spin,r)-ahead)<1e-9)
                assert(math.abs(D.rollFor(loft,surface,spin,r)-right)<1e-9)
                assert(math.abs(D.rollFor(loft,surface,-spin,r)+right)<1e-9)
              end
            end
          end
          for _,spin in ipairs{0,0.001,2.75,11,22,33,66} do
            local r = D.landFor(5.5,47,surface,spin)
            assert(r == D.landFor(5.5,47,surface,-spin))
            local along = r + D.slideFor(47,surface,spin,r)
            local side = D.rollFor(47,surface,spin,r)
            assert(math.abs(math.sqrt(along*along+side*side)-5.5)<1e-8, surface)
          end
        end
      `);
    } finally {
      lua.global.close();
    }
  }
});
