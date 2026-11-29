# Reference engine

Subsystem notes moved out of `AGENTS.md` (2026-11-17). The hard rules are also in
`AGENTS.md`; this file keeps the detail and the history. Paths are from the repo root.

## Reference engine

`make mjref` (`tools/mjref/`, 2026-11-16) runs the same throws through `core/world` and
through MuJoCo, a general rigid-body engine. Where the two disagree, our collision model is
the first suspect. The comparison checks mechanics, not materials: both engines get the
game's own sizes, masses, inertias, friction, bounce and rolling resistance. The report
goes to `build/mjref/report.md`, with every number in `report.json`.

- Setup: any Python 3 with `mujoco` and `numpy`. Create a venv anywhere
  (`python3 -m venv <dir>`, then `<dir>/bin/pip install mujoco numpy`), then
  `make mjref MJPY=<dir>/bin/python`. `MJPY` defaults to `python3`.
- MuJoCo 4.0.1 (Python 3.12, 2026-11-28; the figures below were made with an earlier
  MuJoCo) reproduces the reference side as recorded: the calibrated damping ratios 0.838
  (e 0.15), 0.402 (pairE) and 1.38 to 1.41 (e 0.02 to 0.03); grass drops 0.148 / 0.146 /
  0.154 at 1 / 2 / 4 m/s; the tip thresholds exactly (grass at 2 cm 0.345 N s, at 4 cm
  0.296; snow at 4 cm 0.296, at 6 cm 0.639); a landing at 0 to 60 degrees keeps 0.405 to
  0.411 of its ground speed (0.41), an end-first landing runs on 3.57 to 3.98 m (3.5 to
  3.9), a broadside baton's rebound 0.180 to 0.205 (0.19); and the kubb-on-kubb columns of
  docs/notes/physics.md "A blow down a column" to the kubb: the column of six struck by a
  baton touching 47 / 47 / 56 / 51 / 49% and 2 mm apart 51 / 43 / 32 / 61 / 38% (ref / dt2 /
  stiff / soft / hard), the fence of four 33% in all five. The full run is 1,129 cases in
  about 3.5 minutes on a 14-core Mac, the column set with `hard` about 20 minutes. Q16's
  "line of three struck clean, 0.54 against 0.88 to 1.08" and "column of six 0.10 against
  0.62 to 0.74" came from a hand-made set of 1,337 cases that is not in the repository
  (commit 8427441); `tools/mjref/q16.py` reads the same rows from the column set.
- The real pieces (docs/notes/physics.md "The real pieces"): `--set mod.key=value` to
  `export.lua` and `ours.lua` (common.lua) runs both engines with a switch on, and
  `export.lua` gives MuJoCo the matching pieces: the weighed masses and inertias, a
  cylinder for a baton's flat end (its rim sharp: MuJoCo has no rounded cylinder), an
  octagonal-prism mesh for a bevelled kubb or king, with `multiccd` on so a cylinder or a
  mesh meets a box at several points. `tools/mjref/headline.py <dir>` prints a run's
  headline rows; `tools/mjref/one.lua <case id>` steps one case in ours.
  - The faithful set's switches that MuJoCo has no counterpart for need none:
    `collide.prismSweep` and `world.islands` change only how ours solves (the axis of a
    speculative contact, the step of an island), so export.lua's MuJoCo side is the same
    with them on or off and one MuJoCo run serves both (`--set collide.prismSweep=1 --set
    world.islands=8` to `ours.lua` alone, into a copy of the folder with `mj.jsonl`
    linked). `world.seatHold` has no counterpart either: MuJoCo has no turf, so the seated
    base is in ours only and the columns' comparison carries it (with it off the touching
    column reads 0.40 against 0.46 with it).
  - Kubb on kubb with the faithful set, 2026-11-28 (MuJoCo 4.0.1, `--cases column`, the five
    variants: 1,761 cases in 49 minutes on a loaded 14-core Mac; ours 65 s, with the
    islands 460 s): the table in docs/notes/physics.md "The real pieces", "Kubb on kubb
    against MuJoCo". Inside MuJoCo's band: the line of three, the 2 x 3 block, the wedge,
    the pushed columns. Under it: the touching column by 4 points, the columns 5 mm and
    2 cm apart by 5 and 3, the pile of seven by 4, the fence by 4, the 2 mm column by 20.
- Runtime: 5 to 12 minutes on a 10-core Mac, depending on what else is running. Our engine takes 7 s for all 1063 cases in
  both modes. MuJoCo takes the rest: four solver variants at 9600 to 19200 Hz, spread over
  the cores, after about 50 s of restitution calibration.
- The pipeline:
  - `export.lua` writes `params.json` (from `body.kinds`, `world.tune`, `world.surfaces`,
    `flight.tune`, `drill.tune`, `collide.tune`) and `cases.json`.
  - `cases.lua` defines each scenario once, using the game's own launch code
    (`world.batonLaunchState`, `world.drillLaunchState`, `drill.solveAt`, `plan.tumbleFor`).
  - `ours.lua` runs every case through the `world` API, as the game does, headless. Each
    case runs in two modes. "mech" is the flat plane with dig and bite at zero; these are
    the mechanics MuJoCo can model, so this is the comparison. "game" is the surface as
    played (texture, dig, bite; ground seed 1), shown for context.
  - `mjsim.py` builds one MJCF model per case from `params.json` and runs it.
  - `compare.py` computes every metric from both engines' traces with one function, so
    the definitions cannot drift apart.
- Scenarios:
  - Drops: a kubb or a baton lying flat, landing at 1, 2 and 4 m/s on each surface.
  - Baton landings: phi 0 to 165 degrees (90 is end first). Each lands at 7 m/s forward and
    4.5 m/s down, tumbling at 6.5 rad/s, starting 2, 6 or 10 mm up. At 4.5 m/s a 240 Hz
    step covers 1.9 cm, so the three starts meet the ground at different points of a step.
  - Broadside strikes on a standing kubb (h 0.03 to 0.145 m × 2 to 10 m/s) and on the king.
  - Tyler's end-on case: a tumbling baton coming down 0.2, 0.3 or 0.4 m short of a kubb.
  - The tip threshold: a standing kubb struck by a blow J (8 percent grid) at h 0.02 to
    0.14 m, on grass and snow.
  - Dominoes: pairs and rows of three, gaps of 1 mm to 15 cm.
  - The clean drill to a mark 6 m out: lofts 30 and 47, 0 to 3 taps, nose 41/45/49
    degrees, on each surface.
  - Free flight against `flight.carry`.
  - Not in `make mjref`: the drive (0.16.0, `lua5.4 tools/mjref/export.lua <dir> --cases
    drive [--per 30]`, the same flag to `ours.lua`, then `mjsim.py` and `python3
    tools/mjref/drive.py <dir>`): the two group positions of
    `tests/fixtures/drive/positions.lua` thrown at a setting with a seeded jitter, and a
    column of three struck by an upright baton turning or not at 6 to 12 m/s. `drive.py`
    compares them as distributions (kubbs felled, two or more, the baton's rest) and the
    column by each kubb's peak energy and momentum. Results: docs/notes/throw.md "The force
    carried into a group".
  - Not in `make mjref` either: kubb on kubb (2026-11-22, `export.lua <dir> --cases
    column`, the same flag to `ours.lua`, then `mjsim.py <dir> --variants
    ref,dt2,stiff,soft,hard` and `python3 tools/mjref/column.py <dir> [--by] [--energy]
    [--only <layout>]`): the 276 columns and piles of `tests/fixtures/contact/columns.lua`
    (cases.lua `cases.column`), struck by a level baton or by the front kubb set moving with
    no baton. `column.py` prints kubbs toppled per layout and strike in both engines, each
    kubb's share and mean peak energy, front first. `chainlog.py <dir> <id> [--variant
    hard] [--z]` runs one case in MuJoCo and prints, per 1/240 s, each body's speed and
    turn and each pair's normal impulse, the print `lua5.4 tools/columnprobe.lua --trace
    <id>` gives for ours (the net impulse each contact leaves in a step, through
    `world.onContact`'s fifth argument; `--max` the largest any of the step's passes
    reached, which reads a pass's overshoot as a harder push). About 10 minutes with
    `hard` on a loaded 10-core Mac. Results: docs/notes/physics.md "A blow down a column".
    From 0.18 the case set has a lone kubb too (`col1`), struck as the columns are and by
    slower batons near where it stops falling (`C.lone`: 0.5 to 1.4 m/s); the baton's
    blow on its face is docs/notes/physics.md "The baton's blow".
- `--variants` (mjsim.py, 2026-11-22) picks the variants to run, among them `hard`, which
  the default run leaves out: dt 1/38400 s, timeconst 0.0005 s (MuJoCo wants the
  timeconst at least twice the step), toward the rigid contact our impulses model. Its
  calibrated bounces hold across speeds as the others' do: two kubbs face to face part at
  0.35 / 0.35 / 0.35 / 0.35 / 0.31 of their approach at 0.5 / 1 / 2 / 4 / 6 m/s (ref 0.34
  to 0.35, 0.29 at 6), the ground 0.14 to 0.15.
- Kubb on kubb, the comparison (2026-11-22; the table is in docs/notes/physics.md "A blow
  down a column"): a column pushed by its front kubb with no baton topples as many in both
  engines at every gap, and on the five piles of a throw-in ours fells as many or more
  (a fence of four across the throw 54% against 33% in every variant). A column of six
  struck by a baton is the one case outside the band: ours 12 to 24% at the four gaps
  against 27 to 61%, and the stiffest contact (`hard`, 31 to 49%) does not come nearer
  ours. Two checks on the reference itself: given kubb on kubb friction 0.8 instead of
  0.4, MuJoCo topples the column of six as ours does at 0.4 (2 mm: `ref` 24%, `hard`
  14%, ours 12%) and its piles do not move; given a ground damped past critical (damping
  ratio 3), the column barely moves (2 mm: 42 and 36% against 51 and 38), so its ground's
  springiness is not what fells the column.
- Contact parameters (MuJoCo):
  - Solver: elliptic friction cones, `impratio` 10, the Newton solver (200 iterations,
    tolerance 1e-12) and the `implicitfast` integrator.
  - Every pair of geoms that can meet gets an explicit contact pair, with solimp
    `0.99 0.999 0.001 0.5 2`.
  - Ground pairs: friction is the surface's mu. A baton's ground pair is condim 6:
    torsional friction is roll × batonTurnHold, and rolling friction is roll. MuJoCo's
    rolling friction is a length, as `surf.roll` is.
  - Boxes on the ground, and every pair of pieces: condim 3 with pairMu.
  - Drag (`k|v|v`) and the drill's `aeroTurn` torque are applied through `xfrc_applied` to
    the projectile until its first contact, as in `world.step`.
- A drill's nose in flight (`noseDeg`) is read at the last sample before the touch. The
  first sample after it already carries the impact's turn.
- Restitution: MuJoCo has no coefficient of restitution. Its contact is a damped spring
  (solref = timeconst, dampratio). For each variant and each target e, the damping ratio is
  set by bisection on a drop test: a kubb lying flat lands at 2 m/s, and the result is the
  mean over four starting points a quarter step apart. e is read from the height of the
  bounce. At timeconst 0.002 s and 9600 Hz the ratios are 0.86 for e 0.15 (grass), 0.43
  for pairE 0.35, and 1.4 for e 0.02 to 0.03 (over 1: an overdamped spring still bounces a
  little). Drop checks: grass gives 0.148 / 0.147 / 0.154 at 1 / 2 / 4 m/s against 0.15.
  MuJoCo cannot hold a small e steady across speeds: sand and snow give 0 at 1 m/s and
  0.06 at 4 m/s. Ours gives 0.13 to 0.15 on grass and 0.003 to 0.024 on sand and snow.
- Convergence: four variants. ref is dt 1/9600 with timeconst 0.002; dt2 halves the step;
  stiff and soft use timeconst 0.001 and 0.004. Each variant is calibrated for itself.
  - A metric counts when the spread across the variants is within half its scale. It also
    counts when all four variants sit on the same side of ours and their spread is under
    half their distance from it: they disagree on how much, not on which way.
  - A discrete outcome must agree in all four, or the case is left out.
  - D is the mean over a case's counted metrics of min(1, |ours − MuJoCo| / scale), taking
    the variant nearest ours.
  - Scales: 0.10 m for distances, 0.02 m for apex heights, 15 degrees for angles, 0.2 for
    ratios, 0.05 m for flight distance, and 20 percent for a tip threshold.
  - 1039 of 1063 cases count. MuJoCo is not converged on:
    - the apex and spin kept of a tumbling baton's landing (about half the cases);
    - a drill's run on and rest distance from the mark (about two thirds);
    - how far a struck kubb slides (20 of 35);
    - small restitutions.
  - Those are reported, not scored.
- Headline results (2026-11-16, ranked by size × confidence):
  1. **Impacts lose too little speed to friction, and how much depends on where the step
     falls.** Fixed 2026-11-16 ("Physics", "Friction in the bounce"): a landing keeps
     0.47 to 0.51 of its ground speed on grass (MuJoCo 0.41), the same from any step
     phase, and runs on 1.10 m (MuJoCo 1.15). What it was:
     - A baton landing at 0 to 60 degrees kept 0.56 to 0.89 of its ground speed (mean
       0.75) against MuJoCo's 0.41, and ran on 2.5 m against 1.2 on grass, 1.4 against
       0.75 on sand. Started 2 or 10 mm up, the same landing kept 0.59 or 0.79.
     - Cause: friction was solved only in the bias passes, capped at mu times the normal
       impulse found there, which for a speculative contact removes only the approach
       speed past the gap still to close. The restitution passes (stage 7) then added the
       rest of the impact and the bounce with no friction.
     - The turf drag and grip were not tuned against it (they came for the creep and the
       slide on an end) and are unchanged; `drill.tune.slide` was measured again.
     - A row of four face to face struck at low power, where MuJoCo fells the back kubb
       every time and ours felled none in 12 of 60, is fixed 2026-11-17 ("Physics", "The
       bounce reaches the row"): 60 of 60. Still open: when the baton
       passes 6 cm to the side of the row, 1 mm clear of it in MuJoCo, ours touches it.
  2. **A drill's attitude in flight is limited by the time step.** Fixed 2026-11-16
     ("Physics", "The turn in flight"): the nose in flight is now within 0.5 degrees of
     MuJoCo in every drill case (mean 0.11; was 2.9, mean 1.28). What it was:
     - The headline (loft 30, one tap: 51 degrees against MuJoCo's 40) was mostly the
       metric. It read the first sample after the touch, when the impact is already
       turning the kubb. `compare.py` now reads the last sample in the air: 39.7 degrees
       against 37.1 before the fix, 37.1 against 37.1 after.
     - The step error was real but small: `aeroTurn` and `gyro` once a 1/240 s step, up to
       3 degrees too steep.
     - Not a defect: one tap rolls a drill sideways most and lands it lowest (33 to 37
       degrees, yaw 22 to 37 degrees at the touch). That is precession under the air's
       turn. It is converged (the same at 240 Hz with substeps, 2400 and 9600 Hz) and
       MuJoCo agrees. Left and right differ at one tap because the wrist's spiral makes
       them -19 and +25 rad/s; with `drill.spiral=0` they mirror exactly.
  3. **Free flight lands 2 to 3 cm short of the aim.** Fixed 2026-11-16 ("Physics",
     "Free flight"): the flight is stepped by the trapezoid and lands within +0.05 to
     +0.34 cm and +0.1 to +0.5 ms of MuJoCo. What it was:
     - MuJoCo matches `flight.carry` to 1 mm. Ours comes down through 0.3 m 2.0 to 2.9 cm
       short, and 2 to 4 ms early, at every loft and speed (7.18 against 7.21 m at loft 30,
       9 m/s).
     - Cause: `world.step` and the lone flight integrate semi-implicitly (v += g dt, then
       x += v dt), which drops g dt t / 2. `flight.carry` integrates by midpoint.
     - Fix: in flight, x += v dt + g dt² / 2 (one line in each of the two copies), or make
       `carry` step as the engine does. Small, but every aim carries it.
  4. **Low strikes on a standing kubb need 10 to 26 percent more J in ours.**
     - On grass at h 0.02, J is 0.403 in ours against 0.345 (0.435 before the bounce
       friction); at h 0.04 0.320 against 0.296 (was equal). Snow is the same or worse at
       h 0.04 to 0.06 (0.373 and 0.745 against 0.296 and 0.639), and ours is not monotone
       there.
     - High strikes match exactly: grass h 0.08 to 0.14 gives the same J in both, and both
       sit within 7 percent of the rigid-pivot estimate.
     - Iterations (16) and warm starting change nothing. At 960 Hz ours moves to 0.373.
     - Cause: time-step error while the box rotates fast about a sliding edge: the corner
       contacts of `collide.groundBox` at 240 Hz.
     - No cheap fix. Accept it unless play shows foot hits feel wrong.
  5. **Smaller ones:**
     - An end-first landing (phi 90) runs on 4.4 m in ours against 3.5 to 3.9 m (4.2 to
       4.7 before the bounce friction).
     - Snow's high-strike threshold is one grid step (8 percent) higher in ours.
     - Dominoes agree (D ≤ 0.16). Ours topples the second kubb a little less often right at
       the threshold.
     - A broadside baton's rebound agrees: 0.22 of its speed in ours against 0.19.
- Where MuJoCo is the less believable one:
  - Its box edges are sharp, while our capsule meets a box as a box rounded by `batonRound`
    0.01.
  - It has no turf: no dig, bite, texture or plough. The "game" column is ours alone.
  - It cannot give a small restitution that holds across speeds.
  - It does not converge on a tumbling baton's bounce height or a drill's run on: they
    change with the contact stiffness. Read those cells as a range, not a reference.
- `tools/physfuzz.lua` (docs/notes/physics-fuzz.md) looks for invariant breaks within our engine,
  including a half-time-step check. This compares our engine against another engine. The
  two share no files. Findings 2 to 4 are the kind its dt check should flag.
