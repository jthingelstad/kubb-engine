// The session under wasmoon, loaded from the bundle as a client loads it (the web's
// tests/engine/engine.test.mjs, through kubbCall here instead of the web's Engine
// class): the host's start-up calls, a practice throw, and the multiplayer proof: one
// Lua state acts through a whole match, others only apply its actions, and every
// recording and hash agrees. Then a replay of a finished match.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createEngine } from './wasm.mjs';

// What the web's src/engine Engine does, over kubbCall: the same methods, so the
// tests below read as they do there. Every engine gets the pointer tune.
class Engine {
  static async create({ tune = 'pointer' } = {}) {
    const e = new Engine();
    Object.assign(e, await createEngine());
    if (tune) e.call('useTune', { name: tune });
    return e;
  }
  newPractice(opts = {}) { return this.call('new', { ...opts, mode: 'practice' }); }
  newMatch(opts = {}) { return this.call('new', { ...opts, mode: 'match' }); }
  restore(snapshot) {
    const out = JSON.parse(this.text('restore', snapshot));
    if (out && 'error' in out) throw new Error(`restore: ${out.error}`);
    return out;
  }
  snapshot() { return this.text('snapshot'); }
  hash() { return this.call('hash'); }
  view() { return this.call('view'); }
  need() { return this.call('need'); }
  aim() { return this.call('aim'); }
  frame(input = {}) {
    const a = { dt: input.dt ?? 1 / 60 };
    if (input.arm !== undefined && input.arm !== null) a.arm = input.arm;
    return this.call('frame', a);
  }
  showAt(t) { return this.call('showAt', { t }); }
  setControl(control) { return this.call('setControl', control); }
  apply(action) { return this.call('apply', action); }
  replayLoad(data) { return this.call('replayLoad', { setup: data.setup, h0: data.h0, log: data.log }); }
  replayStep() { return this.call('replayStep'); }
  replayBack() { return this.call('replayBack'); }
  replayRewind() { return this.call('replayRewind'); }
  replayInfo() { return this.call('replayInfo'); }
  replayEnd() { return this.call('replayEnd'); }
}

const START = { year: 2026, month: 11, day: 15, hour: 10, min: 0 };

// The arm angles of a swing as a pointer gives them, a frame each: back to
// `back` degrees, a quick flick forward to `stop`, held there.
function swingArms(back, stop) {
  const arms = [0, -5];
  for (let a = -5; a > -back;) {
    a = Math.max(-back, a - 400 / 60);
    arms.push(a);
  }
  for (let a = -back; a < stop;) {
    a = Math.min(stop, a + 2400 / 60);
    arms.push(a);
  }
  for (let i = 0; i < 6; i++) arms.push(stop);
  return arms;
}

test("the host's start-up calls: version, tune, client label", async () => {
  const bare = await Engine.create({ tune: null });
  const engineJson = JSON.parse(fs.readFileSync(new URL('../../engine.json', import.meta.url), 'utf8'));
  // since 1.5.0 also the engine's name, the major.minor its matches are pinned to, the
  // snapshot's version and what it offers a shared match
  const ev = bare.call('engineVersion');
  assert.equal(ev.version, engineJson.version);
  assert.equal(ev.name, 'kubb-engine');
  assert.equal(ev.match, engineJson.version.split('.').slice(0, 2).join('.'));
  assert.equal(ev.snapshotVersion, 1);
  assert.ok(ev.features.includes('applyFrom') && ev.features.includes('togoBlind'));
  assert.throws(() => bare.newPractice({ surface: 'grass' }), /no tune: call useTune first/);
  assert.throws(() => bare.call('useTune', { name: 'missing' }), /no module tune\/missing/);
  assert.deepEqual(bare.call('useTune', { name: 'pointer' }), { tune: 'pointer' });
  assert.throws(() => bare.call('useTune', { name: 'crank' }), /already pointer/);
  // since 0.7.4 setClient says the Location line too: Playdate's when none is given
  assert.deepEqual(bare.call('setClient', { label: 'web 0.4.2' }), { client: 'web 0.4.2', location: 'Playdate' });
  bare.newMatch({ seed: 3, cpu: 'both', start: START, maxTurns: 1 });
  assert.match(bare.call('sheet').text, /\[Scored by "Throwing Wood web 0\.4\.2"\]/);
  assert.match(bare.call('sheet').text, /\[Location "Playdate"\]/);
  const placed = bare.hash().hash;
  assert.deepEqual(bare.call('setClient', { label: 'web 0.4.2', location: 'throwingwood.com' }),
    { client: 'web 0.4.2', location: 'throwingwood.com' });
  assert.match(bare.call('sheet').text, /\[Location "throwingwood\.com"\]/);
  assert.equal(bare.hash().hash, placed, 'the location is not in the hash');
  bare.call('setClient', { label: 'web 0.4.2' });
  const plain = await Engine.create();
  plain.newMatch({ seed: 3, cpu: 'both', start: START, maxTurns: 1 });
  assert.match(plain.call('sheet').text, new RegExp(`\\[Scored by "Throwing Wood kubb-engine ${engineJson.version.replaceAll('.', '\\.')}"\\]`));
  assert.equal(plain.hash().hash, bare.hash().hash, 'the label is not in the hash');
});

test("the touch host can play the same match as the pointer host", async () => {
  const touch = await Engine.create({ tune: 'touch' });
  const dial = await Engine.create();
  for (const e of [touch, dial]) e.newMatch({ seed: 42, first: 'A', start: START });
  assert.equal(touch.hash().hash, dial.hash().hash);
  const out = touch.call('frame', { touch: [
    { phase: 'down', x: 0.25, y: 1, t: 0 },
    { x: 0.25, y: 1.2, t: 0.5 },
    { phase: 'up', x: 0.25, y: 0.85, t: 0.67 },
  ] });
  assert.equal(out.action.input, 'touch');
  const remote = dial.apply(out.action);
  assert.deepEqual(remote.recording, out.recording);
  assert.equal(touch.hash().hash, dial.hash().hash);
});

test("Club chooses its practiced grass inkast with the joint arm", async () => {
  for (const tune of ["jointarm", "pointer"]) {
    const engine = await Engine.create({ tune });
    try {
      await engine.lua.doString(`
        local toss = {kind="toss", side="A", kubb="k", pieces={}, targets={}, lineY=0, forwardY=0, n=1, of=3}
        for _,surface in ipairs({"Grass","grass","sand","snow","regolith"}) do
          toss.surface = surface
          for _,level in ipairs({"club","pro","beginner","kid"}) do
            local d = tw.cpu.decide(toss,tw.autothrow.rng(71),level)
            local arc = (tw.web.session.tuneName=="jointarm" and level=="club" and surface:lower()=="grass") and 105 or 135
            assert(d.intent.arc==arc and tw.plan.arcFor("drill")==135)
          end
        end
      `);
    } finally {
      engine.lua.global.close();
    }
  }
});

test("the offline joint arm takes a touch throw and replays it in a second host", async () => {
  const actor = await Engine.create({ tune: 'jointarm' });
  const remote = await Engine.create({ tune: 'jointarm' });
  const standard = await Engine.create();
  try {
    for (const e of [actor, remote, standard]) e.newMatch({ seed: 42, first: 'A', start: START });
    const touch = { touch: [
      { phase: 'down', x: 0.25, y: 1, t: 0 },
      { x: 0.25, y: 1.2, t: 0.5 },
      { phase: 'up', x: 0.25, y: 0.85, t: 0.67 },
    ] };
    const out = actor.call('frame', touch);
    assert.equal(out.action.input, 'touch');
    assert.ok(out.action.launch.driveSpeed > 0);
    assert.ok(out.action.launch.handZ > 0);
    assert.ok(out.action.swing.strokeTime > 0);
    assert.deepEqual(remote.apply(out.action).recording, out.recording);
    assert.equal(remote.hash().hash, actor.hash().hash);
    const original = standard.call('frame', touch);
    assert.equal(original.action.launch.driveSpeed, undefined);
  } finally {
    for (const e of [actor, remote, standard]) e.lua.global.close();
  }
});

test("the CPU's inkast hand controls cadence and joint errors before release", async () => {
  const e = await Engine.create({ tune: 'jointarm' });
  try {
    await e.lua.doString(`
      local A = tw.autothrow
      local toss = {kind="toss",side="A",pieces={},lineY=0,forwardY=0,kubb="field1"}
      local target = {id="base1", role="base", kind="kubb", half="B", x=1, y=8}
      local baton = {kind="baton",side="A",lineY=0,forwardY=0,pieces={target},targets={"base1"}}
      assert(A.tune.jointDrillPace == 1 and A.tune.jointDrillTorque == 1)
      for _,level in ipairs({"kid","beginner","club","pro"}) do
        for seed=11,20 do
          local function choose(s) return A.choose(s,A.rng(seed),1,level) end
          A.tune.jointDrillPace,A.tune.jointDrillTorque=0,0
          local before,oldBaton=choose(toss),choose(baton)
          A.tune.jointDrillPace,A.tune.jointDrillTorque=1,1
          local after,newBaton=choose(toss),choose(baton)
          local hand=A.tune.inkast[level].hand
          assert(math.abs((before.swing.joints.shoulder-1)*hand-(after.swing.joints.shoulder-1)) < 1e-10)
          assert(math.abs(before.swing.joints.heading*hand-after.swing.joints.heading) < 1e-10)
          local pace=(A.tune.flickDps[1]+A.tune.flickDps[2])/2
          if before.swing.flickDps >= A.tune.flickDps[1] then
            assert(math.abs((before.swing.flickDps-pace)*hand-(after.swing.flickDps-pace)) < 1e-8)
          else
            assert(after.swing.flickDps == before.swing.flickDps)
          end
          assert(after.launch.driveSpeed and after.launch.handZ)
          assert(newBaton.swing.flickDps == oldBaton.swing.flickDps)
          assert(newBaton.launch.speed == oldBaton.launch.speed and newBaton.launch.loft == oldBaton.launch.loft)
        end
      end`);
  } finally {
    e.lua.global.close();
  }
});

test("baton repeatability changes pre-release joint commands and leaves the inkast hand alone", async () => {
  const e = await Engine.create({ tune: 'jointarm' });
  try {
    await e.lua.doString(`
      local A = tw.autothrow
      local target = {id="k",role="field",kind="kubb",half="B",x=.2,y=4}
      local baton = {kind="baton",side="A",lineY=0,forwardY=0,pieces={target},targets={"k"}}
      local toss = {kind="toss",side="A",pieces={},lineY=0,forwardY=0,kubb="k"}
      local function near(a,b) assert(math.abs(a-b)<1e-9) end
      for _,level in ipairs({"kid","beginner","club","pro"}) do
        for seed=13,18 do
          local function choose(s) return A.choose(s,A.rng(seed),1,level) end
          A.tune.jointBatonSignal[level] = 0
          A.tune.jointBatonPace, A.tune.jointBatonSpread[level], A.tune.jointBatonHeading[level] = 0,1,1
          local raw, inkast = choose(baton), choose(toss)
          A.tune.jointBatonPace, A.tune.jointBatonSpread[level], A.tune.jointBatonHeading[level] = 1,.4,2
          local controlled, again = choose(baton), choose(toss)
          local first, second = raw.swing.joints, controlled.swing.joints
          near((first.shoulder-1)*.4,second.shoulder-1)
          near((first.elbow-1)*.4,second.elbow-1)
          near(first.heading*.8,second.heading)
          near(first.grip*.4,second.grip)
          assert(controlled.launch.driveSpeed and controlled.swing.strokeTime)
          near(inkast.launch.speed,again.launch.speed)
          near(inkast.swing.joints.heading,again.swing.joints.heading)
          A.tune.jointBatonSignal[level] = 2
          local byEffort = choose(baton)
          local factor = (controlled.plan.speed/9)^2
          near(byEffort.swing.joints.elbow-1,(second.elbow-1)*factor)
          near(byEffort.swing.joints.heading,second.heading*factor)
        end
      end
    `);
  } finally { e.lua.global.close(); }
});

test("a practice throw gives a sane recording", async () => {
  const e = await Engine.create();
  const v = e.newPractice({ surface: "grass" });
  assert.equal(v.need.kind, "throw");
  assert.equal(v.items.length, 17);
  const plan = v.aim.plan;
  let out;
  for (const arm of swingArms(
    (plan.powerLo + plan.powerHi) / 2,
    plan.release,
  )) {
    out = e.frame({ dt: 1 / 60, arm });
    if (out.event) break;
  }
  assert.equal(out.event, "release");
  const rec = out.recording;
  assert.equal(rec.input, "pointer");
  assert.equal(out.action.input, "pointer");
  assert.ok(rec.frames > 30 && rec.frames < 12 * 60);
  assert.equal(rec.frameDt, 1 / 60);
  assert.equal(rec.projectile.how, "baton");
  assert.ok(
    ["MISS", "HELICOPTER"].includes(rec.result.flag) ||
      /DOWN$/.test(rec.result.flag),
  );
  for (const b of rec.bodies) {
    assert.equal(b.poses.length, b.frames * 7);
    assert.ok(b.start >= 0 && b.start + b.frames - 1 <= rec.frames);
  }
  const p = e.showAt(rec.duration / 2);
  assert.ok(p.camera.f > 0);
  assert.equal(p.items.length, 18, "the pitch, the baton and the stakes");
  const after = e.view();
  assert.equal(after.need.kind, "throw");
  assert.ok(after.aim.verdicts && after.aim.verdicts.power);
});

test("sliced cpuPlay keeps the pre-job view and need until both throws commit", async () => {
  const e = await Engine.create();
  e.newMatch({ cpu: 'A', seed: 7101, surface: 'grass', wind: 'light', first: 'A', maxTurns: 3,
    start: { year: 2026, month: 11, day: 28, hour: 9, min: 0 } });
  const raw = e.call('frameView');
  const modes = [
    () => e.call('setView', {}),
    () => e.call('setView', { side: 'B' }),
    () => e.call('setWide', { box: { left: 0, top: 0, right: 400, bottom: 240 } }),
  ];
  const before = modes.map(setMode => {
    e.call('setWide', {});
    setMode();
    return { view: { ...e.view(), inFlight: true }, need: { ...e.need(), inFlight: true } };
  });
  e.call('setWide', {});
  e.call('setView', {});
  assert.equal(raw.need.throws, 0);
  const slice = { steps: 20 };
  let result = e.call('cpuPlay', { slice });
  let reads = 0;
  let sawSecondThrow = false;
  while (result.inFlight) {
    assert.ok(reads < 1000, 'the job completes');
    const mode = reads++ % modes.length;
    e.call('setWide', {});
    modes[mode]();
    assert.deepEqual(e.need(), before[mode].need);
    assert.deepEqual(e.view(), before[mode].view);
    assert.deepEqual(e.call('frameView'), raw);
    if (e.call('reasons').seq === 1) sawSecondThrow = true;
    result = e.call('advance', slice);
  }
  assert.ok(sawSecondThrow, 'checked the committed view after the first throw finished');
  assert.equal(result.flight.done, true);
  assert.equal(result.steps.length, 2);
  assert.equal(result.need.throws, 2);
  assert.deepEqual(e.need(), result.need);
  assert.deepEqual(e.view(), result.view);
});

test("reportThrow uses the completed recording for ordinary and opening throws", async () => {
  const e = await Engine.create();
  const start = { year: 2026, month: 11, day: 26, hour: 12, min: 0 };
  const touch = [{ phase: 'down', t: 0, x: 0, y: 1 }, { t: 0.3, x: 0, y: 1.2 }, { t: 0.5, x: 0, y: 0.65 }];

  function checkReport(rec) {
    const report = e.call('reportThrow');
    assert.equal(report.seq, rec.seq);
    assert.deepEqual(report.result, rec.result);
    const pieces = new Map(report.items.map(it => [it.id, it]));
    assert.equal(pieces.size, report.items.length, 'each piece occurs once');
    assert.deepEqual(new Set(pieces.keys()), new Set([...rec.items, ...rec.bodies].map(it => it.id)));
    // A body's last recorded position and orientation, to the recording's precision.
    for (const body of rec.bodies) {
      if (!body.frames) continue; // an opening king may have stayed in place
      const it = pieces.get(body.id);
      const final = body.poses.slice(-7);
      for (const [i, key] of ['x', 'y', 'z', 'qw', 'qx', 'qy', 'qz'].entries()) {
        assert.ok(Math.abs(it[key] * rec.poseScale - final[i]) <= 0.500001, body.id + '.' + key);
      }
    }
    if (rec.kind === 'togo') {
      for (const side of ['A', 'B']) {
        const baton = pieces.get(rec.projectiles[side].id);
        assert.equal(baton.x, rec.result[side].restX);
        assert.equal(baton.y, rec.result[side].restY);
      }
    }
    return report;
  }

  e.newPractice({ surface: 'grass' });
  assert.deepEqual(e.call('reportThrow'), {});
  assert.ok(checkReport(e.call('frame', { touch }).recording).practiceBefore);

  e.newMatch({ cpu: 'B', togo: true, seed: 11, first: 'A', start });
  const decided = e.call('frame', { touch });
  assert.equal(decided.need.kind, 'throw');
  assert.equal(decided.recording.result.how, 'closer');
  checkReport(decided.recording);
  const cpu = e.call('cpuPlay', { recordings: true });
  const ordinary = cpu.steps.at(-1).recording;
  assert.equal(checkReport(ordinary).seq, cpu.need.throws - 1);
  e.restore(e.snapshot());
  assert.deepEqual(e.call('reportThrow'), {});

  // Matching releases on the flat Court tie. Watch from B to exercise the other frame.
  e.call('setView', { side: 'B' });
  e.newMatch({ togo: true, seed: 11, first: 'A', start, scene: 'court' });
  const first = e.call('frame', { touch });
  assert.deepEqual(e.call('reportThrow'), {});
  const tied = e.apply({ ...first.action, side: 'B' });
  assert.equal(tied.need.round, 2);
  assert.equal(tied.recording.result.why, 'tie');
  checkReport(tied.recording);
});

test("two browsers play a whole match in step; a third joins mid-match", async () => {
  const actor = await Engine.create();
  const watcher = await Engine.create();
  actor.newMatch({
    seed: 5, // 42 ended on turn 3 once drills ran on (playdate-kubb #121)
    cpu: "B",
    start: START,
    wind: "light",
    raising: "hand",
    maxTurns: 30,
    teams: {
      A: { name: "Home", players: [{ name: "Ann" }, { name: "Bo" }] },
      B: { name: "Away", players: [{ name: "Cy" }] },
    },
  });
  watcher.restore(actor.snapshot());
  watcher.setControl({ sides: [], cpu: false });
  assert.equal(watcher.hash().hash, actor.hash().hash);

  let late = null;
  let actions = 0;
  let humanThrows = 0;
  let guard = 0;
  const check = (action, rec) => {
    const w = watcher.apply(action);
    if (rec) assert.equal(JSON.stringify(w.recording), JSON.stringify(rec));
    assert.equal(
      watcher.hash().hash,
      actor.hash().hash,
      `hash after action ${actions}`,
    );
    if (late) {
      const l = late.apply(action);
      if (rec) assert.equal(JSON.stringify(l.recording), JSON.stringify(rec));
      assert.equal(late.hash().hash, actor.hash().hash);
    }
    actions++;
  };

  while (guard++ < 2000) {
    const n = actor.need();
    if (n.kind === "over") break;
    if (actions === 25 && !(late instanceof Engine)) {
      late = await Engine.create();
      late.restore(actor.snapshot());
      late.setControl({ sides: [], cpu: false });
      assert.equal(late.hash().hash, actor.hash().hash);
    }
    if (n.kind === "raise") {
      const action = { type: "raise", choice: n.default };
      actor.apply(action);
      check(action);
    } else if (n.kind === "punish") {
      const action = { type: "punish", x: n.cursor.x, y: n.cursor.y };
      assert.equal(actor.apply(action).ok, true);
      check(action);
    } else if (n.cpu) {
      let out;
      for (let i = 0; i < 600 && !out?.action; i++)
        out = actor.frame({ dt: 1 / 60 });
      assert.ok(out.action, "the computer threw");
      check(out.action, out.recording);
    } else {
      // a human swing on the dial at the plan's power and release
      const plan = actor.aim().aim.plan;
      // this script's swing does not let go at a stop under 0, which 8 degrees early
      // reaches on a short drive (a 2 m baton planned at 7.5 degrees, seen in 1.3.0)
      const stop = Math.max(1, plan.release + ((humanThrows % 3) - 1) * 8);
      let out;
      for (const arm of swingArms(plan.back, stop)) {
        out = actor.frame({ dt: 1 / 60, arm });
        if (out.event) break;
      }
      if (!out.action) out = actor.frame({ dt: 1 / 60 }); // let go: the release
      assert.ok(out.action, `the human threw (${out.event})`);
      assert.equal(out.action.scripted, false);
      humanThrows++;
      check(out.action, out.recording);
    }
  }
  const n = actor.need();
  assert.equal(n.kind, "over");
  assert.equal(watcher.need().kind, "over");
  assert.equal(watcher.need().file.text, n.file.text);
  assert.ok(late instanceof Engine, "the late browser joined");
  assert.ok(humanThrows > 5);
  console.log(
    `      ${actions} actions (${humanThrows} by hand), ${n.turn} turns, ${n.how}; snapshot ${actor.hash().bytes} bytes`,
  );
});

// A finished match played again from its options and its log (session/replay.lua, the
// pitch's replay): every recording and hash the same, read only, BACK in step.
test("a replay plays the match again: the same recordings and hashes, read only", async () => {
  const actor = await Engine.create();
  const setup = {
    seed: 5,
    cpu: "B",
    start: START,
    wind: "light",
    raising: "hand",
    maxTurns: 8,
    teams: {
      A: { name: "Home", players: [{ name: "Ann", key: "m1" }] },
      B: { name: "Away", players: [{ name: "Cy" }] },
    },
  };
  actor.newMatch(setup);
  const h0 = actor.hash().hash;
  const log = [];
  const recs = [];
  let guard = 0;
  while (actor.need().kind !== "over" && guard++ < 2000) {
    const n = actor.need();
    let action;
    let rec = null;
    if (n.kind === "raise") {
      action = { type: "raise", choice: n.default };
      actor.apply(action);
    } else if (n.kind === "punish") {
      action = { type: "punish", x: n.cursor.x, y: n.cursor.y };
      actor.apply(action);
    } else {
      let out;
      if (n.cpu) {
        for (let i = 0; i < 600 && !out?.action; i++)
          out = actor.frame({ dt: 1 / 60 });
      } else {
        const plan = actor.aim().aim.plan;
        for (const arm of swingArms(plan.back, plan.release)) {
          out = actor.frame({ dt: 1 / 60, arm });
          if (out.event) break;
        }
        if (!out.action) out = actor.frame({ dt: 1 / 60 });
      }
      action = out.action;
      rec = out.recording;
    }
    // through JSON, as the document carries it
    log.push({ a: JSON.parse(JSON.stringify(action)), h: actor.hash().hash });
    recs.push(rec && JSON.stringify(rec));
  }
  assert.equal(actor.need().kind, "over");

  const viewer = await Engine.create();
  const v = viewer.replayLoad({ setup, h0, log });
  assert.equal(v.replay.i, 0);
  assert.equal(v.replay.total, log.length);
  assert.equal(v.need.local, false, "nobody acts in a replay");
  assert.throws(() => viewer.apply(log[0].a), /read only/);
  assert.throws(
    () => viewer.setControl({ sides: ["A"], cpu: true }),
    /read only/,
  );
  const turnAt = [];
  for (let i = 0; i < log.length; i++) {
    const r = viewer.replayStep();
    assert.equal(r.ok, true, `action ${i + 1}`);
    assert.equal(viewer.hash().hash, log[i].h, `hash after action ${i + 1}`);
    if (recs[i]) assert.equal(JSON.stringify(r.recording), recs[i]);
    turnAt.push(r.replay.turn);
  }
  const end = viewer.replayInfo();
  assert.equal(end.done, true);
  assert.equal(end.differs, false);
  assert.equal(viewer.need().file.text, actor.need().file.text);
  // BACK from the end: the start of the turn before the last
  const back = viewer.replayBack();
  const last = turnAt.at(-1);
  assert.equal(back.replay.turn, last - 1);
  assert.equal(
    viewer.hash().hash,
    back.replay.i ? log[back.replay.i - 1].h : h0,
  );
  viewer.replayRewind();
  assert.equal(viewer.hash().hash, h0);
  viewer.replayEnd();
  console.log(`      replayed ${log.length} actions, ${last} turns`);
});

// What a highlight-reel server runs on a shared match against the computer (docs/SESSION.md
// "What a server can prove"), under wasmoon: the computer's throws made again, a person's
// throws held to the dial, the finished room document, and the start renamed.
test("a server's checks: checkCpu, checkThrows, replayDocument, renameStart", async () => {
  const actor = await Engine.create();
  const setup = {
    seed: 7, cpu: "B", start: START, wind: "light", raising: "hand", maxTurns: 6,
    teams: {
      A: { name: "Home", players: [{ name: "Ann", key: "m1" }] },
      B: { name: "Computer", players: [{ name: "Computer" }] },
    },
  };
  actor.newMatch(setup);
  const start = actor.snapshot();
  const log = [];
  let personThrow = -1;
  let guard = 0;
  while (actor.need().kind !== "over" && guard++ < 2000) {
    const n = actor.need();
    let action;
    if (n.kind === "raise") {
      action = { type: "raise", choice: n.default };
      actor.apply(action);
    } else if (n.kind === "punish") {
      action = { type: "punish", x: n.cursor.x, y: n.cursor.y };
      actor.apply(action);
    } else {
      let out;
      if (n.cpu) {
        for (let i = 0; i < 600 && !out?.action; i++) out = actor.frame({ dt: 1 / 60 });
      } else {
        const before = actor.snapshot();
        const plan = actor.aim().aim.plan;
        for (const arm of swingArms(plan.back, plan.release)) {
          out = actor.frame({ dt: 1 / 60, arm });
          if (out.event) break;
        }
        if (!out.action) out = actor.frame({ dt: 1 / 60 });
        if (personThrow < 0) {
          personThrow = log.length;
          const probe = await Engine.create();
          probe.restore(before);
          assert.equal(probe.call('checkThrow', out.action).ok, true, 'the dial throw is in bounds');
          probe.restore(before);
          const fast = { ...out.action, launch: { ...out.action.launch, speed: 30 } };
          assert.equal(probe.call('checkThrow', fast).ok, false, '30 m/s is not');
        }
      }
      action = out.action;
    }
    log.push({ a: JSON.parse(JSON.stringify(action)) });
  }
  const server = await Engine.create();
  const opts = { start, log, checkCpu: true, checkThrows: true, document: true };
  server.call('replayLoad', opts);
  const info = server.call('replayFinish');
  assert.equal(info.over, true);
  assert.equal(info.forged, false);
  assert.equal(info.outOfBounds, false);
  assert.ok(info.cpuChecked > 5 && info.throwsChecked > 5);
  const doc = server.call('replayDocument');
  assert.equal(doc.hashes.at(-1), actor.hash().hash);
  assert.equal(doc.document.match.snap, actor.snapshot());
  server.call('replayEnd');
  // a computer throw slowed: forged at that action
  const cpuAt = log.findIndex((e) => e.a.type === 'throw' && e.a.scripted);
  const forged = structuredClone(log);
  forged[cpuAt].a.launch.speed /= 2;
  server.call('replayLoad', { ...opts, log: forged, document: undefined });
  const f = server.call('replayFinish');
  assert.equal(f.forged, true);
  assert.equal(f.forgedAt, cpuAt);
  server.call('replayEnd');
  // renamed: the same match under other names, other hashes
  const renamed = server.call('renameStart', { start, names: { A: "Shared" } }).start;
  assert.notEqual(renamed, start);
  assert.equal(server.call('checkStart', { start: renamed }).ok, true);
  server.call('replayLoad', { start: renamed, log, checkCpu: true });
  const r = server.call('replayFinish');
  assert.equal(r.over, true);
  assert.equal(r.forged, false);
  assert.notEqual(server.hash().hash, actor.hash().hash);
  server.call('replayEnd');
});

// 1.4.0 under wasmoon: the throw to go by a swing on the dial, a watcher applying the
// batons and every action after them in step; the view from one side changing no hash;
// cpuPlay against a watched computer turn.
test("1.4: the throw to go by hand, a view from B, and cpuPlay, all in step", async () => {
  const actor = await Engine.create();
  const watcher = await Engine.create();
  actor.newMatch({ seed: 9, cpu: "B", start: START, togo: true, maxTurns: 6 });
  actor.call("setView", { side: "B" });
  watcher.restore(actor.snapshot());
  watcher.setControl({ sides: [], cpu: false });
  let n = actor.need();
  assert.equal(n.kind, "togo");
  assert.equal(n.side, "A");
  assert.equal(n.frame, "B", "the view's frame");
  assert.equal(n.computer.B, true);
  const plan = actor.aim().aim.plan;
  let out;
  for (const arm of swingArms(plan.back, plan.release)) {
    out = actor.frame({ dt: 1 / 60, arm });
    if (out.event) break;
  }
  if (!out.action) out = actor.frame({ dt: 1 / 60 });
  assert.ok(out.action, "the baton to go was thrown");
  assert.equal(out.action.type, "togo");
  assert.equal(out.recording.kind, "togo");
  const w = watcher.apply(out.action);
  assert.equal(w.ok, true);
  assert.equal(watcher.hash().hash, actor.hash().hash, "in step after the throw to go");
  const res = out.recording.result;
  assert.ok(res.how === "again" || res.first === "A" || res.first === "B");
  console.log(`      throw to go: ${res.text} (${res.how})`);
  // the computer's turn, skipped on one, watched on the other
  const skip = await Engine.create();
  for (let guard = 0; guard < 400; guard++) {
    n = actor.need();
    if (n.kind === "over" || n.kind === "togo") break;
    if (n.cpu) {
      skip.restore(actor.snapshot());
      const played = skip.call("cpuPlay", {});
      let steps = 0;
      while (actor.need().cpu && actor.need().kind === "throw" && steps < played.steps.length) {
        let o;
        for (let i = 0; i < 900 && !o?.action; i++) o = actor.frame({ dt: 1 / 60 });
        assert.ok(o.action);
        watcher.apply(o.action);
        assert.equal(actor.hash().hash, played.steps[steps].h, `cpuPlay step ${steps} = the watched throw`);
        steps++;
      }
      assert.ok(steps > 0);
      assert.equal(steps, played.steps.length, "every step cpuPlay made was watched");
      console.log(`      cpuPlay: ${steps} computer throws, each the watched one's hash; then ${played.need.kind} ${played.need.side ?? ''} (turn ${played.need.turn})`);
      break;
    }
    if (n.kind === "raise") {
      const a = { type: "raise", kubb: n.lying[n.lying.length - 1].id };
      assert.equal(actor.apply(a).ok, true);
      watcher.apply(a);
    } else if (n.kind === "punish") {
      const a = { type: "punish", x: n.cursor.x, y: n.cursor.y, frame: n.frame };
      assert.equal(actor.apply(a).ok, true);
      watcher.apply(a);
    } else {
      const p = actor.aim().aim.plan;
      let o;
      for (const arm of swingArms(p.back, Math.max(1, p.release))) {
        o = actor.frame({ dt: 1 / 60, arm });
        if (o.event) break;
      }
      if (!o.action) o = actor.frame({ dt: 1 / 60 });
      assert.ok(o.action);
      watcher.apply(o.action);
    }
    assert.equal(watcher.hash().hash, actor.hash().hash);
  }
  actor.call("setView", {});
});
