# Physics

Subsystem notes moved out of `AGENTS.md` (2026-11-17). The hard rules are also in
`AGENTS.md`; this file keeps the detail and the history. Paths are from the repo root.

## Terrain support at rest (1.9.0)

A 7 mm chamfer on a kubb's long edge makes a 9.90 mm face. On level ground
the centre of mass passes over the edge between the broad face and the chamfer
at atan(28/35), or 38.66 degrees of roll. At 38.8 degrees the contact solver's
2 mm speculative margin could see all four chamfer vertices while the two
furthest from the ground carried no load. The 1.8 solver then stopped the
kubb partway through its roll.

On terrain the slow-body timer now measures how long the motion has been
quiet. Once it expires the solver checks support on each step. It uses the
existing ground contact manifold, including the refined Beach features. A
contact qualifies when it carried a positive normal impulse or when its gap
is within the solver's 0.5 mm positional resolution. The latter admits a
nearly coincident support as the load shifts between points on rough ground.
The projected centre must lie over a triangle of these contacts.

Run `lua5.4 tests/lua/run.lua tests/lua/session/test_pitchground.lua`. The
level grass control (patch seed 7) places the same kubb either side of
38.66 degrees and releases it from rest in both pitch frames. Under Wasmoon,
38.6 degrees reached the broad face in 1.21 s in both versions. At 38.8
degrees 1.8 slept at 39.31 degrees in 0.25 s. The new solver reached 44.78
degrees on the chamfer in 0.825 s. Full-match cap checks use
`node tools/terrainrest.mjs 1038 A beach` and `1038 B beach`.

## Open after 1.0.0

Found while the clients moved to 1.0.0 (2026-11-22), none fixed in it. Each needs a minor
(it moves hashes) or a measurement first.

- **A seated kubb that rocks without falling steps at the next throw.** A standing kubb
  that a throw rocks (often one nothing touched) ends the playback up to its seat away
  from where it began: the turf gave and it stands nearer plumb. The next world seats it
  again, so the client draws it stepping by that much at the next throw's first frame (the
  web measured 1.1 degrees on snow and 0.43 on grass; seed 5, Minnesota, both sides the
  computer, raising automatic, maxTurns 6). Clients draw items as given and cannot fix it.
  The note under "The seat" says a kubb that has moved keeps the pose it came to rest in;
  `match.settleStanding` now leaves a kubb within `settleDeg + seat` alone and the next
  build seats it afresh, so the two disagree. To settle: a rocked kubb either keeps its
  rest pose (and its seat is gone until it is stood again) or is never rocked off its seat
  by a throw that does not move it.
- **A kept drive raised to a new floor is still dear on the Playdate.** 1.0.0's drag-free
  check made it 5 to 19 times cheaper in desktop Lua (0.025 to 0.09 ms), but on the device
  it measured 34 ms at 1.5 m and 77 ms at 3 m (max 88), about 850 to 1100 times desktop
  where the rest of a plan runs at 280 to 430: what is left is carry steps. The Playdate
  keeps its guard (no such solve while the circle or the stance moves). A cheaper carry,
  or a floor found without one, would let it go (playdate-kubb docs/notes/performance.md
  "Engine 1.0").
- **A glance at a top corner** depends on where the step falls ("A glance at a top corner"
  below; the fix is the unmerged branch `at-touch`. It no longer waits on a filmed count:
  the owner closed Q21 on 2026-11-28, and the fix stands on its own ground, that an outcome
  must not depend on where the 240 Hz step falls. It ships with the impact work in 1.5.0).
  Its successor is built switched off: the islands ("The real pieces"), which take the
  share of grazes that turn on the step's phase from 4.0% to 2.0%.
- **The iPhone's distance tab** rounds to whole metres where the web now reads tenths under
  5 m ("1.5 M"); the engine gives `dist` unrounded, so this is the iPhone's to match.

## Physics

### Grass that stays pressed down

On the faithful grass pitch, a closing wood contact that transmits a normal impulse leaves a local permanent depression. Both sides subsequently collide with the same lowered height and its slope. The existing normal impulse resolves the short compression and rebound together. There is no separate spring or extra impulse. The core tune keeps its rigid ground.

Crum, Wolff and Becker report 0.28 inches of peak compression at 17 psi under their field plunger and 0.20 inches of remaining depression after unloading. The scene takes one effective loading stiffness, 16.5 MPa/m, and retains 5/7 of the peak travel. This linear approximation uses the same material for a baton's round end and a kubb's chamfered foot. Each active contact receives an equal share of that piece's nominal end area. Side-on wood uses the same areas, so the model does not resolve an actual side footprint. [Field plunger, Fig. 6](https://archive.lib.msu.edu/tic/rpr/1999/72275,%20Michigan%20State,%20Crum.PDF)

For a closing normal speed v, Newton restitution e and delivered normal impulse J, the estimated compression work at a point is Jv/(2(1+e)). With virgin stiffness k equal to pressure stiffness times contact area, a peak depth d stores k d²/2 on first loading. On a previous mark p, unloading over the elastic fraction 1−f gives work k(d²−p²/f)/2 to reach a deeper peak, with f = 5/7. A press that stays within that reload work leaves the old mark in place. This estimate partitions a multi-point impact using its solved impulses. It does not resolve forces over the contact cycle or predict static creep.

The assumed deformable layer is 30 mm thick. A field study measured combined thatch and mat averages of 29.9–31.8 mm across cool-season grasses. The model stops increasing peak travel once that layer is exhausted. Its largest retained displacement is 5/7 of 30 mm, rounded to 22 mm. The ordinary unilateral contact continues to carry the full load on the compacted pitch. The measured thickness establishes the scale. Complete layer compaction and a firm underlying support are scene assumptions. [Thatch and mat, Fig. 2](https://doi.org/10.1002/agj2.20231)

The pitch keeps the maximum local set on its existing 10 cm height grid, in steps of 2 mm. A contact between grid nodes makes a broader, shallower mark. The pitch's original seed, geometry and other matches stay independent. Tests drop wood twice from opposite ends onto one mark and drop it onto a fully compacted patch.

Run the real Wasmoon dial and action replay with `node tools/groundgivebench.mjs on day baton`, then repeat with `off`, `inkast`, or `beach`. The inkast follows the opening of the same seed-77 match. Across three local runs, the median Park baton took 16.83 ms with wear and 14.01 ms rigid (2.479 s and 2.108 s to natural rest). The corresponding inkast took 10.90 ms and 8.78 ms (2.467 s and 2.221 s). The baton and inkast left peak node depths of 16 and 20 mm. Beach retained the same hash. The 300 seed-1 grass fuzz throws reported zero energy, penetration, rest and finite failures.


DESIGN.md section 5. Pure Lua in `core/`: `quat`, `body`, `collide`, `world`,
`playback`, `bench`.

- Units are meters, kilograms, seconds, radians. World axes: x across the pitch, y from
  Team A's baseline (y = 0) to Team B's (y = 8), z up; the ground is z = 0.
- A body is one flat table of numbers (`core/body.lua`): position, velocity, quaternion,
  world angular velocity, its rotation matrix `r11..r33` (column 3 is the local z axis, the
  long axis of every piece) and world inverse inertia. Kinds: `kubb` and `king` (boxes),
  `baton` (capsule, solid-cylinder inertia), `stake` (a static capsule post: infinite
  mass, never wakes or moves). Sizes are DESIGN 2, not tunables.
- `world.new{ surface, pieces, stakes }` adds the six stakes (`stake1..6`, `core/pitch`
  order, unless `stakes = false`) and then the pieces (`{id, kind, x, y, yaw}` standing, or
  a full pose `qw..qz`, `z`, `toppled` for a piece already down). `world.launchBaton(w, x,
  lineY, swivel, loftDeg, speed, tumbleRate, tiltDeg)` takes the stage 1 swing outputs
  (tilt is a real tilted spin axis); `world.launch` throws any body, a kubb included;
  `world.launchKubb(w, id, x, lineY, swivel, loftDeg, speed, tumbleRate)` lobs kubb `id`
  like a clean baton (upright in the hand, end over end, no tilt).
  `world.step` advances one fixed step (1/240 s), `world.run`, `world.isAtRest`,
  `world.result` (touched, stakesTouched, toppled, kingToppled, outNotToppled, rest poses,
  firstContact, firstHit).
- A drilled kubb (`world.launchDrill`) is a plain body released from the swing and
  scattered by seeded normals at launch; the air turns it in flight (`aeroTurn` in `core/world`,
  the projectile only) and on the ground it is a kubb like any other ("Drilling").
- **The air's drag** (audit 8, 2026-11-16; before it a throw flew in a vacuum unless there
  was wind). The thrown piece (`w.projectile`, until its first contact) loses `k |r| r` of
  its velocity a second, `r` the air's velocity past it (the wind less its own), `k` = 0.5
  rho Cd A / m per kind (`tw.flight.tune.dragK`, `b.dragK`), right after gravity in both the
  full step and the lone flight (written out in each, no call; they stay identical). From
  the drag tables in White, Fluid Mechanics, Tables 7.2 and 7.3 (after Hoerner), at a
  throw's Reynolds number: the baton, a 0.30 x 0.044 m cylinder turning end over end, Cd
  0.77 side on (L/D 6.8) and 0.95 end on, each times the crossflow principle's mean
  |sin|^3 over the turn (4 / 3 pi): Cd A 0.0049 m^2, k 0.0118 /m; the kubb, a 0.15 x 0.07
  x 0.07 m block tumbling or spiralling about broadside, a quarter of its surface (the
  mean area a tumbling convex body shows) with Cd 1.0: Cd A 0.0130 m^2, k 0.0194 /m. At 10
  m/s that is 1.2 m/s^2 on a baton and 1.9 on a kubb. Small but not nothing: a baton
  aimed 8 m with no drag comes down 0.37 to 0.54 m short (loft 10 to 50), so the aim needs
  3.3 to 4.1% more speed (8.96 to 9.27 m/s at 30 degrees), and a drill aimed to land 6 m out
  0.33 to 0.48 m short (4.2 to 5.1% more speed). It meets the kubbs about 6% slower along
  the ground (7.49 to 7.02 m/s at 8 m on the plan's base arc). Pieces after the first
  contact get none (slow and briefly in the air: a kubb knocked flying at 3 m/s for 0.3 s
  would lose about 5 cm/s). The aim solves with it (`flight.carry`, below). Cost: a square
  root and a few multiplications a step while the piece is in the air (`make bench` with
  the same throw and k = 0 is unchanged: 0.026 ms a step, lone 0.001, air 0.005).
- **The aim's arithmetic** (`core/flight`): `flight.carry(speed, e, h, k)` is how far a
  launch at loft e from h above the ground carries through still air with drag k, and its
  time (midpoint steps of `carryStep` 1/20 s, within 2.5 mm of a fine integration on any
  throw the game makes); `flight.speedForCarry(R, e, h, k)` inverts it (the drag-free speed,
  a scaled step and secant steps to 0.1 um, or until a step stops getting closer, which
  is where the device's 32-bit floats end: 4 or 5 carries; it also returns the flight
  time, which `plan.solve` keeps as `flightT` instead of carrying again). `flight.predict` (the cameras,
  `plan.reachForSpeed`), `throwplan`'s `carrySpeed` (`plan.solve`, `plan.speedFor`),
  `drill.solveAt` (with the kubb's k, to its landing height) and `autothrow.speedFor` all
  use them (a baton aimed at a standing piece carries to `handHeight - aimZ`, its centre
  through the piece at `plan.aimZFor`'s height: "Aimed through the piece"), so a clean
  throw comes down where it is aimed: the world's centre within 0.1 mm of `carry` with no
  drag and about 2 mm with it (`carry`'s own step), since the flight's position is
  stepped by the trapezoid (below, "Free flight"). Before 2026-11-16 the world came down
  2 to 4 cm short and 2 to 4 ms early, the fixed step's error. `plan.solve` costs 11 us (baton) and
  16 us (drill) on the desktop, from 0.7 and 2.1. The power scale is unchanged in metres:
  a backswing carries as far as before and needs a little more speed for it.
  On the device a carry costs about 0.7 ms, and the aim solves every frame the circle or
  the stance moves. The first drag build took the autobench's "aim target" frame from 4.1
  to 10.0 ms of update (32.9 to 27.6 fps). So `plan.solve` makes 6 carries instead of 8
  (desktop results unchanged bit for bit), and the throw scene's arc reads a baton plan's
  `dist` and `flightT` instead of predicting twice a frame. That brings it to 8.6 ms of
  update and 30.5 fps (aim walk 29.7) (2026-11-16).
- **The bite** (2026-11-16, Jamie: "I think we need to add the bite to the ground model…
  it is key… and this is where grass, snow, and sand will act different"). An edge or
  corner that strikes the turf steeply cuts in and is held: a ground contact gets extra
  friction `surf.bite` x ramp x pointed x steep, judged once when the contact first presses
  (the ramp is the dig's: the approach speed past `digSpeed` over `digRamp`, capped at 1;
  `pointed` how much a corner or edge rather than a face meets the ground; `steep` the
  approach speed over the point's whole speed, so a skim barely bites) and kept per corner
  (`b.gBite`), fading by `dt / biteTime` a step while the edge stays down. The patch's
  `digVar` varies it. Grass 0.7 (`biteTime` 0.05 s), sand 2 (0.1 s), snow 0 (packed snow
  lets an edge skate; its plugging is in its dig). Every body has it: batons, lobbed and
  drilled kubbs, the king. Contacts are made before touching (speculative) and an impact
  lasts one step, so the bite is a friction coefficient, not a force cap. Not
  bit-identical: every throw on grass or sand where an edge strikes the ground.
- Toppled means the long axis came within `toppleDeg` of horizontal. There is no tipping
  state machine: tipping, rocking back and falling come out of the contacts.
- The leaner rule (Jamie, 2026-11-13): a kubb or king that comes to rest propped on another
  piece is down if it would fall with the prop taken away. `body.wouldFall` is the test: the
  plumb line through the centre misses the end face it stands on (a kubb past about 25
  degrees from upright, the king past about 17). `world.step` applies it when a box goes to
  sleep, never while it is still rocking; `world.result` applies it to anything still moving
  when the throw ran out of time; `world.addPiece` applies it to a piece placed already leaning.
- Sleep (`world.step`, phase 8): a piece sleeps once it has moved slower than the sleep
  thresholds for `sleepTime` while held up. Held up means one of these, in that step:
  - it pressed on the ground;
  - it pressed on a sleeping or static piece (`b.restStep`);
  - it pressed on an awake piece that is itself on the ground or on a sleeping or static
    piece, or asleep (`b.propStep`, `b.propBy`).

  Until 2026-11-16 only the ground counted, so a kubb lying flat on a lying kubb stayed
  awake at 0.00 m/s for the full 12 s. Pieces pressing on each other also wait for each
  other: one that is ready waits while an awake piece it presses on (`b.mateStep`,
  `b.mateMin`, the least of their sleep timers) still needs more than a step, so they sleep
  in the same step. One that slept first left the other the warm started push from the
  ground for their shared weight, which kicked it and woke the sleeper again (a kubb woke
  6 times and the baton on it 5, until 11.8 s; 1:1658). A piece knocked later still wakes
  everything it touches (`test_physics`: "a kubb resting on a lying kubb sleeps, and wakes
  when the one under it is knocked"). The record is three numbers and a reference on each
  body, set in the store loop: no tables in the step.
- **The dead landing** (0.11, 2026-11-21). Jamie: "Spinning is the key to kubbs touching.
  By spinning they land and then roll into each other", the roll is "one or two rolls",
  and a dead landing "means the contact with the ground is completely on target and
  doesn't bounce. The roll dynamics can then occur because a bounce and spin introduces
  a ton of dynamics you cannot control".
  - **What 0.10 did.** A perfect hand still scattered a spun nose-first drill 24 cm each
    way: the roll's phase at the touch decided a sideways kick. A flat landing lost all
    its speed and spin in one 20 ms face slam; on a nose-first one the corner's friction
    stopped the spin in under 0.1 s. A random search over 480 settings of the ground
    (dig, lever, bite, restitution, friction, the plug's hold on spin, nose, taps) found
    no aimable roll: 5 to 12 cm of roll came only with 10 to 20 cm of scatter.
  - **The rule** (`world.tune` `deadLanding` and the `dead*` values). The world records
    the thrown kubb's spin about its long axis, its other turn and how far its nose
    points off its travel while it flies. At its first touch of the ground, if the nose
    is 30 to 60 degrees down, the spin is at least 10 rad/s (no taps is the spiral's 3:
    never caught), the other turn is under 0.8 rad/s and the nose is within 18 degrees
    of its travel, the turf catches it: its speed over the ground goes to nothing and it
    keeps only its spin. While it lies down it keeps that spin and its fall forward, with no
    slide aside (the turf holds the nose like a socket; without that the spin drove the kubb
    across like a wheel, a metre on sand), and
    no turn aside. Once its long axis is level, 0.6 of the spin sets it rolling without
    slipping and the ordinary contact physics rolls it out. A caught kubb not lying
    within 0.4 s (held up on another) is let go. This is a rule standing in for turf the
    contact model does not have, not contact physics.
  - **The plug and a rolling kubb** (`kubbSpinHold` 0.05). The turf's hold on a rolling
    body took a kubb's spin about its long axis with the rest of its turn, as one
    vector, and stopped a lying kubb's roll in the step it began. It now holds the rest
    of the turn only. This reaches every kubb on the ground, struck ones too.
  - **The hand.** `world.launchDrill` takes the hand's steadiness (the release scatter
    times `plan.levels`' `drillScatter`: beginner 2, club 1, pro 0.35), and the wrist's
    spiral goes the way of the taps (`drill.body`; against them a left-spun kubb flew
    unsteady and was seldom caught).
  - **The aim.** `drill.tune.slide` is measured again and `drill.tune.roll` is new: how
    far a clean drill rests to the right of its line, by spin, loft and distance
    (`tools/drillscatter.lua --only 5` prints both). `drill.solveAt` aims short of the
    marker by the run-on and to the side by the roll, so the marker is where it rests.
    On grass at the default arc a caught drill does not run on, and rolls about 5 cm for
    one tap, 16 for two and 33 for three; sand rolls less (4, 10 and 23 cm).
  - **Measured.** A clean pro drill is caught 96 times in 100; in the Gym a pro drill rests
    6 cm from its mark and a club drill, caught about half the time, 21 cm. The Gym numbers
    are in docs/VERSIONING.md under 0.11.0.
  - Not bit-identical: every drilled kubb, and any kubb that rolls on the ground.
- **Rest on a face** (a play-test match, 2026-11-20: "Drilled Kubb landed on its edge --
  not possible!"; the second kubb of an inkast slept free on a long edge, rolled 44
  degrees, its centre 4.95 cm up, nothing within 0.4 m). The sleep test had no stability
  check. A box tipping slowly over an edge is held by the turf (`texture.drag` and
  `grip`, which take a share of a lying piece's spin as well as its slide, 14.5/s on
  grass once slow) and by the dig's rolling lever; near the balance the tipping is too
  slow to beat them (on grass gravity turns a kubb 0.5 mm past its edge at 1.5 rad/s^2,
  and the grip holds that under 0.1 rad/s), so it passed `sleepAng` and slept balanced.
  Now a box held up by the ground alone (no piece pressed this step: not `restStep`, not
  `propStep`) sleeps only on a face: its support is the corners on the ground, and on
  flat ground the centre is over them only when a whole face is down. `boxFlat(b,
  flatTol)` takes the face whose axis is nearest vertical and asks that its corners stand
  within `flatTol` (2 mm, the contact margin) of each other; resting faces read under
  0.5 mm, the edge and corner balances 20 mm and more. On an edge it stays awake, the
  turf's hold only slows it, and it falls onto a face. A box propped on another piece (a
  kubb, the king, a stake, a baton) is the leaner rule's as before. The grip was left
  as it is: keeping it off the spin of a box on an edge (tried) moved nothing measurable
  (run on +1 cm at the median) and costs a call a step. Measured (2000 jittered drills
  into an empty half per surface, aim, loft, power, wrist and spin jittered; before ->
  after): rests free on an edge or a corner, grass 14 (1 in 143) -> 0, sand 151 (1 in
  13) -> 0, snow 32 (1 in 62) -> 0; run on p10 / p50 / p90 unchanged to the centimetre;
  steps +0.3 to +0.7%, no throw ran out of time (longest 3.9 s). `tools/drillscatter.lua
  --only 3`: run on unchanged to the millimetre; poses at rest that are neither flat nor
  on an end, grass 1 / 2% -> 0, sand 10 / 9% -> 0, snow 4 / 1% -> 0; touch to rest mean
  +0.01 to +0.10 s (sand most), the longest 2.9 s (was 2.3). `make realgames` (150
  matches seed 2): within the run's noise everywhere (missed 31.3 -> 31.3%, took two 8.0
  -> 7.8%, cleared 50.0 -> 51.2%, base from 8 m 28.1 -> 28.2%, king 75.7 -> 76.3%). Cost:
  `boxFlat` runs only for a slow box with no prop (a few multiplies); the bench and the
  match case are unchanged (0.017 ms a step; match case 0.005 to 0.006, ground 0.011,
  multi 0.019). Tests: `test_rest.lua` (the set-down near the edge's balance that slept
  there on every surface, 1200 jittered drills, and leaners on a kubb, a stake and a
  baton). Not bit-identical: any throw where a box slowed on an edge or a corner with
  nothing propping it.
- `core/playback`: compute ahead and play back. Poses are recorded every 1/50 s of
  simulated time (per body, only from the first frame it moved); the screen shows any time
  between two records (`playback.poseAt` interpolates) at the pace of "Playback" below.
- The pure core rule applies: no `playdate.*` in these files; the clock is passed in
  (`os.clock` on the desktop, `playdate.getElapsedTime` on the device).
- Tests: `tests/lua/test_quat.lua`, `tests/lua/test_physics.lua` (rest and sleep, energy,
  tipping thresholds against the analytic values, dominoes, baton hits and misses,
  surfaces, stakes, determinism, playback). Outcomes are tested with tolerances.
- Benchmark (in playdate-kubb; this repo has no `make bench`): `make bench` on the desktop; on the device the System Menu "Pitch" item, set to
  "bench" (shown only with the `debug` flag file, below), runs the identical `core/bench` scenario a chunk of steps per frame, then times
  30 draws of the throw scene, shows ms per step, steps per 20 ms frame (overall and in
  the collision phase), total time and draw ms per frame, and appends one line to
  `bench.txt` in the Data folder. Real time needs 4.8 steps per 20 ms frame.
- Speed. The device is about 500 times slower than a Mac on this code, and not evenly:
  a Lua function call costs about 9 us there, a C call (`math.sqrt`) about 4 us, a new
  table about 54 us and a closure about 35 us, and reading fields from many different
  tables in turn costs several times reading one table (cache misses). So the hot paths of
  `core/world` and `core/collide` are written out in full: no helper calls per pair,
  contact or solver pass, comparisons instead of `math.abs/min/max`, one record table per
  solver contact read with `<const>` indices, ground contacts and contacts with a sleeping
  or static body specialized, and the pair loop jumps over runs of sleeping bodies. The
  arithmetic is term for term the plain version's, so results did not change: a change to
  these files should keep a dump of every body after a fixed scenario bit-identical on the
  desktop, or say why not.
- **A baton on a kubb's top** (a play-test match, 2026-11-20: "batons bounce off the top
  of kubbs way too much"; 29 of 41 first touches of a standing piece on the top; the worst,
  a clean throw at 6.89 m/s, left the kubb standing and the baton going on at 4.55 m/s,
  rising). Studied with `tools/topprobe.lua`; the contact is not changed.
  - Where the touches are: a baton arrives near upright (`r33` -0.95 to -1), so a throw a
    few centimetres high sets its lower end on the top. That was most of it, and the aim
    now goes lower (docs/notes/real-games.md, "Aim lower, at the body").
  - Why a kubb stands: over the first four steps of the top touches that left it standing
    (pro, 3 to 5 m) the baton took a mean 0.39 N s back and 1.10 N s up, so the kubb took
    as much forward and down. Tipping it over its far foot from the top needs the forward
    share over the downward to pass its depth over its height, 0.07 / 0.15 = 0.47; 0.35 is
    under it, and under the friction's 0.4 too, so the contact stuck rather than slid:
    friction was not cut short, and more of it (0.6, 0.8) moved nothing. A push down
    inside the kubb's footprint cannot tip it; the baton pivots over its planted end and
    vaults (`tests/lua/test_topcontact.lua`: planted on the top it stands and the baton
    rises over 0.1 m; 6 cm lower it falls). Rounding the kubb's edges more for a baton
    (`collide.tune.batonRound` 0.02, 0.03) moved nothing either.
  - The bounce: two wooden blocks on a pendulum part at 0.41 to 0.47 at 1.2 to 1.5 m/s
    (Alonso-Marroquin et al., Granular Matter 2013, arXiv 1405.3049); a block dropped on
    acrylic 0.39 to 0.60. Wood struck harder dents and gives up more (Sakai et al., J. Soc.
    Mat. Sci. Japan 2022). No baton-on-kubb figure at 3 to 8 m/s was found, so 0.25 to 0.45
    is the defensible range and `pairE` 0.35 sits in it. A baton's own bounce of 0.2 off
    any piece was built and measured, not kept: the share of top touches after which the
    baton rose 5 cm or more fell from 59% to 40% (pro), but the kubb fell less (per top
    touch 89% -> 86%; the computer's field hits 67% -> 65%), and in `make realgames` every
    figure moved away from the real games (cleared the field 55.5% -> 51.7%, turns a game
    19.3 -> 21.6). The bounce is part of what fells a kubb struck on an edge; the vault
    over a planted end is mechanics, not bounce (at 0.2 the fixture's baton rose higher).
- **Free flight** (2026-11-16, from the reference engine's finding 3). A body with no
  contact this step moves by the trapezoid: x += (v before the step's forces + v after) / 2
  x dt, which is exact under gravity alone and drops nothing of the drag's turn. Until
  then it moved by the step's end velocity (x += v dt after v += g dt), which loses g dt^2
  / 2 a step: over a flight 2.0 to 2.9 cm short and 2 to 4 ms early at every loft and
  speed against MuJoCo and `flight.carry`. Now within +0.05 to +0.34 cm and +0.1 to +0.5
  ms of MuJoCo (`make mjref`, flight cases; their D 0.54 -> 0.05 at most). A body with any
  contact record this step (`b.cStep`, stamped in stage 3) moves as before, so contacts,
  rests and stacks are untouched. Both copies (the full step's stage 5 and the lone flight)
  do it the same way; the velocity before the forces is kept per awake body in `OVX`,
  `OVY`, `OVZ` (file scope, no tables a step). Cost: an add and a multiply per coordinate
  (`make bench`: lone 0.001, air 0.005, ground 0.010 to 0.011, multi 0.016 to 0.017 ms
  a step, the same as before within the bench's resolution). `test_wind` now measures its
  crossing at 0.2 m, in the air: an upright baton touches the ground with its centre
  about 0.15 m up and pivots, so a crossing at 0.15 m measured the landing. Not
  bit-identical: every throw (a launch 2 to 3 cm longer at the same speed).
- **The turn in flight** (2026-11-16, from the reference engine's finding 2). A drilled
  kubb in the air (the projectile with `b.aeroK`, until its first contact) takes the air's
  turn and the gyroscopic term in `world.tune.flightTurns` (4) substeps of the step, in
  `flightTurn`, called by the lone flight and by stage 5 of the full step (stage 1 skips
  both terms for it). It works in the kubb's own frame: the air past it is turned against
  the spin each substep, the air's turn is a kick to the two cross axes, and a kubb's
  square section (Ix = Iy) makes the gyroscopic term an exact turn of the cross spin at
  (Ix - Iz) wz / Ix (Euler's equations). The attitude is normalized and the rotation and
  world inertia made once at the end, so it costs about a third more than one plain step
  for that body (lone drill step 1.5 -> 2.0 us on the desktop), nothing for anything else.
  Before, both terms were applied once a 1/240 s step to a kubb spinning at 25 to 69
  rad/s: up to 3 degrees too steep at the touch. The nose in flight, the last sample
  before the touch, against MuJoCo (72 drill cases): within 0.5 degrees (mean 0.11),
  was 2.9 (mean 1.28); at 240 Hz now within 0.2 degrees of the same engine at 9600 Hz.
  A baton is left alone: its slower turn moves its landing by 0.02 degrees, and
  substepping it changed the bench scenario for nothing. What players get: the same
  drills, the nose at the touch 0.2 degrees less steep on average, run-on within noise
  (`tools/drillscatter.lua --only 3`, grass loft 30: median 138 cm, was 139).
- **Friction in the bounce** (2026-11-16, from the reference engine's finding 1). Stage 7
  of `world.step` (the restitution passes) now solves each contact's friction as well as
  its normal, capped at mu times the contact's whole normal impulse (`r[K_LN]`, the bias
  passes' and the bounce's together). `solve(tk, list, n)` runs over a list: stages 4 and
  6 pass every record (`REC`), stage 7 the bounce group (`BOUNCE`, file scope): the
  contacts that bounce, with their target -e v0 in `r[K_REST]`, and the other contacts of
  the pieces that bounce, held at their relax target. Before, friction was solved only in
  the bias passes, which for a speculative contact take only the approach speed past the
  gap still to close; the rest of the impact and the bounce came with no friction. So a
  landing kept 0.56 to 0.89 of its speed along the ground (mean 0.75, by where the step
  fell) against Coulomb's and MuJoCo's 0.41. Now (`make mjref`, landing cases, bare):
  - speed kept: grass 0.47 to 0.51 (MuJoCo 0.41), sand 0.35 (0.28), snow 0.82 (0.80);
  - the same landing started 2, 6 or 10 mm up: spread 0.02 on grass (was 0.33), 0.04 on
    sand (0.33), 0.00 on snow (0.07);
  - run on, median: grass 1.10 m (MuJoCo 1.15, was 2.56), sand 0.62 (0.74, was 1.56),
    snow 6.99 (7.01, was 8.16);
  - D by scenario, before (main at 5160562) -> after (on top of the `capsuleBox` clip):
    broadside 0.087 -> 0.031, domino 0.059 -> 0.041, drill 0.192 -> 0.072, end on 0.272
    -> 0.138, king 0.158 -> 0.030, landing 0.639 -> 0.430, tip 0.027 -> 0.025; drop
    0.083 -> 0.104 (a kubb dropped on sand at 1 m/s
    bounces 0.020 of its speed, was 0.010, against 0.03 asked and MuJoCo's 0).
  The held contacts get friction too. Without it (tried) the king, broadside and end-on
  cases move back toward before (king D 0.124) and a row of two struck 7 cm apart falls
  as before; with it, a row of four face to face struck on the front kubb falls less
  than MuJoCo's at low power (below; fixed 2026-11-17 by the next item). The turf terms (`texture.drag`, `grip`, the
  bite) are not retuned: none was tuned against the shortfall (drag and grip came for
  the creep and the slide on an end, the bite on Jamie's word), and the turf now takes
  the same share of a landing as before or less (game against bare run on: grass 0.49 ->
  0.64, sand 0.33 -> 0.37, snow 0.26 -> 0.29). `drill.tune.slide` is measured again
  ("Drilling", "The aim allowance"). Cost (the desktop, best of 30): lone 0.001, air
  0.005, ground 0.010 to 0.011 ms a step as before; multi 0.016 to 0.017 -> 0.018 and the
  bench throw 0.0131 -> 0.0146 to 0.0149 ms (about a tenth more where pieces collide: the
  bounce passes now run the friction rows too); the whole match case 0.005 to 0.006 as
  before. Not bit-identical: every throw with a contact. What players get:
  - a baton kicks on less after landing: the 8 m/s test throw 0.21 m on grass in play
    (0.55 bare; MuJoCo bare 0.48; was 2.98 bare), and over the kick sweep (loft 35, 6 to
    9 m/s, tumble 5 to 9) grass median 0.19 m in play (was 0.82), bare 0.41 (MuJoCo 0.46);
  - batons that skip off the grass arrive at the kubb with about half their speed (2 to
    4 m/s, were 4 to 8); `tools/groundstats.lua` grass slide after touching down 1.01 m
    (was 1.50), hits 7.3% (12.7%);
  - a clean drill runs on less and spreads wider for its length ("Drilling", "On the
    ground"): grass at half past 1 median 0.68 m, p10 0.17, p90 1.44 (was 0.88 / 0.44 /
    1.53), loft 30 median 1.26 (1.38); sand median 0.15 and 0.35 (0.19 and 0.37), dead
    stops 26% at half past 1 (11%). Against `docs/reference/REALCLIPS.md` pass 2 (119
    tournament drills; `tools/drillscatter.lua --only 3` now prints its measures), grass
    at half past 1, real / before / after: run on any direction median 0.22 / 0.88 /
    0.68 m; under 0.3 m 61% / 4% / 19%; 0.43 m or more 13% / 91% / 68%; along the throw
    median +0.02 / +0.86 / +0.57 m, p10 -0.16 / +0.38 / +0.12; behind the touch 11%
    (clearly) / 0.3% / 1.0% (at all); last visible motion median 0.37 / 0.42 / 0.50 s.
    About a third of the gap in the median; the rest is the next item. BLAST and THE WALL score less for a clean drill ("Practice
    drills");
  - struck kubbs slide less, and touching rows fall less from one baton:
    `tools/compound.lua --quick`, four in a line face to face, one or more down 75.3%
    of hits (was 98.7), two or more 27.3% (69.3); 3 cm apart 61.5 / 10.3% (94.9 / 32.1);
    before measured at 5160562, after with the `capsuleBox` clip. Since the next item
    (2026-11-17): 93.5 / 53.2%, all four 35.1%; 3 cm apart 76.9 / 17.9%.
    Against MuJoCo, the same 100 throws from 0.03 s before the first touch (grass, bare):
    on the row of four, when the baton reaches the row, MuJoCo fells exactly one (the
    back kubb, the front three leaning) in 60 of 60; ours one in 48, none in 12 (were
    one in 53, two in 6, three in 1, with the `capsuleBox` clip). On a row of two 7 cm
    apart MuJoCo fells 1.33 on average (none 1, one 38, two 21); ours 1.33 (was 1.77,
    two in 46). Since the next item: one or more in 60 of 60, and 1.50 on the row of two.
  - matches (`make realgames`, 150 games, seed 2; real games / before / after, both
    with the `capsuleBox` clip): turns a game 8.9 / 20.2 / 18.7; batons that missed 24.7
    / 14.5 / 18.2%; took two 16.0 / 12.1 / 5.7%, three or more 10.0 / 1.6 / 0.1%;
    cleared every field kubb 83.4 / 61.9 / 63.1%; base kubb from the baseline 32.7 /
    27.6 / 25.6%; the king 83.8 / 94.9 / 94.5%. Shorter games and more misses, nearer the real ones; fewer multi-kubb
    batons, farther from them ("Tuned toward the real games"). The next item's figures
    supersede these.
  `make physfuzz N=2000 SEED=1`, before (main with the `capsuleBox` clip) -> after
  (failed throws): energy 5 -> 5, penetration 14 -> 12, rest 22 -> 26, finite 0 -> 0, dt
  18 -> 20 (marginal 169 -> 88), mirror 2 -> 3 (marginal 58 -> 47); 1163 -> 1087 pieces
  toppled at 240 Hz against 1114 -> 1080 at 480 Hz. Of the five energy rises four are
  under 0.03 J; one drill nose first into a lying kubb (1:728) gains 0.72 J in the step
  after, in the push out of the overlap the impact left (the bias passes); the same
  state stepped by the engine before this change gains 0.08 J. Left open. Before the
  clip (main at 5160562) the change took penetration 83 -> 68 and added a baton glancing
  off a kubb's upright edge that rolled about its own axis at 204 rad/s (1:1177, limit
  200); with the clip that throw is clean.
- **The bounce reaches the row** (2026-11-17). After "Friction in the bounce" one baton
  fell far fewer kubbs from a row of touching kubbs (`tools/compound.lua --quick`, four
  face to face, all four down 16.2% of hits -> 0). The friction was right; three things
  in stage 7 kept the push from crossing the row, plus a warm start bug they exposed:
  - The bounce group stopped at the pieces that bounce and their own contacts, so the
    front kubb's friction and bounce were solved against a second kubb held at its relax
    target, and the third and fourth never saw the impact inside the step. Now the
    group spreads (an island, no tables: a mark on the body) through every pressing
    contact between two awake pieces (kind 2) to all the pieces pressed against them.
  - Four bounce passes do not carry a push across four bodies. When the spread added a
    body (`row`), the passes now run until no impulse changes by `restitutionTol`
    (1e-4 N s), up to `restitutionMaxIterations` (32); a row of four settles in 10 to
    30. Any other bounce keeps `restitutionIterations` (4). Run to convergence there
    too (tried), a sliding contact's friction and its push fed each other pass after
    pass (a spinning baton's corner swung between all of its bounce and none, 1:822; a
    baton on a kubb on the ground crept, 1:669), and the fuzz's energy rises went from 5
    to 24. A joint solve of the sliding and normal rows (tried) left 16 to 17. Row only:
    6. Only the islands that grew go past four (`b.rowStep`, spread like the bounce mark): a bounce elsewhere in the same step keeps its four passes (Codex on #145). `world.bouncePasses` counts the passes.
  - B's arm in a pair record was taken at A's surface, across the speculative gap, so a
    gap-open contact turned B about the wrong point. It is now `p - n*sep - B.pos`.
  - The ground warm start was applied as each record was built, so a body's later
    corners read their approach speed with the earlier corners' warm start in it (a
    resting kubb's corner read -4.03 m/s and bounced: an energy rise in the fuzz,
    1:1305). It is now applied in one loop after every record is built.
  Measured (main at ae88c82 -> this):
  - `tools/compound.lua --quick`, one or more / two or more / all, before "Friction in
    the bounce" / main / now: four touching 97.3 / 74.3 / 16.2, 75.3 / 27.3 / 0, 93.5 /
    53.2 / 35.1; four 3 cm apart 96.2 / 47.4 / 15.4, 61.5 / 10.3 / 0, 76.9 / 17.9 / 1.3;
    three touching 97.3 / 85.1 / 74.3, 98.7 / 81.3 / 62.7, 98.7 / 89.3 / 81.3; three 3
    cm apart 97.4 / 75.0 / 67.1, 94.9 / 60.3 / 33.3, 98.7 / 71.8 / 52.6. Two behind,
    two or more: 7 cm 79.7 / 62.7 / 66.7, 30 cm 54.1 / 54.3 / 62.9. Side by side about
    the same. The match sample, two or more toppled 12.2 / 5.1 / 6.1%.
  - Against MuJoCo (100 throws from 0.03 s before the first touch, grass, bare): the row
    of four, one or more down in 60 of 60 (MuJoCo 60, main 48); three touching agree in
    58 of 60 (main 49); the row of two 7 cm apart 1.50 on average (MuJoCo 1.33, main
    1.33); the row of four struck at the ground 0.57 (MuJoCo 0.82, main 0.17); one kubb
    felled 59 of 60 (MuJoCo 60, main 58), in the air 0.2 s or more 43 (MuJoCo 47, main
    30; mean 0.276 s against 0.322).
  - `make mjref`: the landing cases unchanged (grass 0.47 to 0.51 kept, spread 0.02,
    run on 1.10 m; sand 0.35 / 0.04 / 0.62; snow 0.82 / 0.00 / 6.99). D by scenario:
    broadside 0.032 -> 0.028, domino 0.038 -> 0.043, drill 0.075, drop 0.104, end on
    0.129 -> 0.125, flight 0.025, king 0.031 -> 0.029, landing 0.432, tip 0.025.
  - `tools/batonprobe.lua` (725 touched): toppled 621 -> 619, bounce backs 5 -> 4,
    flew 0.2 s or more 221 -> 260, end first spin lost 106 -> 105.
  - `tools/drillscatter.lua --only 3`: unchanged within a point (grass 47, run on
    median 0.68 m, under 0.3 m 19%, 0.43 m or more 68 -> 69%, along the throw +0.57,
    behind the touch 1.0 -> 1.4%).
  - `make realgames` (real / main / now): turns 8.9 / 18.7 / 19.1; missed 24.7 / 17.6
    / 17.9%; took two 16.0 / 5.7 / 6.3%, three or more 10.0 / 0.2 / 0.2%; cleared 83.4
    / 63.1 / 61.7%; base kubb from the baseline 32.7 / 25.7 / 25.7%; king 83.8 / 94.5 /
    96.6%. Matches barely move: match groups are seldom touching (0.4% of hits).
  - `make physfuzz N=2000 SEED=1`: energy 5 -> 6, penetration 12 -> 12, rest 1 -> 3
    (wake cycles in rows: 1:699, 1:1458, 1:1272), finite 0, dt 20 -> 22 (marginal 88 ->
    83), mirror 3 -> 4 (marginal 47 -> 38); 1:728 rises 0.56 J (was 0.72); toppled 1087
    -> 1110 at 240 Hz, 1080 -> 1089 at 480 Hz.
  - `docs/reference/REALCLIPS.md`: a tight group fell whole 2 of 9 (6 to 55%), groups of
    four or more 0 of 6 (0 to 39%), two or more 8 of 9 (56 to 98%). Ours: four touching
    all 35% (inside), three touching all 81% (above), two or more 53 to 89%.
  - Cost (`make bench`, desktop): 68.0k -> 64.6k steps a second, collision phase 0.051
    -> 0.054 ms a step (with debris 0.055 -> 0.058), multi 0.016 -> 0.017; lone, air,
    ground and the match case as before.
  - Tests: the row hard blow back to 2.0 N s (C had raised it to 2.5); the baton hits
    bound now `flew <= 0.5 * touched`; `kubb-on-kubb-sleeps` launches at 0.98; THE WALL
    best one or more (0.10 grounds on its thirty seeds, one at best; 0.17 and two over
    ninety, 0.20 on main). Not bit-identical: every throw that touches two pieces.
  Still open: the side pass (6 cm to the side of a row, 1 mm clear in MuJoCo, ours
  touches), and three touching falling whole more often than the clips.
- Lone flight (`world.loneFlight`, on): when exactly one body is awake and it cannot reach
  the ground or any other body within this step (its height above the ground, and above the
  top of every other body, beats its speed plus a step of gravity and its spin, with a
  millimetre to spare), `world.step` runs only that body's share of the full step: the
  same arithmetic in the same order, no pair or ground search. The baton in the air is most
  of a throw's steps (561 of the match case's 1107 on the desktop); those steps cost a fifth
  of a full step there (0.0016 against 0.0078 ms). `tests/lua/test_loneflight.lua` checks
  every body every 10 steps of the match case's throws is identical with it off and on, and
  a dump of every body after every step of the default bench and 12 games was identical.
  `w.loneStep == w.steps` marks a lone step for the benches.
- `world.prof`: set it to `world.newProf(clock)` and `world.step` adds the seconds of each
  phase (`world.PHASES`) into it; nil costs one test per phase.
- The ground's texture (Jamie, 2026-11-14: "in a real game of Kubb there is always random
  stuff because of the surface"). Every surface a game can be played on carries a
  `texture` (`world.SURFACES`: grass, sand, snow, and from 0.14 the grid, "The grid" below). The ground stays a flat plane; what a
  flat plane leaves out is put back where it is cheap:
  - **Patches.** The ground is cut into `cell` (0.25 m) patches, each with five numbers in
    -1..1 from an integer hash of the patch and the throw's seed. They are read only when
    a ground contact is new (no tables, no calls): the patch's friction, bounce and dig
    vary by `muVar`, `eVar`, `digVar` (kept per contact in `b.gMf`, `b.gEf`). The patch is
    also tilted: a landing faster than `bumpSpeed` meets a slope of up to `bump` each way
    times its steepness squared (a low skidding drill barely feels it, a baton dropping end
    first does). That step's contact is a kind 4 record: solved like a contact with a still
    body along the tilted normal, stored as the ground's. So the landing is turned and
    nothing is added. Until 2026-11-16 (audit 6) the bump added sideways speed, and over
    180 steep landings a step gained up to 0.35 J. Now the worst step gains 0.6 mJ, which is
    the solver's own residue (0.9 mJ with no bump). Measured against the old bump:
    - end-first batons that lose most of their spin at once: 24% to 15%
    - batonprobe toppled: 88% to 87%
    - the clean drill's run-on (drillscatter 3, cm, loft 47/30): grass 89/156 to 83/155,
      sand 27/47 to 25/45, snow 87/149 to 86/146
    - groundstats hits: grass 9.3% to 11.3%, sand 8.0% to 7.3%, snow 10.0% to 11.3%
  - **Grass holds.** A baton or a lying piece touching the ground loses `drag` of its ground
    speed and spin a second, and `grip` more below `gripSpeed`, so it stops instead of
    creeping. The rates scale with how hard it presses: the step's `load` (above) over its
    weight, never more than 1. A baton propped on a kubb with one end in the grass is held
    less, and a harder push (a landing, a pivot) is left to the contacts' friction. The
    rates were the same however lightly a piece touched until 2026-11-16 (audit 9). Measured
    against the cap and the flat rates:
    - end-first batons that lose most of their spin at once: 13% to 10%
    - batonprobe toppled: 91% to 93%
    - the clean drill's run-on (drillscatter 3, cm, loft 47/30): grass 84/155 to 87/158,
      sand 26/46 to 27/48, snow 88/147 to 89/149
    - groundstats slide: 1.40/0.51/1.74 to 1.46/0.53/1.77 m; hits within a point
    - on an end on sand: 0.010 to 0.013 s a throw (90th percentile 0.017 to 0.037)

    Falling kubbs are left alone (a falling kubb must still fall); a standing one that
    slides is held by its corners' friction, and on snow "A kubb's foot ploughs snow" below.
  - **Snow ploughs** (`plough`, 1/s per m): the drag grows with the distance a piece has
    slid since it last left the ground (`b.plough`, reset off the ground, in the lone
    flight too), so a slide on snow starts slick and ends heavy.
  - **The surfaces.** Grass: high friction, moderate dig, holds. Sand (DESIGN 5): very high
    dig, almost no bounce or slide, soft and packed spots, ridges that turn a landing more,
    drags and grabs hard. Snow (Jamie, 2026-11-14): slick (`mu` 0.25) but soft: a steep
    landing plugs, almost no bounce, icy and soft patches, and it ploughs. Over 400 scripted
    batons (`tools/groundstats.lua --surface`): the slide after touching down is 1.39 m on
    grass, 0.46 on sand, 1.85 on snow; a kubb toppled in 11.5%, 6.0% and 11.8% of throws.
    Since the baton hits pass (below; 300 throws each): 1.76, 0.64 and 1.98 m (1.39, 0.45
    and 1.88 before in the same run); toppled 11.7%, 8.0% and 13.7% (11.7, 6.7, 13.0).
    Physics matches (20 each, seed 7, `tools/physmatch.lua --surface`): 21.1, 29.6 and
    21.6 turns; on sand a baton has to land on its kubb.
  - **Nothing slides on an end**, by friction alone (physics audit item 2, 2026-11-16).
    Until then a baton within 30 degrees of upright sliding on the ground faster than
    `tripSpeed` had spin added toward the way it was going (`trip`, 60 rad/s^2 per m/s,
    120 on sand, 70 on snow) with nothing pushed back and the ground's push ignored. The
    friction at its end already tips it: on grass (0.7) and sand (0.9) a baton leaning
    up to 30 degrees either way cannot stay up (it would need friction under the tangent
    of its lean), so the trip went with no replacement. On snow (0.25) a baton leaning
    back about 14 degrees balances on its end and skates (set down at 4 m/s leaning back
    10 degrees, 0.58 s and 1.58 m on its end without the trip), so a baton on an end
    ploughs snow at its foot like a kubb (below). Measured (a baton set down on an end
    sliding at 0.5 / 1 / 2 / 4 m/s, leaning 10 degrees forward, upright and 10 back, 20
    grounds; seconds on its end, trip -> none): grass 0.08 to 0.40 -> 0.08 to 0.58 s,
    the slides the same within 2 cm (the long ones are at 0.5 m/s, 12 cm); sand 0.07 to
    0.42 -> 0.07 to 0.48 s, within 2 cm; snow 0.09 to 0.43 -> 0.08 to 0.50 s with the
    plough, 0.47 -> 0.48 m at the worst. `tools/groundstats.lua` (300 batons; s on an end
    a throw, slide, toppled): grass 0.007 -> 0.009 s, 1.67 -> 1.64 m, 10.7% -> 11.0%;
    snow 0.006 -> 0.008 s, 1.98 -> 1.90 m, 13.7% -> 13.3%; sand 0.009 -> 0.010 s, 0.61
    -> 0.55 m, 7.3% -> 8.0%. The longer ones are a baton tumbling up over an end and
    falling back, its centre moving at 0.2 to 0.9 m/s, which the trip's spin hurried.
    `tools/batonprobe.lua --quick`: toppled 204 of 233 -> 205 of 229, end-first landings
    that lost their spin 24 of 133 both. `tools/compound.lua --quick` and
    `tools/drillscatter.lua --only 3` unchanged (drills never met the trip). 40 physics
    matches (seed 2): 23.9 -> 25.6 turns, base 36% -> 39%, field 74% both. `make bench`:
    the match case's steps cost the same (ground 0.011, multi 0.017 ms); the bench's own
    throw comes to rest again (1.97 s; 255 collision steps). Not bit-identical: every
    textured throw where a baton slides on an end.
  - **A kubb's foot ploughs snow** (Jamie, 2026-11-15: the texture "does not apply to
    kubbs"; honest since 2026-11-16, physics audit item 1; a baton on an end too since
    item 2). Flat snow's friction (0.25) is
    under the 0.47 a kubb's footprint needs to tip (half its width over half its height),
    so on the corners' friction alone a kubb shoved at its centre glides standing and never
    falls. On snow a standing kubb or the king (within 30 degrees of upright, on the
    ground) whose foot (the point under its centre) slides faster than `footSpeed` (0.3
    m/s) sinks in and ploughs: a resistance at the foot against that slip, at most
    `footMu` (0.3) times the ground's push that step and never past stopping the slip
    (Coulomb, like the corners' friction), so it slows the piece and tips it the way it is
    going. Grass and sand have none: their friction (0.7, 0.9) is past 0.47 already.
    Until 2026-11-16 it was the foot catch, `foot` (grass 25, snow 12) of the slip taken
    away a second whatever the weight, a second grip on top of the corners' friction.
    Measured (a kubb shoved to a speed, 20 grounds; 1 / 1.5 / 2 / 3 m/s; toppled and
    slide; foot catch -> footMu). Snow, at the centre: 55 / 100 / 100 / 100% and 0.16 /
    0.30 / 0.49 / 1.08 m -> 90 / 95 / 95 / 95% and 0.18 / 0.29 / 0.52 / 1.10 m (0% and
    0.20 / 0.46 / 0.82 / 1.86 m with neither); shoved low (3 cm) 30 / 100 / 100 / 100% ->
    55 / 100 / 100 / 100%; a 0.5 m/s nudge stands (0.03 m). A footMu of 0.25 (snow's own
    mu) tipped 50 / 75 / 80 / 80%, 0.4 all of them. Grass without the foot catch: a
    centre shove 100% at 1 m/s and up either way, slides 0.13 / 0.17 / 0.29 / 0.59 ->
    0.15 / 0.20 / 0.33 / 0.64 m; a low shove at 1.5 m/s falls 85% -> 100%; a 0.5 m/s nudge
    stands. Sand unchanged. `tools/groundstats.lua` (300 batons): grass 10.7% -> 10.7%,
    slide 1.67 m both; snow 13.0% -> 13.7%, slide 1.98 m both. `tools/batonprobe.lua
    --quick`: toppled 206 -> 204 of 233. `tools/compound.lua --quick` within its noise
    (four touching end on, all four 20.5% -> 23.3%; three touching 54.8% -> 52.1%); the
    domino table moves in one row (a 1 m/s shove at 8 cm: B falls at 15 cm, not at 7).
    `tools/drillscatter.lua --only 3` run on mean (cm, loft 47 / 30): grass 101 / 175 ->
    102 / 178, snow 110 / 168 -> 103 / 162, sand unchanged. 40 physics matches (seed 2):
    19.0 -> 23.9 turns, base 40% -> 36%, field 76% -> 74% (different games). The match
    case's steps cost the same (`make bench`: ground 0.011, multi 0.016 ms). The bench's
    own throw now leaves the baton wedged on a fallen kubb between two standing ones,
    where the pair contacts' push bias keeps it rocking until `maxTime`, so it runs more
    collision steps (517 against 370) and reads higher per step; the playback calm test
    throws the bench throw at one kubb of the group for that reason. Not bit-identical:
    any textured throw where a standing kubb or the king slides faster than `footSpeed`.
  - **The seed** is the throw's own (`world.seedFrom` of the launch position and
    velocities, set in `world.launch`): the same throw meets the same ground (replays,
    tests, the autobench), every other throw its own. `world.new{ groundSeed = n }` fixes
    it; `world.new{ texture = false }` is the plain surface (the mechanics tests in
    `test_physics.lua` use it, and `tools/groundstats.lua --flat`).
  - **Measured** (`lua5.4 tools/groundstats.lua [--n --seed --surface --flat]`: 400 scripted
    batons at the base kubbs): on grass a baton slid on an end 0.050 s a throw before, 0.008
    with the texture; slid 2.1 m after touching down, 1.4; came to rest in 2.12 s of
    simulated time, 1.85; toppled a kubb in 12.5% of throws, 11.5. A drill still rests
    within 0.27 m of its marker, and the cuts part by 17 cm on average, A right of B on 59
    grounds of 60 (`test_drill.lua`). Physics matches run longer (23.9 turns against 19.9
    over 40, seed 7): the scripted thrower aims a little short and counted on the skid,
    which is what a real player has to unlearn from surface to surface.
  - On the device (`telemetry/2026-11-14/bench/run6`, against flat grass in the same run):
    the three match-case throws 10.61 s against 10.69 (0.43 of real time both), a physics
    step 3.88 against 3.84 ms. The autobench has a flat-grass variant.
  - The 32-bit device Lua: the patch is `math.floor` (a true integer); `//` leaves a float
    that `&` and `>>` refuse there (the desktop's 64-bit Lua takes it, so only the
    Simulator self-tests catch it). Tests: `test_ground.lua`.
  - This changed every throw on grass on purpose, so dumps after a scenario are not
    identical to before; the lone flight is untouched (no ground in the air).
- **The grid** (0.14, 2026-11-22; the Techno scene's floor, docs/notes/scenes.md. Jamie:
  "I think the surface should feel intentionally flat and electronic, maybe even
  magnetic"). A fourth surface, `world.surfaces.grid`, offered only by the Techno scene.
  The intent, in order: no texture, a glide, a magnetic stop, a mild hold on a standing
  kubb, and still kubb. All but the hold are the existing parameters:
  - **No texture**: `muVar`, `eVar`, `digVar` and `bump` 0 (`bumpSpeed` out of reach),
    `dig` 0 and `bite` 0, so every patch is alike, nothing digs in or bites, and the same
    throw does the same thing on any ground seed (`test_scenes`: bit for bit). The patch
    hash still runs on a new contact; its numbers multiply by zero.
  - **Glide**: `mu` 0.55 (grass 0.7), `e` 0.05 (grass 0.15: a built floor gives little
    back), `drag` 0.6 a second (grass 2.5), `roll` 0.002 (grass 0.01). `mu` stays over the
    0.47 a kubb's footprint needs to tip ("A kubb's foot ploughs snow"), so a kubb shoved
    at its centre at 1 m/s or more falls, as on grass, with no `footMu`. At 0.5 the baton
    slid 2.5 m after touching down (grass 1.0) and toppled base kubbs on twice as many
    skips; 0.55 with drag 0.6 slides it 1.9 m.
  - **The magnet**: `grip` 60 a second below `gripSpeed` 0.7 m/s (grass 12 below 0.5), so
    a sliding baton or lying kubb stops within about 0.05 s of slowing to 0.7 m/s, its
    slide and its roll together: no creep, no last half-roll. A caught drill's roll from
    its taps is shorter than on grass for that reason (`drill.tune.roll.grid`).
  - **The hold** (new, `texture.hold`, 1/s): a kubb or the king standing within 30
    degrees of upright on the ground loses `hold` x its load share of its turn about the
    level axes a second. A rate, not a lever (a lever would hold a kubb balanced just
    past its edge, where the leaner rule and `boxFlat` keep it awake to the end of the
    throw). Grass, sand and snow have none: their step reads one field more and does
    nothing else, and `tools/physdump.lua --games 4` is bit-identical on them.
  - `drill.tune.slide.grid` and `roll.grid` measured as for the others
    (`tools/drillscatter.lua --only 5 --surface grid --grounds 60`, `--hand 1`, and
    `--hand 0` for the two caught lofts with taps), so a drill aims right on it: a clean
    drill rests +5 and 0 cm along its mark at the two arcs (with grass's table, +47 and
    +12).

  The hold, chosen at 6 (glancing batons across a lone kubb at 4 m, 600 throws, about 99
  touches; the share that fell, and of those that stood the time the kubb rocked faster
  than 0.3 rad/s after the touch, p90 and max):

  | | grass | grid 0 | grid 3 | grid 6 | grid 12 | grid 25 |
  | --- | --- | --- | --- | --- | --- | --- |
  | fell | 67% | 67% | 67% | 67% | 65% | 60% |
  | rocking p90 / max (s) | 0.79 / 0.95 | 0.83 / 0.97 | 0.70 / 0.72 | 0.59 / 0.65 | 0.53 / 0.86 | 0.53 / 0.77 |

  Weaker (3) barely shows; stronger starts to save kubbs a glancing touch should fell (12:
  two points fewer, 25: seven) with no shorter rocking. A kubb set rocking at 15 rad/s
  settles in 0.63 s at 6 against 0.85 with none; at 20 rad/s it falls either way.

  Measured against grass (final parameters):

  | measure | grass | grid |
  | --- | --- | --- |
  | baton slide after touching down, m (`groundstats`, 300 at base kubbs) | 1.01 (p90 2.42) | 1.94 (p90 3.57) |
  | baton creeping under 0.6 m/s, s a throw | 0.098 | 0.045 |
  | release to rest, s | 1.86 | 2.16 |
  | scripted batons that toppled a base kubb | 7.3% | 13.3% |
  | clean drill run on, cm, loft 47 / 30 (`drillscatter --only 3`) | 80 / 155 | 100 / 171 |
  | its sd, cm | 55 / 72 | 56 / 71 |
  | a person's recorded hand, fell at 2 / 4 / 6 / 8 m (`meterprobe`) | 84 / 72 / 50 / 27% | 84 / 75 / 54 / 30% |
  | the same, a master (x0.5) | 94 / 92 / 80 / 63% | 94 / 94 / 84 / 65% |
  | a perfect swing, and in both bars, at 8 m | 100%, 99% | 100%, 99% |
  | a one-tap drill onto the basket: person median, within 0.3 m | 8 cm, 74% | 8 cm, 72% |
  | computer at a lone kubb, pro, touched at 2 / 4 / 6 / 8 m (`topprobe`) | 96 / 86 / 68 / 38% | 96 / 92 / 72 / 40% |
  | the same, fell when touched | 98 / 97 / 95 / 96% | 96 / 97 / 92 / 91% |
  | club, touched | 92 / 72 / 50 / 30% | 94 / 78 / 58 / 37% |
  | club, fell when touched | 93 / 94 / 89 / 83% | 92 / 91 / 86 / 81% |
  | touches after the ground first (skips), pro / club | 18 / 18% | 22 / 25% |

  The Gym (`node tools/gym.mjs --throwers cpu,human --levels club,pro --surfaces
  Grass,Grid --n 200`, 200 matches a configuration, seed 1; computer club, computer pro,
  human club, human pro; `±` about 1 turn, 1 point on baton shares, 2 on turn shares):

  | measure | grass | grid |
  | --- | --- | --- |
  | turns a game | 14.3 / 12.3 / 15.3 / 14.4 | 15.2 / 13.0 / 14.8 / 14.0 |
  | field batons that missed | 25.5 / 17.0 / 30.6 / 32.0% | 23.1 / 14.9 / 29.1 / 29.2% |
  | field batons that took two or more | 15.8 / 29.0 / 10.1 / 14.8% | 13.9 / 26.1 / 8.9 / 14.0% |
  | kubbs a field baton (three or more counted as three) | 0.92 / 1.19 / 0.81 / 0.85 | 0.92 / 1.16 / 0.81 / 0.86 |
  | turns that cleared the field | 71.1 / 77.2 / 61.1 / 65.2% | 64.8 / 75.3 / 62.7 / 64.6% |
  | base kubb from the baseline | 25.1 / 34.5 / 29.2 / 28.4% | 29.8 / 36.2 / 30.6 / 30.4% |
  | king shots that toppled it | 84 / 97 / 86 / 82% | 89 / 100 / 84 / 86% |
  | a baton landing short ran on, m | 2.30 / 2.73 / 2.13 / 2.11 | 3.24 / 3.52 / 2.90 / 2.92 |
  | drill rests from its mark, m | 0.21 / 0.06 / 0.45 / 0.45 | 0.25 / 0.05 / 0.47 / 0.46 |
  | field group, mean distance to its centre, m | 0.33 / 0.27 / 0.57 / 0.57 | 0.43 / 0.27 / 0.57 / 0.59 |
  | field group, farthest two apart, m | 0.95 / 0.77 / 1.69 / 1.71 | 1.30 / 0.79 / 1.69 / 1.79 |
  | first touch: the kubb slid and stood | 0.5 / 0.1 / 0.1 / 0.1% | 2.4 / 0.9 / 0.5 / 0.5% |
  | time to rest, every throw, s | 1.74 / 1.73 / 1.75 / 1.75 | 1.89 / 1.84 / 1.83 / 1.84 |
  | still moving at the end, broken bodies | 0, 0 | 0, 0 |

  Still kubb: the 8 m base kubb falls to a good baton, a thrown kubb lands where it is
  aimed (pro 5 cm), groups are cleared in about the same batons (3.7 to 3.9 against 3.6
  to 3.8), and matches run as long within a turn. What changes is the glide: batons
  that land short skip on a metre farther and reach the kubb more often (fewer misses,
  more base kubbs from the baseline), a kubb struck low slides standing a little more
  often, and the club computer's drills, caught about half the time, glide apart when
  they are not (its groups spread 0.43 m from their centre against 0.33). The pro's
  caught drills do not move. Not bit-identical: nothing on grass, sand or snow; every
  throw on the grid is new.
- **Baton hits** (Tyler's play test, 2026-11-15: "a baton phased through a kubb", "a fast
  baton barely moved a kubb", "hit twice hard and did not fall", "kubbs feel like they
  glide"). `lua5.4 tools/batonprobe.lua [--quick] [--tyler traces.jsonl] [--rates n]
  [--set name=value]` measures them: a sweep of batons from the baseline at one kubb 8 m
  out (lofts 8 to 50, carries 0.6 m short to 0.35 m long, three grounds), end-first
  landings, a traces file's batons replayed, and the computer's hit rates. No baton passes
  through a kubb (replays of Tyler's 76 batons, with and without wind and debris); three
  things were wrong:
  - **Square edges.** A baton that clipped a kubb's top edge met the top face, normal
    straight up, and pressed the kubb into the grass (it could not tip it with friction
    alone), so it seemed to pass through. `collide.tune.batonRound` (0.01 m): a capsule meets
    a box (a kubb, the king) as a box of half sides 0.01 smaller swept by a 0.01 ball, so an
    edge gives a normal between its faces (`sphereBox`; the contact point stays on the
    baton). Stakes meet boxes square (THE WALL's measurements stand). Boxes meet the ground
    and each other as before.
  - **A baton along a face or an edge** (physics fuzz, 2026-11-16). `collide.capsuleBox`
    made one contact at the closest point, plus the end spheres. A baton lying along a
    kubb's edge or face turned about that one point and its other half sank in: 66 mm into
    the king (1:5977), 19 mm along a kubb's upright edge (1:66). Now, once the closest
    point is within the margin, the segment is clipped to the feature that point is on (a
    face spans two of the box's axes, a rounded edge one, a corner none), and each end of
    the clipped piece more than `CLIP_GAP` (4 cm) from the closest point gets its own
    `sphereBox`: two or three contacts along a face, never a contact off the box. The
    closest point is found on the box less its rounding (as `sphereBox` meets it), and
    either end of the baton is taken instead when it is nearer: for a baton nearly
    parallel to the box the projection creeps, and Codex (PR #139) found an end 2.3 mm
    into the king's rounded edge while the projected point was 5.9 mm clear. A baton
    whose nearest point is beyond the margin returns at once, so flight costs no more.
    A gap of 10 cm left 1.25% penetration in a quick fuzz against 0.50% at 4 cm. The
    pinned cases are `baton-across-kubb-edge` (1:352, 10.9 -> 0.7 mm) and
    `baton-across-king-foot` (1:1227, 22 mm -> none).
  - **Still open: a baton turning about a rounded edge.** Since the flight fix (2026-11-16,
    the trapezoid move) the launches of 1:66 and 1:5977 come down elsewhere, and with the
    clip they still reach 7.4 and 25.5 mm (35 and 65 mm without it). The solver holds
    every contact it is given (after the passes each pushes apart); the overlap grows at
    points it was not given, because the baton swings about a rounded edge and the edge's
    normal turns 10 to 75 degrees a step. With the restitution passes off, 1:66 stays
    under 5 mm.
  - **The bounce.** The restitution passes act on the contacts that bounce and nothing else,
    so a baton's bounce off a standing kubb was applied with nothing holding the kubb's
    footing: part of it drove the kubb into the grass and the ground threw it up the next
    step. Keeping every ground contact in the passes (target 0) fixed that but let a kubb
    tipping onto a lying one sink into it (`test_physics`, the leaner), so it was not kept;
    `pairE` (wood on wood) went from 0.35 to 0.2 instead, which shrinks the bounce that
    escapes. Fixed in the solver on 2026-11-16 and `pairE` is 0.35 again ("The pair bounce
    with its footing" below).
  - **A baton's spin on the ground** was held as one vector by `rollResist`: the angular
    impulse that stops a spin along its own direction. A baton turns most easily about its
    long axis, so any part of its spin along it made that impulse tiny, and a baton landing
    on an end lost all of its spin in the one hard step of the landing and went on without
    turning. Now its spin is held in two parts, each never past stopping: the end-over-end
    turn by the plug (`b.dig`) and `batonTurnHold` (1) of the rolling resistance
    (`surf.roll`), its roll about the long axis by the plug and all of it. The rolling
    resistance is the turf giving under the ground's push, the step's `load`: all of the
    ground's impulse, except in a step where a contact strikes faster than
    `restitutionSpeed`, when only the weight's share. The strike's turn loss is the plug's.
    (Until 2026-11-16, audit 9, a cap of 4 times the weight a step, `rollCap`, kept a
    landing's spike out. It also took a pivot's hard push out.) Boxes keep `rollResist`.
  - **Measured** (the sweep, 747 to 757 throws that touched the kubb; before -> after):
    toppled 90% -> 90%; fast (over 6 m/s at the touch) and left standing 44 -> 29;
    tilted past 25 degrees and back up 8 -> 3; the kubb off the ground (its lowest point
    over 1 cm) 67% -> 65%, for 0.2 s or more 168 -> 140; end-first landings that lost
    three quarters of their spin within 0.05 s 139 of 391 (36%) -> 55 (14%). Tyler's 76
    batons toppled something 42 -> 45 times. A touched king falls 66% either way. Over
    `tools/compound.lua --quick` two kubbs side by side 3 cm apart both fall 5% -> 10%,
    three 11% -> 16%, two in line 30 cm apart 47% -> 32%. Batons keep turning, so they go
    farther on the ground (grass 1.39 -> 1.76 m, `tools/groundstats.lua`) and slide on an
    end as little as before (0.007 -> 0.008 s a throw).
  - **Cost** (`make bench`, desktop): the match case's steps cost the same (lone 0.001,
    ground 0.010 to 0.011, multi 0.014 to 0.016 ms); the bench throw now wakes six bodies
    instead of four (513 collision steps instead of 187), so its own per-step figure reads
    higher for that reason. Not bit-identical: every throw with a baton touching a box or
    the ground, and every wood-on-wood bounce. Box-only scenarios without a bounce over
    0.4 m/s and the lone flight are unchanged (`test_loneflight` holds).
- **Tight rows** (Jamie, 2026-11-15, from a web match: four field kubbs standing in a
  row end on, and "my baton is just bouncing off of them"; "in a tournament I would have
  hit all five down with one baton"). Two things were wrong:
  - **A sleeper was a wall.** A sleeping body is immovable to the solver, and a touch woke
    only the body touched: the kubb the baton struck woke, leaned on its sleeping neighbour
    and stood braced against a wall for that step, so the blow went into the wall and was
    gone (a 1.0 N s blow on the front of four touching kubbs left 0.07 N s in the row), and
    the neighbour woke a step later to nothing. Now a body woken by a touch wakes every
    sleeper it touches in the same step, and so on through the group (`world.step`, after
    the pair loop; `b.wokeStep`). Nothing runs there in a step that wakes nobody, and a
    piece standing clear of the others (over the 2 mm contact margin) is woken as before.
  - **Kubb on kubb friction** was `pairMu` (0.4): a kubb tipped against its neighbour was
    held up by the rub of its edge down the neighbour's face. Two boxes met at `boxMu` (0.2)
    from then until 2026-11-16 ("Edge on edge" below: one friction for all wood again).
  - **Measured** (`tools/compound.lua --quick`, which now sweeps rows of three and four
    end on; before -> after): four touching, any kubb down 26% -> 81% of batons that hit
    the row, all four 0% -> 22%; three touching, all three 1% -> 53%; four 3 cm apart, all
    four 4% -> 24%; two in line and the side by side layouts within 2 points. The
    computer's club throws at the row from that match (400): all four 1% -> 16%, none 44%
    -> 37%; its near-clean throws (200): all four 3% -> 35%, none 23% -> 12%. 40 physics
    matches (seed 2): 25.9 -> 22.5 turns, field kubbs 61% -> 63%. `make bench` is
    unchanged. Not bit-identical: any throw where a woken piece touches a sleeper, or two
    boxes rub. A throw at pieces standing apart that never meet is unchanged.
  - **Pairs the loop passed** (Codex on the web game's sync, 2026-11-15). The pair loop
    skips a pair while both sleep. Two bodies both woken in one step (a baton wakes two
    kubbs that touch each other), or a woken body and a stake, could be such a pair, and
    their contact was missing for that step. The group wake's pass now makes it, once
    (`WT`: where the pair loop was when a body woke; `WPOS`: its place in the queue), and
    wakes nobody for it. The row measurements above are unchanged; 40 physics matches
    (seed 2) 22.5 -> 21.2 turns. Not bit-identical: a step where two touching sleepers,
    or a sleeper touching a stake, wake together.
  - Still true: a baton that clips the top of the front kubb mostly goes over the row, and
    a low sweep slides the row upright more often than it trips it. The foot catch (taken
    out 2026-11-16, "The ground's texture") did not change that on grass: the row shares the blow, moves at a
    quarter of the struck kubb's speed and is stopped by friction within 1 to 2 cm, too
    slow for any foot to trip (a row shoved at 2 m/s: nobody falls, before and after).
- **Edge on edge** (2026-11-16, the physics audit). Box against box made contacts at the
  corners of each box inside the other only, so two kubbs that met where their edges cross
  had no contact there: a kubb lying across a lying kubb at 30 degrees or more fell straight
  through it to the ground, and a kubb tipped into a neighbour turned 20 to 70 degrees sank
  an edge up to 18 mm into it (15 of 45 tips over 5 mm; `tests/lua/test_physics.lua` has
  both). `collide.boxBox` now runs the standard separating-axis test with the nine edge
  axes as well as the six face axes (Ericson, Real-Time Collision Detection 4.4 and 5.1.9):
  - an edge axis that parts the boxes by the margin ends the test (no contacts);
  - if the boxes overlap least along an edge axis (by `EDGE_TOL`, 0.5 mm, less than any
    face axis), one contact at the closest points of the two edges that face each other;
  - otherwise the face of the other box turned most against the reference face is clipped
    to it (`clipFace`), and each point where one of its edges crosses a side of the
    reference face is a contact (crossed lying kubbs: four);
  - corners stay as they were; a crossing within `CLIP_TOL` (1 mm) of a corner is left to
    it. Boxes standing square to each other (every axis within about 1.8 degrees of one of
    the other's: a row of kubbs, aligned debris) have no edge axis that is not a face axis,
    so the nine are skipped, and the clip returns at once when every corner of the
    incident face is within the reference face's sides. An edge axis's overlap is compared
    unnormalized first, so most of them cost no square root.
  - **One wood-on-wood friction.** `boxMu` (0.2) is gone; every pair of pieces meets at
    `pairMu` 0.4 (Engineering ToolBox, friction coefficients: clean dry wood on wood 0.25
    to 0.5, oak on oak sliding 0.48 along the grain and 0.32 across it, wood on wet wood
    0.2). The audit read the low
    value as standing in for these edge contacts. It did not: a row of kubbs stands square,
    edge contacts never arise in it, and with the edges and 0.4 the row stands up to blows
    as it did at 0.4 before "Tight rows". What holds it is the rub of wood on wood: the
    kubbs tip together and end leaning face to face, like books on a shelf, and energy never
    grows (checked step by step). A probe (four touching, a blow at 13 cm, flat ground):
    at 0.2 a 1.6 N s blow fells all four, at 0.4 three; 2.0 N s fells three either way
    round; a tap fells none.
  - **Measured** (before -> after on main at 213e428, after the foot catch came out;
    `tools/compound.lua --quick`): four touching end on, any kubb down 99% -> 69% of batons
    that hit the row, all four 26% -> 0%; four 3 cm apart, all four 21% -> 0%; three
    touching, all three 61% -> 45%, three 3 cm apart 64% -> 41%; two in line and the side by
    side layouts within 4 points. The domino table moves five cells, A or B standing where
    it fell or the reverse (a 12 rad/s tip at 3 cm leaves A leaning on B). On the main
    before that (490bd4a) the rows moved the same way (four touching all four 21% -> 0%),
    and the edges alone, friction left at 0.2, were within the sweep's noise of before (21%
    -> 12%; three 55% -> 51%). 40 physics matches (seed 2): 19.6 -> 18.6 turns, field
    batons hit 75% -> 77%. `tools/batonprobe.lua --quick`, `tools/groundstats.lua` and
    `tools/drillscatter.lua --only 3` were unchanged to the digit (no box meets a box in
    them).
  - **Cost** (desktop): `boxBox` on a touching square pair 3.8 -> 4.2 us (the squareness
    test), on a tipped pair at an angle 2.9 -> 5.0 us, crossed lying kubbs 2.8 -> 6.0 us (and
    four contacts instead of none). A tight row of four turned a few degrees, the second
    after a blow: 0.041 -> 0.050 ms a step at the same friction (the pair phase about a
    third more, the rest from the extra contacts), 0.062 with the new friction (the row
    stays up and touching longer). `make bench` is within its noise (multi 0.016 both).
  - Not bit-identical: any step where two boxes are within the margin of each other and not
    square to each other, or whose crossed faces' edges cross. A square tight row, the
    lone flight and every throw where no box meets a box are unchanged.
- **The pair bounce with its footing** (2026-11-16, the physics audit). The restitution
  passes (world.step, phase 7) now solve a bounce between two pieces together with every
  other contact of those two pieces that pressed this step (`r[K_LNMAX] > 0`: the kubb's
  footing on the ground, a neighbour), each held to the target it had in the relax pass
  (`r[K_RELAX]`, 0 or the small push-out of an overlap) rather than left out. The bounce
  target is still `-e` times the approach speed before the solve (`K_V0`), worked out once.
  A body is marked for this with `b.bounceStep`, the step stamp, so contacts of bodies in no
  pair bounce are untouched. The earlier try held every ground contact to 0, which
  pulled a contact that was pushing out an overlap back to rest and let the leaner sink;
  holding each to its relax target and only on bodies in a pair bounce keeps the leaner.
  - **`pairE` 0.35.** No measured coefficient of restitution for wood on wood turned up; the
    nearest is a wooden ball dropped on concrete, 0.60 (The Physics Factbook,
    "Coefficients of restitution", 2005), and a block meeting a block on an edge or a
    face gives up more than a ball does. 0.35 is the value before 2026-11-15, the low end of
    a plausible 0.35 to 0.5. At 0.5 `test_batonhits` fails (13 of 42 struck kubbs off the
    ground for 0.2 s or more, the limit 30%), so 0.5 was not taken.
  - **The fault is gone.** `test_physics` has it: a baton driven into a standing kubb at 4,
    7 and 10 m/s, three heights, two descents; the kubb's lowest corner, on the ground,
    moved down at up to 2.17 m/s with the old passes at 0.35 and 0.78 m/s with the fix
    (limit 1). Since the `capsuleBox` clip (2026-11-16) the test counts only the steps
    where the baton touches the kubb: one throw kicked the kubb into the air, and its
    landing on a corner a quarter second later, tumbling at 23 rad/s, came down at
    1.55 m/s. That is a landing, not this fault. While touching, the worst is 0.01 m/s.
    Over the batonprobe sweep (764 throws that touched the kubb; steps where a box corner
    on the ground moves down faster than 0.3 m/s): main at 0.2 792 (mean 1.00 m/s, max
    4.00), main at 0.35 877 (1.10, 4.52), this at 0.35 224 (0.72, 2.84).
  - **Measured** (before -> after, main at de58e7a; `pairE` 0.2 -> 0.35 with the fix):
    batonprobe sweep toppled 87% -> 91%, fast and left standing 28 -> 27, bounce-backs
    2 -> 0, off the ground 61% -> 63% and for 0.2 s or more 162 -> 277. The last is mostly
    kubbs kicked at the foot by a skidding baton: the ground now answers in the same step,
    so the kubb keeps more of the kick and flips up and over instead of losing it in a
    second hard step (traced: energy falls every step either way). `tools/compound.lua
    --quick`: rows fall more, four touching end on any kubb 67% -> 99%, all four 0% -> 9%;
    four 3 cm apart any 66% -> 87%, all four 0% -> 7%; three touching all three 52% -> 67%,
    three 3 cm apart 37% -> 51%; two side by side 3 cm both 12% -> 23%, three 7 cm all three
    6% -> 15%; two in line 30 cm 40% -> 52%. Two domino cells move (a 9 rad/s tip with a 3 cm gap
    leaves A standing, a 1 m/s shove at 13 cm with a 15 cm gap leaves B standing). 40 physics
    matches (seed 2): 18.7 -> 19.4 turns, field batons hit 77% -> 78%.
    `tools/drillscatter.lua --only 3` is unchanged to the digit (no pair contact in it).
  - **Cost:** nothing measurable (`make bench`: ground 0.009 to 0.010, multi 0.016 both);
    the extra work is one stamp per bouncing pair and a check per contact in steps that
    have a pair bounce.
  - Not bit-identical: any step with a bounce between two pieces faster than
    `restitutionSpeed`.
- **A blow down a column** (2026-11-22, the owner after a match: "Batons are not carrying
  enough force into the kubbs. That is why we aren't getting triples and more at the rate
  that real games get them"). A study of kubb on kubb against MuJoCo. No physics was
  changed: on the groups a throw-in leaves ours stands inside the reference's band or over
  it, and every change that brought the one case it misses into the band was either
  unsound or put the cause in the wrong place. The measuring tools and the pinned cases
  stay.
  - **The cases** (`tests/fixtures/contact/columns.lua`): columns of three and six kubbs
    face to face along the throw, touching, 2 mm, 5 mm and 2 cm apart; struck by an
    upright baton flying level (6, 9 and 12 m/s, turning at 12 rad/s or not, the lower
    end of its segment 3, 4.5 or 8 cm up), or by the front kubb itself set moving as a
    blow leaves it (0.3, 0.6 and 1.0 N s at 4, 10 and 14 cm), no baton: kubb on kubb
    alone; and five piles of the kind a throw-in leaves (a 2 x 3 block 2 mm apart, a
    seven-kubb pile, a fence of four across the throw, a wedge of five, three in line 8
    cm apart) struck by the level baton across the front face. `lua5.4
    tools/columnprobe.lua` runs them in our engine (`--trace <id>` step by step: each
    kubb's speed and turn and each pair's net impulse), `export.lua <dir> --cases column` and
    `mjsim.py --variants ref,dt2,stiff,soft,hard` in MuJoCo (`hard`, new: a contact four
    times stiffer than `stiff` at a quarter of its step, toward the rigid limit),
    `tools/mjref/column.py <dir> [--by] [--energy]` compares them, and
    `tools/mjref/chainlog.py <dir> <id>` prints MuJoCo's step by step beside
    `columnprobe --trace`. `tests/lua/test_column.lua` pins the column of six and the
    piles.
  - **Measured** (kubbs toppled, the share of all thrown at; ours on the flat ground
    MuJoCo models, and MuJoCo's five variants, ref / dt2 / stiff / soft / hard):

    | case | ours | MuJoCo | | case | ours | MuJoCo |
    | --- | --- | --- | --- | --- | --- | --- |
    | col6 touching, baton | 24 | 47 / 47 / 56 / 51 / 49 | | col6 touching, pushed | 9 | 15 / 13 / 26 / 17 / 15 |
    | col6 2 mm, baton | 12 | 51 / 43 / 32 / 61 / 38 | | col6 2 mm, pushed | 4 | 2 / 4 / 0 / 6 / 0 |
    | col6 5 mm, baton | 17 | 31 / 32 / 32 / 37 / 31 | | col6 5 mm, pushed | 0 | 2 / 0 / 4 / 4 / 4 |
    | col6 2 cm, baton | 13 | 31 / 32 / 27 / 40 / 35 | | col6 2 cm, pushed | 0 | 4 / 4 / 4 / 4 / 4 |
    | col3 touching, baton | 93 | 93 / 91 / 93 / 96 / 91 | | col3 touching, pushed | 48 | 52 / 48 / 59 / 52 / 48 |
    | col3 2 mm, baton | 76 | 96 / 98 / 94 / 93 / 94 | | col3 2 mm, pushed | 37 | 37 / 37 / 44 / 44 / 37 |
    | col3 5 mm, baton | 91 | 91 / 96 / 94 / 94 / 96 | | col3 5 mm, pushed | 37 | 41 / 41 / 48 / 33 / 37 |
    | col3 2 cm, baton | 87 | 91 / 83 / 87 / 89 / 87 | | col3 2 cm, pushed | 33 | 37 / 37 / 41 / 33 / 44 |
    | block 2 x 3 | 61 | 56 / 56 / 56 / 58 / 56 | | fence of four | 54 | 33 in all five |
    | pile of seven | 60 | 51 / 52 / 45 / 56 / 52 | | wedge of five | 100 | 97 / 97 / 100 / 98 / 98 |
    | three in line, 8 cm | 97 | 100 / 100 / 92 / 97 / 97 | | | | |

    Kubb on kubb alone agrees: a column pushed by its front kubb topples as many in both,
    to a few points, at every gap. So do the piles, or ours fells more (the fence 54
    against 33). The columns of three agree but at 2 mm. What ours misses is a baton
    driven into a column of six: 12 to 24% against 27 to 61%, at every gap, and the
    stiffest variant (`hard`) is not nearer ours than the others. MuJoCo's variants agree
    on that much; this is the case the 0.16 study found (docs/notes/throw.md "The force
    carried into a group").
  - **Where it is lost.** The same column started in both engines from MuJoCo's own state
    20 ms after the blow (`ref`): ours topples 44% against 47 and 49% (2 mm); from 0.1 s
    36% against 45 and 50. At 2 cm, 19% against 28 and 29 from 20 ms, 22 against 26 and
    29 from 0.1 s. So most of it is made in the first 20 ms, while the baton strikes and
    the blow goes down the column, and a few points after.
  - **What it is not** (the baton into the column of six, all gaps, 432 kubbs; ours 16%):
    the step (1/480 s 18%, 1/960 19%), the contact margin (0.5 mm 18%), the solver's passes
    (16 velocity and 16 bounce passes 20%), the bounce threshold (`restitutionSpeed` 0.2
    17%, 0.1 16%), the box-box
    manifold (two square faces 2 mm apart: four points, each from both boxes, the face
    normal; a kubb tipped 2 to 20 degrees onto the next: its top edge on the face, the
    face's normal; nothing lost and no wrong feature), the rounding of a kubb's edge to a
    baton (`batonRound` 0.002 19%, 0.005 17%), and where a baton's contacts sit on a face
    (each end of the clipped stretch a contact of its own: 16%; with square edges too, 19%).
  - **What it is.** Three things, each with a number:
    - **The blow inside one step moves the column as a block.** A contact whose approach
      began inside the step (the baton's push reaching the second kubb 2 mm away) has
      none when the step begins (`v0`), so the bounce passes hold it at rest: the first
      three kubbs move as one, 1.61 / 1.38 / 1.14 m/s and 15 to 22 rad/s together, and
      the next step the whole column slides at 0.6 m/s with no turn left (`columnprobe
      --trace col-col6-0.002-b0.045-9-0`; MuJoCo's stiffest variant passes it on kubb by
      kubb, the front one stopped and lifted, the back ones turning). It is why the column
      2 mm or 5 mm apart is far below and 2 cm is less so. Three ways to give those
      contacts their bounce were built and measured: Newton's rule with the approach each
      first met in the bias passes (col6 baton 34%, inside the band at 2 and 5 mm, the
      touching column 42%), the island met contact by contact in order of depth, each a
      small impact of its own and the footing's impulse kept between them (15%), and
      Poisson's rule, each contact bouncing e times the impulse that stopped it (19%).
      The first is the only one in the band, and it is not sound: down a pushed column
      each kubb takes more energy than the one in front of it (0.027, 0.066, 0.093, 0.095
      J, MuJoCo 0.030, 0.023, 0.011, 0.007), so pushed columns go over the band (col6 2 mm
      pushed 15%, col3 2 mm pushed 52%) and the 2 x 3 block to 67%. The sound two do not
      fell more. None was kept.
    - **Friction between kubbs in a struck column.** It is the one number that moves the
      case: kubb on kubb friction 0.2 (the baton's left at 0.4) 36%, 0 58%. MuJoCo given
      0.8 between kubbs topples the column of six as ours does at 0.4 (2 mm: 24 and 14%
      for `ref` and `hard`, against ours 12; 2 cm: 10 and 6, ours 13), while its piles do
      not move (the block 56 and 56, the pile of seven 52 and 51). Ours at 0.2 is inside
      the band on the columns (36%), the pushed columns (4%) and the piles. So in a struck
      column the rub between kubbs holds ours about twice as hard as the reference at the
      same coefficient, and why is not found. It is not a harder push through the faces:
      in the step of the blow the first face passes a net 1.12 N s in ours (2 mm, 9 m/s,
      level; `columnprobe --trace`, the net impulse each contact leaves), inside MuJoCo's
      own 0.80 (`hard`) to 1.21 (`ref`), and met kubb by kubb 0.68, and the column falls
      no more either way. (Until Codex on #49 the trace summed each contact's largest
      impulse in the step's passes, 1.52 here, which read a pass's overshoot as a harder
      push.) The coefficient is not wrong
      (clean dry wood 0.25 to 0.5), so it was left. (The 23.5% of touched kubbs left
      standing cited here before is the Gym's recorded-throw bank, people's online throws
      played on the engine they were made on (0.2 to 0.7), not a measurement of real wood:
      it argues nothing about wood.)
    - **The baton's blow lands a little low on the face.** Struck level at 9 m/s, the
      front kubb leaves at 2.48 m/s turning at 32 rad/s in ours, 2.80 and 37 in MuJoCo:
      the same normal impulse (1.49 and 1.48 N s) and the same friction (0.60 and 0.61),
      but its centre 10.9 cm up the face in ours (contacts at 7.5 and 14 cm) against 11.7
      in MuJoCo (4.5 and 15 cm, 69% at the top). That is the 15 to 30% less energy in the
      front kubb the 0.16 study saw; with no friction on the baton ours gives 2.87 and 38.
      Found and fixed in 0.18.0 ("The baton's blow", below): the blow was held at an
      interior contact between the two ends of the line.
  - **What a player would get from the column fix.** The Gym (`node tools/gym.mjs --engine
    <dir> --throwers cpu,human --levels club,pro --n 300`, seed 1, grass; the computer with
    `cpu.tune.drive.on=1` too) on 0.16.0, on 0.16.0 with the in-band Newton rule above,
    and on 0.16.0 with kubb on kubb friction 0.2 (the one number that put the column in its
    band). Field batons that took two / three or more / toppled four or more, by thrower
    and level, against real games' 16.0 / 10.0:

    | | 0.16.0 | the Newton rule | kubb on kubb 0.2 |
    | --- | --- | --- | --- |
    | cpu club | 13.8 / 1.9 / 0.1 | 13.2 / 1.9 / 0.1 | 14.2 / 2.5 / 0.2 |
    | cpu pro | 22.2 / 6.8 / 0.8 | 22.3 / 6.9 / 0.8 | 21.9 / 7.6 / 0.9 |
    | cpu club, drive on | 15.2 / 3.1 / 0.2 | 15.1 / 3.1 / 0.2 | |
    | cpu pro, drive on | 22.9 / 9.2 / 1.0 | 23.3 / 9.0 / 1.0 | |
    | human club | 11.3 / 1.6 / 0.1 | 11.2 / 1.6 / 0.1 | 11.5 / 1.7 / 0.1 |
    | human pro | 16.3 / 2.9 / 0.2 | 16.1 / 2.7 / 0.2 | 16.0 / 3.0 / 0.2 |

    `gym compare` finds nothing past 99% for the Newton rule but the energy anomaly (the
    world gaining over 0.02 J in a step: 1.7 to 2.8, 1.9 to 3.2, 5.7 to 8.3 per 1000
    throws); for the friction, the computer at club's three or more (1.9 to 2.5) and a
    few small rows. Base kubbs from 8 m, the king, touched and stood and rethrown kubbs do
    not move in either. The columns a baton meets in a match are few: what keeps the
    person's triples down is the groups the person leaves, not how a blow passes through
    them. The person's field group at pro is 0.65 m from its centre on average (the pro
    computer's 0.27), 7% of its kubbs touch another (30%; the owner's range for real play
    60 to 90%), and one baton could take a group of three or more whole in 0.5% of them.
    Before the next physics change, tighten the person's groups: the thrown kubb on the
    meter (docs/notes/throw.md "The thrown kubb on the person's meter") and how a
    person's kubbs are raised (`par`). The raise comparison
    (`gym versus --a "level=pro;raise=<policy>" --b "level=pro;raise=apart"`, 300 seeds
    both ways round): the pro computer attacking groups raised `together` (45% of their
    kubbs touching another) takes three or more with 10.9% of its field batons and four or
    more with 1.5, against 7.8 and 0.9 at groups raised `apart` (11% touching); raised
    `toward`, 8.0% (29% touching). The Newton rule gives 10.4, 8.0 and 7.9. On this engine
    a touching group gives the computer more triples, not fewer.
- **The baton's blow** (0.18.0, 2026-11-22; the owner: "Batons are not carrying enough
  force into the kubbs"). A baton lying along a kubb's face meets it along a line, and
  `collide.capsuleBox` made three contacts there: the closest point of the segment to the
  box (for a segment parallel to the face, the point level with the box's centre) and each
  end of the stretch clipped to the face ("A baton along a face or an edge"). The middle
  one is redundant, a mix of the two ends, but the sequential solver meets it first and
  the blow stays there: an upright baton driven level at 9 m/s into a lone kubb's back
  face, the lower end of its segment 4.5 cm up, pushed at 7.5 cm (0.70 N s) and 14 cm
  (0.79), nothing at 4.5 cm, so its blow sat 10.9 cm up the face, where MuJoCo's line from
  4.5 to 15 cm puts it at 11.7 (69% at the top), and the kubb left at 2.48 m/s turning at
  32.4 rad/s against 2.76 to 2.80 and 36.7 in all four variants. The normal impulse (1.49
  and 1.48 N s) and the friction (0.60 and 0.61) were the same: the lever was not.
  - **Not MuJoCo's softness.** Its `ref`, `stiff` and `hard` variants give the same
    2.76 to 2.80 m/s and 36.7 rad/s; struck in free space (no ground, no gravity) the
    kubb's speed in ours and MuJoCo's agree to a few percent before and after, so it is
    where the impulse acts, not how much there is.
  - **The fix** (`core/collide.lua` `capsuleBox`): when both ends of the stretch make a
    contact, the closest point between them is dropped (its record overwritten by the last
    end's, no table), unless it is deeper than both ends by more than `CLIP_TOL_IN` (0.2
    mm: a stretch over a rounded edge, where the middle can be the deepest point). The same
    blow now pushes at 4.5 cm (0.35 N s) and 14 cm (1.13), and the kubb leaves at 2.70 m/s
    and 36.0 rad/s. Over the lone kubb struck at 3, 4.5 and 8 cm (the segment's lower end),
    6, 9 and 12 m/s, turning at 12 rad/s or not (`tools/columnprobe.lua --only col1`,
    `tools/mjref --cases column`), the kubb's speed one step after the touch against
    MuJoCo's: mean 0.87 -> 0.91 of it, its turn 0.88 -> 0.93; struck low and not turning
    0.94 -> 0.96 and 0.95 -> 0.97; turning 0.84 -> 0.90 and 0.86 -> 0.94; the kubb's
    energy about 0.76 -> 0.83 of MuJoCo's.
  - **What is left.** Struck high (the segment's lower end 8 cm up, a short line from 8 to
    14 cm), ours is unchanged at 0.83 and 0.81 of MuJoCo's: the two ends already were the
    contacts. MuJoCo puts 86% of that blow at the top (15 cm), ours 69% at 14 cm. A sharp
    edge (`batonRound` 0) takes ours from 2.20 to 2.35 m/s against 2.78; the rest is how a
    two-point impact is shared, which a rigid solve with a bounce target at each point does
    not do as a compliant impact does. The rounding is Tyler's play test's (a baton
    clipping a top edge pressed the kubb down) and stays.
  - **What it moved.** Little, because a baton seldom meets a face along a line: it
    arrives leaning 14 to 29 degrees and turning, and meets an edge or a corner. In 10
    matches at pro (`tools/physmatch.lua`), 2005 of 26344 baton-on-box contact calls
    dropped a middle point, most of them a lying baton resting on a kubb. A lone kubb near
    where it stops falling (baton 0.5 to 1.4 m/s) falls when MuJoCo says it falls in 69 of
    72 cases before and after. `make mjref` by scenario: broadside 0.028 and 0.028, king
    0.029 -> 0.025, tip, domino, drill, landing, end on and flight unchanged; the tip
    thresholds the same to the digit. The columns and piles: within their noise (the
    column of six 2 mm apart 13 -> 12 of 108; the pinned cases hold). The drive's two
    positions (`tools/driveprobe.lua --plan`, 200 throws): group 1 1.51 -> 1.53 and 1.94
    -> 1.98 kubbs a baton, group 2 the same. `make physfuzz N=2000 SEED=1`: energy 155 ->
    155, penetration 176 -> 181 (the deepest 32 mm both, at the base kubbs), rest, finite
    and mirror unchanged, dt 24 -> 23.
  - **The Gym** (300 matches a configuration, seed 1, grass, 0.16.0 on main against this;
    computer and human thrower at beginner, club and pro, and the computer at club and pro
    with `cpu.tune.drive.on=1`): `gym compare` finds nothing past 99% in any of the
    rows that must hold or the ones the fix was for. Took two / three or more / four or
    more, before -> after: cpu beginner 6.5 / 0.6 / 0.0 -> 6.7 / 0.7 / 0.0, club 13.8 /
    1.9 / 0.1 -> 13.7 / 1.9 / 0.1, pro 22.2 / 6.8 / 0.8 -> 21.8 / 6.8 / 0.8; with the
    drive club 15.2 / 3.1 / 0.2 -> 15.3 / 3.2 / 0.2, pro 22.9 / 9.2 / 1.0 -> 22.7 / 9.5 /
    1.0; human beginner 9.0 / 0.9 / 0.0 -> 9.0 / 1.0 / 0.0, club 11.3 / 1.6 / 0.1 -> 11.4
    / 1.6 / 0.1, pro 16.3 / 2.9 / 0.2 -> 16.5 / 2.6 / 0.1. Base kubbs from 8 m: 8.4, 25.4,
    34.3, 36.6, 29.1, 28.6% -> 8.4, 25.4, 34.3, 36.3, 29.2, 28.4% (cpu beginner, club, pro,
    human beginner, club, pro; with the drive 26.0, 34.5 -> 26.1, 35.0); the king 69.5,
    86.5, 96.8, 94.2, 83.6, 88.6% -> 68.6, 88.7, 95.8, 91.2, 85.8, 87.7% (with the drive
    91.7, 96.8 -> 93.1, 96.8); a miss that touched the kubb and left it standing 15.1,
    11.0, 12.4, 8.3, 8.0, 6.9% -> 15.3, 11.1, 12.5, 8.8, 7.8, 6.7% of misses (the recorded
    bank's 23.5% is people's throws played on the engines they were made on, 0.2 to 0.7, not
    a real rate); the struck kubb toppled 84.2 to 95.6% both. Every
    level stays where it was against `docs/reference/play-levels.json`, so nothing needs
    recalibrating. Cost: nothing measurable (`core/bench` 0.0194 to 0.0197 ms a step
    before and after, the match case 0.006 to 0.009; the change makes one contact fewer
    and a few comparisons). Not bit-identical: every throw where a baton meets a kubb or
    the king along a face or an edge.
- **A baton rocking in a groove** (0.18.0, from the first step in 1.0.0, 2026-11-22; the Gym gate on the refitted person,
  `unsettled: field: 1`). Traced on desktop Lua at match 20 of seed 1, throw 171 (human at
  club, Grass; CI on Linux names 20:108, the same gate on another libm, not reproducible
  here): the third baton came to lie across two lying, sleeping batons, in the groove
  between them (two capsule contacts, normals about 45 degrees off vertical, each held at
  -0.5 mm), its far end hovering 0.5 to 1.4 mm over the grass. Balanced on the two
  contacts, it rolled to and fro in the groove with a period near a second, `v` about
  3 mm/s and the spin peaking just over `sleepAng` (0.3 rad/s), so its sleep timer reset
  every swing and the throw ran to `maxTime` (12 s). Nothing held the roll: rolling
  resistance came only from the ground's impulse (`surf.roll`), and the end on the grass
  barely pressed. The motion is chaotic, not a fixed cycle: any small change ends it
  (iterations 12: rest at 1.2 s, `warm` 0: 1.0 s, `pairMu` 0.5: 1.3 s, `dt` 1/500: 1.2 s,
  `sleepAng` 0.35: 8.0 s), which is why it shows once in some thousands of throws.
  - **The fix.** A baton pressed on by other pieces (a sleeping or static one, or an awake
    one) gets rolling resistance from that push, as it does from the ground's:
    `rollResist` with `pairRoll` (2 mm, a guess: wood on wood, a fifth of short grass)
    times the sum of those contacts' normal impulses. The throw above rests at 4.3 s;
    every earlier throw of that match is unchanged.
  - **Late only, in 0.18.** From the first step it is not hash-neutral (with the
    sleeping-piece contacts alone it moved 26 of 881 golden actions, first
    m04-grass-light-B, action 28), so 0.18.0 applied it only after `pairRollAfter` (4 s),
    when every golden throw had settled.
  - **From the first step, 1.0.** `pairRollAfter` is gone, and the push the lever works
    on is capped at the baton's weight in the step (`m g dt`, as the ground's load is in a
    step that strikes): uncapped, a baton's blow on a kubb was a brake on its spin, and
    the first golden throw moved. Measured against 0.18.0 (2026-11-22): the Gym, 300
    matches a configuration, seed 1, grass, computer and person at beginner, club and pro,
    `gym compare` finds 6 of 612 figures past 99%, what chance gives (the pro rows' half
    turn and lean at the touch, the person at pro's best take of a group of three, 4.48
    -> 4.60); took two 7.1, 16.5, 23.3, 9.0, 11.4, 16.5% -> 7.2, 16.6, 23.8, 8.7, 11.5,
    16.8; three or more 0.7, 3.4, 10.0, 1.0, 1.6, 2.6% -> 0.7, 3.5, 10.1, 1.0, 1.5, 2.6;
    base kubbs toppled 20.9, 31.0, 37.0, 41.2, 35.0, 33.8% -> 20.7, 31.1, 36.7, 41.4,
    35.0, 33.9. `make physfuzz N=2000 SEED=1`: energy 156 -> 157, penetration 125 both,
    rest 1 -> 0, finite 6 both, dt 28 -> 29, mirror 8 both. Not bit-identical
    (`tools/physdump.lua --games 2`): any step where a baton rests on another piece. The
    golden corpus moves from the first match's first action (a baton resting on a kubb
    after its throw), so `make golden`.
- **A piece propped on another comes to rest** (1.0.0, 2026-11-22; the Gym gate with the seat
  on, `unsettled: field: 1` at 15:101, human pro, seed 1). Three contact faults, each of
  which kept a propped or edge-borne piece awake to `maxTime` (12 s) once some history
  set it up; none is a creep under gravity (a real pair is held by friction, and here it
  was: the bodies moved under 1 mm/s between the kicks):
  - **A corner beside a box read as inside it** (`cornersInto`). A corner whose own
    normal leans off the reference face takes the reference normal and its distance to
    that face's plane; past the face's edge, beside the box, that distance is negative
    while the corner is clear. b2, toppled and propped on a4, crept until one corner read
    3.1 mm deep while it was 2.4 mm clear, and the push for it (`pushRate`) kicked the pair
    to 0.4 rad/s, over `sleepAng`, every few tenths of a second. A corner outside the box
    is now at most touching. From its state 10 s into the throw the pair rests in 0.26 s
    (it ran to 12 s), b2 moving 0.3 mm (`tests/lua/test_proppedpair.lua`).
  - **A projection that stops just over the margin** (`capsuleBox`, 20:332 of seed 1, human
    club). The closest pair the segment-box projection finds is only that: a kubb lying
    on a long edge against a sleeping baton read 2.19 mm at that point against a 2.18 mm
    margin, while the stretch's end at the face's edge was 0.56 mm in. The miss returned
    no contact at all, one step in four, and on that step the kubb was held by the ground
    alone on an edge, which may not sleep (`boxFlat`): its timer reset. The stretch's ends
    are now tried either way.
  - **A stretch end within `CLIP_GAP` of the projected point** (22:400 of seed 5, human
    pro): the end, 1.7 mm deeper than the projected point and carrying the kubb, was
    dropped on the steps it fell inside `t - CLIP_GAP` and kept on the others. The two
    are one contact, so the deeper is kept.
  - **Measured.** The quick gate over seeds 1 to 8 (seat on): 7 unsettled throws without
    these (15:101 of 1; two at cpu beginner of 2, the first 7:46; 19:185 of 5; 13:110 and 11:71 of 6; a drill at
    4:171 of 7), none with them (the groove's 20:108 and 20:171 of seed 1 rest at 2.3
    and 1.7 s). The Gym, these alone against the seat without them (300 matches a configuration, seed
    1, grass): 21 figures past 99%, more than chance: the person at beginner's illegal
    batons 0.9 -> 0.0% (0.18.0's 0.0: with the seat, a base kubb's phantom corner met the
    thrower's own baton as an own-half hit), and the pro computer's first contact moves
    (met with its lower end 71.4 -> 68.6%, with its middle 27.3 -> 30.0, a half turn
    within 30 degrees 80.1 -> 78.2), the other rows within a few standard errors (a
    group's spread at cpu beginner, the person's bottom contacts 4.1 to 4.5 -> 3.4 to
    3.5%). Took two and three or more do not move. `make physfuzz N=2000 SEED=1`: energy
    156 -> 153, penetration 127 -> 126, rest 1 both, finite 4 both, dt 36 -> 35, mirror
    11 -> 10. `tools/physdump.lua --games 2`: the bench and match-case throws are
    unchanged; game 1 moves from throw 9.
- **A glance at a top corner** (2026-11-22, the owner's report of a kubb that stood after
  a fast hit; known, unfixed). The report's last throw replayed (`tools/reportprobe.lua`):
  the front kubb was struck on its top corner by a baton at 8.6 m/s coming down at 3.2 m/s,
  and stood at 24.7 degrees, braced by a lying kubb behind it. Without that kubb it falls;
  MuJoCo (`ref`, `stiff`, `hard`) topples it with its neighbours either way. The cause is
  not the brace. The contacts are made at the step's start, a step's travel ahead of the
  touch (speculative, `tmargin`), with the point and normal of the closest features while
  the baton is still centimetres away. Met square on a face that is the touch's own; at a
  top edge or a corner, met glancing, it is not: the normal is tens of degrees too far
  over, the kubb is pushed aside instead of down, and the outcome depends on where in the
  240 Hz step the touch falls.
  - **The step's phase.** The same throw started 0 to 7 eighths of a step later (the
    kubb's tilt at rest, degrees; `x` fell):

    | phase (eighths of a step) | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
    | --- | --- | --- | --- | --- | --- | --- | --- | --- |
    | `batonRound` 1 cm (the engine) | 25 | 31 x | 34 x | 31 x | 25 | 7 | 4 | 25 |

    The report's kubb falls in 3 of 8 phases. At 960 and 3840 Hz with sharp edges it falls.
  - **The rounding.** Falls in 8 phases, as built and with the touch found again at its
    moment (below):

    | edge | as built | touch at its moment |
    | --- | --- | --- |
    | `batonRound` 1 cm | 3 of 8 | 0 of 8 (1 to 3 degrees) |
    | 0.5 cm | not measured | 0 of 8 (7 to 22 degrees) |
    | sharp (0) | 5 of 8 | 8 of 8 |

    The 1 cm rounding lets a baton slip over a corner it would catch; with the touch met
    at its moment the slip is the same every phase, so it stands every time.
  - **The graze family against MuJoCo** (`tests/fixtures/contact/columns.lua` `brace`, 324
    cases of a baton coming down 20 degrees onto a lone or braced kubb's top edge, its
    lowest point 2 to 12 mm under the edge; `tools/mjref --cases column`): the share
    felled, ours as built 94 to 100% by layout, with the touch at its moment 83 to 94% (1 cm
    rounding) and 86 to 97% (3 mm), MuJoCo 40 to 65%. The 2 mm graze of a lone kubb: ours
    30 to 36 of 36, MuJoCo 8 of 17. A rigid edge contact fells a graze that MuJoCo's
    compliant contact skims. Part of MuJoCo's lower share is its own: its friction creeps
    near the cone's edge (a kubb leaning 21 degrees on a kubb at mu 0.4 slides 9 to 13 cm in
    2.5 s, 1 to 1.7 cm at 20), so it is a bound, not a target.
  - **The Gym** (300 matches a configuration, seed 1, grass; the computer and the person,
    fit 1, at club and pro; as built -> touch at its moment, 1 cm): base kubbs from 8 m cpu
    club 25.4 -> 22.9%, pro 34.3 -> 30.5, human club 29.2 -> 25.9, pro 28.4 -> 26.3; a
    landing on a kubb's top that fells it, cpu club 69.7 -> 52.0%, human 90.0 and 90.5 ->
    77.5 and 77.8; a miss that touched the kubb and left it standing, human 7.8 and 6.7 ->
    12.5 and 12.6%; took two and three or more unchanged. The fix makes the game harder
    where the report asked for the opposite, because fewer grazes fall.
  - **Where it stands.** A fast glance at a top corner falls or stands by where the step
    falls: a known defect, unfixed. The fix is built (`atTouch` in `world.step`: when the
    nearest contact is open by more than the margin and the pair closes on it within the
    step, the pair is met again at the touch and its contacts carried back to the step's
    start; with it, a footing driven into the ground inside the step bounces as a landing
    does), on a branch, `at-touch`, not merged. Until 2026-11-28 it waited on a
    measurement of what a real baton does to a kubb's top edge (docs/reference/QUESTIONS.md
    Q21). The owner closed that question: a graze of a lone kubb falls "for sure", one held
    up by a kubb behind it likely does not, and the rest depends on the turn, where the
    baton meets the kubb and the shapes (owner-2026-11-28#s12, owner-2026-11-28#s13). So the
    fix stands on its own ground, an outcome must not depend on where the step falls, and
    ships with the impact work in 1.5.0, where the rounding follows a real baton's end (a
    flat face with a rim of about 7 mm, owner-2026-11-28#s2, owner-2026-11-28#s3) and the
    golden hashes move anyway. Built switched off on 2026-11-28 (`world.tune.atTouch`, with the
  baton's flat end): "The real pieces" below has the phase test before and after, and why it
  does not settle a graze family.
- **A baton that meets the ground first** (2026-11-22; the owner: batons should bang the
  kubbs, not tap them). Of the person's touches of a lone kubb (`tools/groundfirst.lua`,
  fit 2, 300 throws a range) 29% at 6 m and 38% at 8 m meet the turf first, and reach the
  kubb at 6.2 and 5.8 m/s against 9.7 and 9.8 on the fly. They are not weak throws: they
  meet the ground at 9.4 and 9.5 m/s. The ground's account (means, joules; the baton's
  translational + rotational energy):

  | 8 m, ground first | meeting the ground | off it again | 0.1 s later | at the kubb |
  | --- | --- | --- | --- | --- |
  | ours, as played (the 49 of 51 that left the ground before the kubb) | 11.32 + 0.01 (9.51 m/s) | 4.55 + 1.37 (5.98) | | 4.38 + 1.33 (5.78) |
  | ours, the same throws, no kubb | 11.35 + 0.01 | 4.59 + 1.38 (6.01) | 3.89 + 1.23 (5.51) | |
  | ours, no kubb, flat (no texture, dig or bite) | 11.35 + 0.01 | 4.69 + 1.54 (6.08) | 4.37 + 1.47 (5.86) | |
  | MuJoCo `ref` (6 and 8 m, 105 landings) | 11.20 + 0.02 (9.46) | 5.00 + 1.25 (6.28) | 4.72 + 1.22 (6.10) | |

  About 45% of the energy goes in the first strike in both engines (`stiff` and `hard`
  within 1%), and about 1.4 J of what is left is spin: the leading end is held as it
  strikes and the baton pivots over it. The term is the friction at that end: flat with
  `mu` 0 the baton keeps 80% (7.8 m/s), with `mu` 0.2 63%, at grass's 0.7 55%; `e` 0.6
  instead of 0.15 keeps 69%; the texture's bumps and drag, dig, bite and rolling
  resistance move it by 0 to 3%. MuJoCo shares the coefficients (it is given ours), so it
  confirms the mechanics, not grass's `mu` at an impact; nothing to fix against it. What
  the soft arrival costs is small: a ground-first touch fells the lone kubb 93% (6 m, of
  54) and 92% (8 m, of 51), on the fly 100% (of 133 and 84).
- **The seat** (built switched off, 2026-11-22, and on from 1.0.0; the owner asked for it
  by name: kubbs stand too firmly. Switched on by the owner, 2026-11-22: "yes turn on the
  kubbs too stable"). `world.tune.seatOn` 1 (as shipped) leans a kubb standing plumb (set
  down or raised: its pose a turn about the vertical alone) up to its surface's `seat`
  degrees, in a direction of its own, seeded from where it stands (`world.seedFrom` of x
  and y as side A sees them, 1.0.0; as built, of x, y and its turn in whichever side's
  view the world was built), so the same each time a world is built there, from either
  side's view (`world.seat`). It rests
  on the edge it leans to; once anything wakes it, it is the ordinary physics' (a nudge
  rocks it back plumb, the turf gave), and a kubb that has moved keeps the pose it came to
  rest in. The king, batons and the grid's kubbs stand as before. Off (0) every piece
  stands as in 0.18.0 (`tests/lua/test_seat.lua`).
  - **Switched on (1.0.0), two things it needed.** The session draws the pose the throw's
    world will build (`session/throw`'s items take `world.seat` with the world's surface):
    as built, a kubb with no kept pose was drawn plumb while nothing played and leaned at
    the throw's first frame, up to 2.96 degrees (146 of 1297 standing kubbs at a throw's
    start in three seeded matches). And `match.settleStanding` leaves a kubb tilted within
    its surface's seat alone (`settleDeg` plus `seat`): as built it woke every seated kubb
    with a kept pose at each change of phase, which rocked it back plumb (within 0.4 s,
    moving 25 of 40 by over 1 mm on grass) and lost its seat (182 kubbs woken in three
    seeded games, none with the seat off; none now). Six tests that pin a contact against a
    plumb kubb (MuJoCo's column and lone-kubb cases, the rounded edge's normal, a baton
    planted on a level top, a report's launches, two touching sleepers) run with the seat
    off, each saying why; two neighbours tests follow the matches the seat plays (a turn
    handed over with no kubbs to throw; the crowded raise is now seed 2's).
  - **And two more before 1.0.0.** As built the seed read the world's own coordinates and
    turn, which are the thrower's view: a kubb with no kept pose leaned one way in side A's
    view and another in side B's, so a kubb drawn between throws (the session's frame) could
    step at the next throw by up to twice its seat. It is now seeded from the point as side
    A sees it and turned with the frame (`test_seat`: one lean in both views). And each
    `setup.settled` entry carries `seat`, the orientation the raised or placed kubb will
    stand at, so a client ends a watched raise where the throw's world will have it. Four
    more tests that pin plumb geometry or a measurement made on plumb kubbs run with the
    seat off, each saying why (a drill and a lob from the baseline at a base kubb's x, the
    meter's lone-kubb targets, the two group positions).
  - **The range.** A lawn's dips under a 7 cm foot are 1 to 3 mm, a lean of 1 to 2.5
    degrees: grass `seat` 2. A foot pressed into loose sand sits deeper and less even:
    sand 3. Packed snow takes a footprint and holds it: snow 1.5. The Techno grid is a hard
    floor: 0. Each kubb's lean is uniform in 0 to `seat`, its direction uniform; none
    measured, all guesses for the owner to feel.
  - **The blow that tips it** (`tools/seatprobe.lua`, a lone kubb at 200 places struck
    level as tools/mjref's tip cases, flat ground; N s, plumb, then min / median / max
    with the seat, and the share of places tipped by 0.95 of plumb):

    | surface | struck at | plumb | with the seat | tipped by 0.95 |
    | --- | --- | --- | --- | --- |
    | grass (2) | 4 cm | 0.297 | 0.295 / 0.301 / 0.331 | 0% |
    | grass | 10 cm | 0.152 | 0.140 / 0.152 / 0.163 | 4% |
    | grass | 14 cm | 0.109 | 0.100 / 0.109 / 0.112 | 5% |
    | sand (3) | 10 cm | 0.152 | 0.135 / 0.152 / 0.169 | 10% |
    | sand | 14 cm | 0.109 | 0.096 / 0.106 / 0.114 | 12% |
    | snow (1.5) | 4 cm | 0.346 | 0.296 / 0.322 / 0.346 | 62% |
    | snow | 10 cm | 0.174 | 0.160 / 0.178 / 0.192 | 2% |

    A lean of 2 degrees is a twelfth of the 25 the kubb must turn through to fall, so a
    blow away from the lean needs up to 8% less and one towards it up to 8% more: the
    median does not move. Low on snow the seat makes it slide less and tip sooner.
  - **The graze family** (`tools/columnprobe.lua --only col-brace --game`, 108 throws a
    layout): felled 93 to 100% a layout, off and on alike (the largest move one layout
    93 -> 98%, another 94 -> 93).
  - **The Gym** (300 matches a configuration, seed 1, grass, computer and person at
    beginner, club and pro; off -> on): `gym compare` finds 18 figures past 99%, most of
    them the touches it was for: a touch at 3 m/s or more that left the kubb unmoved, cpu
    beginner 7.4 -> 4.8%, cpu club 2.4 -> 1.5, human beginner 2.4 -> 1.3; a touch within
    1 cm of the top at 3 m/s or more that left it standing, cpu beginner 21.8 -> 18.7; the
    kubb did not move, cpu beginner 2.8 -> 1.8. Took two 7.1, 16.5, 23.3, 9.0, 11.4, 16.5%
    -> 6.8, 17.1, 23.9, 9.2, 11.2, 16.2; three or more 0.7, 3.4, 10.0, 1.0, 1.6, 2.6% ->
    0.7, 3.7, 10.4, 1.1, 1.7, 2.9 (cpu beginner, club, pro, human beginner, club, pro);
    base kubbs toppled 20.9, 31.0, 37.0, 41.2, 35.0, 33.8% -> 20.7, 31.5, 37.3, 40.9, 34.0,
    32.7. A small seat moves the soft touches, not the level of play. The ranges are
    estimates, the owner's to set.
- Tried and rejected (2026-11-13): `dt` 1/120 halves the steps but fails three behaviour
  tests and the bigger contact margin gives ghost hits; 3 solver iterations instead of 4
  would save about 8% of a collision step but changes the feel, so it was not applied.

## The real pieces (2026-11-28; built switched off, on for the web and the iPhone in 1.7.0)

The pieces as a weighed tournament set has them (owner-2026-11-28#s1 to #s5), the turf's
hold on a raised kubb's base (#s14, #s15) and the moment of touch. The owner, 2026-11-28:
"I'm fine with some switches to the physics engine to allow the Playdate to work better.
But keep the compromises isolated to the Playdate and don't degrade the other versions
because of it." So each piece is built as faithful as it can be, with no step-cost limit,
and the core's defaults stay the cheap model of 1.4.2, which is what the Playdate runs
(it vendors `core/` and sets none of these tables).

Every switch defaults off: with all of them off `make golden-check` and
`tools/physdump.lua`'s output are bit-identical to main. Switching any on changes every
throw (a minor version and `make golden`), so that is its own pull request. Tests:
`tests/lua/test_realpieces.lua` (each feature with its switch on), and two physcases
pinned with switches on (`baton-rolls-over-top-edge*.lua`; a physcase takes `tune = {
world, body, collide }`).

### The faithful set, and which hosts turn it on

`tune/faithful.lua` lists the set and applies it (`tw.tune.faithful.apply()`): the
weights, the flat end with eight rim points and the exact deepest point, the bevels with
the prism sweep, the seated base and the islands. `world.tune.atTouch` is not in it
(below). Since 1.7.0 `tune/pointer.lua`'s `apply` runs `tw.tune.faithful.apply()` and
then `tw.tune.faithfulplan.apply()` (before the session makes any world); `tune/touch.lua`
takes pointer's `apply`, so the web (pointer) and the iPhone (touch) stay identical, hash
for hash. The Playdate changes nothing and keeps every switch off ("1.7.0: switched on"
below).

| switch | default | faithful | what it is |
| --- | --- | --- | --- |
| `body.tune.realWeights` | 0 | 1 | kubb 460 g, baton 320 g (weighed), king 1.52 kg (the kubb's density) |
| `body.tune.batonEnd` | 0 | 1 | the baton's flat end with a rounded rim (`batonRim` 7 mm) |
| `body.tune.rimPoints` | 4 | 8 | points round each rim |
| `body.tune.rimExact` | 0 | 1 | the rim's deepest point against a box, found by search |
| `body.tune.bevel` | 0 | 1 | a kubb's and the king's long edges chamfered (`bevelSize` 7 mm) |
| `world.tune.seatHold` | 0 | 1 | a standing kubb's base held by the turf (`seatMu` per surface) |
| `collide.tune.prismSweep` | 0 | 1 | two prisms apart now met on the axis that parts them at the step's end |
| `world.tune.islands` | 0 | 8 | pieces in reach of another stepped in up to 8 substeps, pair contacts warm started |
| `world.tune.islandSub` | 0 | 0.5 | the island's substeps follow its fastest piece: its speed over 0.5 m/s, rounded up, at most `islands` |
| `world.tune.islandSpeed` | 0 | 0 | an island slower than this stepped once (measured, not in the set: `islandSub` does it and more) |
| `world.tune.atTouch` | 0 | 0 | the moment of touch: left out (the islands deliver what it was for) |

### What is built

- **Real weights**, `body.tune.realWeights`. A body's mass is `body.weights[kind]` instead
  of `body.kinds[kind].mass`, read when the body is made; its inertia follows by the same
  formulas (`body.massOf`, `body.inertia(k, mass)`). The king was not weighed: it gets the
  weighed kubb's density over its 9 x 9 x 30 cm box. No plan or aim reads a mass. Free in
  the narrow phase.
- **The baton's flat end**, `body.tune.batonEnd` (`batonRim` 7 mm). The end is a flat face
  at the capsule's tip (`hl + r`, so the baton is as long and as wide as before) with its
  rim rounded: the circle of radius `rc = r - rim` at `ec = hl + r - rim` along the axis,
  swept by a ball of radius `rim`. The side is the capsule's; a capsule contact on a dome's
  cap is dropped; each end within reach is met at `rimPoints` points of its rim, evenly
  round it, the first the point turned most against the other piece, the others kept
  within `0.7 rc` of its gap. Against a box (`capsuleRim`), the ground (`groundRim`) and a
  capsule (`rimCapsule`: a stake, another baton's side) alike.
  - **The rim's manifold** (core/world `solveManifold`). An end's points against the
    ground or one piece, normals alike, are one manifold: their normal impulses are solved
    together in each pass, as an n x n system with an active set (each push held at zero
    or more) and a small diagonal term that picks the least pushes when four points of a
    face are one rigid contact too many; then their friction once, at the centre of
    pressure, capped at mu times the whole push, with a twist about the normal held by the
    same friction over the points' mean distance from the centre. The friction is kept on
    each point in proportion to its push (the same force and moment as at the centre), so
    the warm start, the bounce passes (which take a manifold whole or not at all) and the
    store are as before. Ground contacts are slots 1, 3 to `rimN + 1` (the end at -u) and
    2, `rimN + 2` to `2 rimN`; contacts with a piece slots 11 and 12. This is the fix for
    the sideways push: solved point by point, the first point took the whole push
    (0.79 of 1.0 N s with the next 0.09, 0.10 and 0), the end tipped and friction drove
    the foot aside: a plumb drop at 4.5 m/s left at 0.57 m/s sideways and came to rest
    17 cm aside, a landing along the throw 0.15 m/s aside. Now the four pushes are equal
    (0.239 each), a plumb drop has no sideways speed at all (below 1e-15 m/s), a landing
    along the throw 0.004 on grass (the texture's patches, which differ point to point)
    and 0 on the flat ground; end on into a kubb's face the kubb goes aside 0.05 to 0.08
    m/s in the first 0.1 s as with the dome (its own footing), against 0.35 to 0.53 m/s
    before.
  - **The rim's accuracy** (`tools/rimprobe.lua`, 3000 poses of an end near a kubb's top
    face, edge or corner, the reported deepest gap against the rim sampled every tenth of
    a degree):

    | points | face, worst | edge, mean / p95 / worst | corner, mean / p95 / worst (mm) |
    | --- | --- | --- | --- |
    | 4 | 0.49 | 0.60 / 2.57 / 4.27 | 0.78 / 2.41 / 4.00 |
    | 8 | 0.22 | 0.25 / 1.05 / 1.79 | 0.42 / 1.26 / 1.77 |
    | 4 or 8, `rimExact` | 0.00 | 0.00 / 0.00 / 0.04 | 0.00 / 0.00 / 0.00 |

    The error is largest where the box is round (the baton meets a kubb rounded by
    `batonRound`, 1 cm), where the end's centre's normal is a poor guess at the rim's
    deepest point. `rimExact` samples eight points and refines the angle by a
    golden-section search (to about 0.05 degrees), then turns the ring so its first point
    is there: the deepest point is exact. What remains: the other points are evenly
    spaced, so the support polygon is an octagon (0.92 rc in the worst direction) or a
    square (0.71 rc), not the circle: a baton on its end tips at about 8 degrees with
    four points in the worst direction where the circle would hold to about 11 (eight
    points: 10); across the band of side between the dome's equator and the rim a box's
    edge can sit up to 1.3 mm inside; against another baton the other is its capsule
    (batons end to end meet a dome, up to 6 mm short of its face, rare). The inertia keeps
    the solid cylinder's.
- **Bevels**, `body.tune.bevel` (`bevelSize` 7 mm). A kubb's and the king's four long edges
  are cut flat by a chamfer of legs 7 mm (the owner's photographs: a flat chamfer, the top
  and bottom edges sharp), so the piece is an octagonal prism (`b.bevel`). Exact for a
  polyhedron (core/collide `groundPrism`, `prismPrism`):
  - against the ground, its sixteen vertices (slots 1 to 8 the ring at -hz, 9 to 16 at +hz);
  - against a box or another prism, the separating-axis test over each piece's five
    directions (local x, y, z and the two diagonals: every face normal and every edge
    direction of the prism is one of them), 10 face axes and 25 edge axes; on a face axis
    the other piece's face turned most against it clipped to the reference face
    (Sutherland and Hodgman), each point within the margin a contact; on an edge axis the
    closest points of the two supporting edges. A square box met with a bevelled one is a
    prism with a vanishing bevel (and that limit meets as the square boxes do: over 7,351
    random close pairs the deepest gap agrees within 0.01 mm where both are within a few
    millimetres; test_realpieces pins one);
  - the baton meets a bevelled kubb as before, rounded by `batonRound` (1 cm on every edge,
    rounder than the bevel along the long edges; the top and bottom edges stay rounded
    for the baton as the play test of 2026-11-15 wanted);
  - `body.lowestZ`, `body.wouldFall` (the leaner rule: the plumb line within the
    octagon) and the sleep rule's `boxFlat` (a prism rests on any of its eight sides, a
    chamfer included: 9.9 mm wide, a kubb's centre over it within about 6 degrees) follow
    the octagon. The mass and inertia keep the box's (the chamfers take 2% of the
    section; the weighed mass is the real piece's).
- **The seated base**, `world.tune.seatHold` (`seatSlide` 5 mm, `seatLift` 3 mm, the
  surface's `seatMu`: grass 0.6, sand 0.6, snow 0.45, grid 0; estimates). A kubb that a
  world stands up (`world.addPiece`, within 30 degrees of upright, on a surface with a
  `seatMu`) is seated: the ground contacts of its base (the end on the ground: a box's
  four corners there, a prism's eight) take `seatMu` more friction, the turf round its
  bottom 2 to 3 cm holding the foot sideways. The hold is let go for good once the base
  has slid 5 mm or lifted 3 mm from where it was set, or the kubb has toppled (the turf
  torn). One test a ground contact; nothing for a kubb that is not seated.
  - How it sits beside the rules already there, so two mechanisms do not fight: the
    **seat lean** (`seatOn`, 1.0) is the pose a kubb stands in (a lean up to `seat`
    degrees in its dip of turf); the hold is how hard the turf grips the base in that
    pose, so the two compose. The **dig** and the **bite** are what a contact gets from
    how it *arrives* (steep and fast: extra friction, a plug, an edge cut into the turf),
    for a landing piece; a seated base arrives at nothing, so neither touches it, and a
    kubb that lands keeps its dig and bite and is never seated (only a world's
    `addPiece` seats). The snow's `footMu` ploughs a foot that slides faster than
    `footSpeed`; on snow the hold comes first and the plough once the turf lets go.
  - What it does (`tools/holdprobe.lua`, a lone plumb kubb struck level at height h, the
    least blow that tips it, N s, off / on):

    | | 2 cm | 4 cm | 7 cm | 10 cm | 14 cm |
    | --- | --- | --- | --- | --- | --- |
    | grass | 0.356 / 0.455 | 0.298 / 0.328 | 0.240 / 0.224 | 0.152 / 0.152 | 0.109 / 0.109 |
    | sand | 0.390 / 0.449 | 0.310 / 0.323 | 0.226 / 0.221 | 0.152 / 0.152 | 0.109 / 0.109 |
    | snow | 0.376 / 0.490 | 0.341 / 0.416 | 0.343 / 0.312 | 0.174 / 0.152 | 0.110 / 0.109 |

    A blow at the foot, which slid the base out and let the friction tip the kubb, now
    meets a held base and needs a quarter more (it pushes the kubb over its own front
    edge, with little lever); a blow from mid-height up tips a held base as easily or
    more easily (on snow, where the foot skidded, 0.343 -> 0.312 at 7 cm and 0.174 ->
    0.152 at 10 cm: the kubb tips over a held base instead of skating); a high blow is
    unchanged. A firm blow (1.5 times the threshold without the hold) fells it at every
    height either way, and carries it 10 to 20% less far at the foot. Nothing becomes
    unfellable: the hold is friction, never more, and the turf lets go.
  - Open: every world seats its standing kubbs afresh, so a kubb a throw slid but left
    standing is held again at the next throw (the engine keeps no seat state between
    throws; the open item "A seated kubb that rocks" above is the same question).
- **The prism sweep**, `collide.tune.prismSweep` (the piles' defect, found 2026-11-28).
  With the bevels on, a 2 x 3 block fell 76% and a pile of seven 79% where MuJoCo with the
  same octagonal prisms fells 53 to 62% (the boxes 60 and 48). The cause was not the
  bevelled manifold between touching kubbs, nor friction on the chamfers, nor the seated
  base (each measured: the bevel alone moves the piles, the weights and the seat do not;
  a vanishing bevel gives the boxes' figures once the cause is gone). It was a
  speculative contact on the wrong axis. Two kubbs side by side 2 mm apart across the
  throw: as the front one is driven along the throw past its neighbour, their near
  corners' chamfers come to face each other, 6.9 mm apart along the diagonal while the
  faces are still 2 mm apart across. The separating-axis test rightly reports the
  diagonal (the gap is the largest along it), and the contact is made speculatively
  within the margin (2 mm plus what both can close in a step, 19 mm for a struck kubb).
  The solver then holds that gap closed no faster than 6.9 mm a step along the diagonal,
  as if the chamfers kept facing each other; in truth they slide past and the gap across
  stays 2 mm, so nothing touches. A struck kubb was stopped dead against a neighbour it
  passed (`columnprobe --trace col-block2x3-x0-9-0`: k2 at 2.0 m/s, a push of 0.18 and
  0.25 N s from k4 and k6 behind its corners, down to 0.95 m/s in a step, and k4 and k6
  set tipping). Square boxes never had it: their vertical edges cross in no axis, so a
  diagonal is never a candidate. The fix is at the narrow phase: for two prisms apart now
  (every contact speculative), `prismPrism` moves both on by the step as they move now
  (their speed and turn, the turn exact by Rodrigues' rotation) and runs the same test at
  the step's end; the axis that parts them there is the contact's axis, the contacts made
  on it as the pieces stand now (here the faces across, whose stretches do not overlap
  yet: no contact). Apart by the margin at the end: no contact. Meeting at the end (no
  axis parts them), or parted by the same axis: as before, so a face coming at a face,
  and a column at rest 2 mm apart waiting for a blow inside the step, keep their
  contacts. Cost: a second separating-axis test for a speculative prism pair. Piles with
  the faithful set: the block 76 -> 60%, the pile of seven 79 -> 48%, the fence 48 -> 46%
  (the table below). Tests: `tests/lua/test_islands.lua`.
- **Islands**, `world.tune.islands` (8 in the faithful set; the column's defect, and the
  design the moment of touch below asked for). Every step, the island is every awake piece
  within reach of another piece (sleeping, awake or a stake: the pair loop's own test, the
  bounding spheres closer than the margin and what both can close in the step). The
  island is stepped in `islands` substeps of dt / n, the rest (pieces alone on the ground
  or in the air) in one run of dt, so a lone flight costs what it does now (it takes the
  lone step, `world.loneFlight`, as before) and a piece alone is stepped bit for bit as
  without (pinned). Each run is the whole of the step's stages for its bodies (core/world
  `run`): forces, pairs, ground, prepare, solve, move, relax, bounce, store and tail, with
  its own dt, so the dig, bite, drag, sleep and rolling resistance are per second as
  before; `world.step` with the switch off is that same `run` once over every awake body
  (bit-identical to 1.5.0). A woken body joins the run that woke it; a body of another
  run is neither partner nor sleeper there. The dead landing's rule runs once a step, at
  the top of the first run that takes the caught kubb, as without substeps (run every
  substep it gave its designed energy eight times, which the fuzz's energy check rightly
  counted).
  - **Warm starts.** Every pair contact has a feature (core/collide `C.feat`): a box's
    corner (100 + k), a clipped crossing (200 + side), an edge pair (300 + axes), a prism's
    clipped point by the faces that meet and the point's origin (an incident vertex, an
    incident edge across a reference side, or a reference corner) and its edge pair, a
    baton's closest point and stretch ends (1 to 3) and rim points (10 + k, 30 + k). After
    each run a pair contact's impulses, normal and friction (as a world vector), are kept
    on its dynamic body by partner and feature; the next run of that body starts the same
    contact from them, `warm` (0.9) times, scaled by the runs' lengths, the friction
    projected on the new tangents, as the ground's slots always were (and the ground's
    now look up the body's own last run, so a body moving between the island and the rest
    keeps its warm start). What is kept is what the push and relax passes left, not the
    bounce: the next substep starts from the contact's push, not from this one's impact
    (kept with the bounce in it, the 2 mm column and the block fell 5 points less and
    the wedge 10). A rim's manifold (slots 11, 12) starts at zero as before.
    `world.tune.islandWarm` 0 turns the warm starts off (for measuring: col6 touching 46%
    either way, the 2 mm column 28 against 24, the block 65 against 60).
  - **What it fixes.** Inside one step of 1/240 s a blow did not travel kubb to kubb: a
    contact whose approach began inside the step had none when it began, and its margin
    came from the speeds before the solve, so a touching column moved as a block (0.18's
    finding). In substeps of 1/1920 s each face meets its approach within a substep and
    the blow passes kubb by kubb: the touching column of six 26 -> 46% (MuJoCo 50 to 62),
    5 mm apart 19 -> 33 (38 to 47), 2 cm 16 -> 27 (30 to 44), the pushed column 19 -> 11
    (9 to 13). A touch falls within dt / 8 of where it truly falls: grazes whose outcome
    depends on the step's phase 4.0% off, 2.5 to 3.0% with the set before, 2.0% with the
    islands (`tools/grazeprobe.lua`, 200 grazes, 8 phases and 7, which do not line up
    with the substeps). And the spun drill that gained energy on sand (a kubb spinning at
    47 rad/s about its long axis, landing on a lying kubb: its friction linearised over a
    step in which a corner turns 11 degrees, +0.48 J) does not.
  - **What it does not.** The column of six 2 mm apart stays where it was (12% with the
    set before, 24% now; MuJoCo 44 to 66), and 16 substeps give 23%: it is not the step.
    The trace (`columnprobe --trace col-col6-0.002-b0.045-9-0` beside `chainlog.py`) now
    passes the blow kubb by kubb as MuJoCo's `hard` does (the front kubb 1.0 m/s, the
    column at 0.65 m/s within three steps), but in ours the column then slides as a block
    with no turn and stops, where in MuJoCo each kubb tips forward at 2 to 3 rad/s while it
    slides. Face to face, kubbs turning together must shear at their faces; the faces'
    friction, pressed by the column's own braking, locks that shear in ours. That is 0.18's
    second cause ("Friction between kubbs in a struck column": ours holds about twice as
    hard as MuJoCo at the same coefficient, why not found), not the time step.
- **The moment of touch**, `world.tune.atTouch`, as built in 1.5.0 (`atTouch` and `atEnd`,
  the branch `at-touch`'s commit): unchanged here and left out of the faithful set. It was
  measured not to make grazes independent of the step's phase (`tools/grazeprobe.lua`: the
  outcome depends on the phase in 4.0% of grazes off, 5.0% with atTouch, 5.5% with all of
  1.5.0's switches), and with the square arrival on it adds nothing to the fuzz. What it
  was for, the islands deliver (above).
- **Also**: the dead landing's socket no longer divides by zero when the caught kubb's long
  axis is exactly plumb (1.5.0). Bit-neutral.

### What the faithful set does (main 812771f plus the islands branch, desktop Lua 5.4)

(Measured with the islands always in 8 substeps, as #80 built them. The set now takes them
as the island's speed needs, `islandSub` 0.5: "The cost where it runs" below gives that
configuration's kubb-on-kubb table, fuzz, grazes and Gym beside these; they agree within a
point or two but where it says.)

The square arrival is on (club, pro and a person's meter, 1.5.0's default). "Off" is every
switch off (1.5.0 as shipped); "before" is the set as #75 built it (no sweep, no islands);
"on" is the faithful set as it is now.

- **The attitude sweep** (`tools/arrivalprobe.lua --parts sweep --weights engine`, on adds
  the set; 6 phases a cell; attitude 90 is level and end on, 0 and 180 upright, 120 and
  135 the lower end leading, tipped 30 and 45 degrees):

  | | attitude | 0 | 45 | 90 | 120 | 135 | 180 |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | lone kubb, energy taken, 8 m/s | off | 0.25 | 0.30 | 0.42 | 0.18 | 0.11 | 0.24 |
  | | on | 0.24 | 0.30 | 0.41 | 0.18 | 0.11 | 0.23 |
  | lone kubb, travel (cm), 10 m/s | off | 87 | 214 | 134 | 86 | 51 | 87 |
  | | on | 72 | 177 | 147 | 94 | 66 | 69 |
  | touching column of five, felled, 6 m/s | off | 1.0 | 0.0 | 1.0 | 0.2 | 0.0 | 1.0 |
  | | before | 1.0 | 0.3 | 1.0 | 1.8 | 3.5 | 1.0 |
  | | on | 3.3 | 1.0 | 3.8 | 0.5 | 1.3 | 2.3 |
  | the same, 8 m/s | off | 1.3 | 1.3 | 5.0 | 1.7 | 1.3 | 1.5 |
  | | before | 3.0 | 3.0 | 5.0 | 5.0 | 2.7 | 2.7 |
  | | on | 5.0 | 2.7 | 4.2 | 3.0 | 1.0 | 4.3 |
  | the same, 10 m/s | off | 5.0 | 2.0 | 5.0 | 3.8 | 1.0 | 5.0 |
  | | before | 5.0 | 2.2 | 5.0 | 5.0 | 5.0 | 5.0 |
  | | on | 4.2 | 4.0 | 4.7 | 5.0 | 1.2 | 4.2 |
  | loose group of five, felled, 8 m/s | off | 2.3 | 3.0 | 2.0 | 1.3 | 2.0 | 2.3 |
  | | before | 2.2 | 3.0 | 2.2 | 2.2 | 1.5 | 2.0 |
  | | on | 2.5 | 2.7 | 3.0 | 3.3 | 1.2 | 2.7 |

  The owner's account (owner-2026-11-28#s8, #s9): a square end-on hit passes nearly all
  its energy and can fell four or five in a tight group. Level and end on, the touching
  column falls nearly whole at 8 and 10 m/s either way (on: 4.2 and 4.7 of 5), and with
  the islands at 6 m/s too (1.0 -> 3.8): the blow now goes down the column kubb by kubb
  instead of the column taking it as a block. The set before the islands felled the
  column whole or nearly with the lower end leading, tipped 30 to 45 degrees (120 and 135
  degrees: 5.0 and 2.7 at 8 m/s, 5.0 and 5.0 at 10);
  with the islands that arrival fells 1.0 to 5.0 (at 45 degrees 1.0 to 1.3 at every speed;
  traced and set against MuJoCo below, "The tipped hit": the new figure is the right one,
  the old was the column taking the blow as a block). Upright and nearly upright arrivals fell more (0 degrees,
  8 m/s: 3.0 -> 5.0). A lone kubb falls at every attitude either way; the front kubb of
  a column now keeps a quarter of the energy it did (the rest goes on down the column).
  The loose group falls a little more (8 m/s, end on: 2.2 -> 3.0).
- **As the game throws** (`tools/arrivalprobe.lua --parts arrival`, 200 throws a cell; at
  rest, the struck kubb's travel, median, cm; kubbs felled at the two tight groups):

  | | pro lone | club lone | a person's dead centre, lone | the same from 8 m | pro, group 1 (baseline) | group 2 (advantage line) | club, group 1 | group 2 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | off | 83 | 54 | 147 | 131 | 2.58 | 2.07 | 2.10 | 2.01 |
  | on | 100 | 63 | 156 | 160 | 2.60 | 2.10 | 2.22 | 2.09 |

  The owner's other account (a hard square hit on a lone field kubb from an advantage
  line can send it rolling back to the baseline, rarely): the faithful set lengthens a
  struck kubb's run by 10 to 20%; the share felled is the same (pro 96 -> 97%, club 91 ->
  93%).
- **The fuzz** (`tools/physfuzz.lua --seed 1`, every check; grass 2000 throws, sand and
  snow 1000; realistic rates, failed throws in brackets; "on" is `--faithful`, the set and
  tune/faithfulplan.lua's plan, after #77; off's checks are #75's, unchanged code, its aim
  rows taken again after #77):

  | check | grass off | before | on | sand off | before | on | snow off | before | on |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | energy | 0.62 (11) | 0.53 (10) | 0.28 (6) | 1.66 (14) | 3.03 (27) | 1.43 (13) | 0.12 (1) | 0.12 (1) | 0 |
  | penetration | 0.57 (12) | 0.40 (7) | 0.03 (1) | 0.49 (4) | 0.25 (2) | 0 | 0.49 (4) | 0.14 (2) | 0 |
  | rest | 0 | 0.19 (3) | 0 | 0 | 0.18 (2) | 0 | 0 | 0 | 0 |
  | finite | 0.01 (1) | 0.01 (1) | 0.01 (1) | 0 | 0 | 0 | 0.01 (1) | 0.01 (1) | 0.01 (1) |
  | dt (stable) | 1.60 (32) | 1.84 (34) | 0.23 (6) | 1.54 (13) | 2.35 (21) | 0.18 (2) | 1.91 (16) | 2.09 (18) | 0.25 (2) |
  | mirror (stable) | 0.06 (1) | 0.49 (8) | 0.46 (9) | 0.14 (2) | 0.68 (6) | 0.43 (4) | 0.12 (1) | 0.49 (5) | 0.31 (3) |
  | any | 2.80 | 3.40 | 1.01 | 3.83 | 6.48 | 2.04 | 2.66 | 2.85 | 0.57 |
  | aim at 5.27 / 8 m (clean baton) | 82 / 57% | 82 / 70% | 82 / 53% | 75 / 92% | 75 / 100% | 100 / 96% | 100 / 83% | 100 / 96% | 100 / 83% |

  The 240 against 480 Hz disagreement (dt) falls six to ten times on every surface: the
  island at 1/1920 s against 1/3840 s. Penetration goes, and so do the rests still settling
  at 12 s. The sand's energy failures: before, 21 of 27 were drilled kubbs spinning at 30
  to 47 rad/s about the long axis landing in a group (0.25 to 0.48 J in a step, a pair
  contact's friction linearised over a step in which a corner turns 11 degrees; with the
  pair's friction at zero the rise is gone, with its bounce at zero it is 0.10 J). On they
  are 13, the largest 0.026 J (the threshold 0.02), and 6 of them drills alone on the sand,
  which the islands do not take and before had the same. Measured on the way: run in every
  substep, the dead landing's rule gave its designed energy eight times a step, and the
  check counted it (2.47% on sand, 0.92% on snow) until the rule ran once a step as
  without the islands. The mirror check is a count of knife-edge throws (#75: it moves with
  any change; over seeds 1 to 3 on grass off 15 of 6000). The aim rows are the plan's to
  read (#77), but one is the islands': the clean 8 m baton on grass hits 25 of 47 with the
  set (53%, the same with `--pieces` and with `--faithful`) against 33 of 47 before the
  islands (70%; off 27 of 47, 57%). The plan's aim at 8 m wants measuring again with the
  islands on (open, below).
- **Where batons meet a lone kubb** (`tools/topprobe.lua`, all ranges; hit / top / fell /
  top fell): off clean 100 / 95 / 100 / 100%, pro 76 / 64 / 92 / 99, club 66 / 54 / 83 / 96,
  beginner 37 / 69 / 86 / 94; on clean 88 / 96 / 100 / 100, pro 74 / 65 / 95 / 99, club 65 /
  55 / 86 / 98, beginner 37 / 72 / 89 / 94. A touch fells 3 points more often at every
  level. The clean baton at 8 m misses with the flat end (0 of 10 against 10 of 10 with
  the dome): it is not the sideways push (that is fixed, and the aim's 8 m hit rate in
  the fuzz is 74% off against 62% with the flat end alone over seeds 1 to 3, 121 throws
  each). The plan's clean baton at 8 m lands about 20 cm short of the kubb, end first,
  in both; the dome skids into the kubb, the flat end bounces higher (1.31 m/s up
  against 0.70) and passes over it. MuJoCo with a cylinder for the flat end does the
  same kind of thing (the end-first landing at 75 degrees: its first rebound 0.47 m/s up
  against the capsule's -0.75), so it is the plan's aim, made on the dome, that wants
  checking with the flat end on (core/throwplan, outside this change). Checked
  (2026-11-28, docs/notes/throw.md "The aim with the real pieces"): the aim was right; the
  tools launched the square plan upright, without the lean it was solved for. Thrown as
  the session throws it, the clean baton fells a lone kubb every time from 1 to 8 m with
  the set as without it.
- **Kubb on kubb against MuJoCo** (the columns of `tests/fixtures/contact/columns.lua`,
  `export.lua --cases column`, `mjsim.py --variants ref,dt2,stiff,soft,hard`,
  `tools/mjref/q16.py` and `column.py`, MuJoCo 4.0.1 given the same pieces: masses, a
  cylinder for the flat end, an octagonal-prism mesh for the bevels, `multiccd` on; ours on
  the flat ground, "mech"; 2026-11-28, both runs on main 812771f, the share toppled unless
  said):

  | row | off: ours | MuJoCo | before: ours | on: ours | MuJoCo (the set) |
  | --- | --- | --- | --- | --- | --- |
  | line of three touching, struck clean: felled behind the front | 1.89 | 1.83 to 2.00 | 1.94 | 1.94 | 1.94 to 2.00 |
  | column of six touching, baton | 0.24 | 0.47 to 0.56 | 0.26 | 0.46 | 0.50 to 0.62 |
  | column of six 2 mm apart, baton | 0.28 | 0.32 to 0.61 | 0.12 | 0.24 | 0.44 to 0.66 |
  | column of six 5 mm apart, baton | 0.17 | 0.31 to 0.37 | 0.19 | 0.33 | 0.38 to 0.47 |
  | column of six 2 cm apart, baton | 0.11 | 0.27 to 0.40 | 0.16 | 0.27 | 0.30 to 0.44 |
  | column of six touching, pushed | 0.09 | 0.13 to 0.26 | 0.19 | 0.11 | 0.09 to 0.13 |
  | fence of four across the throw, 2 mm apart | 0.54 | 0.33 | 0.48 | 0.46 | 0.50 |
  | 2 x 3 block | 0.60 | 0.56 to 0.58 | 0.76 | 0.60 | 0.53 to 0.62 |
  | pile of seven | 0.48 | 0.45 to 0.56 | 0.79 | 0.48 | 0.52 to 0.62 |
  | wedge of five | 0.98 | 0.97 to 1.00 | 0.95 | 0.98 | 0.98 to 1.00 |

  (Ours off measured again here, `columnprobe`, which reads as compare.py does; MuJoCo's
  off figures are the study of 0.18 and #75's. #75 gave the 2 mm column with the set 0.34:
  this run gives 0.12, the seated base's doing, 0.34 with it off.) The piles are back with the boxes and inside MuJoCo's band but for the pile of
  seven, 4 points under it (and 3 over the boxes' off figure). The touching column and the
  columns 5 mm and 2 cm apart come from 25 to 30 points under the band to 4 to 5 under it;
  the pushed column comes into it. The 2 mm column stays 20 points under (above, "What it
  does not"). The seated base is in ours and not in MuJoCo (it has no turf): with it off,
  ours gives the touching column 0.40, the 2 mm column 0.26, the block 0.57, the pile of
  seven 0.50. Not in the table and unchanged by this work: a struck kubb with a kubb
  lying behind it (the brace cases, `--cases column`'s `brace-*`) falls 94 to 99% in ours
  with the islands (97 to 100 before) against 29 to 62% in MuJoCo with the set: the graze
  family above, where a rigid edge contact fells what MuJoCo's compliant one skims.
- **MuJoCo's headline rows** (`make mjref` with the set on, `tools/mjref/headline.py`):
  a baton landing at 0 to 60 degrees keeps 0.488 of its ground speed (MuJoCo 0.427 to
  0.471, was 0.486 against 0.405 to 0.411), runs on 1.14 m (1.32 to 1.93, was 1.13
  against 1.22 to 1.24); an end-first landing runs on 4.05 m (2.52 to 3.02, was 4.42
  against 3.57 to 3.98); a broadside baton's rebound 0.230 (0.217 to 0.237, was 0.221
  against 0.180 to 0.205); the second domino 0.19 (0.22 to 0.24, was 0.19 against 0.22 to
  0.25). The tip thresholds now carry the seated base, which MuJoCo has no turf for:
  grass at 2 cm 0.373 N s (MuJoCo 0.345), at 4 cm 0.320 (0.320), at 10 cm 0.160 (0.160).
- **The Gym**: `node tools/gym.mjs run --n 300 --levels club,pro --throwers cpu,human`, seed 1,
  grass, 300 matches a configuration, 95% intervals, off, before (`--set` the set as #75
  built it) and on (the set with the sweep and the islands); `gym compare` either way round
  gives the same rows with the sign of z turned. Against `docs/reference/play-levels.json`
  (measured unless said):

  | row | | cpu club | cpu pro | person, club | person, pro | real club | real pro |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | field batons: took three or more (%) | off | 3.6 ± 0.2 | 12.2 ± 0.7 | 2.3 ± 0.2 | 3.3 ± 0.3 | 3 to 7 | 12 to 18 |
  | | before | 5.2 ± 0.3 | 16.7 ± 0.9 | 2.8 ± 0.2 | 4.5 ± 0.3 | | |
  | | on | 4.9 ± 0.3 | 14.8 ± 0.8 | 2.8 ± 0.2 | 4.1 ± 0.3 | | |
  | field batons: took two (%) | off | 18.2 ± 0.5 | 27.4 ± 1.0 | 12.9 ± 0.4 | 16.6 ± 0.5 | | |
  | | before | 20.8 ± 0.5 | 27.8 ± 1.1 | 13.0 ± 0.5 | 16.9 ± 0.5 | | |
  | | on | 20.2 ± 0.5 | 27.8 ± 1.1 | 12.8 ± 0.5 | 16.0 ± 0.5 | | |
  | base kubbs from 8 m (%) | off | 26.8 ± 1.1 | 40.1 ± 1.3 | 24.7 ± 1.1 | 24.8 ± 1.1 | 19 to 27 | 39 to 48 |
  | | before | 28.0 ± 1.1 | 44.0 ± 1.3 | 25.3 ± 1.1 | 26.1 ± 1.1 | | |
  | | on | 24.9 ± 1.0 | 38.7 ± 1.2 | 24.8 ± 1.1 | 24.7 ± 1.1 | | |
  | turns with field kubbs cleared (%) | off | 66.3 ± 1.3 | 90.9 ± 1.2 | 62.0 ± 1.4 | 65.4 ± 1.4 | 68 to 80 | 87 to 94 |
  | | before | 69.3 ± 1.2 | 93.9 ± 1.1 | 64.3 ± 1.4 | 67.8 ± 1.4 | | |
  | | on | 69.4 ± 1.3 | 93.6 ± 1.0 | 62.5 ± 1.4 | 66.2 ± 1.4 | | |
  | turns a game | off | 19.3 ± 1.2 | 9.04 ± 0.51 | 17.7 ± 1.0 | 16.4 ± 1.0 | | |
  | | before | 19.3 ± 1.2 | 7.89 ± 0.35 | 16.5 ± 1.0 | 15.8 ± 0.9 | | |
  | | on | 19.0 ± 1.1 | 8.42 ± 0.39 | 17.2 ± 1.0 | 16.1 ± 1.0 | | |
  | a touched kubb stood (%) | off | 22.2 ± 0.8 | 17.2 ± 1.1 | 6.1 ± 0.4 | 6.3 ± 0.4 | | |
  | | before | 17.4 ± 0.7 | 12.9 ± 1.1 | 5.2 ± 0.4 | 5.2 ± 0.4 | | |
  | | on | 19.7 ± 0.7 | 14.2 ± 1.0 | 5.5 ± 0.4 | 5.3 ± 0.4 | | |

  Every computer row is inside its real range with the set on but pro's base kubbs from
  8 m, 0.3 under the range's foot (38.7 ± 1.2 against 39): the islands take 3 to 5 points
  off the base kubbs (before 44.0, off 40.1) and club's came back inside (28.0, 0.8 over,
  to 24.9). What moves them is the touch: with substeps a baton's first contact is found
  at a substep, not a step's margin ahead, and contacts within 1 cm of a kubb's top that
  leave it standing rise (cpu club 3.7 -> 6.3%, pro 3.5 -> 6.4), the grazes MuJoCo also
  fells less often than we do. The person's rows move less, as before. These runs use the
  plan as main had it before the aim's work (#77); with tune/faithfulplan.lua's values the
  8 m figures are its to re-measure.
- **The cost**: `tools/impactbench.lua --reps 4 --jitter 16`, ms a step over the throw on the
  desktop (the throws playdate-kubb's performance check times), for information: the web
  and the iPhone have no step budget the set comes near, and the Playdate keeps it off.

  | throw | off | weights | flat end, 4 points | flat end, 8 points, exact | bevel | seat | the set | device off | device, the set (est.) |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | cluster 5 m | 0.0174 | | | 0.0273 | 0.0191 | | 0.0374 | 8.6 | 18.5 |
  | cluster 1 m | 0.0280 | | | 0.0396 | 0.0336 | | 0.0460 | 16.2 to 16.5 | 27 |
  | drive 1.5 m | 0.0302 | 0.0296 | 0.0323 | 0.0376 | 0.0311 | 0.0297 | 0.0410 | 16.2 to 16.5 | 22 |
  | 8 m base | 0.0064 | 0.0067 | 0.0069 | 0.0100 | 0.0073 | 0.0065 | 0.0103 | 4.1 to 4.5 | 7 |
  | core/bench | 0.0399 | 0.0354 | 0.0336 | 0.0373 | 0.0519 | 0.0396 | 0.0401 | | |

  The device's figures are 1.1.0's performance check; the estimate scales each row's
  off by the desktop ratio. The set as #75 built it costs up to 115% a step (the settled
  bench pile nothing, a drive 36%, the cluster from 1 m 64%, from 5 m 115%): the rim's
  eight points and the deepest-point search (the pairs phase), the manifold's small
  solves, and the prism's 35 axes and clipping where kubbs touch (the bench's settled
  pile, 0.040 -> 0.052 with the bevel alone). The weights and the seat cost nothing
  measurable. The Playdate keeps every switch off.

  With the islands (2026-11-28, the same bench, ms a step, a lightly loaded desktop):

  | throw | off | before | on | on, `islandSpeed` 0.5 |
  | --- | --- | --- | --- | --- |
  | cluster 5 m | 0.0180 | 0.0346 | 0.0960 | 0.0829 |
  | cluster 1 m | 0.0298 | 0.0480 | 0.355 | 0.228 |
  | drive 1.5 m | 0.0315 | 0.0429 | 0.334 | 0.228 |
  | 8 m base | 0.0067 | 0.0104 | 0.0134 | 0.0133 |
  | core/bench | 0.0419 | 0.0416 | 0.527 | 0.256 |
  | match hit | 0.0078 | 0.0139 | 0.0328 | 0.0328 |

  Eight substeps cost what they say where pieces touch: 3 to 13 times the set before, up
  to half a millisecond a step on the desktop (a settled pile, kept awake, its eight runs
  each with the prism's tests), nothing where a baton flies alone (the lone step) or a
  piece slides alone. On the web (wasmoon, several times slower than native Lua) that is
  the cost to watch: a throw of 2 s simulated whole at a touch could take a second there.
  The levers (2026-11-28, "The cost where it runs" below): `world.tune.islandSub`, in the
  set at 0.5, gives the island as many substeps as its fastest piece needs, its speed (with
  its turn at its radius and a step's fall) over 0.5 m/s rounded up, at most `islands`: 8 for
  a blow, one for a pile settling. Measured and left out: `world.tune.islandSpeed`, an island whose every piece is
  slower than this (its speed and its turn at its radius) is stepped once, warm started.
  At 0.5 m/s it halves the dearest rows and leaves the kubb-on-kubb table as it is (the
  touching column 0.46, the 2 mm column 0.23, the block 0.61, the pile of seven 0.48);
  the fuzz, the grazes and the Gym are not measured with it, so it is not in the set.

### The cost where it runs (2026-11-28)

**How the clients run a throw.** Neither the web nor the iPhone steps the physics frame by
frame. At release the session computes the whole throw to rest in one call
(session/throw.lua: `playback.finish`, no clock, no budget), on the page's main thread under
wasmoon and on the iPhone's main actor, then plays the recording back at 60 frames a second
(the web's frame clamps dt at 1/20 s, the iPhone's at 0.05 s, so playback never jumps). So
an overrun neither drops steps nor plays in slow motion as the Playdate does: **the page or
the app stalls at release for the whole throw's compute**, then plays it at full speed. The
same holds where a throw is applied from elsewhere (a shared match's `applyFrom`, its live
check of the computer's throws) and multiplies where a match is rebuilt from its log (every
throw at once). The budgeted path exists and is unused for the throw: `playback.advance(pb,
budget, clock, ahead)` with `playback.pace` slowing the picture (the neighbours' pitches use
it, 2 ms a frame). The figure that matters is therefore the whole throw's time, and the
dearest four steps (a 60 Hz frame of the 240 Hz step) only if a client moves to the
budgeted path.

**Measured** (`node tools/impactbench.mjs --reps 4 --jitter 4`, wasmoon 1.16.0 under Node on
an Apple M4 Pro, the web's Lua; and `lua5.4 tools/impactbench.lua`, the same file natively;
16 throws a row where the target is jittered; off is every switch off, "8 always" the set as
#80 built it, "the set" as tune/faithful.lua has it now, with `islandSub` 0.5; ms a step over
the throw, the dearest four steps, the whole throw mean / worst):

| throw | off, wasm | 8 always, wasm | the set, wasm | off, native | the set, native |
| --- | --- | --- | --- | --- | --- |
| lone flight (8 m, empty grass) | 0.007, 0.13, 2.7 / 3.2 | 0.013, 0.59, 4.9 / 7.0 | 0.013, 0.60, 5.0 / 6.7 | 1.4 / 1.6 | 2.4 / 3.2 |
| 8 m at a base kubb | 0.013, 0.21, 5.8 / 6.2 | 0.028, 5.3, 15.6 / 17.2 | 0.028, 5.0, 15.1 / 16.5 | 2.8 / 3.0 | 7.1 / 7.7 |
| cluster from 5 m | 0.040, 0.54, 14 / 16 | 0.18, 8.0, 77 / 142 | 0.14, 7.7, 59 / 86 | 6.6 / 7.5 | 28 / 41 |
| cluster from 1 m | 0.059, 0.63, 15 / 17 | 0.71, 8.1, 234 / 283 | 0.22, 8.0, 81 / 107 | 7.1 / 8.1 | 38 / 48 |
| drive from 1.5 m | 0.064, 0.76, 19 / 23 | 0.62, 6.9, 211 / 295 | 0.32, 7.3, 102 / 178 | 8.5 / 10.7 | 50 / 82 |
| a settled pile (core/bench) | 0.089, 1.3, 48 / 49 | 0.53, 6.1, 241 / 247 | 0.16, 3.3, 67 / 68 | 22 / 22 | 34 / 34 |
| a column of six struck at 9 m/s | 0.29, 5.1, 60 / 61 | 1.79, 28.6, 615 / 630 | 0.48, 26.2, 165 / 171 | 25 / 26 | 74 / 74 |
| a pile of seven struck at 9 m/s | 0.19, 5.0, 81 / 86 | 2.80, 37.6, 791 / 822 | 1.07, 38.2, 302 / 321 | 35 / 35 | 129 / 129 |
| the match's field hit | 0.016, 0.27, 5.0 / 5.1 | 0.073, 12.5, 27 / 27 | 0.069, 12.3, 26 / 26 | 2.4 / 2.4 | 12 / 12 |

wasmoon runs these 2.0 to 2.3 times native Lua's time. Over real matches (the Gym's, six of
cpu pro and six of a person's club, every world a match makes, natively): off median 3.1 ms,
p90 9.5, p99 19, worst 27 (the person: 2.9, 5.9, 10, 12); 8 always 16, 104, 236, 323 (10, 59,
127, 204); the set 8.2, 48, 112, 152 (6.7, 27, 54, 92).

**A phone.** Neither client has a measured device figure (the iPhone's RENDER.md: "A
physical phone's numbers are still to measure"; its simulator figures run natively on a Mac,
release 12 ms; the web's DESIGN.md: about 5 ms a throw under Node). The estimate here is
three times this desktop for the same Lua: a phone's performance core at a half to two thirds
of an M4 Pro's single-thread speed (A14 to A17 class), mobile Safari's JavaScriptCore running
WebAssembly no faster than V8, and a phone's thermal and low-power throttling. Under it the
set's throw on a phone's browser takes about 55 ms at the median, 330 ms one throw in ten,
780 ms one in a hundred and up to 1.1 s (a struck pile: 0.9 s); on the iPhone app (native
Lua) about 25, 145, 340 and 460 ms. Off, the same on a phone's browser: 21, 65, 130, 185 ms.

**The levers, measured against each other** (the set with each; cost under wasmoon as above,
earlier runs on a busier desktop: ratios hold; kubb on kubb as `tools/columnprobe.lua
--faithful`, flat ground; fuzz `physfuzz --faithful --seed 1`, realistic "any"; grazes
`grazeprobe --faithful`, 8 and 7 phases):

| configuration | cluster 1 m / drive / col6 / pile7 (wasm ms a throw) | col6 touching, 2 mm, 5 mm, 2 cm, pushed | block, pile7, fence, wedge | fuzz any: grass, sand, snow | phase-dependent grazes |
| --- | --- | --- | --- | --- | --- |
| 8 always (#80) | 387 / 343 / 1056 / 1338 | 0.46 0.28 0.31 0.27 0.11 | 0.60 0.46 0.46 0.98 | 1.01 2.04 0.57 | 1.5% / 2.0% |
| `islandSpeed` 0.5 | 207 / 225 / 564 / 721 | 0.46 0.27 0.31 0.27 0.11 | 0.60 0.46 0.46 0.98 | 1.32 1.98 0.69 | 1.5% / 2.0% |
| `islands` 4 | 244 / 181 / 544 / 786 | 0.36 0.23 0.16 0.13 0.07 | 0.69 0.46 0.44 0.98 | 1.13 2.66 1.18 | 2.0% / 2.5% |
| `islandSub` 2 | 72 / 81 / 201 / 395 | 0.36 0.21 0.30 0.21 0.15 | 0.61 0.45 0.46 0.97 | 1.49 2.47 0.87 | 2.5% / 2.0% |
| `islandSub` 1 | 89 / 111 / 233 / 429 | 0.45 0.27 0.31 0.22 0.09 | 0.61 0.48 0.46 0.97 | 1.42 2.53 0.63 | 2.0% / 2.0% |
| **`islandSub` 0.5 (the set)** | 130 / 165 / 275 / 494 | 0.45 0.28 0.32 0.24 0.11 | 0.61 0.48 0.46 0.98 | 1.27 2.10 0.94 | 1.5% / 2.0% |
| MuJoCo, the same pieces | | 0.50-0.62 0.44-0.66 0.38-0.47 0.30-0.44 0.09-0.13 | 0.53-0.62 0.52-0.62 0.50 0.98-1.00 | | |
| off (1.5.0) | 15 / 19 / 60 / 81 | 0.24 0.28 0.17 0.11 0.09 | 0.60 0.48 0.54 0.98 | 2.80 3.83 2.66 | 4.0% |

Fewer substeps always (4) gives up what the islands bought (the columns 5 mm and 2 cm apart
back toward off). Substeps by speed keep it while they reach 8 for a blow: `islandSub` 0.5
(8 substeps from 3.5 m/s, one below 0.5) matches 8 always on every kubb-on-kubb row within a
point or three and on the grazes; 1 loses three points on the 2 cm column and, once, left a
leaning kubb rattling for 3 s (core/bench: a slow island stepped once kept it turning in
place, 0.2 mJ, under every check's threshold); 2 loses ten on the touching column. Per
surface, the set's fuzz (realistic rate, failed throws in brackets): grass energy 0.41% (8),
penetration 0.03 (1), rest 0, finite 0.01 (1), dt 0.30 (8), mirror 0.53 (10); sand energy
1.55 (14), dt 0.18 (2), mirror 0.37 (3); snow energy 0.12 (1), finite 0.01 (1), dt 0.25 (2),
mirror 0.55 (5); 8 always had grass energy 6 and snow 0, the rest within a throw or two.
The added failures are throws whose path the change moved onto a single-stepped landing (a
kubb alone on the ground, which the islands never take), the family the set before the
islands had.

**The Gym** (`node tools/gym.mjs run --n 300 --levels club,pro --throwers cpu,human --seed 1
--set faithful=1`, with `--set world.tune.islandSub=0` for 8 always; then both with `--set
autothrow.tune.tiltApart=1`, the computer's tilt apart, which the 1.6.0 switch-on turns on):

| row | configuration | cpu club | cpu pro | person, club | person, pro | real club | real pro |
| --- | --- | --- | --- | --- | --- | --- | --- |
| field batons: three or more (%) | off | 3.6 ± 0.2 | 12.2 ± 0.7 | 2.3 ± 0.2 | 3.3 ± 0.3 | 3 to 7 | 12 to 18 |
| | 8 always | 4.7 ± 0.3 | 14.2 ± 0.8 | 2.8 ± 0.2 | 4.3 ± 0.3 | | |
| | the set | 4.8 ± 0.3 | 14.5 ± 0.8 | 2.8 ± 0.2 | 3.9 ± 0.3 | | |
| | the set, tilt apart | 3.5 ± 0.3 | 14.5 ± 0.8 | 2.9 ± 0.2 | 4.0 ± 0.3 | | |
| | 8 always, tilt apart | 3.5 ± 0.3 | 14.4 ± 0.8 | 3.0 ± 0.2 | 3.9 ± 0.3 | | |
| field batons: took two (%) | off | 18.2 ± 0.5 | 27.4 ± 1.0 | 12.9 ± 0.4 | 16.6 ± 0.5 | | |
| | 8 always | 19.4 ± 0.5 | 28.6 ± 1.0 | 13.0 ± 0.5 | 16.3 ± 0.5 | | |
| | the set | 19.9 ± 0.5 | 27.5 ± 1.0 | 12.9 ± 0.5 | 15.6 ± 0.5 | | |
| | the set, tilt apart | 16.4 ± 0.5 | 28.4 ± 1.0 | 13.2 ± 0.5 | 15.9 ± 0.5 | | |
| | 8 always, tilt apart | 16.3 ± 0.5 | 28.9 ± 1.0 | 12.8 ± 0.5 | 16.4 ± 0.5 | | |
| base kubbs from 8 m (%) | off | 26.8 ± 1.1 | 40.1 ± 1.3 | 24.7 ± 1.1 | 24.8 ± 1.1 | 19 to 27 | 39 to 48 |
| | 8 always | 23.7 ± 1.0 | 38.6 ± 1.2 | 25.6 ± 1.1 | 24.9 ± 1.1 | | |
| | the set | 23.2 ± 1.0 | 38.3 ± 1.2 | 25.6 ± 1.1 | 25.2 ± 1.1 | | |
| | the set, tilt apart | 20.5 ± 0.9 | 36.7 ± 1.2 | 25.0 ± 1.1 | 24.2 ± 1.1 | | |
| | 8 always, tilt apart | 21.0 ± 0.9 | 36.2 ± 1.2 | 24.8 ± 1.1 | 24.0 ± 1.1 | | |
| turns with field kubbs cleared (%) | off | 66.3 ± 1.3 | 90.9 ± 1.2 | 62.0 ± 1.4 | 65.4 ± 1.4 | 68 to 80 | 87 to 94 |
| | 8 always | 71.3 ± 1.2 | 94.1 ± 1.0 | 64.3 ± 1.4 | 67.5 ± 1.4 | | |
| | the set | 72.1 ± 1.2 | 94.7 ± 0.9 | 62.4 ± 1.4 | 65.2 ± 1.4 | | |
| | the set, tilt apart | 73.4 ± 1.3 | 94.4 ± 0.9 | 63.0 ± 1.4 | 68.7 ± 1.4 | | |
| | 8 always, tilt apart | 73.9 ± 1.3 | 94.1 ± 1.0 | 62.9 ± 1.4 | 66.3 ± 1.4 | | |
| turns a game | off | 19.3 ± 1.2 | 9.04 ± 0.51 | 17.7 ± 1.0 | 16.4 ± 1.0 | | |
| | 8 always | 18.7 ± 1.0 | 8.75 ± 0.39 | 16.3 ± 1.0 | 16.0 ± 0.9 | | |
| | the set | 18.9 ± 1.0 | 8.97 ± 0.43 | 17.0 ± 1.0 | 16.4 ± 0.9 | | |
| | the set, tilt apart | 16.0 ± 0.9 | 9.01 ± 0.37 | 16.5 ± 1.0 | 15.3 ± 0.9 | | |
| | 8 always, tilt apart | 16.0 ± 0.9 | 9.06 ± 0.38 | 17.3 ± 1.0 | 16.1 ± 1.0 | | |
| a touched kubb stood (%) | off | 22.2 ± 0.8 | 17.2 ± 1.1 | 6.1 ± 0.4 | 6.3 ± 0.4 | | |
| | 8 always | 19.2 ± 0.7 | 15.3 ± 1.0 | 5.5 ± 0.4 | 5.4 ± 0.4 | | |
| | the set | 18.8 ± 0.7 | 14.6 ± 1.0 | 5.6 ± 0.4 | 5.6 ± 0.4 | | |
| | the set, tilt apart | 14.0 ± 0.6 | 12.8 ± 0.9 | 5.4 ± 0.4 | 5.3 ± 0.4 | | |
| | 8 always, tilt apart | 14.1 ± 0.6 | 13.6 ± 0.9 | 5.6 ± 0.4 | 5.4 ± 0.4 | | |

The set and 8 always agree on every row within its interval, with the tilt apart or not: the
speed lever costs nothing the Gym sees. Two rows sit outside the real ranges with either:
pro's base kubbs from 8 m (38.3, 36.7 with the tilt apart, against 39 to 48: the islands
take 2 points, the tilt apart 1.5 more) and pro's cleared turns a few tenths over the top
(94.7). Both are the levels' calibration (the plan's nerves), for the switch-on.

**What it gives up, and what is still too dear.** Against 8 always the set gives up nothing
measured (the 2 cm column 3 points, inside its noise; 2 more realistic fuzz failures in a
thousand on grass and snow). It costs a quarter to a half of 8 always where pieces touch and
the same where they do not. It is still 3 to 6 times off's cost where pieces touch: on a
phone's browser, by the estimate above, a release stall of a third of a second one throw in
ten and up to a second for a hit into a pile, against off's tenth of a second. That is not a
cost to switch on behind a synchronous release. What would close it, in the order to try:
(1) the session computes the throw in budgeted slices (`playback.advance` with a frame's
budget and `playback.pace`, as the neighbours do; session/, the clients' frame loop), so no
frame stalls and the dear frames at a touch play slower, as on the Playdate; (2) the narrow
phase once a step for the island, the substeps updating each contact's gap from the bodies'
motion (Box2D v3's soft step: today every substep runs the whole narrow phase, half of the
island's time); (3) the prism's separating-axis test in one piece's frame (the other half of
the pairs' time is its 35 axes). The prism test's working values were moved into locals here
(`prismAxis`, bit for bit the same: every pose of 87 pile and column cases at every step).

### The tipped hit (traced 2026-11-28)

With the islands on, a baton arriving lower end first, tipped 45 degrees from end on (the
attitude sweep's 135 degrees), into a touching column fells about one kubb where the set
before the islands felled 2.7 to 5.0. Traced and set against MuJoCo: **the new figure is the
right one.** In plain words: the baton's leading end meets the front kubb's face low, its rim
catches and the baton is thrown up and over the column, so most of its blow goes into
lifting and turning itself and into pressing the front kubb down into the turf, not along
the column. The old figure came from the defect the islands fixed: in one step of 1/240 s the
whole column took the blow as one block.

- **The trace** (`tools/arrivalprobe.lua --faithful --parts sweep --layouts col5 --speeds 8
  --trace 135:0`, with `--set world.islands=0` for before). The whole touch falls in one step
  either way. The baton leaves at 1.13 m/s along the throw and 3.10 up before, 1.45 and 3.18
  with the islands; the kubbs come out at 0.83 to 0.87 m/s every one before (the column as a
  block: the impulses 2.88, 1.61, 1.21, 0.81, 0.41 N s down the chain in the same step), and
  with the islands at 0.14 for the front kubb and 0.41 to 0.45 behind it, which the turf and
  the faces' friction stop within 0.1 s. The difference is the baton's contact with the front
  kubb (2.88 N s before, 1.81 with the islands) and what passes from kubb to kubb inside the
  step; the turf takes about 1.2 N s along the throw in both MuJoCo and ours with the islands
  (the baton's push down on the front kubb's face loads its footing).
- **MuJoCo's case** (`tools/mjref` `--cases tipped`: the sweep's launch into the column of
  five, attitudes 90 to 150, 6, 8 and 10 m/s, 12 phases each; MuJoCo 4.0.1 given the same
  pieces, a cylinder for the flat end and octagonal-prism meshes; kubbs felled of 60):

  | attitude, 8 m/s | ours, islands off | ours, the set | MuJoCo (ref, dt2, stiff, soft, hard) |
  | --- | --- | --- | --- |
  | 90 (end on) | 60 | 51 | 60 every variant |
  | 105 | 57 | 37 | 60 every variant |
  | 120 | 60 | 39 | 33 to 52 |
  | 135 | 41 | 12 | 0 to 16 |
  | 150 | 5 | 11 | 0 |

  At 135 degrees MuJoCo's baton leaves at 1.25 to 1.29 m/s along and 3.39 to 3.54 up, turning
  34.6 rad/s (ours with the islands 1.31, 3.15, 34.8; before 1.11, 3.12, 32.5), and its kubbs
  at 0.32 to 0.55 m/s front to back (ours 0.14 to 0.46; before 0.66 to 0.78). At 10 m/s
  MuJoCo fells 12 to 38 of 60 at 135 degrees, ours 16 (before 60). Nothing to fix in the
  engine: `test_islands` pins the 135-degree row (0 to 24 of 60).
- **What is still off** (no fix here): at 105 degrees (nearly end on) ours fells 37 of 60
  against MuJoCo's 60. That is the seated base, which MuJoCo has no turf for: with
  `world.tune.seatHold` 0 ours fells 60 of 60 there (and 23 at 135). At 150 degrees ours
  fells one a throw where MuJoCo fells none. At 6 m/s, 105 degrees, ours 12 of 60 against
  39 to 58 either way (islands or not): the grazes' family (rigid against compliant).

### What to switch on, and in what order

1. First, the session's release: the throw computed in budgeted slices
   (`playback.advance` and `playback.pace`) instead of whole (`playback.finish`), or the
   physics another two to three times cheaper where pieces touch ("The cost where it runs":
   the narrow phase once a step for the island). Until one of them lands, the set costs a
   phone's browser a release stall of about a third of a second one throw in ten and up to
   a second for a hit into a pile.
2. Then the weights, the flat end (eight points, `rimExact`), the seated base, the bevels
   with the prism sweep and the islands with their substeps by speed (`islandSub` 0.5),
   together, as `tune/faithful.lua` has them, on the web and the iPhone only
   (`tune/pointer.lua`'s apply, with tune/faithfulplan.lua's after it), with a minor
   version and `make golden`. Measured above: the piles inside MuJoCo's band but for the
   pile of seven (4 points under), the touching column 5 points under it, the fuzz's
   failures a half to a quarter of off's on every surface, the grazes' dependence on the
   step's phase 1.5 to 2.0% against off's 4.0, the Gym's computer rows in the real ranges
   but pro's base kubbs from 8 m (38.3 against 39; 36.7 with the tilt apart) and pro's
   cleared turns (94.7 against 94): the levels' calibration, measured in that pull request.
3. Open, none of them blocking the switch itself: the column of six 2 mm apart (the faces'
   friction, 0.18's second cause), the seated base against MuJoCo's turf-less pieces (a
   baton tipped 15 degrees into a touching column: ours 37 of 60, MuJoCo 60), the graze
   family (rigid against compliant). The tipped hit at 45 degrees is settled ("The tipped
   hit"), and the plan's clean throw fells a lone kubb from 1 to 8 m every time with the set
   (docs/notes/throw.md "The aim with the real pieces").

### 1.7.0: switched on (2026-11-28)

**What is on, and where.** `tune/pointer.lua`'s apply runs `tw.tune.faithful.apply()` and
then `tw.tune.faithfulplan.apply()`; `tune/touch.lua` takes that apply, so the web and the
iPhone play the set, hash for hash. `world.tune.atTouch` stays off. tune/faithfulplan.lua also
carries the computer's hand on these pieces (docs/notes/computer-player.md "The hand on the real
pieces (1.7.0)"). Nothing under `core/` changed, so the Playdate, which vendors `core/` alone
and applies no tune, keeps every switch off. `make golden` at 1.7.0 (29 matches, 1,162
actions); `make slices-all` gives every hash and recording of all of them sliced as unsliced
(one step a slice, a zero budget and random budgets).

**The core's defaults are unchanged** (what the Playdate plays): `tools/physdump.lua --games
2`, `tools/physmatch.lua --n 6 --seed 1` and `--n 4 --rules kid --level kid` (each now with
`--core`) give byte-identical output to the commit this was built on (sha256 of the three
together `5d39c2b965ec07ab...` before and after), `tests/fixtures/cpu/choose.txt` is unchanged,
the Gym's computer rows with `--core` are 1.7.0's to the digit, and `make fuzz-check`'s `--core`
counts are 1.7.0's to the throw. `tests/lua/test_coredefaults.lua` pins the switches off and the
core's hand in the core's own Lua state; `tests/lua/session/test_faithfulon.lua` pins the set
and the hand under the pointer tune.

**What every tool measures.** Since the tune applies the set, every tool that loads the core
by itself applies the same two files first (`tools/pieces.lua`): the probes, physfuzz,
physmatch, clusters, columnprobe, grazeprobe, impactbench, tools/mjref and the Gym's workers;
`--core` measures the Playdate's pieces. Tools that go through the session (trustcheck,
slicebench, the golden and slices drivers, the session tests) get it from `useTune`.
`make fuzz-check`, `make games` and the strength gate run both.

**The cost** (wasmoon 1.16.0 under Node, an Apple M4 Pro, the web's Lua):

- whole throws (`node tools/impactbench.mjs --reps 4 --jitter 4`, mean / worst ms, the core's
  pieces then the set): lone flight 2.9 / 3.6 -> 5.1 / 6.9; 8 m at a base kubb 5.8 / 6.4 -> 15.5
  / 17.2; cluster from 5 m 14.0 / 15.8 -> 84.5 / 142.0; cluster from 1 m 15.1 / 16.9 -> 125.9 /
  172.2; drive from 1.5 m 18.4 / 23.3 -> 106.0 / 176.4; a column of six struck 60.4 / 63.9 ->
  169.6 / 177.0; a pile of seven struck 81.6 / 84.4 -> 303.8 / 321.3. The dearest four steps (a
  60 Hz frame) at most 5.2 -> 37.4 ms (the pile).
- sliced (`node tools/slicebench.mjs`): the longest slice at a 4 ms budget is 4.0 to 4.7 ms
  wherever pieces do not pile (5.9 for the match's field hit), and 9.6 to 10.8 ms for a struck column or pile, where one step
  alone costs about 10 ms (at a 2 ms budget the longest slice is 10.6 ms, one step: the worst
  single step measured). Through the session, two computer matches (47 throws): the release
  call computed whole takes 12.2 ms at the median and 45.2 at the worst; sliced at 4 ms every
  call is at most 5.97 ms (99th 5.21), none over the budget by 2 ms, for 10% more time in all;
  at 2 ms, 4.96 at most. The computation stays ahead of the picture except where a throw
  starts at the strike (col6, pile7: no flight to get ahead in) and, on the phone estimate
  (a third of the steps a slice), the drive at 2 ms.

**The live check** (`lua5.4 tools/trustcheck.lua`): every throw of the golden corpus (891 of
the computer's, 144 of a person's, 7 batons to go) and 343 of the recorded hand at x2, x1 and
x0.5 against the club computer pass; none refused; the computer's check 1.47 ms mean, 2.70 at
most, natively. (One of the recorded hand's newcomer throws was refused at first, "the
backswing is outside what the swing records": the Gym's human thrower could draw a backswing
short of `swing.tune.startBackDeg`, which no swing records. Fixed in the tool, tools/gym/human.lua;
the check is right.)

**Fixed on the way** (the set's matches reach places the core's did not): `names.check` refused
an honest snapshot with a kubb lying on another (`pose.onTop`, a piece's id; session/namecheck.lua
now allows it), and the neighbours' step budget could be passed by one unit when a pitch that
had waited was resumed after others had spent the call's budget (session/neighbours.lua: the
unit is held to what is left again). Three session tests that need a match to reach a place
(a punishment kubb, a crowded raise) take new seeds.

**Against MuJoCo** (`make mjref` with the set, the default since 1.7.0, and `MJARGS=--core`;
1,129 cases, `tools/mjref/headline.py`; ours, then MuJoCo's band over its variants; MuJoCo is
given the same pieces each time, so its band moves too):

| row | the core's pieces | the set |
| --- | --- | --- |
| a baton landing at 0 to 60 degrees, grass: speed kept | 0.486 / 0.405 to 0.411 | 0.488 / 0.427 to 0.471 |
| the same: run on (m) | 1.13 / 1.22 to 1.24 | 1.14 / 1.32 to 1.94 |
| an end-first landing, grass: run on (m) | 4.42 / 3.57 to 3.98 | 4.05 / 2.52 to 3.01 |
| broadside on a standing kubb: the baton's rebound | 0.221 / 0.180 to 0.205 | 0.254 / 0.218 to 0.237 |
| Tyler's end-on case: kubb travel (m) | 0.337 / 0.306 to 0.340 | 0.294 / 0.323 to 0.349 |
| dominoes: the second kubb toppled | 0.194 / 0.222 to 0.250 | 0.181 / 0.222 to 0.236 |
| tip threshold J, grass, 2 cm up | 0.435 / 0.345 | 0.373 / 0.345 |
| tip threshold J, snow, 4 cm / 6 cm up | 0.320 / 0.296, 0.745 / 0.639 | 0.373 / 0.296, 0.869 / 0.690 |

Nearer MuJoCo with the set: the landing's speed kept, the end-first run on, the grass tip at 2
cm. Further: the run on after a flat landing, Tyler's end-on travel (in MuJoCo's band on the
core's pieces, 3 cm under it with the set), the broadside rebound and the snow tips (the seated
base holds a kubb that MuJoCo's turf-less pieces tip: open item 3 above). None of these rows is
a gate, and none decides the switch-on; they are recorded for the open items.

## The pitch (1.8.0; built switched off, on for the web and the iPhone)

The owner played 1.7.0 on a phone: "everything is too perfect… every kubb thrown lands
perfect", and "don't forget the randomness of the pitch too". Then (2026-11-29): "stop
making rules about physics and object behavior. That needs to be driven by the math. When we
make these rules it makes the game feel fake." So 1.8.0 makes the ground a place the
ordinary mechanics meet, and takes the catch rule away where the ground is on.

`world.tune.ground` (0 in the core, so the Playdate keeps the plane and its stand-ins; 1 in
tune/faithful.lua, so the web and the iPhone stand on the pitch) and `world.tune.deadLanding`
(1 in the core, 0 in tune/faithful.lua).

### The model: true geometry and material, through the ordinary contact

- **Shape: a height field the bodies contact.** core/ground builds, from a seed, a height
  h(x, y) over the pitch and a margin round it (-3.5 .. 3.5 by -3.5 .. 11.5 m): a fall in one
  direction across the whole pitch (a plane), plus smooth bumps (value noise with the
  quintic fade, two octaves: `scale` and `fineScale`, `relief` high). Heights are kept on a
  0.1 m grid. The solver differentiates the bilinear height it actually contacts. At a
  grid line the adjacent patches can have different slopes. The cell selected in the
  fixed pitch frame supplies the tangent for either thrower. Past an edge the height
  stays constant in the direction across that edge. core/collide's `groundField`
  meets every point of a body (a box's 8 corners, a bevelled box's 16 vertices, a baton's end
  spheres or its rims) with the ground under that point: its separation is its distance from
  the ground's tangent plane there, along the ground's own normal n = (-h_x, -h_y, 1)/|..|.
  A rim baton's end takes the normal under its end's centre for all its points (one
  manifold, as on the plane). The world solves these as contacts with a static body (kind 4):
  normal, two tangents from n, Coulomb friction in that tangent plane, restitution along n,
  warm started from the step before (the friction carried as the ground's x and y and put
  back on the new tangents). Nothing is tilted for a step and nothing is drawn per throw:
  the bounce, roll, slide and rest come from where the ground is and which way it faces.
- **Why geometry, not a tilted normal on the plane.** The brief offered either; the owner's
  direction ruled out shortcuts. Geometry is also what a client can draw the pieces on, and a
  piece at rest on it is at rest by the same contact that holds it on the plane (Coulomb's
  cone about the true normal), so a gentle fall holds a kubb and a steep one slides it with
  no rule (tests/lua/test_pitchground.lua).
- **Material: smooth patches through the same contact.** Two fields in -1 .. 1 on a 0.25 m
  grid: hardness (compacted, dry: hard; watered, loose: soft) and the turf's thickness. A new
  ground contact takes, where it touches, friction mu (1 + muVar thick), restitution e (1 +
  eVar hard) and a yield factor (1 - digVar hard) on the surface's dig and bite; a lying
  piece's blades' drag is drag (1 + dragVar thick) where it lies. The variations are the
  surface's (`world.surfaces[...].field`), times the scene's `patch`. They replace the
  texture's hashed cells (each 0.25 m cell its own percentages, re-rolled every throw from
  the throw's own numbers), which is gone where the ground is on.
- **The seat.** A kubb (or the king) set down plumb stands with its base along the ground's
  normal under it, at the height where its lowest point meets the ground (`world.seat` with
  the pitch, `world.restZ`): geometry, in place of the lean drawn from a hash of its
  position. The session's items (what a client draws between throws) are placed the same
  way, so nothing jumps when a throw's world is built; `match.settleStanding` measures a
  standing kubb's tilt and gap from the ground under it.
- **Sleep.** On the plane a box held by the ground sleeps only on a face (`boxFlat`). On the
  pitch no face lies level, nor along the ground under its centre alone (a bump's curve turns
  the ground by more than flatTol across a lying kubb), so the test is what holds a box up:
  three or more of its points within flatTol of the ground under them, its centre of mass over
  a triangle of them (`supported`).
- **The stakes** stand their height above the ground where each is driven (`world.addStakes`).
- **Practice** that changes its surface changes its pitch, and its pieces are set on the new
  ground (`throw.resettle`).
- **One pitch a match** (docs/SESSION.md "The pitch"): `mix(seed, 21, 0)`, the scene's shape,
  the surface's material; the same for both sides (side B's world reads it turned the half
  turn, core/frame), every throw, restore, replay and rebuild; cached by seed. The neighbouring
  pitches of the Tournament play on the plane.
- **Cost of building one:** 10,721 height nodes (71 by 151) and 1,769 material nodes (29 by 61), built once a match (cached).

Beach also searches the downward faces of a kubb or king. The remaining possible
supports of a convex face on bilinear terrain are local maxima along the wood's edges and
terrain knots inside the projected face. The solver keeps distinct peaks and ridge ends.
At a crease the solver prefers a normal shared by the terrain and wood. A secondary wood
edge still has its ordinary nonpenetration constraint against the terrain when its tangent
cannot support the entire piece. Keeping both ends of the contact span allows the solver to
share the weight as the piece rocks. Positive gaps use the ordinary speculative bound.
Where two grid lines meet a wood edge, adjoining cells can separate in different directions.
The solver retains an edge row there only if it has a common supporting normal.
Previous impulses follow the same wood and terrain features. Placement uses the greatest vertical
overlap from this same manifold. Coarse tile bounds skip faces and edges that cannot
have an extremum, and the solver reads the 2 cm cells only in the trail area.

Run `lua5.4 tools/terrainwitness.lua 256 200 25000` for an independent comparison.
On Beach match seed 1038 the whole base seats b4 0.13350 mm higher than a vertex
check. At the third print's lip the difference reaches 2.60631 mm for a kubb on its side.
The final argument compares seated pieces to an exhaustive polygon-clipping search on
terrain seed 1038, pose seed 2127, in both frames. Of 25,000 placements, 4,328 needed a
point between the vertices. The largest residual was below 3e-16 m on desktop Lua.
`tests/lua/session/test_beachsupport.lua` checks the load carried at the crest,
ridge endpoints, cache ownership and moving boxes through their final rest. For a complete
Wasmoon match, run `node tools/terrainrest.mjs 1038 A`; it verifies one recording per accepted
throw and reports any bodies still awake when a throw reaches the time cap. Seeds 91 and 1038
exercise the footprint lip and the long match with either first side.

### The numbers and their basis

| scene | fall (slope) | relief (m) | bump scale (m) | patch share | patch scale (m) |
| --- | --- | --- | --- | --- | --- |
| Tournament (grass) | 0.005 (1 in 200) | 0.005 | 1.5 | 0.5 | 2 |
| Park (grass) | 0.01 (1 in 100) | 0.012 | 1.2 | 1 | 1.5 |
| Camping (grass) | 0.02 (1 in 50) | 0.025 | 1.0 | 1.3 | 1.2 |
| Beach (sand) | 0.015 | 0.015 | 0.9 | 1 | 1.2 |
| Minnesota (snow) | 0.01 | 0.012 | 1.0 | 1 | 1.2 |
| Techno (grid) | 0 | 0 | | 0 | |

| surface | muVar | eVar | digVar | dragVar |
| --- | --- | --- | --- | --- |
| grass | 0.15 | 0.3 | 0.4 | 0.4 |
| sand | 0.1 | 0.3 | 0.5 | 0.3 |
| snow | 0.3 | 0.3 | 0.5 | 0.3 |
| grid | 0 | 0 | 0 | 0 |

Basis (verified sources first, then estimates, said as such):

- **Falls.** Sports pitches are built to drain with a slight gradient in one direction only
  (sportscotland, natural turf datasheet 103). The figures 1 in 200 (a prepared tournament
  field) to 1 in 100 (a park lawn) are the usual drainage falls of built and maintained turf
  (an estimate from common construction practice; not read from a standard here), and 1 in
  50 for an unbuilt campsite clearing (an estimate). Beach and snow: estimates.
- **Relief.** FIFA's natural pitch rating system grades surface evenness in bands of 10, 20
  and 30 mm (FIFA, Natural pitch rating system, 2022, its evenness rows; the bands as
  extracted from the document, whose method we did not read in full). Tournament's 5 mm is a
  pitch better than the first band, Park's 12 mm about it, Camping's 25 mm in the third:
  `relief` is the noise's amplitude, so the deviations under a straightedge are of that size
  (estimates against those bands, not measured with a straightedge).
- **Hardness and restitution.** Natural turf's Clegg hardness ranges from under 100 Gmax on
  maintained fields to over 250 on dry, compacted ones (Penn State Center for Sports Surface
  Research, surface hardness guide), so a field's patches differ by a factor of two and
  more; a baseball's restitution on natural turf measured 0.38 and 0.48 in two Penn State
  studies (Pennbounce), about ±12% between conditions. eVar 0.3 and digVar 0.4 on grass are
  estimates within that spread. muVar and dragVar (thick and thin turf) and every number for
  sand and snow are estimates.
- **Not chosen for an outcome.** None of these was tuned to a landing rate or a spread;
  those are below, measured.

### What the model expresses, and what it does not

A surface is a shape (the scene's `ground`), a material (the surface's mu, e, dig, bite,
roll, drag and the `field` variations) and the ordinary contact. An invented surface (glass,
"slightly magnetic") is other numbers through the same mechanics: a perfectly flat, hard,
slick floor needs only parameters. What it cannot express yet is **a force a surface exerts
on bodies near it** (an attraction to the floor, a field that pushes pieces to its lines).
Adding one is: a `force` law in the surface's description, a function of a body's height
above the ground (from ground.at) and its velocity, evaluated in world.step's forces stage
for every awake body (gravity's place), added to its velocity as gravity is (and to the lone
step's free flight, whose ground test would need the force's reach as its margin); the
recording, the slices and the determinism carry it unchanged since it is a function of state.
Its cost is one ground read a body a step. Not built in 1.8.0; Techno stays flat, hard and
slick.

### The stand-ins that remain (rules where mechanics belong)

Replaced in 1.8.0 where the ground is on: the catch (`deadLanding`), the texture's hashed
cells, the bump's one-step normal tilt, the seat's hashed lean. Left, each with what would
replace it (none is new):

- **The dig** (world.lua, the ground contact's "a new contact: how steeply and how fast",
  surf.dig, digSpeed, digRamp, digLever, digTime): a steep, fast arrival multiplies its
  friction by (1 + dig), takes its bounce by (1 - dig) and gives the body a rolling lever that
  fades. A stand-in for turf that yields. Mechanically: a plastic, compliant ground, its
  surface pushed down under a contact whose pressure passes the soil's bearing strength (a
  crater that stays), the embedded part held sideways by the soil in front of it (passive
  earth pressure). That is the mechanism that holds a drilled kubb's nose; without it a rigid
  kubb on rigid ground skids on (below).
- **The bite** (surf.bite, biteTime): an edge's extra friction while it is down. The same
  replacement as the dig.
- **The blades' drag and grip** (texture drag, grip below gripSpeed): a lying piece loses a
  share of its speed a second, and much more below gripSpeed "so it stops instead of
  creeping"; the grid's grip 60 a second is its "magnet". Mechanically: rolling and sliding
  resistance from the turf's deformation (a lever growing with sinkage) and, for the
  magnet, a force law (above).
- **The grid's hold** on a standing kubb's rocking (texture hold): a rate taken off its turn.
  Mechanically: the floor's restitution and friction alone, or a force law.
- **Snow's plough** (footMu, footSpeed, plough): a resistance at a sliding foot growing with
  the distance slid. Mechanically: the snow's deformation in front of the piece (as the dig).
- **The seat's hold** (tune.seatHold: seatMu more friction at a raised kubb's base until it
  has slid seatSlide or lifted seatLift): mechanically, a base pressed into the ground's
  surface (a socket in the height field, its walls contacts).
- **The restitution threshold** (restitutionSpeed 0.4 m/s: a slower impact does not bounce):
  the usual solver guard against jitter; mechanically, a restitution that falls with impact
  speed.
- **kubbSpinHold**: the share of the plug that works on a lying kubb's roll; goes with the dig.
- **Sleep** (sleepLin, sleepAng, sleepTime) and flatTol, maxTime: the solver's rest, not a
  claim about the pieces.
- **The leaner rule** (body.wouldFall at sleep): a kubb at rest propped on another counts as
  down if it would fall without the prop: a scoring call, not a force.

### What it did (2026-11-29, desktop Lua 5.4)

The inkast: `lua5.4 tools/meterprobe.lua --parts drill --n 400 --scene <id> --surface <s>`
(seed 1; 400 throws a row spread over 20 of the scene's pitches, seeds 1000 to 1019; the
basket's spot 1.90, 4.75 m, one tap of spin). "stop": came to rest within a kubb's length
(0.15 m) of where it first touched, whatever stopped it; "spread": the rests' rms distance from
their own mean. Before is 1.7.0 (origin/main 35972c9), the web's pieces, `--surface`.

| scene | steady in the bars: stop | spread | median from the spot | club computer: stop | pro: stop |
| --- | --- | --- | --- | --- | --- |
| 1.7.0 grass (caught by rule 98%) | 98% | 13 cm | 10 cm | 81% | 99% |
| 1.7.0 sand | 98% | 12 cm | 10 cm | 82% | 100% |
| 1.7.0 snow | 96% | 20 cm | 10 cm | 70% | 98% |
| 1.7.0 grid | 99% | 11 cm | 10 cm | 78% | 100% |
| Tournament | 14% | 28 cm | 32 cm | 26% | 13% |
| Park | 14% | 27 cm | 31 cm | 24% | 13% |
| Camping | 16% | 28 cm | 32 cm | 26% | 12% |
| Beach | 35% | 23 cm | 23 cm | 34% | 36% |
| Minnesota | 30% | 27 cm | 28 cm | 25% | 22% |
| Techno | 26% | 24 cm | 25 cm | 31% | 23% |
| the plane, no catch (`--set world.tune.ground=0`) | 13% | 27 cm | 31 cm | 26% | 13% |
| Park's pitch with the catch (`--set world.tune.deadLanding=1`) | 98% | 13 cm | 10 cm | 79% | 99% |
| Camping's pitch with the catch | 98% | 13 cm | 9 cm | 80% | 99% |
| the core (`--core`, the Playdate), unchanged | 95% | 16 cm | 10 cm | 70% | 97% |

So the pitch's shape and patches, at the sizes real turf has, move an inkast's rest by little
(with the catch the spread is 13 cm on the plane and on Camping's rough pitch alike), and taking
the catch away moves it most: on rigid ground a drilled kubb that lands nose first is not held.
Traced (a dead-centre steady drill, Park, seed 0's pitch): it touches with its nose 53 degrees
down and spinning at 30 rad/s, and leaves the touch at 1.8 m/s forward and 0.8 m/s up: it
pivots on its nose and is thrown up and on (its centre rises 1.8 cm after the touch), and
comes to rest 43 cm on, where the catch stopped it within 6 cm. The dig (the
plane's and the pitch's alike) takes friction and bounce at that contact but cannot hold the
nose in the ground: the turf's give, which is what holds a real drill, is not in the model
("The stand-ins that remain": a plastic, compliant ground is the replacement). The aim and the
computer still plan for the catch (drill.lua's slide and roll tables), so they land about 30 cm
long of the spot; neither is taught the new landing here.

The Gym's difficulty figures (`node tools/gym.mjs versus ... --n 300 --seed 1 --probe 0`,
grass, turn limit 40, the person's score paired by seed, 95%; each match on a pitch of its own
from its match seed, as the session plays one): the recorded people (hand x1) against club
40.8% (36.8 to 44.7) before, 45.0% (40.9 to 49.1) after; a newcomer (hand x2) against beginner
62.2% (58.4 to 66.0) before, 63.0% (59.3 to 66.7) after; a child (hand x3, Kid rules) against
the Kid computer 88.3% (85.7 to 91.0) before, 90.5% (88.2 to 92.8) after (a child has fun).
(Measured at 5b08e29, before the stakes stood on the pitch; at 6057124 the people against club
read 45.6%, 41.5 to 49.7.) The people against club moved about 4 to 5 points, past "a few": the computer's inkast and the
person's both lose the catch, and the computer leaned on it more (its drilled kubbs stopped
81% of the time at club, now 26%). No level is retuned here; that is the owner's call. A
lone kubb at 1 to 8 m (`lua5.4 tools/aimprobe.lua --n 100`): hits 66% at club and 83% at pro
after against 66% and 82% before, the kid 51% (53%), beginner 44% (46%): the pitch moves a
baton's hit by little. The live check (`lua5.4 tools/trustcheck.lua`): no honest throw
refused, before or after, over the golden corpus and the recorded hand.

The cost (wasmoon 1.16 under Node; `node tools/impactbench.mjs` and `node tools/slicebench.mjs`,
1.7.0 and 1.8.0 each on the same machine, one after the other):

| throw (impactbench) | 1.7.0 ms/step | 1.8.0 ms/step | 1.7.0 whole throw ms | 1.8.0 whole throw ms |
| --- | --- | --- | --- | --- |
| lone flight | 0.017 | 0.015 | 6.3 | 5.6 |
| cluster 5 m | 0.092 | 0.486 | 36.6 | 143.9 |
| cluster 1 m | 0.190 | 0.287 | 53.1 | 91.1 |
| drive 1.5 m | 0.289 | 0.255 | 86.7 | 70.6 |
| 8 m base | 0.029 | 0.036 | 15.9 | 20.6 |
| bench | 0.163 | 0.284 | 69.8 | 125.8 |
| column of six struck | 0.487 | 1.604 | 167.6 | 420.3 |
| pile of seven struck | 1.084 | 1.794 | 305.5 | 568.7 |
| match hit | 0.071 | 0.113 | 26.6 | 50.8 |
| match drill | 0.019 | 0.107 | 10.6 | 64.3 |

Every ground contact is now the general contact (its own normal and tangents, 3 by 3 terms
where the plane's skipped the zeros) with a height and material read at its point, and a
drilled kubb that is not caught tumbles on with its neighbours in the islands' substeps (the
drill's 11 to 64 ms). Sliced, the frames stay in budget: the session's sliced throws' longest
call at a 4 ms budget 6.2 ms (5.5 before), at 8 ms 8.8 (9.1), hash for hash the unsliced
throws; the session's unsliced release call median 11.6 ms, worst 44.4 (12.4 and 44.8 before,
over each version's own 2 computer matches). Building a pitch: about 10 ms natively, once a
match (cached). A whole-throw computation (a client that does not slice, or a check) roughly
doubles where pieces touch; not reduced here.

## Turf instrument comparisons

The rooted-turf field measurements, guided impact controls and reproduction commands are in [Measuring the give of rooted turf](turf-instruments.md).

### Beach craters and rims

The shared pointer and touch physics enable `sandCraters` on Beach. The
normal impulse and incident speed estimate how much work an impact loses.
Contacts below the bounce threshold support the wood without excavating
the rim as it settles. The granular resistance uses
Katsuragi and Durian's measured scaling and their dry beach sand's bulk
density and angle of repose (1,510 kg/m³ and 36°, Table II and Eq. 8).
The square kubb, the area attributed to each support point and the mean
squared penetration speed are approximations. [Drag force scaling for
penetration into granular media](https://doi.org/10.1103/PhysRevE.87.052208)

The contact excavates a volume from the pitch's 10 cm grid. Four adjoining
samples receive the same volume in a rim. Each sample can surrender up to
22 mm of loose sand. The available layer and the rim shape
are assumptions. Repeated excavation cannot draw more from an exhausted
sample. A match snapshot stores only the excavated quantities. The renderer
and the wood both read the resulting height. The impact solver handles the immediate
bounce and tangential impulse.

The sand support test runs after a box is slow and loaded. It checks that the
terrain supports the centre of mass within the solver's 0.5 mm positional
resolution. Two opposite sites can support a nearly motionless box balanced
along a ridge. After the impact plug fades, the loaded sand applies a rolling
resistance with a 2 mm lever, the vertical resolution of its permanent marks.
The ordinary sleep limits, quiet interval and deadline still apply.

While the loaded box settles, at least two short steps resolve the changing
support. A stored sand
impulse can shrink with a shorter step and cannot grow with a longer one.
Only worlds with the excavated sand use these changes.

The targeted regressions in `tests/node/session.test.mjs` follow five named
inkasts to natural rest in both pitch frames at 240, 480 and 960 Hz.
The 4,032-launch reference grid reaches natural rest at 240 and 480 Hz.
Run `node tools/courtaim.mjs beach` and `node tools/courtaim.mjs beach --hz=480`.
In 160 held-out marker throws on pitch seeds 1100–1119,
`node tools/courtaim.mjs check beach` measures 0.19 m median and 0.46 m p90
after the existing aim adjustment. Before persistent sand those figures
were 0.20 m and 0.48 m under Wasmoon.
