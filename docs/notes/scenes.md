# Scenes

Since 0.14 a scene is one of the engine's own objects (`core/scenes`), and it decides
which surfaces and kubb sets a match may have. This note keeps the owner's decisions, the
design and how it met the code. The session's API is in docs/SESSION.md ("Scenes",
"Ground impacts"), the pitch's in docs/PITCH.md (difference 10, `optionRows`), the grid's
physics in docs/notes/physics.md ("The grid"), and the Tournament's neighbouring pitches
in docs/notes/tournament.md.

## The owner's decisions (Jamie, 2026-11-21 and 22)

Product decisions about the game, so they live here rather than in
`docs/reference/observations/` (which records what sources and the owner say about how
kubb is played).

- "I finally figured out how Scenes should be related to Pitch surface and Kubb sets. The
  short version is a Scene should have an allowed set of surfaces and pitch types. This
  way scenes can have special and unique Kubb sets and pitches... it allows the Playdate
  'scene' to become a 1st class object and work in the other games... I'm hoping this
  allows us to simplify things a little bit."
- **Black & White**: "This IS the Playdate", opened to every game for a pure black and
  white view.
- **Tournament**: a kubb tournament, "a grid of pitches that are all live"; the only scene
  where you play with the USA kubb set's colouring. No championship's name or logo
  anywhere.
- **Park**: what exists today, a grassy area (stored id `day`).
- **Beach**: emphasises the sand pitch.
- **Camping**: the existing night scene (stored id `night`).
- **Techno**: dark neon grid (stored id `neon`). "I think the surface should feel
  intentionally flat and electronic, maybe even magnetic." And: "when something hits the
  floor it should give a visual ring on impact."
- **Minnesota**: "so there is a place for Snow".
- All of them in the first App Store release, so engine 0.14.0, the clients next. Kid
  mode is not part of this.

## The catalogue

| id | shown | surfaces (default first) | sets | flags |
| --- | --- | --- | --- | --- |
| `day` | Park | grass | classic | |
| `beach` | Beach | sand | classic | |
| `night` | Camping | grass | classic | dark |
| `tournament` | Tournament | grass | usa | |
| `court` | Court | foam | classic | still |
| `snow` | Snow | snow | minnesota | |
| `bw` | Black & White | grass | classic | mono |
| `neon` | Techno | grid | classic | dark, ring |
| `mars` | Mars | regolith | nasa | still |

The catalogue returns these in display order. Each entry carries its row in `group`: `everyday`, `demanding` or `unreal`.

A scene, its surface and its set are a single unit (Jamie, 2026-12-01). Every scene allows
one surface and one set, Black & White included: it plays grass alone, on Park's pitch
(until 1.10.0 it also allowed sand and snow). The catalogue is still built for more (`surfaces`
and `sets` are lists, `choices` names a key when a scene allows two), but no scene leaves a
choice today. `sweden`
and `wisconsin` are in no scene and stay valid in anything kept. The flags are what a
renderer cannot work out from the surface: a dark sky, impacts that ring, black and
white only. Sand puffs and snow sprays are the client's to draw from the surface and the
impacts; only Techno's ring was asked for.

## Beach

Loose sand, the same everywhere (Jamie, 2026-12-01: "Beach is just loose sand consistent
everywhere. The water should be ignored."). The pitch is flat (1.11.0; until then a seeded
1.5% fall and 15 mm of relief); the sand has no patches of packed and
loose ground (`patch = 0`, and the sand surface's `field` variations are zero), so every point
has the same friction, bounce, dig and drag. Nothing marks it during a match: 1.8.0's seeded
trail of footprints and 1.9.0's craters and rims are gone (1.10.0). The wind on Beach is the
match's wind option from any direction, as in every other scene; 1.9.0's onshore bearing is
gone. (1.8.0 to 1.10.0 searched the whole face of the wood for support over the relief; on
the flat sand that is gone with the relief: docs/notes/physics.md "The pitch".)

`lua5.4 tools/courtaim.lua check beach` checks 160 held-out inkast markers per aim on pitch
seeds 1100–1119 (results under "Aiming on Beach, Snow and Techno").

## Court

The indoor court is a level hard floor covered by a 25 mm (1 inch) closed-cell EVA foam mat,
the same everywhere, including the painted lines (1.10.0; Jamie, 2026-12-01: "court is
impossible to play as is with a hard, smooth surface. Let's modify that pitch to assume a 1"
foam pad is on the floor. If someone made an indoor Kubb pitch that is what they would do to
protect the pieces and the floor."). The surface is `foam`, shown as Foam. It is flat (no
fall, no relief, no patches) and it keeps no mark: any give is elastic. Until 1.10.0 the floor
was bare silica-textured acrylic (`acrylic`, gone with no alias).

The mat is the soft, low-rebound kind someone lays to protect wood and floor (a landing or
tumbling mat, or soft interlocking EVA floor tiles), not a firm, springy one. It goes through
mechanisms the engine already has, with no rule of its own: the Mars regolith's layer
(`dustWork` in core/world: a landing first spends a fixed energy per kilogram in the top
layer, and the floor returns a share of what is left), the baton's rolling lever (`roll`),
and the same lever for a box (`boxRoll`, new and read only by this surface: a box's edge sunk
into the mat resists its tumbling as a baton's round side does).

- **The mat's compression (a published figure).** Zotefoams' Evazote EV30 (30 kg/m³
  closed-cell EVA, Shore OO 40, [product information sheet A034](https://www.zotefoams.com/wp-content/uploads/2025/03/PIS-A034-Evazote-EV30.pdf))
  lists 39 kPa at 25% compression and 100 kPa at 50% (ISO 7214): as a Winkler layer, a
  modulus of about 156 kPa over 25 mm, k = 6.2 MPa/m.
- **Restitution 0.2 (a bound, not a measurement).** A wooden block dropped on such a mat
  barely bounces: a rebound under about 5% of the drop height bounds e at 0.22, and 0.2 (4% of
  the energy returned) is taken. No published coefficient of restitution for wood on a
  landing mat was found; EN 12503-1 grades gymnastic mats by a resilience percentage whose
  values are behind its paywall. The firm-mat figure used first, Koepp K-EV35's 60 ± 5%
  pendulum resilience (ISO 4662, 0.2 J; [data sheet](https://www.koepp.de/de-wAssets/docs/service-center/datenblaetter/zellpolyethylen/K-EV35_weiss_01.2026.pdf)),
  describes a springy foam, not this mat.
- **The layer's work, 6.5 J/kg (derived).** Compressing the 25 mm layer to half its thickness
  on the EV30 curve (stress taken as linear between the two points) stores about
  22 kJ/m³ x 0.025 m = 0.56 kJ/m², 2.7 J under a kubb's 7 x 7 cm end, 6.8 J/kg for a 0.40 kg
  kubb; with 4% returned, 96% of it is lost: 6.5 J/kg. A landing slower than 3.6 m/s along
  the normal does not bounce; at 5 m/s the effective restitution is 0.14. The same figure
  serves every piece and attitude, which a real mat would not.
- **Rolling levers, 4 mm for the baton and for a box (derived, estimates).** On the Winkler
  layer an edge sinks until the foam under it carries the load. A kubb's chamfered edge
  (a 9.9 mm face, 0.15 m long) under its own weight (26 N/m) sinks 0.4 mm over a contact
  half-width of 5 mm; struck at 1 to 2 m/s along the normal, as a tumbling kubb meets the mat
  edge after edge, it sinks 5 to 10 mm over a half-width of 10 to 15 mm. With almost none of
  the energy returned the reaction sits ahead of the edge by about a third of the half-width
  (the centroid of the loaded front half): 1.8 mm at rest, 3.5 to 5 mm in a tumble; 4 mm is
  taken. A baton (0.25 kg, 22 mm radius, 0.30 m) sinks 0.4 mm at rest (half-width 4 mm, lever
  3/8 of it, 1.5 mm) and 3 mm when it lands at 1 m/s (half-width 12 mm, lever 4.5 mm); 4 mm is
  taken for both.
- **Friction 0.9 (an estimate).** A dry EVA compound measured 1.18 ± 0.03 against a
  counterface the source does not name ([Polymers 2022, 14, 4171, Table 4](https://pmc.ncbi.nlm.nih.gov/articles/PMC9571719/table/polymers-14-04171-t004));
  no wood-on-EVA figure was found, and 0.9 is under it.
- No seat lean, no seat hold, no dig, no bite, no drag: the mat is flat and uniform, and it
  keeps no state.

Six fixed pins occupy the standard stake positions. They use the same capsules as
other pitches (19 mm diameter, 150 mm proud of the floor). Four fixed timber boards
surround the court, 300 mm high and 50 mm thick. Their inside faces stand a metre
beyond each sideline and 3.5 m behind each baseline to leave room for the stance.
These are court design dimensions. The collision solver uses the engine's wood pair
friction and restitution at the boards and pins. A piece that clears one can leave
the enclosure. The painted boundaries still decide where a kubb can be raised.

What the mat does, measured from the same fixed releases on the bare acrylic (1.9.1), on the
firm, springy foam first proposed for 1.10.0 (e 0.45, 2.7 J/kg, levers 1.5 mm for the baton and
none for a box) and on the soft mat above (desktop Lua 5.4, the faithful pieces, no fixtures): 160
drilled kubbs at the 160 held-out markers of `tools/courtaim.lua check`, aimed with the
first-contact aim so the releases do not depend on any table, and 160 batons at 3 to 8 m.
Measured outputs, not targets: the mat was chosen for what a protective indoor mat is, and
these are what it gives.

| | acrylic | firm foam | soft foam |
| --- | ---: | ---: | ---: |
| drilled kubb, first contact to rest: median | 1.59 m | 1.33 m | 0.91 m |
| mean | 1.79 m | 1.46 m | 1.01 m |
| 90th percentile | 3.19 m | 2.55 m | 1.96 m |
| drilled kubb rests in the far half | 117 of 160 (73%) | 128 of 160 (80%) | 138 of 160 (86%) |
| baton, first contact to rest: median | 1.45 m | 0.74 m | 0.57 m |
| mean | 1.94 m | 1.24 m | 0.96 m |
| 90th percentile | 4.21 m | 3.25 m | 2.33 m |

### Aiming an inkast on the foam

The pointer and touch plans use a table measured on the foam with the faithful pieces.
Each launch loft, spin and carry gives the mean rest along and across the launch line.
The plan intersects this curve with the marker's range and turns the launch by its
predicted sideways travel. The physics that follows the release is independent of the
table. A collision with a board, pin or another piece can change the rest.

`lua5.4 tools/courtaim.lua court` generates both tables from 16,128 fixed launches (4,032 before 1.12.0) on an
empty court; all slept before the 12 s limit. `lua5.4 tools/courtaim.lua check court` aims
at 160 other markers, between the table nodes, with the same clean hand. There is no
random seed in either measurement. On desktop Lua the measured aim on the soft mat finishes a
median 0.40 m from the marker (90th percentile 0.88 m, mean error down the pitch −0.03 m); the
grass allowance on the same mat gives 0.47 m, 1.05 m and +0.23 m. (On the firm foam the
measured aim gave 0.64 m, 1.28 m and +0.03 m.) On the acrylic (1.9.1) the
acrylic table gave 0.75 m, 1.58 m and +0.04 m, and the grass allowance 1.18 m, 2.30 m and
+0.68 m. The table estimates a mean rebound across contact attitudes; individual runs can
finish far from it.

### Aiming on Beach, Snow and Techno

The pointer and touch plans also use measured rest curves for sand, snow and grid.
Regenerate one with `lua5.4 tools/courtaim.lua beach`, replacing `beach` with
`snow` or `neon` for the other scenes. Each fit uses 16,128 fixed launches (4,032 before
1.12.0).
Beach and Snow use twelve pitch seeds (1000–1011; since 1.11.0 they choose Snow's patches
only, every pitch being flat). Techno has a uniform floor.

`lua5.4 tools/courtaim.lua check beach` (likewise for `snow` and `neon`) compares
the previous plan with the measured plan on the same 160 held-out markers.
Beach and Snow use pitch seeds 1100–1119. Errors are in metres from the marker.

| Scene | Median, previous → measured | 90th percentile, previous → measured | Mean forward error, previous → measured |
| --- | ---: | ---: | ---: |
| Beach | 0.20 → 0.20 | 0.59 → 0.48 | +0.04 → −0.03 |
| Snow | 0.29 → 0.26 | 0.67 → 0.61 | +0.12 → 0.00 |
| Techno | 0.41 → 0.27 | 0.81 → 0.80 | +0.17 → −0.02 |

1.10.0 measured the sand table again (`lua5.4 tools/courtaim.lua beach`, every launch
asleep before the limit) on the uniform sand with no trail and no craters. With the
re-measured table the held-out Beach check gives a 0.21 m median, 0.51 m 90th percentile
and −0.02 m mean forward error; 1.9.1's own check gave 0.19 m, 0.46 m and −0.04 m. Snow and
Techno do not change in 1.10.0 and keep their tables. See the [pitch contact model](physics.md#the-pitch-180-built-switched-off-on-for-the-web-and-the-iphone)
for the pitch.

1.11.0 makes every pitch flat and measured the sand, snow, grass and regolith tables again
(`lua5.4 tools/courtaim.lua beach`, `snow`, `grass` and `mars`; every launch asleep before
the limit). Court and Techno were flat already and keep their tables. The held-out checks,
the measured aim on 1.10.0 → the 1.10.0 table on 1.11.0's flat pitch → 1.11.0's re-measured
table (median miss, 90th percentile, mean forward error; metres):

| Scene | 1.10.0 | 1.10.0's table, flat | 1.11.0 |
| --- | --- | --- | --- |
| Park | 0.31, 0.80, −0.04 | 0.29, 0.79, −0.03 | 0.32, 0.74, −0.04 |
| Camping | 0.31, 0.73, −0.05 | 0.32, 0.79, −0.04 | 0.31, 0.81, −0.06 |
| Tournament | 0.31, 0.75, −0.03 | 0.31, 0.75, −0.03 | 0.33, 0.76, −0.07 |
| Beach | 0.21, 0.51, −0.02 | 0.17, 0.48, −0.00 | 0.20, 0.45, −0.04 |
| Snow | 0.26, 0.61, −0.00 | 0.25, 0.52, −0.01 | 0.24, 0.52, +0.00 |
| Mars | 0.75, 1.49, +0.01 | 0.75, 1.48, +0.02 | 0.78, 1.41, +0.01 |
| Court | 0.40, 0.88, −0.03 | (its table) | 0.40, 0.88, −0.03 |
| Techno | 0.27, 0.80, −0.02 | (its table) | 0.29, 0.80, −0.02 |

Every difference is within a few centimetres, the size of the sampling between one table and
the next; a table describes the physics it was measured on, so 1.11.0 ships the re-measured
ones.

1.12.0 measures every table again, each spin both ways round and four times the launches a
cell (`tools/courtaim.lua`: 48 launches a cell, 16,128 a surface; 12 a cell, 4,032 a surface
before). Two things the old tables could not hold:

- **The solver is not exactly mirror-symmetric.** The same drill and its mirror image (x,
  swivel and spin negated) on a flat floor rest on average 3 to 8 cm to the left of mirrored
  for a spun kubb (120 pairs a spin on Court, Techno and Park's plane; the QA probe
  `mirror.lua` of 2026-12-02). The old rows averaged the two spins and gave the roll the
  spin's sign, which cancels that difference by construction, so every spun inkast kept it:
  a clean right-spun drill at the default arc rested a mean 6 to 12 cm left of its mark on
  grass, 8 to 15 cm on the Court and 3 to 10 cm on Techno (87 distances from 3.7 to 8 m, three
  marks each). The table is now `signed`: its spins run from -66 to 66 rad/s, each row
  measured that way round (`drill.slideFor`'s `spinKey`).
- **Twelve launches a cell is too few where the rest scatters most.** A clean drill's rest
  scatters 20 cm (Beach) to 1 m (Mars) about its mean. Mars's old roll rows were mostly that
  noise (neighbouring cells -1.3 m and +1.3 m apart): a clean one- or two-tap drill was aimed
  50 to 60 cm aside and rested a mean 48 to 53 cm off its mark the other way.

Held out (the clean person's drill at the default arc, release 135, the drill's exact plan:
3.7 to 8 m by 0.05 m, three marks each, pitch seeds 7001 on; not the table's launches), the
mean sideways miss in cm, 1.11.0 → 1.12.0:

| Scene | -3 | -2 | -1 | 0 | +1 | +2 | +3 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Park | -6.3 → -1.7 | +2.1 → +0.4 | -2.2 → -0.4 | -7.9 → -1.8 | -7.5 → +2.4 | -11.6 → -3.5 | -6.1 → -0.3 |
| Beach | -0.2 → -1.4 | +1.2 → -0.1 | +0.1 → +1.0 | -2.5 → -1.3 | -1.5 → -0.1 | -3.5 → +0.9 | -2.1 → +0.9 |
| Snow | +1.5 → +0.9 | +4.3 → -0.3 | -2.8 → -0.2 | -2.0 → +0.8 | +0.0 → -1.1 | -8.8 → -0.8 | -6.3 → -1.6 |
| Court | -3.7 → -3.5 | +2.7 → +0.7 | -2.6 → +2.9 | -12.4 → -7.1 | -8.0 → -1.2 | -15.4 → -5.8 | -10.7 → +1.9 |
| Techno | +1.9 → -1.2 | +4.0 → +2.8 | -3.2 → +0.6 | -8.2 → -3.4 | -2.7 → +1.9 | -10.1 → -0.0 | -9.9 → -0.4 |
| Mars | -20.9 → +7.7 | -53.4 → +6.8 | -47.9 → -7.5 | +24.0 → +9.5 | +21.1 → +8.2 | +26.3 → +10.0 | -13.9 → +3.7 |

The standard error is 1 to 2.5 cm on Earth's surfaces and 3 to 6 cm on Mars. The no-spin
drill's forward miss falls too (Park +19.7 → +6.1 cm, Techno +25.5 → +10.8, Snow +13.8 →
+2.3). A single throw still lands its own way: on a uniform floor a clean throw at one
distance always rests at the same offset, a few tens of centimetres either side, as a real
throw's contact attitude decides. The table is the mean, not that scatter. The
`tools/courtaim.lua check` scenes (160 held-out markers at loft 28 to 56 degrees and any
spin), 1.11.0 → 1.12.0 (median, 90th percentile, mean forward, mean sideways; metres):

| Scene | 1.11.0 | 1.12.0 |
| --- | --- | --- |
| Park | 0.32, 0.74, -0.04, -0.06 | 0.31, 0.72, -0.04, -0.01 |
| Camping | 0.31, 0.81, -0.06, -0.06 | 0.32, 0.70, -0.06, -0.01 |
| Tournament | 0.33, 0.76, -0.07, -0.06 | 0.33, 0.71, -0.06, -0.00 |
| Beach | 0.20, 0.45, -0.04, -0.01 | 0.20, 0.54, -0.02, +0.02 |
| Snow | 0.24, 0.52, +0.00, -0.00 | 0.22, 0.48, -0.02, -0.01 |
| Court | 0.40, 0.88, -0.03, -0.06 | 0.41, 0.87, -0.01, -0.00 |
| Techno | 0.29, 0.80, -0.02, -0.01 | 0.31, 0.75, -0.03, +0.01 |
| Mars | 0.78, 1.41, +0.01, -0.08 | 0.70, 1.27, -0.03, +0.02 |

On Mars two of the 16,128 launches, table corners no inkast makes (loft 5 to 6 degrees at
12.8 and 13.7 m/s, still tumbling 65 m out at 12 s), reach the time limit;
`lua5.4 tools/courtaim.lua mars --deadline-ok` keeps them where the engine left them.

These curves describe the materials in this version. Remeasure a
surface when its mechanics change.

### Aiming on grass

Park, Camping and Tournament use one inkast rest table in the pointer and
touch plans. A clean hand at the chosen loft and spin is the reference. The
table gives mean travel along and across the release line on open ground.
A crowded group, course wind or a different release can change where the kubb
ends up.

`lua5.4 tools/courtaim.lua grass` produces the two `grass` entries in
`tools/drillaim.lua` (`tune/drillaim.lua` before 3.3.1; since 3.2 the plan reads
`tune/fieldaim.lua`, tools/calibrate-drills.lua). Its 16,128 releases (4,032 before 1.12.0) use the ordinary kubb and 48
pitch seeds (1000–1047; 12 before). At every combination of spin, loft and carry, a third of
the trials use each scene. Each sign of a spin is its own row (1.12.0). Each release runs to
sleep. At each interior carry the table averages the measured centroid and the linear
prediction from its neighbouring carries, a single smoothing pass that keeps the range
trend while reducing sensitivity to the few contact attitudes sampled per pitch.

`lua5.4 tools/courtaim.lua check day` compares the allowance the plan had before it
was measured with the measured one on the same 160 held-out markers. Repeat with
`night` and `tournament`. These checks cover 3.70–7.69 m, 28–56° loft and spins of
both signs on seeds 1100–1119. Every throw settled. The measured aim in metres, on
1.9.1 (its table measured on grass that kept each impact's depression) and on 1.10.0
(re-measured on grass that keeps nothing):

| Scene | Median miss, 1.9.1 → 1.10.0 | 90th percentile | Mean forward error | Mean sideways error |
| --- | ---: | ---: | ---: | ---: |
| Park | 0.33 → 0.31 | 0.75 → 0.80 | −0.04 → −0.04 | −0.05 → −0.06 |
| Camping | 0.34 → 0.31 | 0.83 → 0.73 | −0.02 → −0.05 | −0.05 → −0.04 |
| Tournament | 0.32 → 0.31 | 0.82 → 0.75 | −0.05 → −0.03 | −0.04 → −0.04 |

1.10.0's table is measured with the Tournament exactly flat (below); 1.11.0's with every
pitch flat ("Aiming on Beach, Snow and Techno" has its checks).

## Tournament

A manicured tournament field, exactly flat (1.10.0; the owner, 2026-12-01: "tournament is
the one that should be flat because it is a tournament field that is manicured"), as every
pitch is since 1.11.0. Its turf keeps its thicker and thinner patches (share 0.5 at a 2 m
scale, half the Park's), so the grass's friction, bounce, yield and drag still vary across
it. Until 1.10.0 it had a 1-in-200 fall and 5 mm of relief.

## How the rule is applied

A scene decides where a client sets options, and nowhere else:

- `kubbCall("new")` (match and practice): `session.sceneOptions` resolves a named scene
  (`scenes.resolve`: the surface given if the scene allows it, else its default; the set
  likewise; an unknown id is Park). Practice keeps `setSurface` to the scene's surfaces.
- the pitch: `setOptions` holds the merged surface and set to the named scene's,
  `optionsOf` and `matchOptions` read them through it again (docs/PITCH.md difference 10);
  `optionRows(scene)` is the card.
- the Playdate (`core/matchopts`): its scene is always `bw`, its Surface row is that
  scene's surfaces, and `apply` names the scene.
- `names.check` holds a snapshot's `opts.scene` to the scenes the catalogue lists and
  `opts.set` to every set the engine takes.

## Where the design did not survive contact with the code

- **"An unknown scene id is treated as day" could not cover a missing one.** The pitch's
  vectors (tests/pitch/vectors/, a frozen corpus from the web's JavaScript) hold
  documents with sand, snow, `usa` and `sweden` and no scene, through `setOptions`,
  `matchOptions` and `startMatch`; the golden corpus plays sand and snow matches that name
  no scene through `new`. Reading no scene as Park would turn every one of them to grass
  and move their hashes and outputs. So a scene decides only when one is named: options
  with no scene stand as given, as before 0.14. An id that is named but not listed is
  Park, as asked. A 0.14 client always sends a scene, so on its own screens the rule
  holds everywhere; the gap is only a document or match from before.
- **The rule applies to options being set, not to every place a match is made.** Restore,
  replay, `checkStart` and `renameStart` all build a match through `session.new` from its
  recorded options; a 0.13 match could name Camping on sand. So the rule sits at the
  client's door (`new`) and in the pitch's option calls, and `session.new` keeps any
  recorded scene, surface and set (tested: a 0.13-style Camping match on sand with the
  wisconsin set checks, restores and replays hash for hash).
- **`MATCH_OPTIONS` keeps every value.** It is also the pitch's list of values
  `cleanOptions` accepts and `optionLabel` names (both in the vectors), so it cannot drop
  sweden and wisconsin or lose its set row. It gains the Scene row (first) and `grid`, and
  the card a client shows comes from the new `optionRows(scene)`, with no Kubbs row while
  no scene allows two sets.
- **`setOptions` now refuses a scene id the engine does not list** (0.9 to 0.13 took any
  well formed id). The document still keeps a well formed id another engine wrote, read as
  Park, so a newer engine's scene survives this one's writes.

## Camping

A campsite clearing on grass, flat since 1.11.0, whose turf's patches vary the most of the
grass scenes (share 1.3 at a 1.2 m scale). From 1.8.0 to 1.10.0 one or two buried roots lifted
a 10 to 18 mm ridge inward from a wooded sideline, on a 1-in-50 fall with 25 mm of relief; the
1.11.0 measurement of the shape (docs/notes/physics.md "The pitch") retired them with it.

## Mars

The scene uses 3.71 m/s² throughout the rigid-body step, including the load used
for rolling resistance. Flights treat the thin atmosphere as vacuum. Wind, linear
drag and the aerodynamic torque on a spinning kubb are zero. The hand imparts the
same speed for a given backswing on either planet. The aim solves the local flight
for a target and asks for the backswing that produces that speed. The dial, arc,
drive floor, wrist timing, computer throws and opening throw use that solve. The
scene law belongs to each throw and world, including a restored match.

For a 6 m/s launch at 35° from 0.6 m, the vacuum flight time is given by
`(vz + sqrt(vz² + 2gh)) / g`. Carry is the horizontal speed times that time.
A trained inkast aim uses the local gravity to place first contact short of the
marker by the mean measured travel of that release. The curve depends on carry,
loft and spin. The arc shows the flight to contact. Individual rests vary with
the contact pose and material under the piece. A rock or another piece can
intercept the throw.

`lua5.4 tools/courtaim.lua mars` measures 4,032 clean, fixed launches without
fixtures on the faithful set, over regolith pitch seeds 1000–1011 (16,128 over 1000–1047 since
1.12.0, with `--deadline-ok`). All reached
rest within the 12 s limit. `lua5.4 tools/courtaim.lua check mars` checks 160
other markers on pitch seeds 1100–1119. On desktop Lua, aiming first contact
at the marker finished a median 2.13 m away, with a mean overshoot of 2.10 m.
The measured aim finished a median 0.75 m away (90th percentile 1.49 m), with a
mean forward error within 1 cm of zero. On 1.11.0's flat pitch, re-measured: 2.02 m
and +2.05 m at first contact, the measured aim 0.78 m (1.41 m) and +0.01 m. The uncalibrated core retains the
first-contact marker. Neither aim changes the physics after release.

InSight found 1–2 cm of loose sand and dust over duricrust at its landing site.
The scene assumes a 1.5 cm layer that costs 0.30 J/kg of normal contact energy to
cross (a constant resisting acceleration of 20 m/s²). The crust's restitution
coefficient of 0.4 applies to the remaining energy. The resisting acceleration,
wood–crust restitution, friction of 0.6 and rolling resistance lever of 6 mm are
design estimates. There are no measurements of a wooden kubb striking this soil.
The model uses one contact surface and a loss of energy through the top layer.
It has no penetration geometry, displaced dust or lasting tracks. The pitch is a
flat cleared patch chosen for play (1.11.0; a 0.8% fall and 14 mm of relief before), with
patches of the regolith's friction and bounce.
[DLR's InSight soil cross-section](https://www.dlr.de/en/latest/news/2024/explanation-found-for-encrusting-of-the-martian-soil/structure-of-the-martian-soil-directly-below-the-insight-landing-site)

Five embedded rock boxes occupy different strips between the king and baselines.
Their size, position and exposed height come from the pitch seed. Three are about
a kubb's width, and two are roughly 25 cm across. Each stands on the flat ground
(its `z` is its half height). A client's `ground` call exposes the same boxes in side A's
coordinates. Bodies collide with them. The raising and punishment searches also
respect their footprints. The player can aim around a rock; the computer's target
selection has no rock-avoidance strategy. The rover, NASA set art and suspended
dust are for clients to draw.
