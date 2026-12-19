# The throw, aim, input, tunables and playback

> These engineering notes include earlier experiments and core-only behavior.
> For 3.2 web and Apple sessions see [the release model](../PIECES.md#release-320-december-17)
> and [the control values](../SESSION.md#the-controls).

As of 1.8, a person's swing directly sets the release in every mode. A drilled kubb
gets its spin and wobble from the hand. Only computer throws draw release scatter.
Earlier measurements below use the model in effect at the time.


Subsystem notes moved out of `AGENTS.md` (2026-11-17). The hard rules are also in
`AGENTS.md`; this file keeps the detail and the history. Paths are from the repo root.

## The throw

DESIGN 4 is the rule book (Jamie and Tyler, 2026-11-15, after play-testing the stop on the
notch: "one way to throw, modelled on how a real player throws"). The pure parts are
`core/swing` (the crank only: the clock), `core/throwplan` (`tw.plan`: target, stance and
plan to the clock's targets, and a measured swing to a launch) and `render/hud`'s clock,
verdicts and plan chip; `scenes/throw.lua` puts them together, the same for batons and
drilled kubbs. It replaced the stop on the notch, the A/B + crank swivel and loft, the
double taps, `flight.loftBoost` in the player's throw, the loft plaque, the power chip,
the stop and cut flags, the drill callout and the first HOW TO THROW (written again for
this throw: "HOW TO THROW" below).

- **Controls** (aim mode). The d-pad alone moves the target circle (`s.markerX`,
  `s.markerY`, view frame; 0.5 m across, `throw.tune.markerRadius`), faster the longer it
  is held (`drill.tune.markerSpeed` .. `markerSpeedMax`), kept in `drill.clampMarker`'s
  area (3 m either side, 3.5 to 8.6 m out). It stays where the d-pad leaves it: no
  snapping (Tyler's play test, 2026-11-15: the circle locking onto the kubb made 8 m too
  easy and left no way to aim off it for the wind). A circle moved with the d-pad
  (`s.markerSet`) stays put for the team's next throw while a live target stands within
  `keepNear` (1 m) of it, its default arc read again from the nearest target (`retarget`;
  Codex on #98); one never moved starts
  each throw on a live target (`s.markerOn`, kept while that target stands).
  `throw.aimAt` (self-tests, callers aiming at a piece) still snaps onto a standing target
  within `snapRadius` (0.25 m; `plan.snap` over `s.snaps`). A + d-pad walks (`walkSpeed`,
  along the line, back to `backMax`, up to
  the advantage line for a baton, the baseline for a kubb) and sets `s.stanceSet`; until
  then the stance is `plan.stance`, straight behind the circle as far forward as allowed
  (since 1.13.0, for a person's baton at a field kubb in a match, moved along the line when
  that lines the king up: `throw.autoStance`, "The king out of the line (1.13.0)" below).
  B + up/down taps move the planned release `plan.tune.arcStepDeg` (15) within
  `releaseMinDeg`..`releaseMaxDeg` and set `s.arcSet`; until then the release is
  `plan.arcFor`: a drill's is half past 1; a baton's goes by the distance from the stance
  to the circle, never by the kind of target (from 0.10.0 to 0.15: half past 5 at 2 m and
  under, 4 o'clock at 8 m, a line between; from 0.16 the lower line `plan.tune.arcLine`,
  "The drive"; `throw.defaultArc`). B + left/right taps: a baton's tilt (`s.tilt`, steps of
  `tiltStepDeg` to `tiltMaxDeg`), a kubb's spin (`s.spin`, to `spinSteps` taps). While A or
  B is held the crank does not throw. The swivel is always the plan's (`s.sol.swivel`).
- **The plan.** `replan(s)` (`throw.replan`) runs `plan.solve` into `s.sol` (reused, no
  tables) only when an input changed (`s.planDirty`: the circle, the stance, the arc, the
  projectile) or the level did. A new throw's circle starts on the live target nearest the
  thrower (since 1.13.0, for a person's baton in a match, the nearest field kubb whose line
  can keep the king out of it; `retarget`; it stays on its target while that stands: practice after a throw,
  a team's later batons); the arc, tilt and spin start afresh each match throw. Stay put: a
  team's later batons of a turn keep a stance walked with A. AROUND THE PITCH gives its
  own stance (`setup.playerX`). For self-tests and callers: `throw.aimAt(s, x, y)` (the
  circle, snapping onto a standing target within `snapRadius`), `setStance`, `setArc`, `setTilt`, `setSpin`.
- **The level.** `throw.levelFor(s)`: `s.level` (a named player's, later) or `throw.level`,
  which `main.lua` sets from the System Menu's "Level" (`beginner`, `club`, `pro`; the
  datastore "level", club by default). From 0.13 it changes nothing in a person's throw:
  every person plans and throws on one meter (`throw.meterFor`, "The person's meter"
  below). The field is still read and written so older callers and records keep working.
- **The throw.** On a release `launch(s, r)` takes `plan.launch(s.sol, r, {projectile,
  tilt, spin})` (the solution's level: the person's meter at this distance) and `fire` launches `world.launchBaton` or `world.launchDrill` with
  its outputs (and the flight prediction the cameras use with the same speed, loft and
  swivel). The swing's let-downs (stopped at or before 6) throw nothing. The recorder adds
  no samples in the swing's cooldown.
- **The Playdate's throws** (`throw.autoLaunch(s, a)`, `s.scripted`): `core/autothrow`'s
  launch as it is, mistakes included (`a.speed`, `a.loftDeg`, `a.swivel`, `a.tumbleRate`,
  `a.tilt`, `a.legal`; a kubb drilled with `a.drill`'s `world.launchDrill` fields, lobbed
  when there is no `a.drill`; `a.drill` with only a circle, the autobench's case, is the
  plan's clean drill onto it). With `a.swing` and not instant the scene goes to mode
  `cpuswing` first: the Playdate's arm on the clock, back to `a.swing.back` over
  `cpuBackShare` of `cpuSwingTime` (0.6 s) and forward to `a.swing.releaseAngle`, then the
  throw, with its dots kept on the clock. `throw.showAim` shows its stance, and its circle
  when `a.plan` says where (`s.cpuTarget`); the clock shows `a.plan`'s targets.
- **The clock** (`hud.clock`, "Drawing speed") is always on in the throw scene: the scene's
  `s.dial` (reused) gets the swing's phase, arm and peak (the idle crank's arm), the plan's
  targets, the dead zone (`swing.tune.startBackDeg`) and overpowered past `overDeg` (150, 11
  o'clock), the last throw's peak and stop as dots (until the next wind-up), and the prompt:
  `WIND BACK` (idle, and winding short of the power target), `FLICK!` (inverted, inside
  it), `EASE OFF` (past it), `CRANK DOWN` (the crank parked behind 6 without arming: it must
  come down through 6 first), nothing during the flick; `WATCH` for the Playdate. In flight
  and at rest the hand stays where the crank stopped. `s.promptText` keeps the prompt for
  self-tests.
- **After a throw** `hud.verdicts(powerV, releaseV, steady, sideV)` (SHORT/ON/LONG,
  LOW/ON/HIGH, STEADY/SHAKY, and the nerves' PULLED LEFT/STRAIGHT/PULLED RIGHT, all
  `plan.launch`'s; "Nerves") shows from rest until the next wind-up, the player's
  throws only (`s.showVerdicts`; a new team's turn clears them). The result flag and the
  slow motion flag sit left of the clock. A drilled kubb's rest distance from the circle (`18 CM AWAY`,
  `s.restText`) is a flag in the plan chip's place (`hud.cutFlag`), at rest and on the next
  aim while no tilt or spin is planned. Decided 2026-11-15: the drill callout went (its
  SHORT/ON/LONG was the power band's, now the verdicts' first cell; its ruler and its 234 px
  plate overlapped the verdicts), and its distance moved to that flag. `hud.planChip` shows
  TILT or SPIN while it is not zero.
- **Readout** (the practice pitch's "Pitch: readout", debug only): `hud.readoutText(s.last)`,
  `back <peak>/<target centre> stop <stop>/<target centre> flick <deg/s> shake <0..1>`, then
  HELICOPTER, and the distance and kubbs down, or a drill's rest distance.
- **Telemetry**: the trace line's result is the swing's fields plus the plan and the launch
  (`writeTrace`, at rest; `core/trace`'s header): `level`, `projectile`, `drillId` (a drill
  run's), `tx`, `ty`, `px`, `py` (from the thrower's line), `plan` and `loft`, `powerLo`,
  `powerHi`, `releaseLo`, `releaseHi`, `planTilt` or `spin`, `launchSpeed`, `launchLoft`,
  `swivelOff` (degrees off the plan's swivel), `tumbleRate`, `tilt`, `legal`, `powerV`,
  `releaseV`, `steady`, the nerves' `sideDeg`, `lenShare`, `sideV`, `lenV`, `distance`, and a drill's `mode`, marker, landing, rest and
  thrower. `frames.jsonl` is unchanged.

## HOW TO PLAY

The rules of Kubb on six cards for someone who has never played (Jamie, 2026-11-15:
"short cards"), written the way a friend explains it on the lawn: plain words, real Kubb
talk, Rules V4.0 as the game plays them. `core/howtoplay.lua` (`tw.howtoplay`, pure,
`test_howtoplay.lua`) holds the cards (`CARDS`: `id`, `title`, `text` paragraphs and what
the little pitch shows: pieces, a throw's arrow, an advantage line) and the paging
(`press`: A and right on, B and left back; B on the first card leaves, A on the last goes
to HOW TO THROW, B on the last is done). `render/howtoplay.lua` draws a card in the
hand-off card's look (white on black, the title in display 32, or 16 when too wide, the
words in the label font wrapped to the column, the pitch from above on the right with
THEM at the top and YOU at the bottom, the page count bottom right) into one 400 x 240
image, and raises an error when the words run past `textBottom`: the `howto-play`
self-test draws every card. `scenes/howtoplay.lua` keeps each card's image once made.

1. THE PITCH: two teams, five kubbs on each baseline, the king in the middle; knock down
   all their kubbs, then the king. 2. BATONS: six a turn, underarm, end over end; a
   helicopter does not count; the 2-4-6 opening. 3. THROW THEM BACK IN: the kubbs you knock
   down come back into your half as field kubbs, stood up where they land; out once is
   thrown again, out twice and you pick the spot. 4. FIELD KUBBS FIRST: a base kubb hit too
   soon is stood back up; field kubbs left standing let the other team step up to the one
   nearest the middle. 5. THE KING LAST: from your baseline once all their kubbs are down;
   too early and you lose, or if a kubb thrown in knocks him over. 6. THE SCORE SHEET: every game
   in Planet Kubb Notation, under the title's System Menu "Games"; A: HOW TO THROW.

## HOW TO THROW

The walkthrough of the timed throw (Jamie, 2026-11-14, of the first one: "an interactive
thing that walks the player through the different steps and meaning of the crank for the
throw"; written for the clock throw 2026-11-15, and for the timed throw in 1.13.3). It runs
over the practice pitch, so every step is the real thing: the real crank and bar, the real
circle, walk and plan, and real throws at the far base kubbs (recorded like any practice
throw). Pure part `core/howto.lua` (`tw.howto`, `test_howto.lua`); panel `render/howto.lua`;
glue in `scenes/throw.lua` (`throw.showHowTo`, `throw.stopHowTo`, `throw.howtoFrame`).

- **Steps** (`howto.STEPS`, DESIGN 4's order): 1 the crank is your arm (wind it back
  `howto.tune.windDeg`, 30 degrees, or more); 2 wind, press, press (any throw); 3 how far
  back is how far (a throw with the power ON, or `tries` throws); 4 when you press is the
  arc (the release ON, or `tries`); 5 the d-pad moves the circle (`circleMove` m from where
  it was when the step began); 6 hold A to walk (`walkMove` m); 7 hold B to plan (the arc
  moved and a tilt or spin set); 8 that is the throw. Each step says what to do; once it is
  done it says what it meant (after a throw, that throw's verdicts first: `THAT ONE: ON
  HIGH STEADY`) and A goes on. A quick tap of B (let go within `throw.tune.howtoTap`, 0.3
  s, no d-pad while it was down, and not a press the throw took to start or release a
  swing) skips a step; the last step ends on A or a tap.
- **The panel** (`render.howto.tune`): a black band under the rail (y 14, 64 px: it ends
  above the far base kubbs of the first-person aim), the title in the display font and
  the footer (`TAP B: SKIP`, `A: NEXT`, `A: PLAY`) on its first row, up to three lines in
  the label font; only the title strip while B holds the camera out over the shoulder
  (the plan view's target half starts at y 24). Shown while aiming only (a throw in the
  air is the throw's). One image, redrawn only when `h.rev` changes.
- **The scene** sees the walkthrough's world once a frame (`s.howtoObs`, reused): how far
  the arm is wound, a throw come back to aiming (`s.throws` against `s.howtoThrows`) with its
  verdicts (`s.vPower`, `s.vRelease`, `s.vSteady`), the circle, the stance, the planned
  release, tilt and spin, A pressed and B's tap. `throw.showHowTo` turns a drilling pitch
  back to batons and starts the plan fresh.
- **Where it lives**: the last card of HOW TO PLAY, the drills menu's last item (below:
  A on that card opens the practice pitch with it on, main.lua `"howto"`), and the
  practice pitch's System Menu "Pitch: how to" (chosen while it runs, it ends it). The
  drills menu starts on HOW TO PLAY until HOW TO THROW has been seen: main.lua's `throw.howtoDone` writes the datastore "howto"
  as `{ seen = 2 }` when it ends (finished, skipped through or stopped; not in self-tests;
  0.2.0's walkthrough wrote `seen = true`, so a player who saw that one sees this one).
- Self-test `howto` (above): every step with scripted input fed as the step comes up (the
  throws on the plan's clean swing as it then is, ON ON STEADY), the plan step with B held
  and the camera out, A on the last step, then a second run skipped through with eight
  taps of B; it also checks every line fits the panel in the label font.

## The aim arc

Jamie and Tyler (2026-11-14): "the player should visually see the arc of the baton throw
... like a game of billiards on a computer". While a player aims a baton or a drilled kubb
(not the Playdate's throw), `throw.drawFrame` draws the plan's clean throw over the world
(`drawArc`, outside its caches, no tables): from where the player stands, at the plan's
loft and speed (`arcLaunch`, `s.sol`), onto the target circle (a drill's, 2026-11-15, down
to where the kubb lands short of its circle: `drill.solveAt`'s flight time `sol.T` and
landing `sol.land`, its centre at `drill.tune.landZ`; since 2026-11-16 that is short by the drill's mean run on,
`drill.slideFor`, so the arc ends where it lands and the circle is where it most likely
ends; the circle and the dotted line stay); drawn as the plain parabola from the hand to
that landing in the flight's time, which is within 2 to 4 cm of the flight with the air's
drag (`arcLaunch`); a baton's on a standing kubb or the king (since 2026-11-16) ends at
that piece's near face (`s.aimFace`, set by `replan`) at the plan's aim height
(`sol.aimZ`, "Aimed through the piece"), where the clean throw meets it; dashed (`arcPoints` 24,
every other gap drawn, the first `arcSkip` left out, `arcWidth` 2 px). It shows the plan,
not the throw: the backswing, the flick and where the crank stops still decide it (and the
wind will not show in it).

In first person the arc is nearly edge-on (a line up the middle of the screen through the
circle); the plan view below shows it as an arc. `arc = false` turns the arc off.

## The aim camera

Jamie (2026-11-15, after play-testing the over-the-shoulder crane): "when throwing a baton
we should return to the first person view ... when we hold down B to adjust loft we should
move the camera to that over the shoulder view to see the loft and when B is released come
back to the first person view. Do this for drilling as well", and "Having the camera zoom
out to see more of the pitch". The same for batons and drilled kubbs (`aimCamera` in
`scenes/throw.lua`; the math in `core/camera.lua`, tested in `test_camera.lua`):

- **First person** (the default, `camera.aim` into `s.aimCam`): DESIGN 3's crane straight
  behind the thrower (`camera.tune.aim.side` 0, `back` 3 m, `height` 3.4 m), looking along
  the swivel (the plan's: at the circle), the long lens of the framing rule (the farthest
  live target at least `minTargetPx` tall, `fMin`..`fMax`). It looks `circleBeyond` (1.5 m)
  past the target circle (`camera.lookDistAt`, between `lookMin` and `lookDist`), so the
  circle stays on screen wherever the d-pad puts it. A target close in front (an advantage
  line near the middle: at the long lens it fell under the screen, Codex on #96) is lifted by
  `camera.fitNear`: the circle's near edge stays above `fitBottom` (200), first by raising the
  principal row (to `fitCyMin`), then by widening the lens (to `fitFMin`). The Playdate's aims
  with no circle shown look as before (`lookDistFor` its targets, or `lookDist`).
- **The plan view** (B held, `camera.shoulder` into `s.shCam`, `camera.tune.shoulder`): a
  crane `side` (2.6 m) to the thrower's right, `back` (3.6 m) behind along the aim, `height`
  (3.4 m), turned to the middle of the target half (`lookY` 6 m out, x = 0). Its lens and
  principal point are solved in closed form (a lens shift: verticals stay vertical) so the
  target half (the far baseline `farX` either side, the centerline `nearX`, `pad` beyond,
  the far corners also at `cornerZ`), the planned arc and the circle fill the box
  `left`..`right`, `top`..`bottom` (12..388, 24..200): the longest lens that fits, within
  `fMin`..`fMax` (300..880; it comes out about 340 to 770, far base kubbs 4 to 9 px tall). The
  arc's first quarter (before `throw.tune.arcFitFrom`) is kept inside the sides only: it
  may rise in from the lower edge (`shoulderFit`, scratch arrays, no tables).
- **The swing** (`throw.update`): `s.camMix` goes from 0 (first person) to 1 (the plan
  view) while B is held and back when it is let go, over `shoulder.time` (0.4 s), eased
  (`camera.smooth`); `camera.blend` mixes the two (position, look point and principal point
  straight, the lens in log space). A tap of the arc re-fits the plan view, eased in with
  the time constant `shoulder.refit` (0.15 s; within half a pixel it takes the fit, so the
  camera stops: about 0.45 s), not a jump. The crank throws only with B up, so a throw
  normally starts in first person; one thrown before the swing back has finished starts
  from the camera as it is (the follow camera blends its principal point too). `fire` and
  `throw.prepare` put the mix back to 0. While the camera moves every aim frame redraws the
  world (the frame cache keys on the camera): `camera-swing` counts about 48 graphics calls
  an aim frame with the camera still and about 168 while it moves on batons (a flight frame's
  number), only during the 0.4 s swings and the refit after a tap (`drawcalls`' aim mean,
  no B held, is unchanged: 54.7 before, 54.8 after). With a drill's arc drawn too the
  `camera-swing` means are about 54 still and 173 moving.
- Self-tests: `aim-arc` (first person: the circle on screen and the far base kubb 12 px or
  more; the plan view: the circle on screen and the arc in its box, for targets across the
  half, every release, three stances; then the same for drill circles across the d-pad's
  area), `camera-swing` (first person, half way out, the plan
  view, a tap's re-fit, half way back, first person again, exactly the first frame's
  camera; then a drill's).

## Wind

Jamie and Tyler (2026-11-14): "optional in a game to turn on wind ... some indicator in the
game that would indicate where the wind is blowing, and wind would affect the baton throws
and kubb throws ... while they're in the air". The match options' WIND row (off, light,
strong; `opts.wind`, kept by the save, a resume and a rematch).

- **The air** (`core/wind`, pure, `test_wind.lua`): `wind.levels` light 2.5 and strong 6
  m/s. Each turn rolls a direction and a speed (`wind.turn`: the level's mean times
  `turnLow` to `turnHigh`); each throw is a gust of it (`wind.gust`: speed +-`gust`,
  direction +-`gustDeg`), so no two throws meet quite the same air. The match scene
  (`s.windLevel`, `s.windRng` from `opts.windSeed`, the seed or the clock) turns it into
  the thrower's view frame (`wind.vector`; Team B's is turned like the pitch) and hands it
  to the throw scene (`throw.setWind(s, wx, wy, text)`); practice has none.
- **The push** (`core/world`): `world.new{ windX, windY }`. The wind is the air the
  thrown piece's drag acts in ("Physics", the air's drag): `k |r| r` with `r` = wind - v,
  so a zero wind is still air. Over an 8 m baton at 30 degrees (aimed through still air):
  a light cross wind carries it 0.13 m, a strong one 0.35, a strong head wind costs 0.76 m
  and a tail wind adds 0.38; a lobbed kubb (more drag for its weight) 0.20, 0.55, 1.15 and
  0.62. (Before 2026-11-16 the wind pushed with its drag less a still-air drag the game did
  not have, baton k 0.015 and kubb 0.0086: 0.16, 0.44, 0.97, 0.54 for the baton.)
- **The indicator** (`hud.wind`): an arrow across the minimap's middle the way the wind
  blows in the thrower's view, longer the stronger, and `WIND n M/S` on a label above the
  minimap, while aiming and in flight. The aim arc does not show the wind: judging it is
  the player's.
- The Playdate's own throws do not allow for the wind yet. Self-test `match-wind` (a
  strong-wind match: the label, the speed, Team B's turn).

## Input provider

Scenes never read `playdate.buttonIsPressed`/`getCrankChange` directly; they read an input
provider (`source/input.lua`, `tw.input`): `p:advance()` once per frame, then
`p:held(name)`, `p:pressed(name)` (names `left right up down a b`), `p:crank()` (raw
degrees this frame, `getCrankChange` sign: negative = anti-clockwise), `p:crankPos()`
(`getCrankPosition`: 0 = up, 180 = the bottom of the turn), `p:docked()`,
`p:dt()`. `input.device()` wraps the hardware (dt measured, capped at 0.1 s);
`input.scripted(steps, dt)` plays a step list (`n`, `hold`, `press`, `crank`, `cranks`,
`docked`) at a fixed 1/50 s, with the crank starting at the bottom (or `startPos`).
The wind-up starts only when the crank crosses the bottom of the turn going back
(`swing.armAngle`, `swing.crossedBack`); the throw scene feeds the swing nothing before that.
`input.swingSteps(back, release, opts)` builds a scripted swing (self-tests, the
autobench): wound `back` degrees behind the bottom, a full flick that stops exactly
`release` degrees past it (`opts`: `frames`, `pause`, `peak`, `lead`, `shaky` for a
stuttered flick); the crank sign is applied for you.

## Tunables

Every number that is a guess lives in one table per module, with a comment:

- `tw.camera.tune` (`core/camera.lua`): aim crane (first person), lens range,
  framing rule, how far past the circle it looks (`circleBeyond`), the plan view
  (`shoulder`: crane, fit box, lens range, swing and refit times; "The aim camera"),
  impact camera, follow margins and mid-flight zoom; `tw.camera.minimap` for the minimap.
- `tw.swing.tune` (`core/swing.lua`): crank sign (`forwardSign`, the one constant
  to flip if forward feels backwards on hardware), the dead zone (`startBackDeg`), the
  backswing cap, the flick's start and stop speeds (`swingStartDps`, `releaseStopDps`,
  `speedWindow`), the sky ball (`skyDeg`), the cooldown, the flick's power
  (`fullFlickDps`, `minFlickFrac`), the pull and the shake (`roughFull`).
- `tw.plan.tune` (`core/throwplan.lua`): the power scale (`reachZeroDeg`, the
  anchors: 9 o'clock 4 m, 10 o'clock 8 m), the loft scale (5 o'clock 12 degrees, 3 o'clock
  32), the default arcs by target (`arc`), `arcStepDeg`, the release's range, `tiltStepDeg`
  and `tiltMaxDeg`, `spinSteps` and `spinPerStep`, the sky ball's extra, the helicopter
  limit, the shake's tilt and pull, overpower, STEADY, the baton's tumble (`tumbleTurns`,
  `armR`, `wristShare`, `tumbleMin`: "The baton's tumble"), the height a clean baton's
  centre goes through a standing piece (`aimHeightShare` 0.3, 0.5 until 0.9: "Aimed through the piece");
  the drive (0.16: `driveKneeDeg`, `loftAt0`, `lineMinDeg`, `driveBackMaxDeg`,
  `driveTurnToDeg`, `arcLine`: "The drive");
  `tw.plan.levels` (kid from 0.15.0, beginner, club, pro: the computer's standard, `autothrow.cpuLevel`;
  the targets' half widths, the error inside a target, the shake and overpower costs, the
  nerves and `tumbleSd`; `plan.LEVELS` in menu order); `tw.plan.meters` (the person's
  meter: "The person's meter").
- `tw.flight.tune` (`core/flight.lua`): gravity, hand height, the hand at a short throw
  (`nearM`, `nearHandHeight`, `nearReach`, `nearFlatten`, `nearAimZ`, `nearAimRef`,
  `nearSpeed`, `nearLoftDeg`, `nearTip`, `nearLow`, `nearTurnM`, `nearTurnDeg`,
  `nearTurnOverDeg`, `nearOverLoft`: "The hand at a short throw" below), loft range (5 to 55) and step,
  baton size, wobble. (`boostBelowDeg` and `flight.loftBoost`, the old player's low throw,
  were removed 2026-11-15, as were `swing.tune`'s launch and tumble ranges: the plan's
  scales set the speed, `plan.tumbleFor` the tumble.)
- `tw.scenes.throw.tune` (`source/scenes/throw.lua`): refresh rate, walk speed, how far
  back the player may step, the circle's snap radius (`snapRadius`, `throw.aimAt` only) and how near a live target
  a circle moved by hand must be to stay put (`keepNear`), where the clock shows
  overpowered (`overDeg`), the Playdate's arm on the clock (`cpuSwingTime`,
  `cpuBackShare`), rest hold, practice
  surface, the flight's pacing (`flightRate`, `framePeriod`, `tailPeriod`, `minBudget`;
  `physicsBudget` only for scripted input; see "Playback") and how far ahead the physics
  may record, impact-camera
  slew and baton framing radius, the tossed kubb's tumble (`tossTumble`), the instant
  rest hold, the drilled kubbs kept on the practice pitch (`drillKeep`), the target
  circle (`markerRadius`, `markerSegments`), the aim arc ("The aim arc") and HOW TO
  THROW's tap of B (`howtoTap`).
- `tw.howto.tune` (`core/howto.lua`) and `tw.render.howto.tune`: HOW TO THROW's
  pass thresholds (crank at the bottom, tries, how far the circle and the walk must move)
  and its panel ("HOW TO THROW"). `tw.render.howtoplay.tune`: HOW TO PLAY's card layout
  (title, rule, the words' column and bottom, the little pitch).
- `tw.drill.tune` (`core/drill.lua`): every drilling mapping (throwingwood-playdate's docs/notes/drills.md
  "Drilling").
- `tw.outcome.tune` (`core/outcome.lua`): when a body counts as standing, moved or
  turned, and how high a tossed kubb must rest to be on another.
- `tw.autothrow.tune` (`core/autothrow.lua`): the computer thrower's level, aim, basket,
  the spot beside the group (`spot*`), the baton's lane (`lane*`), a drill's steadier swing
  (`drillScale`) and the synthetic swing's mistakes. How far off a throw goes with its
  range is the shared nerves (`tw.plan.tune` "Nerves", `plan.levels` `nervesDeg`,
  `nervesLen`).
- `tw.world.tune` (`core/world.lua`): step, solver passes, slop and push, contact
  margin, bounce threshold and passes, wood-on-wood friction and bounce (`pairMu`, `pairE`:
  every pair of pieces), sleep and wake
  thresholds, topple angle, out margin, maximum throw time, stake height (0.15 m: a real stake, 6 inches out of the ground).
  `tw.world.surfaces`: one parameter set per ground (grass, sand, snow, and from
  0.14 the Techno scene's grid): friction, bounce, dig, rolling resistance, and the ground's `texture`
  (Physics, "The ground's texture"). `world.SURFACES` lists the playable ones in order.
- `tw.collide.tune` (`core/collide.lua`): `batonRound`, how rounded a box's edges are
  to a baton ("Physics", "Baton hits"). `world.tune.batonTurnHold`: how the ground holds a
  baton's spin.
- `tw.bench` (`core/bench.lua`): the benchmark scenario (pieces, throw, seconds,
  and `bench.debris`, the lying batons and kubbs of a full turn).
- `tw.debris.tune` (`core/debris.lua`): `matchEps`, how close the engine's pose of a
  piece (a lying tossed kubb, a standing kubb, the king) must stay to the one recorded at
  rest for that exact pose to be used.
- `tw.match.tune` (`core/match.lua`): `settleDeg` and `settleGap`, how tilted (0.5
  degrees) or how far off the ground (2 mm) a carried standing piece must be for
  `match.settleStanding` to run it to rest.
- `tw.render.world.tune` and `tw.render.hud.tune`: shadow direction (also the light that
  shades the faces), the tones (`awayBelow`; a piece is never grey and keeps its look
  standing, falling or lying, with outline and detail sized by its length at its
  distance), outline and grain sizes, the ground (`lineWidth`, `dash`/`dashGap`,
  `advDash`, `roughPattern`, `rough`, `outsideFrom`, `roughFar`), stakes (`stakeHeight`,
  `stakeThick` at their true size, `stakeMinPx` the thinnest; no shadow), the baton's
  bands, the king's drawing (`kingCrown`, `kingCollar`, `kingCollarTop`, `kingRing`,
  `kingDiamond`, `kingDetailFrom`: drawing only, the physics king stays a plain box; the
  `king` scenario shows it), the kubb set (`set`, `setFrom`, `setDetailFrom`; the
  sets themselves are `render.world.sets`, see "Kubb sets"), HUD fonts (`labelFont`, `displayFont`) and every HUD box
  (`rail`, `prompt`, `clock`, `verdicts`, `planChip`, `cutFlag`, `flag`, `slow`, ...), and `cache` in each (the
  image caches of "Drawing speed"; `false` draws everything from scratch every frame, with
  the same pixels), and `layer` in `render.world.tune` (the background layer of "Drawing
  speed").
- `tw.render.burst.tune` (`source/render/burst.lua`): the hit bursts' phase lengths, the
  double's second star, the anchor lift, the chips; `tw.burstpick.tune` the double's window and the fall judged at the impact (`fallV`, `fallW`, `judgeFor`, `grazeFor`);
  `tw.sound.tune` (`source/sound.lua`) the knocks' volume and rate spread and the king's
  chord ("Knocks"); `throw.tune.knockLate`.
- `tw.playback.paceTune`, `tw.playback.calm`, `tw.playback.slow` (`core/playback.lua`):
  the pace of the picture, the calm tail and the slow motion ("Playback", "Slow motion").
- `tw.scenes.title.tune`, `tw.render.cards.tune`, `tw.render.ui.tune`: where the title's
  menu, the cards' lines, pips and pitch map, and the ringed buttons sit (screen pixels
  from the design boards), and the system paths tried for the label font.
- `tw.raising.tune` (`core/raising.lua`): the search that slides an obstructed
  footprint clear, and the punishment candidate grid. Stake radius and other piece sizes are
  in `tw.pitch`.

## Playback

What a throw looks like on the device is set by three costs per frame: the physics (on
the device a step with nothing in contact costs about 1.9 ms, a step with kubbs in contact
about 29, and the three match-case throws averaged 4.6 to 7.2 ms a step; real time needs 4.8
steps per 20 ms), the draw (about 18 ms in flight, 11 after the hit) and the rest of the
update (device run of 2026-11-13). The device cannot compute a
throw in real time, so the picture always plays slower than real time; the goal is that it
does so steadily. `source/scenes/throw.lua` and `core/playback.lua`:

- In flight the display is unlocked (`flightRate` 0) and every frame takes `framePeriod`
  (0.040 s): the physics gets what is left after the update's own work, the draw and the
  display (each measured from the frames before, `drawEst` and `postEst`), at least
  `minBudget`. The estimates rise by `estRise` (a quarter) of a step up and fall by a
  quarter of a step down; jumping straight to the slowest frame left the physics 1.7 ms a
  frame short of what the draw really took (0.38 against 0.45 of real time). Locked at 50 Hz, a frame that ran past 20 ms waited for the next 20 ms tick,
  so frames came at 40 or 60 ms by chance.
- `playback.advance` stops before a step that would run more than half a step past its
  budget (judged by the last step's time), not after.
- The pace (`playback.pace`, `paceTune`): the picture plays at real time while 0.4 s
  (`horizon`) or more is computed ahead of it, slower in proportion below that (never under
  `floor`), changing by at most `rise` per second up and `fall` down. So the picture slows
  smoothly to the rate the physics makes frames, instead of running to the end of what is
  computed and stopping. `playback.speed` (the slow motion) is applied on top: the slower of
  the two wins.
- The calm tail (`playback.calm`): once every awake body moves slower than 0.05 m/s and
  0.5 rad/s, nothing visibly moves and the throw only waits for the sleep timer. The scene
  holds the picture and the camera's aim there, gives the physics `tailPeriod` per frame,
  and when the world is at rest it jumps to the end. Starved frames in the tail are not
  counted.
- Self-tests and the desktop use scripted input, which has no device clock: they get
  `physicsBudget` per frame, as before.

### Baton rotation and drill spin in 0.5.0

A clean beginner baton aims for 0.62 turns. Club and pro aim for half a turn,
with greater variation at club level and at longer range. The plan aims the
lower end through the piece by allowing for the baton's segment half-length.
The computer uses the level of the player taking the throw. Its beginner inkast
keeps the natural wrist spiral. Club adds one spin step and pro adds two to
stabilize the kubb in flight.

## The hand at a short throw

A player's report (2026-11-20, iPad, club): two batons at a field kubb 35 cm in front of
the advantage line both missed. Replayed, the first came down on the kubb's top front
edge at 0.34 s (its centre 15 cm up, falling at about 60 degrees, 0.87 N s) and bounced
back to rest at its foot; the kubb rocked 1.4 degrees and stood. The second, LONG, struck
the top edge at 16 cm and went on to rest half a metre past it. The cause was the release:
every baton left the hand upright at `handHeight` (0.6 m) over the feet, so a target a
step away could only be reached by a slow throw falling steeply onto the kubb's top, and a
blow from above presses a kubb into the ground. The computer never met it: it stands at
least `autothrow.tune.minRange` (2 m) from its target, which is why that limit existed. From
0.9 it is 0.25 m: the computer stands on the line and makes the same point-blank throw.

Jamie, the same day: "Real player when hitting a field Kubb that close will hit it low and
hard in an attempt to roll the Kubb into other field kubbs or even on a hope to roll it to
the baseline to hit a baseline Kubb!" / "It would be 1 in 100 to role a field 4M into a
baseline." / "It is common to hit a big cluster of field kubbs that close." / "And players
miss when they attempt to overpower those throws."

Under `flight.tune.nearM` (2 m, the planned distance from the stance to the circle;
`flight.handAt`), by `s = 1 - d / nearM`, the hand goes down toward `nearHandHeight` and
ahead of the feet toward `nearReach`, the baton leaves it tipped forward by `nearTip * s`,
the loft keeps `1 - nearFlatten * s` of itself, and a baton aimed through a piece is aimed
from `nearAimRef` (a kubb's aim at 2 m) toward `nearAimZ` (into its face, not over its
top). On top of that is the firm bowl: where a throw at `nearSpeed` (3.7 m/s, a backswing
of 67.4) and the flattened field loft would carry past the aim, the hand goes lower until
it does not, down to the baton's lower end `nearLow` off the grass; where the hand is that
low and the throw would still be softer (under about 0.5 m), `plan.solve` aims higher
through the face. Without it the planned speed fell under 1.5 m/s at a step away, a slow
throw still came down on the kubb's top, and the power target sat at the bottom of the
clock (30 to 46 at 0.2 m), where a swing hardly moves the baton.

What 0.8.2 saves, to the same bits. The hand (`handAt`, 30 bisection steps of a carry) and
the aim height (`plan.solve`, 20 steps of a `speedForCarry`) are part of every short
baton's hash, so both keep every step whose answer is not already known. Two kinds are:
the aim's last `speedForCarry` repeated the one already made for the answer, so it is kept
instead; and once a bisection's ends are neighbouring floats its midpoint is one of them,
whose side is known, so it stops there (a 32-bit float gets there late in `handAt`, a
double never does). `flight.carry` also works its step's constant products out once,
grouped as before. Shortcuts that decide a midpoint from a root found another way (a
regula falsi on the drop, for instance) are not exact: on the desktop a 1e-9 m margin held
over every case, but on the Playdate's 32-bit floats the carry is not monotone at that
scale and the hand moved by about 3e-8 m in one case in ten; and the aim height's
`speedForCarry` stops early when a step stops getting closer, so its answer can sit up to
about a millimetre from the true root and no margin is safe. `tests/lua/planref.lua`
keeps the 0.8.1 plan, and the identity tests compare the two over a dense sweep on the
desktop and under wasmoon.

The arrival turn (`flight.nearTurn`). The tumble is held to the wrist's range
(`plan.tune.armR`, `wristShare`), which on a short flight left the baton arriving part way
through its half turn, end down (130 to 170 degrees from upright). Thrown full it still
toppled the kubb, but a swing a little short (a flick of 0.85 to 0.9) planted that end in
the grass in front of it: at 1.25 m a flick of 0.88 toppled 56% / 45% in 0.7.4 and less
after the first two passes of this work. Under `nearTurnM` (0.97 m) the plan now turns the
baton to `nearTurnDeg` (110 degrees, the tip included) on arrival, flat into the face and
within the wrist's range; from `nearTurnM` to `nearM` it turns `nearTurnOverDeg` past a half
turn (the top end coming over into the kubb), eased to the level's own tumble by
`nearM`. Both bowls work and the mixture of them does not, so the turn steps at
`nearTurnM` (from about 6 to 13.5 rad/s); at `nearM` it meets the old tumble exactly.

Overpowering (`nearOverLoft`). The level's overpower cost multiplies the shake and the
nerves, which at a step away are far too small to miss by: with only that, a swing two
bands past the power target still toppled the kubb every time under 0.5 m. A swing past the
power target under `nearM` now adds `nearOverLoft` (2.5) degrees of loft per degree past
it, times `s`, so the baton rises over the kubb. On the band nothing changes.

`plan.solve` returns the hand (`handZ`, `handFwd`, `loftShare`, `handTip`, `nearShare`),
`plan.launch` flattens the loft, `session/throw` launches from the hand (from the action's
stance and circle, so the action's format is unchanged) and draws the arc from it (not yet
tipped). At 2 m and over every number is as before (`tools/physdump.lua`, the golden corpus
and `tools/physmatch.lua` unchanged). `tools/pointblank.lua` measures the hit window by
range, a kubb square and turned 45 degrees (`--set flight.nearM=0` for the engine before;
`--sweep` for the plan across `nearM`, `--nerves`, `--flick`, `--over`, `--behind king`,
`--cluster N`). Club, no nerves, the share of swings the gauge calls ON ON that topple
(square / 45 degrees), 0.7.4 against now:

| range | full flick | flick 0.88 | flick 0.85 | power target now |
|---|---|---|---|---|
| 0.2 m | 48/5, 100/100 | 65/14, 100/100 | 72/16, 100/100 | 46.6 to 62.6 |
| 0.35 m | 2/0, 100/100 | 24/0, 100/100 | 55/1, 100/100 | 52.7 to 68.7 |
| 0.5 m | 0/0, 100/100 | 0/0, 100/100 | 0/0, 100/100 | 59.4 to 75.4 |
| 0.75 m | 62/38, 100/100 | 30/1, 100/100 | 40/12, 100/100 | 59.4 to 75.4 |
| 1.0 m | 29/24, 100/100 | 94/59, 100/100 | 85/51, 100/95 | 59.4 to 75.4 |
| 1.25 m | 55/51, 100/100 | 56/45, 100/100 | 42/31, 100/89 | 59.4 to 75.4 |
| 1.5 m | 60/53, 99/78 | 77/38, 100/100 | 43/17, 100/82 | 60.6 to 76.6 |
| 1.75 m | 65/57, 85/65 | 78/27, 99/89 | 40/5, 98/53 | 63.5 to 79.5 |
| 1.9 m | 68/60, 69/59 | 81/25, 99/58 | 45/3, 86/12 | 65.1 to 81.1 |
| 2.0 m | the same | the same | the same | 66.0 to 82.0 |

Overpowered (club, ON on the stop, square / 45): a swing one band past the power target
topples 75/73 at 0.2 m, 50/44 at 0.35 m, 17/15 at 0.5 m, 10/9 at 0.75 m, 24/16 at 1.0 m,
9/5 at 1.25 m and nothing from 1.5 m (0.7.4: 0 to 1% at every range, the baton landing on
the kubb's top or past it). Two bands past topples nothing at any range, in both.

Clusters (`--cluster`, 40 seeded layouts of 3, 5 or 8 field kubbs 0.1 to 0.4 m apart,
the nearest one the target, 3 x 3 swings across ON ON, club): kubbs toppled per baton, the
mean and the share taking 0 / 1 / 2 / 3 / 4 or more:

| kubbs | 0.35 m | 0.75 m | 1.25 m | 2 m |
|---|---|---|---|---|
| 3 | 1.30 (0/70/30/0/0) | 1.39 (0/61/39/0/0) | 1.42 (0/60/39/1/0) | 0.97 (31/41/27/1/0) |
| 5 | 1.32 (1/69/28/2/0) | 1.51 (0/53/43/4/0) | 1.41 (2/58/34/5/0) | 1.02 (32/39/26/4/0) |
| 8 | 1.40 (2/61/34/4/0) | 1.60 (2/45/45/8/1) | 1.41 (7/53/32/8/0) | 1.05 (33/36/24/6/1) |

0.7.4 toppled a mean of about 0.1 / 0.6 / 0.65 at 0.35 / 0.75 / 1.25 m, mostly by missing.
In the real games (`real-games.md`, all ranges together) about a third of the batons that
hit field kubbs took two or more, close to the engine's share here; three or more is rarer
in the engine than in the games. A struck kubb moves 0.1 to 0.4 m on average and never
more than half a metre, so a field kubb rolled 4 m into a baseline kubb does not happen
(Jamie's 1 in 100 is an upper bound); kubb-on-kubb and kubb-on-grass contact are unchanged.

What it costs: a kubb a step away is nearly certain on any sensible swing (the toppling
area is five times the one at 2 m); one band long at 0.2 m still topples three times in
four; full flick on a kubb turned 45 degrees at 1.5 to 1.75 m is 78 to 65%, a few points
under the first two passes; and a king standing up to 0.6 m behind a kubb 1.5 to 1.9 m away
falls about as often as it does behind one at 2 m (about a quarter of ON ON swings), where
it used to fall less.

## The inkast by level in 0.11.0

Jamie, 2026-11-21: the inkast is where the three levels differ most. A beginner tosses
the kubbs out: no group, almost no combinations. A club player knows the technique but
controls it less: some combinations, rarely more than a triple. A pro is precise, with
tight clusters, "6-7 kubbs all touching each other in the basket". "Spinning is the key
to kubbs touching. By spinning they land and then roll into each other."

- **The dead landing and the roll** are in the physics (docs/notes/physics.md "The dead
  landing"): a spun drill that arrives nose first, on line and not tumbling stops where
  it touches and rolls the way it was spun. One that flies wrong bounces with its spin.
- **The hand** is the level's: `plan.levels` `drillScatter` multiplies the release
  scatter (beginner 2, club 1, pro 0.35) for the computer's throw. It travels in a throw
  action's launch as `scatter`. Until 0.13 a player's hand was the level's too; from 0.13
  a person's is the meter's (`plan.scatterFor`: "The person's meter"), and `checkThrow`
  works it out again from the swing.
- **The aim** counts the run-on and the roll (`drill.slideFor`, `drill.rollFor`), so a
  marker is where a clean drill rests, whatever its taps.
- **The computer** (`autothrow.tune.inkast`): a beginner throws every kubb at the basket
  with no spin and wide swing mistakes (0.5 of a baton's). Club and pro spin one tap
  toward the sideline and lay a row: each kubb is aimed to rest flank to flank
  (`rowStep`, 7.5 cm) with the innermost kubb already lying by the basket. They differ
  in the hand (swing mistakes 0.26 and 0.06 of a baton's, and the release scatter
  above). `row = 0` in a level's entry brings back 0.10's clear spots and into-the-group
  aim, for the Gym to compare.
- **The Gym's human thrower** spins as the computer at its level does.

## The recorded hand beats club on the current meter (2026-11-22)

On the current meter the people recorded so far throw better than a club player: the
recorded hand (fit 2) fells an 8 m base kubb 43% of the time against a real club row of 19
to 27% (real games, all teams: 32.7%), lands a thrown kubb dead 78% of the time (the club
computer 56%), and beats the club computer in 86 games of 100 (`gym versus`, 300 seeds both
ways round).

The basis is thin: 212 recorded throws (133 batons, 79 thrown kubbs) from 6 matches and 4
players, one match 35% of them, all on engine 0.13.1 and its wider kubb bars (0.16 narrowed
a thrown kubb's bars to a baton's). The person's bars have not been narrowed on this
evidence: that waits for the owner's word (Q19 in docs/reference/QUESTIONS.md) and for more
recorded matches, about 200 throws a cell from 10 or more matches and 5 or more players.
Gym runs use fit 2 by default (`tools/gym/human-model.json`); `test_meter` and the meter's
tuning still judge against fit 1 (`tools/gym/human-model-0.7.json`), the hand the bars were
tuned with.

The refit and what it moves are in docs/notes/gym.md "Fitting the human thrower".

### Bars that bring the recorded hand to club (a measurement; nothing shipped)

What narrowing the standard meter's bars alone would do to fit 2's recorded hand, for Q19
(`tools/meterprobe.lua --parts hand,drill --n 400 --set plan.meters.standard.<k>=<v>`;
`gym versus --a "level=club;thrower=human" --b "level=<level>" --set ...`, 300 seeds both
ways round). The aims: a lone kubb at 8 m felled 27% of the time (the club row) and a
thrown kubb landed dead about as often as the club computer's (56%). One bar at a time
first (the recorded hand, x1; felled at 8 m / landed dead):

| change | 8 m | dead |
| --- | --- | --- |
| shipped (`powerHalf8` 2, `releaseHalf8` 7.5, kubb x1) | 44% | 78% |
| `powerHalf8` 1.6 / 1.3 / 1.0 / 0.8 | 42 / 41 / 42 / 41% | 67 / 62 / 49 / 42% |
| `releaseHalf8` 6 / 4.5 / 3.5 / 2.5 | 38 / 34 / 32 / 27% | 74 / 67 / 55 / 40% |
| kubb bars x0.75 / x0.55 / x0.4 (`kubbPower`, `kubbRelease`) | 44% | 61 / 43 / 28% |

The power bar hardly moves a baton (fit 2's people seldom miss the power by more than its
inside counts); the release bar does, and it narrows a thrown kubb's too (its bars are a
baton's times the kubb factors). Two candidates:

- **Moderate, A:** `releaseHalf8` 4.5 (from 7.5), nothing else.
- **Reaching the rows, B:** `releaseHalf8` 3.5 and `powerHalf8` 1.3, with the kubb factors at
  1.2 so a thrown kubb is not narrowed past the aim.

| | shipped | A | B |
| --- | --- | --- | --- |
| power bar half width at 4 / 6 / 8 m (degrees of backswing) | 5.6 / 3.8 / 2.0 | the same | 3.6 / 2.5 / 1.3 |
| release bar half width at 4 / 6 / 8 m (degrees on the clock) | 21.0 / 14.2 / 7.5 | 12.6 / 8.5 / 4.5 | 9.8 / 6.6 / 3.5 |
| the release bar whole at 8 m, as clock time (30 degrees an hour) | 15 degrees, 30 min | 9 degrees, 18 min | 7 degrees, 14 min |
| x2 felled at 4 / 6 / 8 m | 52 / 32 / 22% | 44 / 22 / 16% | 36 / 19 / 16% |
| x1 felled at 4 / 6 / 8 m (club rows 72 / 48 / 27) | 76 / 60 / 44% | 71 / 51 / 34% | 64 / 44 / 29% |
| x0.5 felled at 4 / 6 / 8 m | 88 / 79 / 67% | 86 / 73 / 62% | 83 / 70 / 56% |
| thrown kubb x2 / x1 / x0.5: landed dead (club computer 56%) | 38 / 78 / 92% | 24 / 67 / 91% | 19 / 54 / 88% |
| x1: median rest from its spot, within 0.3 m | 6 cm, 79% | 10 cm, 72% | 18 cm, 60% |
| the person (x1) against beginner / club / pro | 98.5 / 86.4 / 19.7% | 98.5 / 61.8 / 4.5% | 97.2 / 35.3 / 2.3% |

(B's x2 / x1 / x0.5 felled rows are with the kubb factors at 1, which change no baton.)
What it would feel like: A keeps the power as it is and narrows the release bar by two
fifths: at 8 m the stop must land within about 4.5 degrees of the target
either side, nine minutes of the clock where it is fifteen now. B asks for the backswing
within 1.3 degrees at 8 m and the stop within 3.5 (seven minutes): a long baton has to be
nearly exact, and the person wins about a third of games against club, where the owner's
target for a typical online player is about four in ten (owner-2026-11-21#s6). Both rest on
fit 2, 212 throws from 6 matches (docs/notes/gym.md); nothing was changed in the meter.

## The person's meter (0.13)

The owner, 2026-11-21 (`docs/reference/observations/owner-2026-11-21.md` `s8`): "player
level really should only mean for the computer opponent. It doesn't mean anything for the
human player. The human player should be playing based on their capabilities." Measured on
0.12.0, a person's perfect swing at a lone kubb 8 m away felled it 13% of the time at
beginner, 38% at club and 63% at pro (`build/meter-seed/perfectprobe.lua`, 400 throws): the
level's nerves were drawn on every throw, the person's as well as the computer's, and the
level also set the person's bars, so picking a harder computer made the person's own throw
harder.

Since 1.3.0 the person's meter has no nerves, a release bar of 5 degrees at 8 m, a release
pull inside the bar and on a thrown kubb, and three levels (Easy, Standard, Hard): "The
honest meter (1.3.0)" below. What follows is 0.13's meter as it was built.

- **A level is the computer's standard only.** `plan.levels` describes how the computer
  throws (`autothrow.cpuLevel`: pro's gauge with the level's nerves, tumble and hand). The
  computer's throws are unchanged (`tests/fixtures/cpu/choose.txt` passes untouched; the 13
  golden matches without a person keep every hash).
- **Every person throws on one meter.** The session plans a person's throw with
  `q.meter = throw.meterFor(s)` (`plan.meter()`, `plan.tune.meter` = `"standard"`), and
  `plan.solve` turns the meter into a level-shaped table for the throw's distance and
  projectile (`plan.meterLevel`), kept as the solution's `level`; `plan.launch` reads it
  from there as it reads a level. `throw.levelFor`, `s.level`, `defaultLevel`, a player's
  `level`, `Session:setLevel` and practice's `level` are still taken and kept, and change
  nothing in a person's throw. A second, wider meter is the Kid meter (0.15.0, below):
  another entry in `plan.meters`, picked by `throw.meterFor` from the throw state's `meter`.
- **The bars carry the difficulty by distance.** The half widths are `powerHalf8` (2
  degrees) and `releaseHalf8` (7.5) at 8 m, times `1 + widen x (8 - d)` (`widen` 0.45,
  never under `narrowMin` 0.5), the distance from the stance to the circle held to `nearM`
  .. `farM` (3 to 10 m); a kubb's 1.35 times that until 0.16 and a baton's since
  (`kubbPower`, `kubbRelease` 1; the Kid meter keeps 1.35). So 6.5 /
  24.4 at 3 m and under, 5.6 / 21 at 4 m, 3.8 / 14.2 at 6 m, 2 / 7.5 at 8 m. The power bar
  is never drawn thinner than 2 degrees either side at 8 m, so it stays usable on a phone
  and a crank. The session's bands are the solution's `powerLo..powerHi` and
  `releaseLo..releaseHi` as before (`bandEdges`, the aim view's `plan`), and `replan` runs
  when the circle or the stance moves, so a surface draws the new bars with no new field.
- **A degree is a degree.** Past the power bar the backswing counts one for one at every
  range: the same backswing carries the same distance whatever the target, less only the
  bar's own forgiveness (`powerHalf x (1 - inGain)`). A first calibration made a degree
  past the bar count up to 3.5 times at 8 m; it was taken out before the release because
  the same arm then threw different distances by where the target was (a 121 degree
  backswing carried about 6 m aimed at 6 m and 4.5 m aimed at 8 m), which a person cannot
  learn.
- **The release sets the line.** A real 8 m miss is mostly sideways (a kubb is about 0.4
  degrees wide from there), and a steady swing had no sideways input. For a person's
  baton (the king shot included) the part of the release past its bar pulls the throw off
  the line, `pullPerDeg` (0.15) degrees a degree (`plan.releasePull`): a late release, past
  the bar's top (HIGH), pulls left; an early one (LOW) pulls right. One fixed convention,
  not the shake's pull, so a player can learn it. Inside the bar there is none. It is an
  angle, so the miss in metres grows with the range by itself: 5 degrees late at 8 m is
  10 cm left, 10 degrees 21 cm; at 4 m half that. The loft still follows the release, and
  the verdict reads true: a release past its bar comes back HIGH or LOW and PULLED LEFT or
  RIGHT. The thrown kubb is not pulled (its scatter past a bar does that job), nor the
  computer. `checkThrow` takes the pull from the stop, which the loft pins.
- **The meter is honest.** Inside a bar an error counts `inGain` (0.1) of itself, at every
  range. A steady swing's shake counts `shakeIn` (0.1) of itself (`plan.shakeCounts`:
  `plan.shrink` with `steadyBelow` as the bar), so a steady swing does not tilt or pull the
  baton off a kubb; a shaky one counts in full past `steadyBelow`. The nerves are small and
  the same for every person: `nervesDeg` 0.12 (at 0.2 a steady dead-centre swing at 8 m
  came back PULLED 4% of the time, at 0.12 none in 400), `nervesLen` 0.008, `tumbleSd`
  0.015, tumble 0.5 turns. So every miss has a readable cause: SHORT, LONG, LOW, HIGH or
  SHAKY.
- **The thrown kubb.** One standard for every person, the bars by distance. The release
  scatter is `plan.scatterFor`: `drillScatter` 0.35 (pro's: a clean swing lands dead as
  pro's does) times `1 + scatterGain x` the shake as it counts `+ roughGain x` how far past
  a bar the swing went as a share of that bar (the larger of the two, at most `roughMax`
  2): `scatterGain` 3, `roughGain` 6. Inside both bars and steady it keeps the clean hand.
  `checkThrow` works it out again from the action's swing and tilt.

**The targets are the reference's rows** (docs/reference/PLAY.md, `play-levels.json`): the
recorded people throw like club players, a newcomer (their misses x2) like beginners and a
master (x0.5) like pros. For a lone standing kubb at 4 / 6 / 8 m: newcomer about 45 / 22 /
10, recorded about 72 / 48 / 27 (8 m: club's base kubb from 8 m, 19 to 27%), master about
88 / 70 / 45 (pro's 39 to 48). The recorded hand is held within about 4 points, the other
two are guides; the recorded swings were made on 0.12's wider bars, and people on a thin
bar will likely do better than the model, so the meter is set on the lower side.

Measured with `lua5.4 tools/meterprobe.lua --n 400 --ranges 2,4,6,8` (seed 1, a lone
standing kubb on grass, turned 0 to 90 degrees):

| | 2 m | 4 m | 6 m | 8 m |
|---|---|---|---|---|
| a perfect swing, fell | 100% | 100% | 100% | 100% |
| steady swings evenly inside both bars, fell | 100% | 100% | 100% | 99% |
| a dead-centre steady swing, fell | 100% | 100% | 100% | 100% |
| steady swings inside both bars, PULLED | 0% | 0% | 0% | 0% |
| the recorded hand x2 (a newcomer), fell (target) | 49% | 36% (45) | 18% (22) | 10% (10) |
| the recorded hand x1, fell (target) | 84% | 72% (72) | 50% (48) | 27% (27) |
| the recorded hand x0.5 (a master), fell (target) | 94% | 92% (88) | 80% (70) | 63% (45) |

The recorded hand is the Gym's fitted human thrower's club baton part, its misses about
the target centre scaled (`human.scale`). On 0.12.0 the same hand at club (club's bars,
inGain and nerves) felled 59 / 44 / 22 at 4 / 6 / 8 m (x1), 26 / 20 / 10 (x2), 89 / 73 / 27
(x0.5). The master sits above pro's row at 6 and 8 m (at 8 m most of a master's releases
stay inside the bar, so the pull rarely reaches it) and the newcomer under beginner's at
4 and 6 m: a narrower release bar with a smaller pull brings the master to 56 to 60 at
8 m but takes the recorded hand to 23 to 25 and the newcomer lower still, so the bars are
left where the recorded hand lands on its row.

Flights at 8 m (a clean swing but for the one error named; carry to the first touch of
the ground, the line's miss at the target, no nerves):

| swing | backswing | carry | side at 8 m | verdicts |
|---|---|---|---|---|
| clean | 131.3 | 8.0 m | 0 | ON ON STEADY STRAIGHT |
| backswing 6 short | 125.3 | 7.5 m | 0 | SHORT ON STEADY STRAIGHT |
| backswing 10 short | 121.3 | 7.0 m | 0 | SHORT ON STEADY STRAIGHT |
| backswing 15 short | 116.3 | 6.3 m | 0 | SHORT ON STEADY STRAIGHT |
| backswing 10 long | 141.3 | 9.2 m | 0 | LONG ON STEADY STRAIGHT |
| release 5 past the bar, late | 131.3 | 8.4 m | 10 cm left | ON HIGH STEADY PULLED LEFT |
| release 10 past the bar, late | 131.3 | 8.7 m | 21 cm left | ON HIGH STEADY PULLED LEFT |
| release 5 past the bar, early | 131.3 | 7.7 m | 10 cm right | ON LOW STEADY PULLED RIGHT |
| release 10 past the bar, early | 131.3 | 7.3 m | 21 cm right | ON LOW STEADY PULLED RIGHT |

A drilled kubb onto the basket's spot (1.9 m out, 4.75 m), one tap of spin, 400 drills:

| thrower | median rest from the spot | within 0.3 m | landed dead | scatter |
|---|---|---|---|---|
| a person, the recorded hand (club drill part) | 8 cm | 74% | 74% | 0.88 |
| a person, steady swings inside both bars | 5 cm | 98% | 94% | 0.36 |
| a person, dead-centre steady | 2 cm | 98% | 96% | 0.36 |
| the computer at club | 8 cm | 80% | 55% | 1.00 |
| the computer at pro | 3 cm | 98% | 96% | 0.35 |

In the Gym (docs/notes/gym.md "The person's meter") each hand's game rows are set beside
the reference row it should sit in.

### The honest meter (1.3.0)

The owner approved, 2026-11-26: "kubb-engine 1.3.0 with the honest person's meter (no
nerves for people, the release pulls batons and kubbs, release bar 5 at 8 m),
Easy/Standard/Hard player levels as bar widths". The rules it follows: what the player does
shows in the result; there is no hidden random draw on a person's throw; a perfect throw
always lands; an easier level means wider bars and never makes a good throw fail; and a
drilled kubb is not placed "literally wherever you want".

**What the recorded matches showed.** 464 throws on the 0.13-era meter, from 20 matches.
Batons at 8 m felled 48% overall, and 79% of those whose swing was inside both bars: the
release bar was wide enough that a swing well off the centre still came back ON, and
nothing told the player why a good-looking throw missed. Thrown kubbs landed a median 7 cm
off the line sideways, with all of their error along the throw: inside the bars a kubb went
exactly where it was aimed, so a person could drill it anywhere.

**What changed** (`plan.meters.standard`; the Kid meter and the computer's levels are not
touched, so the meter alone left the computer's throws bit-for-bit as in 1.2; the aim by
the baton's turn below moves 30 of `tests/fixtures/cpu/choose.txt`'s 480 cases, all close
club and pro batons, "The bars' corners"):

- **No nerves for people.** `nervesDeg`, `nervesLen` and `tumbleSd` are 0 (they were 0.12,
  0.008 and 0.015). The draws are still taken from the swing's seed, so the stream is the
  same length, but each multiplies to exactly 0: the same swing gives the same throw,
  every time. `checkThrow` then pins the swivel to the swing to within rounding.
- **A narrower release bar.** `releaseHalf8` 5 degrees at 8 m (was 7.5): 14.0 / 9.5 / 5.0
  at 4 / 6 / 8 m. The power bar is unchanged (5.6 / 3.8 / 2.0).
- **The release pulls inside the bar too.** `edgeM` 0.035 (0.05 in the first draft; "The
  bars' corners"): a release at the bar's edge turns the line by the angle 3.5 cm makes at
  the throw's distance, straight through to the
  centre (`plan.releasePull`: `-e x er / h` inside, `e = atan(edgeM / d)`), and past the
  edge `pullPerDeg` (0.25 a degree, was 0.15) is added on, so the pull is continuous. A late release
  still pulls left and an early one right. A swing inside both bars still fells a lone
  kubb at every range, at the bars' very corners too.
- **The thrown kubb is pulled too.** `kubbPull` 0.15 degrees a degree past the bar and the
  same edge pull inside it, so a drill's error is sideways as well as along; inside a bar
  its error counts `kubbInGain` 0.3 (a baton's `inGain` stays 0.1), so a kubb inside the
  bars still lands near its spot but not on it.

**Three levels for a person: Easy, Standard, Hard.** A player entry's `throw` (`"easy"`,
`"standard"`, `"hard"`; absent is standard) picks the meter that person throws on
(`plan.meters.easy`, `.standard`, `.hard`; `throw.meterFor`). They differ only in their bars
and in how much an error inside a bar counts, never in randomness: there are no nerves on
any of them.

| meter | power / release at 8 m | at 6 m | at 4 m | `inGain` | `kubbInGain` |
| --- | --- | --- | --- | --- | --- |
| easy | 5.0 / 12.0 | 9.5 / 22.8 | 14.0 / 33.6 | 0.04 | 0.12 |
| standard | 2.0 / 5.0 | 3.8 / 9.5 | 5.6 / 14.0 | 0.1 | 0.3 |
| hard | 2.0 / 3.5 | 3.8 / 6.6 | 5.6 / 9.8 | 0.1 | 0.3 |

**Easy is standard's meter (3.1.1).** Jamie, 2026-12-14: "the diff between easy and
standard should be the speed of the throw with easy slower. And then standard to hard should
be the targets are smaller." So `plan.meters.easy` now has standard's bars and gains, and
the clients slow Easy's timed release instead: a tap's timing error times the ring's speed
is its error in degrees, so a slower ring is the wider bar, felt in the hand rather than
drawn. Hard keeps its narrower release bar. The easy row in the table below, and the
measurements after it, are the meter from 1.3.0 to 3.1.0, kept for the record; on 3.1.1
easy's numbers are standard's.

Easy's gains were lower because its bars were wide: at the standard gains a steady swing
anywhere inside easy's bars drilled only 61% of kubbs within 0.3 m and felled 96 to 99% of
lone kubbs, which breaks "an easier level never makes a good throw fail". A Kid match keeps
the Kid meter for every person, whatever their level.

Measured with `lua5.4 tools/meterprobe.lua --n 400 --ranges 4,6,8 --meter <name>` (seed 1;
the recorded hand is fit 2, `tools/gym/human-model.json`). Before is 1.2.0's standard meter.
A lone standing kubb, felled at 4 / 6 / 8 m:

| | before | easy | standard | hard | target |
| --- | --- | --- | --- | --- | --- |
| a perfect swing | 100 / 100 / 100 | 100 / 100 / 100 | 100 / 100 / 100 | 100 / 100 / 100 | 100 |
| steady swings inside both bars (PULLED) | 100 / 100 / 100 (0) | 100 / 100 / 100 (0) | 100 / 100 / 100 (0) | 100 / 100 / 100 (0) | 100 |
| the recorded hand x2 | 53 / 33 / 24 | 66 / 48 / 28 | 41 / 22 / 16 | 24 / 16 / 13 | beginner 45 / 22 / 10 |
| the recorded hand x1 | 76 / 62 / 44 | 83 / 71 / 58 | 69 / 50 / 29 | 57 / 36 / 22 | club 72 / 48 / 27 |
| the recorded hand x0.5 | 87 / 79 / 69 | 90 / 84 / 81 | 86 / 71 / 60 | 82 / 66 / 46 | pro 88 / 70 / 45 |

Read across: Standard puts the recorded hand on club's row (it was well above it), Easy x2
(a newcomer on Easy) near club's row, and Hard x0.5 (a strong player on Hard) on pro's,
with the recorded hand on Hard clearly under club.

A drilled kubb onto the basket's spot (1.9 m out, 4.75 m), one tap of spin, 400 drills:
median rest from the spot, within 0.3 m, landed dead.

| thrower | before | easy | standard | hard |
| --- | --- | --- | --- | --- |
| the recorded hand x2 | 46 cm, 40%, 38% | 15 cm, 70%, 78% | 70 cm, 27%, 24% | 80 cm, 21%, 16% |
| the recorded hand x1 | 6 cm, 79%, 78% | 7 cm, 88%, 91% | 19 cm, 65%, 66% | 25 cm, 56%, 54% |
| the recorded hand x0.5 | 4 cm, 93%, 92% | 4 cm, 98%, 96% | 8 cm, 90%, 90% | 9 cm, 87%, 86% |
| steady swings inside both bars | 4 cm, 98%, 96% | 10 cm, 98%, 95% | 10 cm, 97%, 94% | 10 cm, 97%, 94% |
| a dead-centre steady swing | 2 cm, 98%, 96% | 3 cm, 98%, 95% | 3 cm, 98%, 95% | 3 cm, 98%, 95% |
| the computer at club / pro | 8 cm, 79%, 56% / 3 cm, 98%, 96% | the same | the same | the same |

A steady drill inside the bars now rests about 10 cm from its spot where it rested 4 cm
from it: still a good kubb, no longer one placed to the centimetre.

**What to watch.**

- Hard's power bar is 2.0 degrees either side at 8 m (1.5 in the first draft), the
  2-degree floor 0.13 kept so the bar stays usable on a phone and a crank; at 2.0 it is
  standard's at every range, so Hard differs by its release bar (3.5 at 8 m against 5).
  The recorded hand on Hard still fells clearly under club's row and x0.5 sits on pro's.
- The recorded matches were thrown on the old meter. People on narrower bars will likely
  aim more carefully than the model, so the meter is set on the lower side again.

### The bars' corners (1.3.0)

The rule is that any swing inside both bars lands. The honest rows above draw swings across
the inside of the bars; this measures the worst of them, a steady swing (shake 0) with a
full flick at each corner of both bars and each edge's midpoint, 0.999 of each half width,
at a lone kubb turned 0 to 90 degrees:

    lua5.4 tools/meterprobe.lua --parts corners --meters easy,standard,hard,kid
      [--corner-step 0.5] [--corner-yaw 15]

On the first 1.3.0 draft that grid (3 to 10 m every half metre, every 15 degrees, 840
throws a meter) missed on every meter, and a perfect swing missed too, between 3.1 and
3.9 m. Two causes:

- **The aim height assumed an upright baton.** `plan.aimZFor` puts the baton's centre 0.173
  m up, right for a baton that arrives upright (half a turn). Under release 15 the drive
  eases the turn (`driveTurnToDeg`), so at 3 to 4 m the baton arrives 0.22 to 0.41 turns
  round, nearly lying down, and its centre at 0.173 m carried its body over the 15 cm kubb.
  1.2.0 has the same band. From 1.3.0 (`plan.tune.aimByTurn` 1) `plan.solve` works out how
  far round the baton is at the kubb and, when it is short of a half turn, lowers the
  centre by the half length it has tipped (`hl x (1 - |cos|)`) and solves the line again
  for that height. A baton that has turned half a turn or more keeps its plan: from release
  15 up every level turns its own 0.5 or 0.62, so those plans are bit-for-bit as in 1.2. This is the plan, not the person: the computer's close drives get it too (30 of
  choose.txt's 480 cases, club and pro batons under release 15), and the drive floors at 3
  and 4 m drop to 8.9 and 11.6 (were 9.3 and 12.3; "The drive").
- **The edge pull was wider than a corner can take.** At `edgeM` 0.05 a release at the
  bar's edge put the baton's centre 5 cm off the kubb's, and with the power at its edge too
  a corner swing glanced off. Tried 0.02 to 0.05, alone and with the pull shrinking as the
  power goes to its edge (a "diamond"): 0.035 with no diamond is the widest that misses
  nothing on the grid. The smaller pull raised the recorded hand's rows (standard x1 to 53%
  at 6 m against 48), so `pullPerDeg` past the bar goes from 0.15 to 0.25, which puts a
  release just past the edge about where it was pulled before and the rows back on club's.

Misses on the grid, final settings (Hard 2.0 / 3.5 at 8 m):

| meter | 3 to 10 m every 0.5 m, every 15 degrees (840) | every 0.25 m, every 5 degrees (4408) |
| --- | --- | --- |
| easy | 0 | 0 |
| standard | 0 | 1 (7.75 m, long and early, turned 70) |
| hard | 0 | 0 |
| kid | 10 (9.5 and 10 m) | not run |

The one dense-grid miss is a kubb struck hard that tilts past 70 degrees and rights itself,
a chaotic edge of the contact, not a line that misses. The Kid meter keeps its nerves (a
seeded draw), so its misses are draws past the bars' far end, not corners. `test_meter`
pins the corners and edges at 3.5, 5 and 8 m, turned 0, 45 and 90, on each player level.

## The Kid meter (0.15)

> **Removed in 2.1.1** (Jamie, 2026-12-09: "remove kid mode from throwing wood entirely").
> Kid mode, its rules, meter and computer are no longer in the engine (docs/notes/kid-mode.md
> "Removed (2.1.1)"). What follows is kept as the record of what was built and measured.


A Kid match (docs/notes/kid-mode.md) plans and launches every person's throw on
`plan.meters.kid`: the session gives its throw state `meter = "kid"` (`session.meterOf`) and
`throw.meterFor(s)` returns `plan.meter(s.meter)`; `checkThrow` holds the throw to the same
meter (`ctx.meter`). The same shape as the standard meter with other numbers, and one field
of its own:

| | standard | Kid |
|---|---|---|
| `powerHalf8`, `releaseHalf8` (half widths at 8 m) | 2, 7.5 | 11, 30 |
| `widen` (how much wider a degree a metre nearer) | 0.45 | 0.3 |
| bars at 6 m / at 3 m and under | 3.8 / 14.2, 6.5 / 24.4 | 17.6 / 48, 27.5 / 75 |
| `inGain` (an error inside a bar counts) | 0.1 | 0.02 |
| `pullPerDeg` (the release's pull past its bar) | 0.15 | 0.08 |
| `shakeGain` (the shake past STEADY) | 0.75 | 0.5 |
| `roughGain` (a kubb's scatter past a bar) | 6 | 3 |
| `flickIn` (a soft flick's shortfall counts) | none: in full | 0.3 |

- **The honest rule holds.** Inside both bars and steady the throw goes where aimed: 100%
  of such swings fell a lone kubb from 2 to 6 m and 99% at 8 m. The in-bar gain is smaller
  because the bars are wider: at 0.1 a tenth of a 17-degree power error is 1.7 degrees,
  enough to land a baton 0.4 m long at 6 m, and a child's swings inside the bars missed one
  in five.
- **The flick** (`flickIn`, read by `plan.launch` and kept by `plan.meterLevel`): the flick
  that counts is `1 - flickIn x (1 - flickFrac)`, for the speed, the power verdict and the
  tumble alike, so SHORT still means short. `checkThrow` starts the flicks it allows from
  `minFlickFrac` so counted.
- Calibrated with `tools/meterprobe.lua --meter kid --hands 3,2,1` (`--meter` names the
  meter; on the Kid meter a helicopter counts as thrown, as the Kid rules do): the recorded
  hand with its misses tripled, a small child, fells a lone kubb 3 m away 80% of the time
  and one 6 m away (a base kubb from the Kid line) 54% (82 / 80 / 75 / 54 / 29 at 2 / 3 /
  4 / 6 / 8 m); on the standard meter the same hand fells 31% and 10%. The full table is in
  docs/notes/kid-mode.md.

## The drive (0.16)

The owner, from two reports on 0.15.1 (`docs/reference/observations/owner-2026-11-22.md`):
at a tight group from the baseline his two batons felled the front kubb only (`s1`), and
from the advantage line 1.4 m from a group the default arc was "normal and far too soft"
(`s2`: "We need a way to throw low and hard into a group"); after the next match, "When
throwing at a close Kubb players do not even have the baton flip. It comes out of the hand
and powers into the group" (`s3`). Until 0.16 a baton could not be thrown flat or down:
the plan's floor was a release of 15 (half past 5, loft 7) and the speed went with the
distance, so at 1.4 m the hardest throw the plan allowed was under 4.5 m/s.

**What was measured first** (`lua5.4 tools/driveprobe.lua`, the two positions written out
by hand in `tests/fixtures/drive/positions.lua`, 150 to 300 throws a setting with a seeded
jitter of 0.6 degrees of aim, 1 degree of loft, 3% of speed, 6 degrees of tilt and 0.06
turns). Kubbs felled per baton and the share felling two or more, each launch at the speed
that puts the baton's centre through the front kubb at the plan's aim height
(`plan.aimZFor`, 0.17 m: a vertical baton's lower end 0.3 of the way up the kubb):

| group 1, 4.17 m from the baseline | loft | m/s | backswing | kubbs | 2+ | the baton at rest |
|---|---|---|---|---|---|---|
| 0.15's default | 12.4 | 8.3 | 112 | 1.60 | 57% | 0.7 m past the group, half of them wide |
| loft 8 | 8 | 9.4 | 123 | 1.81 | 63% | 1.4 m past |
| loft 5 | 5 | 10.6 | 134 | 2.31 | 78% | 1.5 m past |
| flat | 0 | 14.4 | 168 | 2.54 | 81% | 4.3 m past |

| group 2, 1.42 m from the advantage line | loft | m/s | backswing | kubbs | 2+ | the baton at rest |
|---|---|---|---|---|---|---|
| 0.15's default | 5.0 | 4.4 | 74 | 1.67 | 64% | in the group |
| flat | 0 | 5.4 | 84 | 1.85 | 75% | in the group, 16% past |
| loft -5 | -5 | 6.9 | 98 | 1.99 | 92% | 59% past, 15% wide |
| loft -10 | -10 | 11.3 | 140 | 2.17 | 96% | 2.8 m past |

Lower and harder fells more in this physics at both, as long as the baton still meets the
kubb's face: aimed through its middle (7.5 cm, a vertical baton's lower end in the turf)
the same lofts fell no more than the default (1.4 to 1.8), and at the old default the
reported player's own soft flick (SLOW) fell fewer still. The baton goes on through the
group and past it, or off it to the side; it does not go over. A baton that does not
turn end over end (`--turn 0`) fells as many or more (group 1 at loft 5: 2.48; group 2 at
-5: 2.04). The reference engine (below, "The force carried into a group") agrees on what
these throws fell.

**The release scale.** One ARC control, its range extended down: under `driveKneeDeg` (15,
half past 5, loft 7) the planned loft falls on a steeper line to `loftAt0` (-15) at a
release of 0, 6 o'clock (`plan.loftFor`; `releaseMinDeg` 0, `loftMinDeg` -15). Above the
knee every loft is as before. The swing's error about a plan keeps the one line's slope, a
third of a degree of loft a degree of release, whatever the plan (`plan.launchLoft`): a
release 10 degrees early costs 3.3 degrees of loft at a drive as at a lob, so a drive is
not a trap for an early stop, and a plan from the knee up launches bit for bit as before.
A thrown kubb has no drive: its release starts at the knee and its loft is the one line's
(`plan.clampRelease(r, "kubb")`, `plan.loftFor(r, true)`).

**The plan for a drive** is the plan as before: `plan.solve` carries the baton's centre
through the target at the aim height (`plan.aimZFor`, nearer the kubb's face under
`flight.tune.nearM`) from the hand `flight.handAt` gives for the distance, at whatever
loft, flat and downward included; the speed is what that line needs, so the power target
moves out with it (a longer backswing), and the meter's bars are the distance's as
before. The aim arc draws the same parabola from the hand to the face, down as well as
up.

**The floor.** A release is planned no lower than the lowest the swing can make: the
planned speed at most `plan.speedFor(driveBackMaxDeg)` (140 degrees, about 10.9 m/s, 9
past a baseline baton's 131) and the line one the hand can make (a hand 0.6 m up cannot
throw down onto a kubb 4 m away). `plan.solve` raises a plan under the floor to it (only when the plan is under the knee and
its line does not fit; from 0.18.0 by Illinois steps from the line's geometric limit,
kept for the last geometry, about what a default plan costs: 0.02 ms in desktop Lua at 2
to 6 m where 0.16's 24 bisection steps, each line no speed reaches running 3000 carry
steps, cost 0.58 to 0.71 ms), and never past the knee, so from the knee up nothing changes: at 8 m the floor is the knee.
That cheap floor held only while the stance and circle repeated: a kept drive raised to a
new floor (the circle or the stance moved) cost about 0.47 ms at 2 to 5 m, because the
search's first line (the 6 o'clock release) and its start just over the line straight at
the aim both pass within 1e-4 m of the aim and their carries ran 3000 steps to return nan.
From 1.0 a line whose drag-free speed, `sqrt(g R^2 / (2 cos^2 e (R tan e + hz)))`, is
already past the swing's top speed is unfit with no carry (drag only adds to the speed a
line needs: over every line with the hand over the aim, the carry speed was measured at
1.004 times the drag-free speed or more wherever that is near the top speed, and no line
the carry takes is refused), the top speed is worked out once for its tune, and a line
that fits keeps its carry for the plan. In desktop Lua a kept drive raised to a new floor
costs 0.025 to 0.09 ms (worst 0.16) and a default plan 0.005 to 0.008 ms (0.017 to 0.019
on 0.18). Over 1 to 8 m every centimetre, three stances and the ground, kubb and king aim
heights, the floor moves by under 1e-7 degrees except where the carry speed itself steps
(it is not monotonic by about 1e-3 m/s where the carry's last midpoint step changes): at a
kubb 2.21 m away the search now finds the lower of two roots 7e-4 degrees apart. No
golden plan moves.
The floor by distance (a kubb's aim height, the person's meter): 0.0 at 1 m, 0.3 at 1.5
m, 5.0 at 2 m, 8.9 at 3 m, 11.6 at 4 m, 14.8 at 5 m, 15 from 6 m (9.3 and 12.3 at 3 and 4 m
until 1.3.0's aim by the baton's turn, "The bars' corners"). `aim.controls.arc.min`
is that floor for the throw in hand (`docs/SESSION.md`).

**The turn** (`driveTurnToDeg`). Under the knee the planned tumble eases from the level's
own at the knee's loft (7) to none at a release loft of -4 and under: a close drive leaves
the hand upright (tipped forward as the short throw's hand tips it under `nearM`) and
arrives near upright, a small part of a turn. Its tilt is the swing's, so the helicopter
rule (`legalTiltDeg`) is as before: a drive is legal exactly when another throw with the
same swing would be. The nerves' turn draw is added as before and the rate never goes
under `tumbleMin` (no backspin), so `session/check`'s tumble bound already holds.

**The default** (`plan.tune.arcLine`, `plan.arcFor(kind, d)`). One line by distance for
every target, as Jamie ruled on 2026-11-20 ("arc based on target is just obviously
wrong"), lowered: knots of distance and release, straight between: 15 at 1 m and under
(the point-blank bowl, unchanged), 6 at 1.5 m, 13.6 at 4 m, 37.5 at 6 m, 60 at 8 m, and from
8 m out the line before (`plan.sharedArcFor`, which the computer keeps until its drive is
switched on). A first version gave the lowered line to field kubbs only; measured (below),
the king and a Kid match's base kubbs hold on it, so every target takes it (Q18, closed).
What a newcomer who touches nothing throws:

| distance | release | launch loft | m/s | backswing | turns | 0.15's loft and m/s |
|---|---|---|---|---|---|---|
| 1.5 m | 6.0 | -4.6 | 6.5 | 95 | 0 | 5.2, 4.6 |
| 3 m | 10.6 | 0.5 | 10.0 | 128 | 0.20 | 9.5, 7.1 |
| 4 m | 13.6 | 4.9 | 10.3 | 131 | 0.41 | 12.0, 8.1 |
| 6 m | 37.5 | 14.5 | 10.0 | 128 | 0.5 | 17.0, 9.5 |
| 8 m | 60 | 22.0 | 10.3 | 131 | 0.5 | the same |

On the two positions (300 throws each, the same jitter): group 1 falls 1.93 a baton (65%
two or more) to the new default against 1.60 (57%), group 2 1.95 (90%) against 1.67
(64%). `tests/lua/test_drive.lua` pins both at a margin of 0.15 kubbs a baton (at n = 60 it
measures +0.31 and +0.33).

**What else it reaches.** In play the line moves a throw at something other than a field
kubb under 8 m in three places: the king from the baseline (4 m), a Kid match's base kubbs
from the Kid line (6 m) and its king, and an empty spot. Measured, the lowered line against
the two lines (field kubbs lowered, the rest on the line before):

- the king at 4 m (`tools/meterprobe.lua --king --ranges 4 --n 600`, a lone king): a perfect
  swing fells it 100% on both; the recorded hand 87% before and 89% on the one line, a
  newcomer (x2) 54% and 62%, a master (x0.5) 97% and 97%
- the king in the Gym's matches (human thrower, 300 matches a configuration): king shots
  that toppled it 88.4% / 84.0% / 85.3% (beginner / club / pro hand) before, 94.2% / 83.6% /
  88.6% after (n 308, 354 and 334; club's 0.4 point fall is well inside its interval of
  about 4); games lost to a king knocked down early 3.0% / 0.3% / 0.3% before, 2.7% /
  0.3% / 0.3% after; base kubbs from 8 m unchanged; base kubbs from an advantage line 58.2%
  / 53.7% / 53.7% before, 59.0% / 55.7% / 57.8% after
- a Kid match (the Kid meter, `--meter kid`): a lone base kubb at 6 m, a small child's hand
  (x3) 54% before and 56% after, x2 76% and 76%, x1 91% and 91%; the king at 4 m 83% and 86%,
  92% and 93%, 97% and 97%. In the Gym's Kid matches (`--rules kid`, human thrower) king
  shots that toppled it 96.2% / 99.7% / 96.5% before and 96.2% / 98.7% / 96.8% after, base
  kubbs from the Kid line and turns a game unchanged. (The Gym's `--rules kid` was read and
  never passed to its matches until 0.16.0; it is now.)

**At a lone kubb** (`tools/meterprobe.lua --arc line|shared`, 300 throws): the recorded hand
fells a lone field kubb 85% / 85% / 69% at 1.5 / 2 / 4 m on 0.15's default and 89% / 93% /
71% on the drive; a newcomer (x2) 50% / 49% / 35% against 67% / 77% / 38%. On the Kid meter
a small child's hand (x3) 79% / 83% / 78% at 1.5 / 2 / 3 m against 85% / 88% / 85%: from the
Kid line the drive is the kinder throw. A perfect swing fells it every time on both.

**What did not change.** Base kubbs from 8 m, the king, every plan from the knee up and
the computer's throws (`cpu.tune.drive` was off in 0.16, on at club and pro from 0.18.0:
`docs/reference/plays/field.md` `field.drive`) launch bit for bit as before; `tools/physdump.lua` is unchanged. The Playdate's
crank feeds the same arm degrees (`core/swing`, the device traces in `test_swing`
unchanged); a plan under the knee costs it one bisection when the plan changes, never per
frame.

### The force carried into a group

The owner (`s3`): "Batons are not carrying enough force into the kubbs. That is why we
aren't getting triples and more at the rate that real games get them." Measured against
MuJoCo (`tools/mjref`, `export.lua --cases drive`, then `ours.lua`, `mjsim.py` and
`tools/mjref/drive.py`; 2026-11-22). Two kinds of case:

- **The two positions**, 30 jittered throws a setting in both engines (no stakes, the
  "mech" ground both can model). Kubbs felled per baton, ours against MuJoCo's four
  solver variants: group 1 at 0.15's plan 1.73 against 1.60 to 1.83, flat 1.80 against
  1.37 to 1.60; group 2 at 0.15's plan 1.60 against 1.73 to 1.77, flat 1.60 against 1.40 to
  1.63, -5 1.40 against 1.57 to 1.67, a standing hand at -10 1.80 against 1.90 to 2.07. At n
  = 30 a difference under about 0.3 is noise: on what a drive fells the two engines agree,
  ours a little under at the advantage line and a little over from the baseline. Where the
  baton goes differs: from the baseline flat, ours stops 3 m past the group and MuJoCo's
  runs 5 to 7 m (the turf's run-on, measured before: docs/notes/reference-engine.md).
- **A column of three** face to face along the throw, 0.5 cm or 3 cm apart, struck level
  at the aim height by an upright baton not turning or turning at 12 rad/s, at 6, 8, 10
  and 12 m/s: each kubb's peak energy and momentum. With 3 cm gaps the variants agree and
  ours gives the front kubb 15 to 30% less energy (10 m/s, no turn: 2.53 J against 3.03 to
  3.16; turning: 2.81 against 3.77 to 4.12) and the second about 20% less (0.79 against 0.97
  to 1.03). Touching (0.5 cm), ours keeps the blow in the front kubb (10 m/s: 2.53, 0.38,
  0.36 J down the column) where MuJoCo's reference and half-step variants pass it on (1.57
  to 1.61, 1.40 to 1.44, 0.88), but its stiff variant is close to ours (1.09, 0.49, 0.48):
  MuJoCo does not agree with itself there. In every column case all three kubbs fall in
  both engines, so none of it changes a count.

- **A column of six**, the same blows (8 throws a column: 6 to 12 m/s, turning or not):
  kubbs toppled of 48. With 2 mm between faces ours topples 7 (8 on the game's ground)
  against MuJoCo's 23 (reference), 19 (half step), 15 (stiff) and 35 (soft); with 5 mm, 11
  (13) against 15, 18, 16 and 14. Here every variant topples more than ours: in a column
  that stands all but touching, ours keeps the blow in the first two kubbs and the rest
  move together slowly, where the reference passes it down the column. This is the study
  behind Q16's third cause (a touching column of six toppling 0.10 of the time against
  0.62 to 0.74), confirmed.

What it is not, in ours (`build`-only probes of the column of six, 2 mm, the "mech"
ground): 12 velocity passes, 16 bounce passes, no warm start, a smaller slop, a slower
push and a contact margin of 0.5 or 1 mm move it by at most 4 kubbs of 48. What moves it is
the material between kubbs: friction `pairMu` 0.2 topples 26, bounce `pairE` 0.6 topples
19. But MuJoCo is given the same 0.4 and 0.35 and topples 15 to 35, so the numbers are not
wrong; how ours solves two kubbs pressed face to face (`collide.boxBox`'s contacts and the
pair solve in `core/world`) loses what the same numbers pass on in the reference.

No physics change was made in 0.16.0. On the counts the game scores from realistic groups
(the two positions) the engines agree within sampling, and the column of six, where the
reference does support a change, needs the box-box contact itself reworked and measured
against `tools/physdump.lua`, the Gym's rows that must not move (base kubbs from 8 m, the
king, the inkast's settling, the touched-and-stood rate) and this column: work of its own,
with the column of six as its test (`tools/mjref` `--cases drive`). Changing `pairMu` or
`pairE` instead would put the cause in the wrong place, and the 23.5% touched-and-stood
rate argued against lower friction (that figure is the Gym's recorded-throw bank, people's online throws played on the engine they were made on (0.2 to 0.7), not a measurement of real wood; no real rate
exists: docs/notes/gym.md "The recorded-throw bank"). What the reference and the owner
agree on now is the throw: a harder, lower baton fells more, and that is what 0.16 gives
the person. The doubles and triples the Gym gained (below) come from it.

That work was done on 2026-11-22 (docs/notes/physics.md "A blow down a column"): kubb on
kubb alone and the piles of a throw-in agree with the reference or fell more; the column
of six struck by a baton is still the one case outside its band, and no sound change to
the contacts brought it in, so the physics is as it was. The front kubb's 15 to 30% less energy was
found since: the blow was held low on its face, fixed in 0.18.0 (physics.md "The baton's
blow"); the columns did not move with it.

### The thrown kubb on the person's meter (0.16)

The owner (`s4`): "Drilling physics is great. Amazing. But the player can now drill too
good." The physics of the kubb's flight and landing is unchanged. On 0.15 a thrown kubb's
bars were 1.35 times a baton's (`kubbPower`, `kubbRelease`), so most of the recorded hand's
drill swings fell inside both and kept the clean hand (`drillScatter` 0.35, pro's): they
landed dead 74% of the time, against the club computer's 56%. From 0.16 a kubb's bars are a
baton's (`kubbPower` and `kubbRelease` 1); what an error inside or past them costs is as
before. `lua5.4 tools/meterprobe.lua --parts drill --n 400` (one tap of spin onto the
basket's spot, 1.9 m out and 4.75 m deep, an empty half):

| thrower | median | rms | within 0.15 m | within 0.3 m | landed dead | out | scatter |
|---|---|---|---|---|---|---|---|
| recorded hand x1, 0.15 | 8 cm | 79 cm | 64% | 74% | 74% | 2% | 0.88 |
| recorded hand x1, 0.16 | 16 cm | 82 cm | 50% | 62% | 62% | 3% | 1.33 |
| recorded hand x0.5 (a master), 0.15 | 4 cm | 35 cm | 90% | 95% | 93% | 1% | 0.43 |
| recorded hand x0.5, 0.16 | 4 cm | 30 cm | 85% | 87% | 89% | 1% | 0.54 |
| steady inside both bars, 0.15 and 0.16 | 4 to 5 cm | 9 to 12 cm | 96 to 97% | 98% | 94 to 97% | 0% | 0.36 |
| dead centre, steady | 2 cm | 9 to 10 cm | 97% | 97 to 98% | 96% | 0% | 0.36 |
| the computer at club | 8 cm | 30 cm | 69% | 79% | 56% | 2% | 1.00 |
| the computer at pro | 3 cm | 9 cm | 97% | 98% | 96% | 0% | 0.35 |

So the recorded hand now lands dead about as often as the club computer and groups a
little looser than it near the spot, a steady hand inside the bars is a pro's, and a
perfect swing lands where it was aimed. Narrower still (0.8, 0.6) took the recorded hand
under half within 0.3 m, below the club computer on every column. The Kid meter is its own
entry and keeps 1.35. The Gym's groups by thrower are in docs/notes/gym.md "The drive".

### A hard throw's power bar (0.18.0, not shipped)

The person's power bar went by the distance alone, so a drive at 3 m on a full swing
(10 m/s, a backswing of 128) held a 3 m bar, 6.5 degrees either side, where the same swing
at 8 m holds 2. The recorded swings say a full swing is the harder one to hold: `node
tools/gym.mjs fit <records>` (273 recorded batons on engines 0.2 to 0.7) prints a baton's
misses by the backswing its plan asked for, and a plan of 125 degrees or more was missed
by a median 7.6 degrees of backswing (17 throws) against 4.2 and 4.4 under 110 and from
110 to 125 (183 and 73), its release by 13.1 against 8.9 and 9.5. (Those hard plans were
mostly baselines; the sample cannot tell the distance from the power.)

Built in 0.18.0 and not shipped: a baton's power bar on the standard meter could also go by
its planned speed (a meter's `powerSpeed`, read by `plan.meterLevel`; the standard meter
has none): the speed counts as the distance a throw on the line before needs it at (5.5
m/s 2 m, 7.1 3 m, 8.1 4 m, 8.9 5 m, 9.5 6 m, 10.3 8 m, straight between), and the bar is
that distance's when it is farther than the target. Bars (half widths, degrees), measured:

| distance | the line's speed | power bar as shipped | with `powerSpeed` |
|---|---|---|---|
| 1.5 m | 6.5 | 6.5 | 6.5 |
| 2 m | 8.3 | 6.5 | 5.4 |
| 3 m | 10.0 | 6.5 | 2.7 |
| 4 m | 10.3 | 5.6 | 2.1 |
| 6 m | 10.0 | 3.8 | 2.7 |
| 8 m | 10.3 | 2.0 | 2.0 |

With it, the recorded hand felled a lone kubb at 4 m 62% where it fells 71%, its field
misses in matches were 32.1% (29.6% without), and against the club computer with both
driving it scored 48.0% where without it scores 57.5% (53.6 to 61.4). It was left off
(2026-11-22): the evidence is 17 recorded throws that cannot separate the distance from
the power; the win rate it corrects comes from a human model whose inkast groups are
looser than real ones; a drive is forgiving of a power error by its nature (a flatter,
harder ball still meets the kubb's face, so a narrow bar is not what the throw asks); and
it took back the throw the owner had just asked for. The person ahead of the club
computer (57.5% for the recorded hand) is open, to be measured again when the human model
is refitted from matches played on 0.16 and later.

### Coming down on top (0.18.0)

From 0.16.0 the Gym's human club thrower's batons "came down on top" of a kubb (the
contact within 1 cm of its top, its normal near vertical) on 6.2% of throws where they did
on 3.1% before, against the owner's estimate of at most 3 to 5. Two sweeps (40 matches,
human club): the aim height (`aimHeightShare` 0.2 against 0.3) moves it by nothing (6.3%
against 6.2%); the drive's turn does it all (`driveTurnToDeg` -40, a drive that keeps most
of its half turn, 3.2%). A baton that does not flip arrives near upright with its lower end
leading, and one a little high puts that end on the kubb's top face. It is not the lob onto
the top the owner's estimate describes: such a touch topples the kubb 95% of the time (84%
with the turn), and the take is the same within noise (two 10.7% and 10.3%, three or more
1.7% and 1.3%). The no-flip drive is the owner's (owner-2026-11-22#s3), so it stays; the
owner's 3 to 5 is a turning baton's.

## How batons arrive (2026-11-28, engine 1.4.2)

The owner, 2026-11-28: a hit "is ALL about how the baton hits the Kubb"; players time the
turn so the baton meets the kubb head on and parallel with the ground, which passes on more
of its energy, and a baton mid-turn or landing on an end passes on less
(owner-2026-11-28#s8). The release sets the attitude (lower, more upright; at 3 or 4
o'clock, flat: owner-2026-11-28#s6), and a good player's baton turns half a turn at 4 m and
one turn at 8 m (owner-2026-11-28#s7). `lua5.4 tools/arrivalprobe.lua` (a measuring tool;
nothing in the engine changed) asks two things of today's engine: how its batons arrive,
and whether its physics rewards the owner's arrival. Attitude is the baton's line in its
turning plane at the first touch of a standing kubb: 0 upright, 90 level and end on along
the flight, 180 upright again (under 90 the upper end leads, over 90 the lower end).

**How today's throws arrive.** 200 throws a cell, seed 11, grass; at a lone kubb 2 to 8 m
from the stance and at the two drive positions (`tests/fixtures/drive/positions.lua`:
group1 4.2 m from the baseline, group2 1.4 m from an advantage line). The computer as
autothrow.choose plans and throws at the kubb (its level's arc, swing and nerves); the
person on the standard meter with a dead-centre swing (centre) and with the recorded hand
(hand). Each cell: degrees off level end on at the first touch, median (0 is level, 90
upright), then the share within 20 degrees of level.

| thrower | 2 m | 3 m | 4 m | 5 m | 6 m | 8 m | group1 | group2 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| kid | 50, 15% | 45, 14% | 40, 21% | 38, 32% | 33, 34% | 24, 40% | 37, 26% | 66, 2% |
| beginner | 45, 14% | 42, 17% | 43, 26% | 33, 33% | 39, 41% | 17, 53% | 35, 35% | 62, 3% |
| club | 87, 0% | 18, 56% | 47, 3% | 71, 6% | 60, 12% | 57, 11% | 74, 4% | 66, 0% |
| pro | 90, 0% | 19, 53% | 49, 0% | 82, 1% | 80, 3% | 75, 11% | 83, 2% | 68, 0% |
| centre | 90, 0% | 21, 0% | 50, 0% | 87, 0% | 87, 0% | 88, 0% | 87, 0% | 70, 0% |
| hand | 90, 4% | 21, 33% | 51, 4% | 87, 4% | 87, 10% | 88, 15% | 87, 1% | 70, 6% |

What makes it so: the baton leaves the hand upright at every release
(`world.batonLaunchState`; only a short throw's hand leans it, `flight.handAt`), and the
plan asks club and pro for half a turn (`plan.levels.tumbleTurns` 0.50). From 5 m out a
clean half turn arrives upright again, upside down (the person's dead-centre swing at 177
degrees at 5, 6 and 8 m, 0.49 turns). At 4 m the short throw's lean and the drive's eased
turn (0.39 turns) bring it in at 140 degrees, mid-turn with the lower end first. Under the
knee the drive barely turns: at 2 m and at group2 the baton arrives upright or a little
leaning (0 and 20 degrees, no turn). Only at 3 m (0.19 turns from a leaning hand, 69 to 73
degrees) does about half the computer's arrive near level, and the person's clean swing
just misses the band (21 off). Beginner and kid arrive nearest level from 5 m out because
they over-turn (0.62 to 0.75 turns) and scatter: their medians are luck, not aim. The
computer's batons from 5 m out also touch on the baton's side or the rim of its end
most of the time (club and pro: side 40 to 51%, rim 32 to 52%, the end's face 8 to 19%,
as the engine's dome is split by a real end's 15 mm face), 12 to 14 cm up the kubb's 15,
near its top; the struck lone kubb falls 92 to 99% whatever the attitude.

**Whether the physics rewards a level, head-on arrival.** The arrival set directly: the
baton launched level 0.35 m before the kubb's face, its tip chosen for the attitude at
contact, its lowest point above the ground all the way (an upright baton's centre is then
at the kubb's top, 15.5 cm, a level one's at mid-height), turning at 3.58 rad/s (the pro
plan's at 8 m), six throws a cell with the gap stepped a millimetre so the 240 Hz step
falls six ways. At 8 m/s, the engine's weights (400 g kubb, 250 g baton) and then a
second set of estimates (460 g and 320 g, owner-2026-11-28#s1, set in the tool's copy
of the body table):

| attitude at contact | 0 | 30 | 60 | 75 | 90 | 105 | 120 | 135 | 150 | 165 | 180 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| lone kubb: energy it takes | 0.24, 0.24 | 0.31, 0.31 | 0.23, 0.24 | 0.39, 0.38 | 0.43, 0.44 | 0.29, 0.30 | 0.18, 0.19 | 0.12, 0.12 | 0.15, 0.15 | 0.15, 0.16 | 0.23, 0.23 |
| lone kubb: travel (cm) | 68, 52 | 106, 115 | 74, 89 | 155, 164 | 97, 107 | 78, 89 | 55, 63 | 36, 41 | 32, 39 | 17, 18 | 37, 51 |
| touching column of five: felled | 1.3, 2.0 | 1.7, 4.0 | 1.0, 1.0 | 4.3, 4.2 | 5.0, 5.0 | 4.3, 5.0 | 2.0, 2.0 | 1.3, 1.5 | 1.0, 1.2 | 1.0, 1.0 | 1.5, 2.3 |
| loose group of five: felled | 2.2, 2.8 | 5.0, 5.0 | 2.0, 2.0 | 2.5, 3.0 | 2.0, 3.7 | 3.2, 4.0 | 2.7, 3.0 | 2.0, 1.8 | 3.2, 2.0 | 1.5, 1.0 | 3.0, 3.0 |

(Energy: the most kinetic energy the front kubb holds in the 0.05 s after the touch, a
share of the baton's at the touch. A lone kubb falls at every attitude; the column's front
kubb takes 0.02 to 0.23, since it passes the blow on.) By speed: at 6 m/s a touching column
passes almost nothing at any attitude (0 to 1.3 felled); at 10 m/s it falls whole or nearly at most
attitudes (4 to 5), about 2 at 45 and 60 degrees, and 1.0 to 3.0 mid-turn with the lower
end first (135 to 165). The
heavier estimates move the energy shares by a hundredth or two and the travels by about a tenth.
The column at 8 m/s falls a little more at some attitudes (30 degrees 1.7 to 4.0).

**Reading.** The engine's physics already rewards the owner's arrival: level and head on,
a lone kubb takes 0.43 of the baton's energy against 0.24 upright and 0.12 to 0.15
mid-turn with the lower end first, and a touching column of five falls whole at 8 m/s
against one or two kubbs at either. The worst band, 120 to 165 degrees, is the owner's
baton "mid-turn ... hitting on an end" (owner-2026-11-28#s8), and it is where today's 4 m
throws arrive. A loose group shows no trend: there the baton must reach each kubb itself,
which `field.power` says too. Today's planned throws are far from it: from 5 m out the
clean throw arrives 87 to 88 degrees off level (upright), the pro computer 75 to 82
(1 to 11% near level); at 4 m 49 to 50 off, the wrong way round; at 2 m upright; only 3 m
is near (19 to 21 off). The planner, not the physics, is what stands between the engine
and a square hit: a release attitude that goes with the release (upright at the bottom of
the swing, flat at 3 or 4 o'clock: owner-2026-11-28#s6) and turns by distance (half at
4 m, one at 8 m: owner-2026-11-28#s7), so that a clean throw arrives within a few degrees
of level at every distance; a spread of turn that keeps most of a level's throws inside
20 degrees; and the aim height the plan solves with (`plan.aimZFor`, `aimByTurn`) made to
follow the arrival, since a level baton's centre belongs at the kubb's middle, not a half
length over its lower end. The legacy masses and bevels were estimates. The account
describes a flat end, a rim and softened edges (owner-2026-11-28#s2 to #s4).
See docs/PIECES.md for current assumptions and the isolated mass comparison.
Retest energy transfer after changing either masses or edge profiles
(docs/reference/QUESTIONS.md Q14, Q16; plays `field.square`, `field.through`).

    lua5.4 tools/arrivalprobe.lua [--parts arrival,sweep] [--n 200] [--who pro,centre]
      [--ranges 2,3,4,5,6,8] [--groups group1,group2] [--speeds 6,8,10] [--step 15]
      [--layouts lone,col5,loose] [--weights engine,real]

## The square arrival (2026-11-28, built switched off; switched on in 1.5.0)

The planner change "How batons arrive" asks for. Built switched off behind one flag
(`plan.tune.square`, 0 at every level and on every meter), it is switched on in 1.5.0 per
thrower: the switch is now data in the level and meter tables, `square` (1 on, 0 off) in
each of `plan.levels` and `plan.meters`, read by `plan.squareFor` (plan.meterLevel's table
and the computer's own level tables, `autothrow.cpuLevel`, copy it). **On** for the club and
pro computers and a person's Easy, Standard and Hard meters; **off** for the kid and
beginner computers and the Kid meter, which lost with it (below). `--set plan.square=0|1`
(arrivalprobe, physfuzz) sets it at every level and meter; a Gym spec sets one level's
(`plan.levels.pro.square=0`, copied to the computer's table as the nerves are). With it
on, a baton planned from `flight.tune.nearM` out (under it the short throw's own hand and
turn are as before):

- **The release attitude** (`plan.releaseTip`). The baton leaves the hand leaning forward
  from upright by a smoothstep of the release as it counts: upright at `squareUpDeg` (0, 6
  o'clock), flat (the upper end forward) at `squareFlatDeg` (60, 4 o'clock) and past it.
  The owner's "release lower and it is more upright, release at 3 or 4 o'clock and it
  releases flat" (owner-2026-11-28#s6). The smoothstep's slope is 0 at both ends, so a
  release error near 4 o'clock (the 8 m throw) costs little attitude and one at 5
  o'clock (the field throw) costs most: 2.25 degrees of lean a degree of release at
  half past 4. It is worked out from the release the swing gave (`plan.launch`'s effRel),
  so a late or early release turns up in the arrival. The launch carries it as `L.tip`,
  the action's `launch.tip` (docs/SESSION.md), and `throw.fire` and `autothrow.launch`
  launch with it.
- **The turn** (plan.solve, `squareTurn`). The arrival is level and end on when the lean
  plus the turn is a quarter turn plus a whole number of half turns. Of those, the plan
  takes the one nearest `squareTurnsPerM` (0.125) turns a metre of the throw: the owner's
  half turn at 4 m and whole turn at 8 m (owner-2026-11-28#s7) are both one turn in 8 m,
  so the rule is that one rate, and the level arrival fixes the rest. It is then held
  inside the wrist's range about the arm (`armR`, `wristShare`), stepping half a turn if
  it must, and timed to when the leading end meets the target's near face. Every level
  plans the same turn (`tumbleTurns` is not read); a level's skill is how closely it
  holds it: `tumbleSd` (its scatter in turns, unchanged: kid 0.12, beginner 0.10, club
  0.08, pro 0.035, times the range, roughness and overpower factors) and its swing's
  release, which now tips the baton too. These are the starting spreads to tune in the
  Gym; with them the probe below keeps kid and beginner well looser than club and pro.
- **Which end leads.** In the engine the baton turns with its upper end going forward
  (`world.batonLaunchState`), and the hand holds the lower end: a low release has the
  held end down, and leaning to flat puts the free end forward and the held end behind.
  At 4 m the computer's 5 o'clock release (`plan.sharedArcFor`) leans 45 degrees and
  turns 0.62 turns to arrive at 270 degrees: the held end leads, the owner's case; the
  default arc's firmer release there (`plan.arcFor`, 1.5 degrees under the knee) leans 12
  and turns 0.72, the held end leading too. At 8 m the baton leaves flat (4 o'clock) and
  turns one whole turn to 450 degrees: the free end leads. With the release attitudes he
  describes the held end cannot lead at both within a turn of his counts: from a flat
  release half a turn brings the held end in and a whole turn the free end, and the next
  held-end arrival at 8 m is one and a half turns. So the plan holds the attitude (level,
  end on) and his turn counts, and the end follows from them: the held end from 3.5 or 4
  m to 6 m (0.54 to 0.72 turns), the free end from 6.5 m out (about one turn) and at 3 m
  and under (a quarter turn or less). Asked later the same day which end hits the kubb on
  an 8 m throw, the owner said "The far end" (owner-2026-11-28#s18): the plan as built, a
  whole turn from a flat release with the free end leading. So his held end that "hits the
  kubb squarely" (owner-2026-11-28#s7) is the 4 m throw's, after half a turn, which the
  plan gives too.
- **The aim.** At a piece the line is solved again so the leading end meets the near face
  `squareMidShare` (0.7) up the piece, moving from `plan.aimZFor`'s height (an upright
  arrival) by how level the arrival planned is: 10.5 cm up a kubb for a level one, its
  rim 2 cm under the top, against the old centre 17 cm up. Not the middle: at 0.5 a
  quarter of pro's and half of club's batons met the turf first in the arrival probe,
  since a miss in length runs short (a soft flick only shortens). Measured on pro and
  club's lone kubbs and group1 at 0.5, 0.65, 0.7, 0.8 and 0.9: turf first falls with the
  height (pro 25, 20, 20, 12, 13%), the struck kubb's fall rate barely moves, and 0.9
  starts to put the end's rim over the top edge, the contact defect below.
- **The drive** (`squareDrive` 1). Under the knee the eased turn (`driveTurnToDeg`) gave
  every arrival between none and the full turn, the mid-turn attitude among them. Planned
  square, a drive arrives level either way: where the eased turn would keep under half
  the turn (a release under about 11 degrees: the drive proper, 3 m and under on the
  default arc) it takes the least turn that does, a quarter turn less its lean (no flip;
  owner-2026-11-28#s11's spear as near as the hand allows); where it would keep more (the
  default arc's 4 m), the square turn whole. Two good arrivals with a step between, as
  `flight.tune.nearTurnM`'s. `squareDrive` 0 eases the square turn as before.

**Replay and check.** A launch without `tip` launches as before whatever the switch, so
an action recorded before this change replays bit for bit with the switch on or off
(`tests/lua/session/test_square.lua` replays a match recorded off, hash for hash, with it
on). `check.throw` solves the thrower's own plan again (its meter, or the computer's
level), so where the switch is on for that thrower it requires a baton's `launch.tip` to
be exactly `plan.releaseTip` of the release as the meter forgives it (the stop is in the
action), and a throw without it is refused; where it is off (the Kid meter, the kid and
beginner computers) any `tip` is refused and an action without one fires as before. The computer's
throws are made again and compared whole, `tip` included. An engine without this code
reads an action with `tip` and launches it upright: the pull request that switches it on
moves the golden hashes, needs its minor version, and clients share a match only on the
same major.minor (docs/VERSIONING.md).

**Cost.** `plan.solve` with it on solves the line once more (a baton at a piece): 9.3 to
14.8 microseconds a solve on the desktop. No tables or closures.

**How batons arrive, on against off.** `tools/arrivalprobe.lua --parts arrival` (200
throws a cell, seed 11, grass; the 1.4.2 table above is the off column and is unchanged
bit for bit). Each cell: degrees off level end on at the first touch (median), then the
share within 20 degrees of level.

| thrower | 2 m | 3 m | 4 m | 5 m | 6 m | 8 m | group1 | group2 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| kid | 13, 71% | 8, 75% | 8, 74% | 11, 66% | 8, 65% | 18, 50% | 12, 64% | 66, 2% |
| beginner | 11, 73% | 10, 73% | 7, 80% | 8, 69% | 2, 62% | 5, 65% | 12, 68% | 62, 3% |
| club | 9, 81% | 7, 85% | 7, 88% | 6, 81% | 6, 76% | 6, 75% | 8, 79% | 66, 0% |
| pro | 5, 99% | 4, 99% | 6, 98% | 6, 91% | 6, 91% | 6, 95% | 6, 95% | 68, 0% |
| centre | 1, 100% | 1, 100% | 1, 100% | 2, 100% | 1, 100% | 1, 100% | 0, 100% | 70, 0% |
| hand | 1, 100% | 1, 100% | 1, 99% | 2, 98% | 1, 100% | 1, 96% | 1, 95% | 70, 6% |

(group2 is 1.4 m from an advantage line, under nearM: unchanged.) What it costs at a lone
kubb, off and on, all distances: the batons whose first touch of anything was the kubb
(of 1200), the share that met the turf first, and the struck kubb's fall rate:

| thrower | first touch the kubb | turf first | the kubb fell | group1: kubbs a hit |
| --- | --- | --- | --- | --- |
| kid | 725, 742 | 21, 39% | 90, 80% | 1.97, 1.79 |
| beginner | 439, 443 | 32, 43% | 86, 76% | 1.78, 1.64 |
| club | 802, 908 | 18, 36% | 98, 91% | 2.34, 2.10 |
| pro | 959, 1047 | 12, 20% | 99, 96% | 2.64, 2.58 |
| centre | 1200, 1200 | 0, 0% | 100, 100% | 3.00, 2.00 |
| hand | 780, 797 | 17, 17% | 99, 97% | 2.71, 2.81 |

A level baton is 4.4 cm tall where an upright one is 30 cm, so its window in height is
narrower: more batons that would have met the kubb's top with their lower end now meet
the turf first, and a kubb struck after the turf falls less. More batons reach the kubb
(pro +9%, club +13%), so felled per throw rises at club and pro (about +6% each) and
falls at kid and beginner (about -9% and -11%), whose length and release scatter are
widest. The clean swing's group1 (3.00 -> 2.00) is one seeded throw repeated, a single
outcome; the recorded hand's 2.71 -> 2.81 and pro's 2.64 -> 2.58 are the spread.

**Penetration** (the contact defect of physics-fuzz.md "Why penetration reads 7%": an
upright baton landing on a kubb's top front edge). `tools/physfuzz.lua --only penetration
--surface Grass`, throws failing (realistic share): seed 7 at 400, 27 (8.02%) off, 3
(0.94%) on; seed 1 at 600, 36 (7.26%) off, 2 (0.22%) on. The square arrival takes away the case the defect lives in; the fix it wants is still
the physics one.

**The Gym** (`gym versus`, grass, seed 1, 200 seeds each played both ways round, 400
games; team A on, team B off, the same level; A's paired score with its 95% interval;
then each team's rows, its own turns and batons, ± the row's 95% half width, which treats
throws as independent):

| row | pro on | pro off | club on | club off |
| --- | --- | --- | --- | --- |
| A's score | 71.4% (67.2 to 75.6) | | 66.2% (61.9 to 70.6) | |
| field batons that missed | 8.7 ± 0.7 | 14.7 ± 0.9 | 15.9 ± 0.6 | 22.9 ± 0.6 |
| field batons that took two | 26.7 ± 1.1 | 23.2 ± 1.0 | 16.2 ± 0.6 | 16.2 ± 0.6 |
| three or more | 11.7 ± 0.8 | 10.6 ± 0.8 | 3.5 ± 0.3 | 3.8 ± 0.3 |
| kubbs a field baton (three or more as 3) | 1.41 | 1.30 | 1.07 | 1.01 |
| base kubb from 8 m | 41.3 ± 1.5 | 35.5 ± 1.6 | 25.5 ± 1.3 | 22.6 ± 1.2 |
| turns with field kubbs cleared | 88.4 ± 1.5 | 81.6 ± 1.9 | 70.3 ± 1.5 | 62.2 ± 1.6 |
| batons to clear | 3.35 ± 0.08 | 3.49 ± 0.09 | 3.85 ± 0.06 | 3.97 ± 0.07 |
| turns a game (its own) | 5.1 ± 0.3 | 4.9 ± 0.3 | 9.8 ± 0.5 | 9.6 ± 0.5 |
| games lost on the king early | 0 | 0 | 1 | 3 |

Against `docs/reference/play-levels.json`: pro's three or more moves toward its 12 to 18
(10.6 -> 11.7) and stays under it; its took two (17 to 23) was over and goes further
over; its base kubbs from 8 m enter its 39 to 48 (35.5 -> 41.3), and its field misses
(12 to 19) go under it (8.7). Club's base kubbs from 8 m stay in 19 to 27 and its cleared
turns enter 68 to 80 (62.2 -> 70.3); its three or more (3 to 7) does not move. So it
mostly makes more batons hit, not more batons take several: what the play expected of a
level arrival into a group (`field.square`, the touching column) does not show in the
games' loose groups, as the sweep's loose group said.

At the weaker levels it costs (150 seeds both ways round, 300 games, the same way): kid
switched on scores 36.0% (30.3 to 41.7) against kid off, beginner 41.3% (36.2 to 46.5)
against beginner off. Their field misses rise (kid 30.0 -> 34.6%, beginner 36.8 -> 39.7%)
and their cleared turns fall (76.3 -> 68.8%, 53.6 -> 48.8%); took two and three or more
do not move. Their scatter in turns and release (now also in the lean) keeps a quarter to
a third of their arrivals off level, and their wider length errors meet a level baton's
narrow window in height. With both teams switched on, club still beats beginner in every
game of 300.

**Reading.** At club and pro the square arrival is a clear gain: it wins about 7 games in
10 against itself switched off, takes the baseline kubbs from 8 m into pro's range, misses
far fewer field kubbs and takes away nearly all of the baton-in-a-kubb defect. It does not
by itself give pro the multi-kubb batons the reference wants (three or more 11.7% against
12 to 18): the games' groups are loose. At kid and beginner it costs games, as
`field.square`'s Levels proposed (a beginner arrives as the turn falls). So the pull
request that switches it on should turn it on at club and pro and on the person's meters
(the recorded hand arrives level 99% of the time, and the kubbs it struck fell about as often: 97% against 99%), and leave
kid and beginner on the turn they have: a per-level switch, or the plan's tumbleTurns kept
for them. That pull request moves the golden hashes and needs a minor version.

**Switched on (1.5.0).** As that reading said: on at club and pro and on a person's three
meters, off at kid and beginner and on the Kid meter, the switch per level and per meter
(above). The fuzz gate's penetration on grass, sand and snow fell from 17, 19 and 13 throws
in 300 to 0, 1 and 2 (docs/notes/physics-fuzz.md "1.5.0: the square arrival"). In the 1.5.0
release, which also switches on field.king and gives Choose its own stream, the computer
at each level against itself with 1.4.2's settings is in docs/VERSIONING.md's 1.5.0 entry.

    lua5.4 tools/arrivalprobe.lua --parts arrival --set plan.square=0
    lua5.4 tools/physfuzz.lua --only penetration --surface Grass --seed 7 --n 400 --set plan.square=0
    node tools/gym.mjs versus --a "level=pro" --b "level=pro;plan.levels.pro.square=0" --n 200 --seed 1

## The aim with the real pieces (2026-11-28, current state; built switched off with them)

The faithful set (docs/notes/physics.md "The real pieces": the legacy weights, the baton's
flat end with its rim, the bevels, the seated base) is switched on for the web and the
iPhone in 1.7.0 (docs/notes/physics.md "1.7.0: switched on"); the Playdate keeps the core's
pieces. Since then every tool here measures the web's pieces by default and `--core` the
core's; the `--faithful` in the commands below is that default. Its notes reported that the plan's
clean baton at 8 m landed about 20 cm short, end first, and that the flat end bounced over
the kubb (tools/topprobe.lua: the clean baton missed at 7 to 8 m), and asked for the aim to
be checked. Checked here, at every distance from 1 to 8 m and for the drive.

**What was wrong: the tools, not the aim.** From 1.5.0 the square arrival's plan is solved
for a baton that leaves the hand leaning (`plan.releaseTip`, the launch's `tip`): flat at 4
o'clock, the 8 m release. The session (`throw.fire`) and the computer (`autothrow.launch`)
launch with that lean. Six measuring tools did not: topprobe, aimsweep, meterprobe and
driveprobe launched with the short throw's hand alone (`flight.handAt`'s tip, 0 from 2 m),
and the fuzz's aim throw (`physcheck.planState`) upright from the feet. A square plan thrown
upright arrives a quarter turn off: from 8 m it lands end first about 20 cm short and skips
up into the kubb's top, which the dome forgave and the flat end, bouncing higher, does not.
Thrown as the session throws it the same plan fells the kubb every time, with either set.
All six now launch with the plan's lean (`L.tip`; physcheck's `p.lean`, which the pinned
cases do not set, so they are unchanged; `--aim-upright` and aimsweep's `--notip` throw the
old way). `test_faithfulaim` pins both: the plan with the set fells the kubb, and the same
plan launched upright does not.

**Where batons meet a lone kubb** (`tools/aimprobe.lua`, 200 throws a cell, seed 11, grass,
the kubb turned 0 to 90 degrees and the turf seeded per throw; the core's pieces, then the
faithful set with the plan's values for it, below). The share of throws that felled it:

| thrower | 1 m | 2 m | 3 m | 4 m | 5 m | 5.27 m | 6 m | 7 m | 8 m | all |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| clean (the computer's plan, a clean swing) | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 |
| kid | 97, 98 | 86, 86 | 78, 80 | 70, 76 | 51, 53 | 48, 53 | 39, 40 | 17, 20 | 8, 9 | 55, 57 |
| beginner | 91, 92 | 76, 77 | 67, 69 | 55, 57 | 42, 43 | 45, 45 | 21, 22 | 12, 13 | 12, 9 | 46, 47 |
| club | 97, 98 | 96, 97 | 92, 94 | 85, 90 | 74, 75 | 68, 68 | 47, 50 | 37, 42 | 27, 28 | 69, 71 |
| pro | 100, 100 | 99, 99 | 99, 99 | 100, 99 | 87, 90 | 88, 91 | 81, 82 | 61, 64 | 42, 45 | 84, 86 |
| a person, dead centre (standard meter) | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 | 100, 100 |
| a person, the recorded hand | 74, 75 | 78, 81 | 82, 82 | 81, 81 | 64, 66 | 56, 58 | 57, 58 | 34, 37 | 22, 23 | 61, 62 |

The clean baton's first touch is the kubb at every distance with either set: from 2 m out
9 to 13 cm up its face (15 cm tall), 0.4 to 3 degrees off level end on; at 1 m the short
throw's own bowl and turn (61 degrees off level, at the top edge), as before. A miss looks the same with either set: no baton goes over a
kubb without touching the turf; the misses are short (rests short of the kubb: kid and
beginner at 7 to 8 m, the recorded hand's soft flicks, 15 to 60 of 200) and, most of them,
the turf first and then past or by it (a length or line error: 8 m club 125 and 126 of 200,
pro 101 and 95). The set fells as often or a point or three more at every level.

**With a turn off the plan** (the fuzz's aim throw: `tools/physfuzz.lua --only aim --n 2000
--seed 1`, the clean plan with its tumble times 0.8 to 1.2 and the turf seeded, now leaning as
planned): 3 m 54 of 54 either set; 5.27 m 28 of 34, 28 of 34 (82%); 8 m 27 of 47 (57%), 25
of 47 (53%). Every miss is a tumble 1.2 or 0.8 times the plan's: a square plan's arrival
turns with the rate (at 8 m a fifth more is 70 degrees off level), which the upright plan's
half turn did not. The fuzz's claimed 100% and 98% were set for the plan before 1.5.0, with
no turn error that size in mind; the set does not move them (one throw of 47 at 8 m).

**With the islands** (2026-11-28; the set as tune/faithful.lua has it now, the islands'
substeps by speed, `islandSub` 0.5; the reports of a 53% clean throw at 8 m were the fuzz's
turned throw above, not the plan's). The three tools measure three things: aimprobe's clean
row is the plan's own throw; topprobe's clean row the pro plan's with a clean swing, the
field arc under 6 m and the base arc from 6 m; the fuzz's aim row the plan's throw turning
0.8 to 1.2 times as fast as planned, four draws in five off the plan. Measured again:

- `tools/aimprobe.lua --faithful --n 200`: the clean throw fells the kubb 200 of 200 at every
  range from 1 to 8 m (and so does a person's dead-centre swing); the same with the islands
  always in 8 substeps. topprobe's clean row 20 of 20 at every range. The fuzz's aim, its
  table now giving the plan's own tumble apart (and `--aim-clean` throwing every aim
  iteration at it): 5.27 m 34 of 34, 8 m 47 of 47, with the set and off alike; its turned
  throws as before (28 of 34, 25 of 47 with the set; 28, 27 off).
- The levels, the share felled with the set (n 200, seed 11; before the islands in
  brackets, the table above):

  | thrower | 1 m | 2 m | 3 m | 4 m | 5 m | 5.27 m | 6 m | 7 m | 8 m | all |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | kid | 98 (98) | 88 (86) | 77 (80) | 69 (76) | 49 (53) | 46 (53) | 37 (40) | 18 (20) | 7 (9) | 54 (57) |
  | beginner | 94 (92) | 82 (77) | 67 (69) | 54 (57) | 43 (43) | 41 (45) | 20 (22) | 8 (13) | 8 (9) | 46 (47) |
  | club | 99 (98) | 95 (97) | 91 (94) | 82 (90) | 70 (75) | 60 (68) | 46 (50) | 38 (42) | 27 (28) | 68 (71) |
  | pro | 100 (100) | 99 (99) | 99 (99) | 97 (99) | 87 (90) | 85 (91) | 76 (82) | 57 (64) | 38 (45) | 82 (86) |
  | the recorded hand | 73 (75) | 80 (81) | 82 (82) | 80 (81) | 66 (66) | 57 (58) | 57 (58) | 36 (37) | 22 (23) | 62 (62) |

  The clean throw loses nothing; the levels' long throws lose 3 to 8 points. Where: of
  pro's 200 at 8 m the kubb was touched first 58 times with the islands off and 48 with
  them, and 95 against 106 met the turf first and then went over or by it (club 126
  against 127). A baton landing short and skipping up at the kubb's foot is now met at a
  substep (the kubb is within the island's reach), and skips over or past more often; a
  landing out of the kubb's reach is unchanged to the millimetre (a scratch check, 40
  landings 22 cm, 30 cm and 3 m beside a kubb: the same speeds and resting places). It is
  the levels' share, not the aim: the Gym's pro base kubbs from 8 m 38.3 with the set
  against 39 to 48 (docs/notes/physics.md "The cost where it runs"), the levels' nerves to
  calibrate in the pull request that switches the set on. Nothing in the plan changes here.

**The drive** (`tools/driveprobe.lua --plan`, the two tight groups): group1 from the
baseline 2.10 kubbs a baton, 2.14 with the set (two or more 73%, 74%); group2's drive from
an advantage line 2.06, 2.15 (96%, 98%), its baton resting in the group 91%, 83% (a heavier
baton carries on a little more: past the group 5%, 14%). It still goes in low and level
(group2's planned loft -2.9).

**The person's meter** (`tools/meterprobe.lua --parts perfect,honest,hand --ranges 2,...,8
--n 200`, each meter, the core's pieces then the faithful set with the plan's values). A
perfect swing and every steady swing inside both bars fell the kubb at every range on every
meter with either set (100%). The recorded hand (club baton part) at x2 (a newcomer), x1 and
x0.5 (a master), the share felled, at 2 / 4 / 6 / 8 m:

| meter | x2 | x1 | x0.5 |
| --- | --- | --- | --- |
| Easy | 77 / 69 / 56 / 28, 79 / 70 / 56 / 28 | 88 / 86 / 78 / 56, 88 / 87 / 79 / 58 | 97 / 96 / 90 / 78, 99 / 96 / 90 / 78 |
| Standard | 62 / 54 / 22 / 15, 64 / 54 / 22 / 16 | 83 / 74 / 52 / 31, 84 / 74 / 52 / 33 | 91 / 90 / 80 / 58, 92 / 92 / 80 / 60 |
| Hard | 52 / 30 / 17 / 12, 53 / 30 / 17 / 13 | 81 / 58 / 38 / 26, 82 / 59 / 38 / 27 | 91 / 86 / 74 / 45, 91 / 86 / 76 / 46 |
| Kid | 94 / 81 / 80 / 61, 94 / 80 / 78 / 60 | 100 / 92 / 90 / 82, 100 / 92 / 90 / 83 | 100 / 96 / 97 / 92, 100 / 96 / 94 / 92 |

No meter is harder to land with the set for the same swing: Easy, Standard and Hard move up
by 0 to 2 points, the Kid meter (upright, square off) by -2 to +1, inside a cell's noise
(200 throws: about 3 to 7 points). Nothing to adjust. Before this the tool launched every
square plan upright, so its figures for the person's three meters since 1.5.0 were the
upright throw's: Standard's steady swings inside both bars fell 79% at 8 m and a
dead-centre swing with a steady shake 88%, where thrown as the session throws them both
fall 100%; its recorded hand at 6 and 8 m read 42% and 24% where it is 52% and 31%.

**The kid and beginner computers and the Kid meter** keep the upright plan (square off).
The set changes nothing in their plan (no lean, the same turn) and they fell as often or
more with it (the lone-kubb table above; the Kid meter just above); `test_faithfulaim` pins
that their clean throw is still upright and still fells a kubb at 5 m.

**The levels against the real ranges** (`node tools/gym.mjs run --n 400 --levels club,pro
--throwers cpu,human --seed 1`, grass, 400 matches a configuration, ± the 95% half width; the
core's pieces, then the faithful set with the plan's drag, `--set body.tune.realWeights=1
body.tune.batonEnd=1 body.tune.rimPoints=8 body.tune.rimExact=1 body.tune.bevel=1
world.tune.seatHold=1 flight.tune.dragK.baton=0.00921875 flight.tune.dragK.kubb=0.016869565`,
each a `--set`; against `docs/reference/play-levels.json`):

| row | cpu club | cpu pro | person, club | person, pro | real club | real pro |
| --- | --- | --- | --- | --- | --- | --- |
| field batons: three or more (%) | 3.5 ± 0.2, 5.5 ± 0.3 | 12.2 ± 0.6, 16.6 ± 0.8 | 2.3 ± 0.2, 2.8 ± 0.2 | 3.3 ± 0.2, 4.4 ± 0.3 | 3 to 7 | 12 to 18 |
| field batons: took two (%) | 18.3 ± 0.4, 20.9 ± 0.5 | 27.7 ± 0.8, 27.6 ± 0.9 | 12.7 ± 0.4, 13.2 ± 0.4 | 16.4 ± 0.5, 16.8 ± 0.5 | | |
| base kubbs from 8 m (%) | 26.5 ± 0.9, 27.5 ± 0.9 | 39.9 ± 1.1, 44.5 ± 1.2 | 24.8 ± 1.0, 26.3 ± 1.0 | 25.0 ± 0.9, 26.2 ± 1.0 | 19 to 27 | 39 to 48 |
| turns with field kubbs cleared (%) | 66.1 ± 1.1, 70.4 ± 1.1 | 90.2 ± 1.0, 93.8 ± 0.9 | 61.7 ± 1.2, 63.4 ± 1.2 | 65.7 ± 1.2, 67.1 ± 1.2 | 68 to 80 | 87 to 94 |
| field batons that missed (%) | 16.4 ± 0.4, 14.4 ± 0.4 | 7.9 ± 0.5, 7.0 ± 0.5 | 31.1 ± 0.5, 30.6 ± 0.6 | 32.6 ± 0.6, 31.8 ± 0.6 | | |
| turns a game | 19.9 ± 1.0, 18.6 ± 1.0 | 9.30 ± 0.47, 7.91 ± 0.31 | 17.6 ± 0.9, 16.3 ± 0.9 | 16.0 ± 0.9, 15.6 ± 0.8 | | |

The default columns are the physics note's off column bit for bit (this change moves
nothing under the core's pieces). With the set every row of pro's is in its range (three or
more 16.6, base kubbs 44.5, cleared 93.8: the last a few tenths under the range's top, to
watch), and club's three or more (5.5) and cleared turns (70.4) come into or stay in theirs.
One row leaves its range: **club's base kubbs from 8 m, 27.5 ± 0.9 against 19 to 27**, half a
point over (it was 27.8 with the pieces alone and the old drag). The aim is not the cause
(club's clean throw at 8 m fells every time; its 8 m misses are its nerves' line and length),
so it is not retuned here. The lever is club's steadiness at the baseline: `plan.levels.club
.nervesDeg` 0.5 to 0.55 (0.13's measurement: 0.8 gave 19.5% and 0.5 25%, about 1.8 points a
tenth, so 0.55 puts it near 26.5 and moves the field rows by less, since nervesDeg scales
with the throw's effort), measured in the pull request that switches the set on; not
`swingScale` (it moves the drill and the field throws as much) nor the nerves' effort
gain (pro's too). A person's rows move by one to two points, none out of its range. (A `gym versus` cannot
put the faithful set against the core's pieces: both teams throw into one world, whose
pieces are made once. The two runs above, seed for seed, are that comparison; `gym compare`
of their scorecards gives the same rows.)

**The strength gate with the set** (`node tools/gym.mjs versus ... --probe 0 --maxturns 40`
with the same `--set`s, seed 1; the gate's own 40 seeds, then 300): club against beginner
100.0%, 100.0% (100.0 to 100.0); pro against club 98.8%, 99.0% (98.2 to 99.8); the child (the
human thrower, `hand=3`) against the Kid computer by the Kid rules 82.5%, 85.8% (83.2 to
88.5). On 1.5.0's pieces the same were 100.0%, 98.7% and 85.8% (300 seeds), so the floors
(90%, 85%, 65%) stand for the switch-on.

**What the plan reads from the pieces** (`tune/faithfulplan.lua`). The aim needs no number
of its own for the flat end: it times the arrival to the leading end's face at the tip,
`hl + r`, the same for the dome and the flat end, and the square arrival brings it in level
and end on, which is how the flat face meets a kubb. The one figure the pieces change is the
air's drag, `k = 0.5 rho Cd A / m`: `flight.tune.dragK` was worked out for the core's masses,
now named beside it (`flight.tune.dragMass`, read by nothing else), and
`tw.tune.faithfulplan.apply()` scales it to the mass `body.massOf` gives each kind: a 320 g
baton 0.00922, a 460 g kubb 0.0169. The aim (`flight.carry`, `plan.solve`, `drill.solveAt`,
`autothrow.speedFor`) and the world's flight (`b.dragK`) read the same table, so they stay one
figure and the power scale (`plan.speedFor`) follows; at the core's masses it is the core's
figure exactly. The square arrival's numbers, the levels and the meters are the core's: none
had to differ. Nothing in core/ changes what it does under the core's defaults: `make
golden-check` passes with every hash as recorded and `tests/fixtures/cpu/choose.txt` is
unchanged.

**The hook the switch-on needs.** The pull request that switches the faithful set on adds,
beside `tw.tune.faithful.apply()` in `tune/pointer.lua`'s apply (or at the end of
`tune/faithful.lua`'s apply, with `import "tune/faithfulplan"` at its top), the one line
`tw.tune.faithfulplan.apply()`, after the pieces' apply (it reads the masses they give) and
before any world is made.

## The arm's release (1.8.0, on for a person on the web and the iPhone)

The owner played 1.7.0 on a phone: "everything is too perfect. Every baton rotates and lands
perfect." Then, of how to fix it: "stop making rules about physics and object behavior. That
needs to be driven by the math. When we make these rules it makes the game feel fake." Until
1.8.0 a person's square plan chose the baton's lean (`plan.releaseTip`, a smoothstep of the
release as the bars forgive it, flat from 4 o'clock) and chose a turn rate (`squareTurn`,
inside the wrist's range) so that every baton arrived level and end on; inside the bars the
lean counted a tenth of the release's error and the turn only the flick's shortfall, so
every good swing arrived square.

**The model: a hinged hand, two links.** With `plan.armFor` (a meter's `arm` 1 and its
`square` 1) a person's baton leaves the hand as the kinematics of an arm and a wrist give:

- **The arm**, as the swing measured it and unforgiven. Its angle at the release (the stop
  the swing recorded, `r.releaseAngle`, the action's `swing.stop`, degrees past 6 o'clock,
  plus `gripDeg`, 0: the baton held in line with the hand) leans the baton (`plan.armTip`);
  the bars' forgiveness and a sky ball's `skyExtraDeg` (the loft's) do not touch it. Its
  angular velocity, the speed of the baton that flies over `armR` (0.9 m, shoulder to the
  baton's centre: a rigid arm turning about the shoulder, v = w r), turns it
  (`plan.armRate`). The dial's own speed is not used: it is calibrated to power (an ON flick
  is about 1200 deg/s, twice a real arm's), not to an arm.
- **The wrist**, the thrower's setting, as the aim is (`plan.wristFor`, in `plan.solve`):
  its angle is the wrist's neutral, 0, so the lean stays the arm's measured angle; its rate
  relative to the arm follows from the thrower's habitual technique, taken from observation:
  of the arrivals level and end on for the planned swing (back and stop dead on the plan, a
  full flick) that the wrist's range allows, the one whose turn is nearest `squareTurnsPerM`
  (0.125) turns a metre, the owner's half a turn at 4 m and one turn at 8 m
  (owner-2026-11-28#s7), exactly as 1.7.0's square plan chose its turn. That habit is the one
  direct observation of how people throw; it is not a physics rule, and it was not set by
  any outcome here. The wrist rate is what is left of that turn after the arm's measured part.
  The range is |rate| up to `wristRateMax`, 21.3 rad/s (1220 deg/s: the mean wrist flexion
  speed of high-velocity windmill softball pitchers, an underarm throw, 1220 +/- 505 deg/s, in
  a 2001 study in the ISBS proceedings archive, ojs.ub.uni-konstanz.de/cpa/article/view/3831;
  the same is taken for a check, an extension, which that study does not measure, so that
  half is an estimate), and the baton is not planned to turn backwards (arm + wrist at least
  `tumbleMin`, 0). When no level arrival lies in the range the plan takes the range's nearer
  end and predicts what that gives.
- **At the launch** the wrist does what the plan chose and the arm what the swing did: the
  lean is `armTip(stop) + wristAngle`, the turn `armRate(speed) + wristRate`. A perfect swing
  arrives square; an early or late stop and a slow arm (a soft flick, a short backswing) show
  in the arrival through the two links alone. No draw, no forgiveness on the rotation, and no
  floor on the launched turn: an arm slower than planned against the planned check turns the
  baton backwards a little, as the kinematics give.
- **The cant**: the swing's shake through `shakeTiltDeg` as before, plus, on a touch stroke,
  the swing plane's own tilt as the finger measured it (below, "The hand's sideways path").

`plan.solve` predicts the arrival (`sol.arrival`, rad; `plan.wrapArrival` folds level to 0)
and the wrist (`sol.wristAngle`, `sol.wristRate`), and aims at a piece by the arrival as the
square plan did (the leading end at `squareMidShare` of the face). The check solves the plan
again from the action and pins the lean to `armTip(swing.stop) + wristAngle` and the turn to
`armRate(launch.speed) + wristRate` exactly (docs/SESSION.md "What a server can prove").

**The wrist the plan chooses** (the default arc, a kubb at each range; the arm's rate, the
wrist's, the turns over the flight, the lean plus the turn):

| range | arm rad/s | wrist rad/s (deg/s) | turns | lean + turn |
| --- | --- | --- | --- | --- |
| 3 m | 9.70 | -5.46 (-313) | 0.22 | 0.25 |
| 4 m | 10.50 | +0.35 (+20) | 0.71 | 0.75 |
| 5 m | 10.38 | -2.42 (-139) | 0.68 | 0.75 |
| 6 m | 10.65 | -4.35 (-249) | 0.65 | 0.75 |
| 7 m | 10.90 | -1.63 (-93) | 1.11 | 1.25 |
| 8 m | 11.13 | -3.34 (-191) | 1.08 | 1.25 |
| 9 m | 11.55 | -4.68 (-268) | 1.06 | 1.25 |

The wrist checks the arm by up to 5.5 rad/s, a quarter of the sourced range, and adds a
little at 4 m. The level arrivals come a half turn apart, so the turn is the habit's to within
a quarter turn either way: 3 m takes the quarter-turn arrival (0.22 turns against the habit's
0.375), 6 m the three-quarter (0.65 against 0.75). The two choices measured before it, for the
record: the least wrist rate to a level arrival gave 0.71 turns at 4 m and 1.58 at 8 m; the
fewest turns the range allows gave 0.21 and 0.08, a near-flat baton.

**What the bars' forgiveness still alters** between the measured swing and the launch (the
honest meter's input aid, kept as it was; not extended to the lean, the turn or the cant):
the backswing inside the power bar counts `inGain` (0.1; easy 0.04) of its error in the
launch speed; the stop inside the release bar counts `inGain` of its error in the loft; the
line takes the release's pull inside the bar (`edgeM` at the edge) instead of the swing's
direction; a steady shake counts `shakeIn` (0.1) of itself in the line's pull and the cant.
The arm's turn is its rate for the launched speed, so the backswing's forgiven error reaches
the turn as it reaches the speed (v = w r must hold for the baton that flies).

**What the mechanics give** (`lua5.4 tools/handprobe.lua --n 400 --targets
base8,field4,col4,off4,lone3,lone5,lone6,lone7`, seed 1, the faithful pieces, the standard
meter, the default arc, no cant; "bars": the Gym's fitted hand kept to swings inside both bars
and steady; "hand": every swing; median [5th, 95th percentile]). Five models: 1.7.0's square
plan; the rigid arm (no wrist); the arm and the least wrist rate to a level arrival; the arm
and the wrist with the fewest turns its range allows; the arm and the wrist with the turn
nearest the observed habit (this):

| | 1.7.0 | rigid arm | least wrist | fewest turns | habit |
| --- | --- | --- | --- | --- | --- |
| turns over the flight, 8 m (bars) | 1.00 [0.80, 1.00] | 1.55 [1.23, 1.55] | 1.58 [1.27, 1.58] | 0.08 [-0.23, 0.08] | 1.08 [0.77, 1.08] |
| turns, 4 m (bars) | 0.72 [0.58, 0.72] | 0.69 [0.56, 0.69] | 0.71 [0.58, 0.71] | 0.21 [0.08, 0.21] | 0.71 [0.58, 0.71] |
| lean at release, 8 m / 4 m (bars) | 90.0 / 11.8 | 60.2 / 13.6 | 60.2 / 13.6 | 60.2 / 13.6 | 60.2 / 13.6 |
| off level at the first touch, 8 m (bars) | 1.1 [0.1, 2.2] | 14.3 [8.9, 19.3] | 2.6 [0.1, 7.1] | 2.0 [0.0, 5.5] | 2.2 [0.1, 6.4] |
| off level, 4 m (bars) | 1.6 [0.1, 4.6] | 9.4 [0.3, 21.9] | 6.1 [0.3, 14.5] | 5.9 [0.0, 13.3] | 6.1 [0.3, 14.5] |
| off level, 3 / 5 / 6 / 7 m (bars) | 0.8 / 1.4 / 1.0 / 0.9 | 68 / 81 / 20 / 76 | 6.2 / 5.8 / 5.0 / 3.2 | 6.0 / 5.5 / 4.7 / 3.2 | 6.0 / 5.8 / 4.8 / 3.2 |
| off level, 8 m (hand) | 1.1 [0.0, 10.2] | 12.2 [0.0, 44.3] | 2.4 [0.0, 48.4] | 1.9 [0.0, 6.2] | 1.8 [0.0, 11.9] |
| helicopters (every population, no cant) | 0% | 0% | 0% | 0% | 0% |
| felled, base kubb 8 m: centre / bars / hand | 100 / 85.2 / 23.5% | 100 / 85.2 / 22.5% | 100 / 86.0 / 23.5% | 100 / 85.8 / 22.2% | 100 / 84.5 / 22.5% |
| felled, field kubb 4 m: centre / bars / hand | 100 / 93.2 / 76.0% | 100 / 92.2 / 76.0% | 100 / 92.5 / 76.8% | 100 / 93.2 / 76.8% | 100 / 92.5 / 76.8% |
| both of a column pair (15 cm), 4 m: centre / bars / hand | 99.8 / 90.2 / 70.5% | 99.8 / 91.0 / 71.5% | 100 / 90.8 / 72.0% | 100 / 90.2 / 71.8% | 100 / 90.8 / 72.0% |
| both of an offset pair, 4 m: centre / bars / hand | 68.8 / 52.2 / 45.2% | 72.5 / 58.5 / 46.0% | 68.8 / 57.8 / 45.2% | 72.8 / 59.5 / 47.2% | 68.8 / 57.8 / 45.2% |
| felled, lone kubb 3 / 5 / 6 / 7 m (bars) | 91.2 / 88.5 / 87.0 / 87.8% | 92.5 / 83.8 / 89.5 / 84.2% | 92.0 / 88.0 / 91.2 / 88.2% | 91.8 / 88.0 / 87.2 / 88.2% | 91.8 / 88.0 / 90.0 / 88.2% |
| felled, lone kubb 3 / 5 / 6 / 7 m (hand) | 76.0 / 59.5 / 51.0 / 39.0% | 77.0 / 49.5 / 52.8 / 29.2% | 75.2 / 57.8 / 53.8 / 39.8% | 76.0 / 57.0 / 52.5 / 39.0% | 76.0 / 57.8 / 53.0 / 39.8% |

(At 4, 5 and 7 m the habit and the least wrist choose the same level arrival, so those cells
agree.) With the wrist a good swing's baton arrives within a few degrees of level at every
range, its spread the swing's own (inside the bars 0 to 6 degrees off level at 8 m and 0 to 15
at 4 m with the habit, against 0 to 2 and 0 to 5 in 1.7.0); widest where the arm's lean moves
most with the stop (the release bar is 14 degrees each side at 4 m, 5 at 8 m). Nothing floors
the launched turn: a slow arm against a planned check turns the baton less (at 3 m, the
strongest check, the slowest arms barely turn it: the 5th percentile's 0.00 to 0.03 turns),
and an arm slow enough against a check would turn it backwards.

**The Gym's difficulty figures** (`node tools/gym.mjs versus --a "level=club;thrower=human;hand=<k>"
--b "level=<level>" --seed 1 --probe 0`, grass, both ways round, the person's score paired by
seed, 95%; each model run the same way; the Gym's thrower has no finger path, so no cant):

| the person | against | 1.7.0 | rigid arm | least wrist | fewest turns | habit |
| --- | --- | --- | --- | --- | --- | --- |
| the recorded people (x1), 600 seeds | club | 39.6% (36.8 to 42.3) | 31.4% (28.8 to 33.9) | 36.4% (33.8 to 39.0) | 34.9% (32.2 to 37.6) | 34.7% (32.0 to 37.3) |
| a newcomer (x2), 300 seeds | beginner | 62.2% (58.4 to 66.0) | 53.9% (50.2 to 57.6) | 63.3% (59.7 to 67.0) | 58.0% (54.3 to 61.7) | 63.1% (59.3 to 66.8) |
| a child (x3, `--rules kid`), 300 seeds | the Kid computer | 88.3% | 88.3% | 88.3% | 88.3% | 88.3% (the Kid meter keeps the core's release) |

The levels are not retuned: that is the owner's call. Against club, the people's rows (1.7.0,
rigid arm, least wrist, fewest turns, habit): field batons missed 31.5 / 33.5 / 31.0 / 31.9 /
31.7%, turns that cleared the field 62.5 / 60.9 / 62.4 / 62.5 / 62.1%, a base kubb from the
baseline 25.6 / 24.6 / 24.7 / 24.2 / 24.5% and from an advantage line 64.4 / 58.7 / 63.2 /
63.2 / 63.1%, king shots that toppled it 80.8 / 83.0 / 77.8 / 77.0 / 80.0%. With the habit the
field play and the king are 1.7.0's within a point; none of these rows moves by more than
about a point and a half, so where the five points the people lose against club come from is
not found here (a guess: a little at each long throw, compounding over a game).

### The hand's sideways path (1.8.0, a touch stroke's cant)

Touch measured it and threw it away (`session/touch.lua` took the finger's sideways drift off
the stroke's travel and kept only the projected arm angle). Now `step` keeps the finger's path,
and at the release `touch.cantOf` puts the swing plane's tilt on the swing's result,
`r.cantDeg`: the finger's sideways motion against its motion along the stroke over the last
`speedWindow` ticks (the ticks the flick's speed is read over), atan(dx, |dy|), degrees, +
to the right. A measured angle with no constant in it. With the arm's release `plan.launch`
adds it to the baton's tilt (the plane it turns in), not to the line; nothing forgives it and
nothing bounds it, so a stroke 30 degrees off its own line helicopters by the rules
(`legalTiltDeg`). The dial and the crank measure no sideways path and give none. The action
carries it as `swing.cant`; the check refuses one past 90 degrees (atan's range: 90 is a
finger whose last ticks before a lift went only sideways), one on a throw not from touch, one on a plan without the arm's
release, and, since an action with it names its planned tilt, pins the tilt to that tilt +
the shake's + `swing.cant`.

Its spread is not measured: the recorded matches the Gym's hand is fitted from keep no finger
paths, so there is no recorded distribution of real strokes' angles to draw from. What a cant
does, given one (`handprobe --cant <deg> --who bars,hand --targets base8,field4,col4`, every
swing given that cant to the side it pulls): at 5, 10 and 20 degrees no helicopters and kubbs
felled within about 2 points of none (inside the bars a base kubb at 8 m 84.5 / 84.2 / 83.8%
against 85.8% with none, a field kubb at 4 m 92.8 / 92.5 / 91.8% against 93.2%, both of a column
pair 90.8 / 90.0 / 89.8% against 90.2%); at 30 degrees every baton helicopters (the steady
shake's tilt is under 2 degrees, so a steady swing helicopters once its stroke runs about 28
degrees off its line). The rate of steady in-the-bars helicopters is therefore the share of
real strokes past about 28 degrees, which needs recorded touch paths to say.

### Rules that stand in for mechanics on a baton's flight (1.8.0, a list; nothing changed)

- `core/swing.lua` 176 and 181: the flick's speed becomes a power share clamped to
  `minFlickFrac`..1 (`fullFlickDps`), so a faster snap than full adds nothing.
- `core/throwplan.lua` `plan.shrink` (the bars' forgiveness, above) and `plan.releasePull`:
  the line from the stop's timing, not from the swing's direction.
- `core/throwplan.lua` the shake's tilt (`shakeTiltDeg` x the shake, `shakeCounts`): the cant
  and the helicopter come from a roughness number, not a sideways path.
- `core/throwplan.lua` `plan.releaseTip` and `squareTurn` (and `tumbleFor`'s wrist range,
  `wristShare`): the square plan's chosen lean and turn, still the computer's (club and pro)
  and the Playdate's.
- `core/throwplan.lua` `plan.wristFor`: the person's wrist is the plan's setting (the level
  arrival nearest the observed habit, `squareTurnsPerM`, in the wrist's range), a technique
  like the aim's, taken from observation; not measured from the swing.
- `core/throwplan.lua` `driveTurn` / `driveTurnToDeg` and `squareDrive`: a drive's turn eased
  to none by rule; the arm's release does not use them.
- `core/flight.lua` `flight.handAt` and `flight.nearTurn` (used by plan.solve under
  `flight.tune.nearM`): a short throw's hand height, lean and turn by distance; the arm's
  release does not apply under nearM, so a person's short baton keeps them.
- `core/throwplan.lua` the nerves' and `tumbleSd`'s seeded draws in `plan.launch` (0 on a
  person's meters except the Kid meter's).
- `core/autothrow.lua` `autothrow.handTilt` (`tune.apart.tiltSd`, `heli`, `heliDeg`): the
  computer's cant drawn, and its helicopters drawn by chance at a set share; `autothrow.swing`'s
  flick (`flickDps`, `softChance`, `softDps`) and shake (`shakeMax`, `shakyChance`) drawn.
- `core/world.lua` `deadLanding` and `core/drill.lua`: a thrown kubb caught where it lands
  (the other 1.8.0 change replaces it).

## The king on the opening and the reply (2026-11-29)

In the iPhone pitch tests on engine 1.7.0, a straight baton repeatedly felled the
king. The test helper's comment mentions field kubbs near the king. A standard
opening begins with five base kubbs on each baseline. The first field kubbs can
appear on the other side's reply, after the opening side fells a base kubb.
The iPhone helper now aims its non-king batons at the far corner to keep these
tests playing. The override lives in the test target. The shipping iPhone
renderer displays the engine's aim and passes the player's selected ground
coordinates to `setTarget`. [iPhone pitch session, 127a2e9](https://github.com/jthingelstad/throwingwood-apple/blob/127a2e9/ThrowingWoodKit/Sources/KubbRenderer/PitchSession.swift#L781-L786) · [iPhone test helper and stroke, 53cb524](https://github.com/jthingelstad/throwingwood-apple/blob/53cb524/ThrowingWoodKit/Tests/KubbPitchTests/Honest.swift#L35-L77)

`tools/openingking.mjs` reproduced the human helper through the public session on
Wasmoon. On Park grass with wind off, A starts a standard 2-4-6 match. Raising
is automatic. Each throw begins from the restored snapshot, with the acting
side controlling the dial. At 60 Hz the arm winds back at 400°/s to the power
band's midpoint, flicks at 2,400°/s to the release band's midpoint, and lifts.
The meter determines the launch. Seeds 1 through 64 were used once per case
on tagged 1.7.0 (`35972c9`) and 1.8.0 main (`de2343b`).

| Throw and input, in the thrower's frame (metres) | 1.7.0 matches with king contact / early loss | 1.8.0 matches with king contact / early loss |
|---|---:|---:|
| A's first turn, untouched default | 0 / 0 | 0 / 0 |
| A's first turn, centre stance (0,0), far baseline marker (0,8) | 0 / 0 | 0 / 0 |
| A's first baton, centre stance, king marker (0,4) | 64 / 64 | 64 / 64 |
| A's first turn, centre stance, marker half a metre beside the king (0.5,4) | 0 / 0 | 0 / 0 |
| B's reply, untouched default after A's untouched opening | 64 / 64 | 5 / 5 |
| B's reply, same field target, stance moved to (1.5,0) for batons | 0 / 0 | 0 / 0 |
| Both sides following the iPhone helper's far-corner marker (2,8) | 0 / 0 | 0 / 0 |

All counted contacts were direct baton–king pairs, and each toppled the king.
Every fall ended the match with `kingEarly` and the other side winning. No inkast
touched the king and there were zero legal king wins. The rules distinguish
the physical fall from permission to attack the king. [US Championship Rules II.B.9(a), reference observation p6.1](../reference/observations/web-us-rules-v2.md)

On the untouched opening, A's first baton aimed at the far centre base kubb,
launched at 22°, and crossed the king's plane at a recorded centre height of
1.282 m (the king is 0.30 m tall). On 1.7.0 A felled two bases. B threw those
kubbs in. Its first baton then automatically aimed at the raised field kubb at
(−0.026,4.945), from (−0.026,0). At a launch angle of 10.30° it crossed the
king's plane at 0.375 m centre height and struck the king. This sequence and
target repeated on all 64 seeds. On 1.8.0 B's first field target ranged from
4.943 to 5.623 m down the pitch. Seeds 11, 34, 40, 45 and 48 lost on that first
B baton. In the stance control, B kept the identical first field target for
each seed on both engines. Moving its stance sideways changed the line past
the king. Crossing heights use linear interpolation of 60 Hz centre positions.
Contacts come from the recording's collision pairs.

The original phrase “down the middle” gives neither side, marker distance,
stance nor stroke. The test source establishes one repeatable gesture. These
counts describe that gesture on these pitches. They do not estimate a player's
chance of losing to an early king.

Run from the engine checkout with `node tools/openingking.mjs . 64` and
`node tools/openingking.mjs /path/to/v1.7.0-checkout 64`. For the throw-by-throw
record on the iPhone fixture's seed 7, use
`KING_CASE=default KING_TRIALS=1 node tools/openingking.mjs . 1 7`.

## The king out of the line (1.13.0)

The iPhone QA of 2026-12-02 played a Park match against club without moving the circle: the
person's first kubb thrown in went where the circle starts, on the middle 5.5 m out, just
behind the king, and the next baton's circle started on that kubb (the nearest target) with
the stance straight behind it, so the line went through the king: "KING TOO EARLY: GAME
OVER" on the second baton of the match. The reply case above is the same trap. Players
throw kubbs in to one side of the king's line so the group can be attacked without the king
in the way, and never line a baton at a field kubb up through the king when another line
exists; the stance may move along the line. Since 1.13.0 the aim the session offers a person
in a match does the same (docs/SESSION.md "The king out of the line"; `session/throw.lua`
`throw.kingReach`, `throw.autoStance`, `markerHome`, `retarget`). The computer's aim, the
throw to go and practice are unchanged, and nothing a person sets is moved.

- The king's reach is 0.245 m: its half width 0.045, a baton's half length 0.15 (a tilted
  or turning baton sweeps that far either side of its line) and a margin of 0.05.
- A person's kubbs are thrown in from a circle 0.495 m to one side (the reach plus 0.25 m,
  the 90th percentile of how far across its circle a person's kubb rests at the middle of
  the power band: 671 kubbs at 1.12.0's middle circle, median 0.13 m, 90th 0.27, 95th 0.35),
  to the side the field kubbs already standing are on, else away from Mars's rocks, else
  the right; kept for the turn.
- A baton's circle starts on the nearest field kubb whose line can be kept clear of the
  king's reach, the stance moved along the line to the nearest spot that does it when
  straight behind does not. When no line can, the nearest as before, and the need says so
  (`setup.kingInLine`); `aim.kingInLine` says so live for the line as aimed.

**The scripted new player** (`lua5.4 tools/kingtrap.lua --seeds 20`, `--off` for the aim
offered before, `--kid` for Kid matches): a person against club (Kid: the Kid computer) who
only swings at the middle of the power band and its release with the aim offered, every
scene, seeds 1 to 20 (the first team alternating), until each side has played three turns.
Desktop Lua 5.4, 2026-12-02, 180 matches a row; "lined" is a baton at a field kubb whose
offered line passed within the king's reach; "in" is the round's judgment (thrown, less
rethrown and punished).

| Aim offered | Batons at field kubbs | Lined through the king | Early kings | Kubbs thrown in, in |
| --- | ---: | ---: | ---: | ---: |
| 1.12.0 (`--off`), standard rules | 435 | 333 | 26 | 671 of 671 (100%) |
| 1.13.0, standard rules | 500 | 0 | 0 | 717 of 717 (100%) |
| 1.12.0 (`--off`), Kid rules | 329 | 206 | 9 stood back up | 478 of 478 (100%) |
| 1.13.0, Kid rules | 320 | 0 | 0 | 484 of 484 (100%) |

The 26 early kings on 1.12.0 were Court 12, Snow 10, Camping 2 and Tournament 2; on Park,
Beach, Black & White, Techno and Mars this exact swing passed over or beside the king
although the line was offered through it. The offset pushed no kubb out: every kubb thrown
in came to rest in bounds both ways. More batons go at field kubbs on 1.13.0 because the
person's turns last longer: no match ends on an early king. The live check took every one
of the person's throws (the stance moved along the line is a stance not set). The Kid rules
already make an early king harmless to the match (stood back up, the turn goes on), but
the baton is lost; the same aim is offered there. `tests/lua/session/test_kingtrap_*.lua`
hold the standard rows at zero on every scene; `test_kingline.lua` the cases and Kid on Park.

The reply case above (`node tools/openingking.mjs . 64`, Park, both sides people): the
untouched reply's batons felled the king early in 6 of 64 matches on 1.12.0 (9 touched it)
and in none on 1.13.0; every other case reads as before (the king case, aimed at the king
with the stance set, 64 of 64 both).

The Gym is unchanged by it: its human thrower takes the computer's choice of target and
stance (`tools/gym/human.lua`, `autothrow.choose`), not the session's offered aim, so its
figures are those of 1.12.0 (docs/notes/gym.md "1.13.0").

## Driving from the advantage line (3.1.0)

At one metre 3.0 gave a player who left ARC alone a 3.7 m/s bowl. A bigger
pull also lifted the baton 1.25 degrees for every degree past the power
bar. This made the natural way of putting pace behind a throw miss high.

The default now stays at a release of 6 degrees from 1.5 m in. At one
metre the hand is 23 cm high, the loft is −3.1 degrees and the clean
swing gives 7 m/s. The hand is set by the same carry calculation in the
preview and the throw, using the current kubb aim height of 0.173 m before
flattening. Where the lower end would come too close to the ground, the
plan raises the aim through the face as far as the geometry allows.
The extra pace fades over the last half metre of the short hand. From
two metres out the normal plan applies.

The same curve that checks the flip on a drive reduces the lift from
extra power. A fully checked drive gains speed without that lift. A
high arc keeps the bowl's speed floor and full lift. A miss in timing
or direction still counts. The shared match check uses the same
`plan.shortLoft` as the launch. There is no group detection, extra
impulse, change in scoring or new computer strategy. The computer
levels that use the default drive inherit the new line.

Run `lua5.4 tests/lua/run.lua tests/lua/session/test_close_drive.lua`
for the one-metre wedge across three gaps and three stops. Also run
`lua5.4 tests/lua/run.lua tests/lua/test_drive.lua` for the two older
positions (seed 77). The speed is a gameplay calibration. The tests
measure throws to rest and count misses.
