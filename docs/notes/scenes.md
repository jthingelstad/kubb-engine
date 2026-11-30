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
| `court` | Court | acrylic | classic | still |
| `snow` | Snow | snow | minnesota | |
| `bw` | Black & White | grass, sand, snow | classic | mono |
| `neon` | Techno | grid | classic | dark, ring |
| `mars` | Mars | regolith | nasa | still |

The catalogue returns these in display order. Each entry carries its row in `group`: `everyday`, `demanding` or `unreal`.

The engine owner's choices inside Jamie's: Black & White allows the three outdoor
surfaces (it is the Playdate's plain view of any pitch) and not the grid, which is
Techno's own; Beach, Park, Camping and Tournament one surface each; every scene one set,
built for more (`sets` is a list, `choices` names `set` when one allows two). `sweden`
and `wisconsin` are in no scene and stay valid in anything kept. The flags are what a
renderer cannot work out from the surface: a dark sky, impacts that ring, black and
white only. Sand puffs and snow sprays are the client's to draw from the surface and the
impacts; only Techno's ring was asked for.

## Beach

The pristine sand pitch starts with one trail of six alternating steps. The pitch
seed sets the trail's direction and position, the step spacing and toe-out, and
the depth of each impression. Each print is about 25 cm long and 11 cm wide. Step
centres advance about 0.48–0.64 m along the trail. A smooth 8–12 mm heel bowl
overlaps a broader 4–6 mm forefoot bowl, leaving a shallow waist. These dimensions
are design estimates for walking impressions in loose sand.

The depressions add to the existing uneven height field. The solver uses the
combined height and its slope for placement and contact. Each depression is
sampled once onto a local 2 cm grid aligned with the 10 cm background. Its
zero-height outer rows and columns meet the original terrain exactly. Contact
interpolates these heights bilinearly and differentiates the same cells. The sand keeps its
existing contact coefficients and material patches. The client gets six small
2 cm grids of the combined height and slope in `ground().pitch.detail`. Each
grid reaches the background around its print. Both player frames use the same
trail. See [The pitch](../SESSION.md#the-pitch-180) for the drawing contract.

On desktop Lua 5.4, `lua5.4 tests/lua/run.lua tests/lua/test_pitchground.lua`
checks pitch seeds 77 and 78. At seed 77 the fourth heel puts a controlled
baton drop's first contact at 0.25833 s in either frame, versus 0.25417 s on the
same sand without the trail. The session test in
`tests/lua/session/test_pitchground.lua` uses match seed 77 and checks the geometry
after throws, cache eviction and restore. Golden match `m33-beach` uses match
seed 86. Replaying it under Wasmoon with the six depressions flattened leaves
the starting hash intact and changes the first throw and all 11 subsequent
action hashes.

`lua5.4 tools/courtaim.lua check beach` checks 160 held-out inkast markers per
aim on pitch seeds 1100–1119. With the measured sand aim, main and the trail
both give a 0.20 m median error and 0.48 m 90th percentile, with mean forward
and sideways errors of −0.03 m and −0.01 m at the probe's centimetre precision.
The probe runs each launch to rest. The aim table is the one already on main.

## Court

The indoor court has a level slab with an aggregate-textured acrylic finish. Every point
has the same friction and restitution, including the painted lines. There is no turf to
yield, trap a nose, resist an edge or wear down. The construction follows the
[SportMaster acrylic court system](https://www.sportmaster.net/picklemaster-pickleball-surfacing-system/).

Wood contact coefficients are engineering estimates. The Coulomb coefficient is 0.65
for dry wood on a textured coating. The normal coefficient of restitution is 0.45,
giving a rebound height of about a fifth of the drop height in a straight impact.
The baton's rolling-resistance lever is 1 mm on the hard floor. None of these values
comes from measurements of kubb pieces on a finished court.

Six fixed pins occupy the standard stake positions. They use the same capsules as
other pitches (19 mm diameter, 150 mm proud of the floor). Four fixed timber boards
surround the court, 300 mm high and 50 mm thick. Their inside faces stand a metre
beyond each sideline and 3.5 m behind each baseline to leave room for the stance.
These are court design dimensions. The collision solver uses the engine's wood pair
friction and restitution at the boards and pins. A piece that clears one can leave
the enclosure. The painted boundaries still decide where a kubb can be raised.

### Aiming an inkast on acrylic

The pointer and touch plans use a table measured on the acrylic slab with the faithful
pieces. Each launch loft, spin and carry gives the mean rest along and across the launch
line. The plan intersects this curve with the marker's range and turns the launch by its
predicted sideways travel. The physics that follows the release is independent of the
table. A collision with a board, pin or another piece can change the rest.

`lua5.4 tools/courtaim.lua` generates both tables from 4,032 fixed launches on an empty
slab. Each cell samples 12 nearby carries and lofts at different headings, in both spin
directions for the nonzero spin settings. All pieces slept before the 12 s time limit.
`lua5.4 tools/courtaim.lua check` aims at 160 other markers, between the table nodes,
with the same clean hand. There is no random seed in either measurement. On desktop Lua,
the signed mean error down the pitch changed from +0.68 m with the grass allowance to
+0.04 m with the acrylic allowance. The median distance from the marker changed from
1.18 m to 0.75 m, and the 90th percentile from 2.30 m to 1.58 m. The table estimates a
mean rebound across contact attitudes. Individual runs on the hard court can finish far
from that mean even with an exactly repeated release.

### Aiming on Beach, Snow and Techno

The pointer and touch plans also use measured rest curves for sand, snow and grid.
Regenerate one with `lua5.4 tools/courtaim.lua beach`, replacing `beach` with
`snow` or `neon` for the other scenes. Each fit uses 4,032 fixed launches.
Beach and Snow use twelve pitch seeds (1000–1011). Techno has a uniform floor.

`lua5.4 tools/courtaim.lua check beach` (likewise for `snow` and `neon`) compares
the previous plan with the measured plan on the same 160 held-out markers.
Beach and Snow use terrain seeds 1100–1119. Errors are in metres from the marker.

| Scene | Median, previous → measured | 90th percentile, previous → measured | Mean forward error, previous → measured |
| --- | ---: | ---: | ---: |
| Beach | 0.20 → 0.20 | 0.59 → 0.48 | +0.04 → −0.03 |
| Snow | 0.29 → 0.26 | 0.67 → 0.61 | +0.12 → 0.00 |
| Techno | 0.41 → 0.27 | 0.81 → 0.80 | +0.17 → −0.02 |

The same held-out Beach check after adding whole-box contact gives a 0.20 m median
and 0.48 m 90th percentile with the existing measured aim. Mean forward error moves
from −0.03 m to −0.02 m. See the [pitch contact model](physics.md#the-pitch-180-built-switched-off-on-for-the-web-and-the-iphone)
for the terrain geometry.

These curves describe the materials and terrain in this version. Remeasure a
surface when its mechanics change.

### Aiming on compressed grass

Park, Camping and Tournament use one inkast rest table in the pointer and
touch plans. A clean hand at the chosen loft and spin is the reference. The
table gives mean travel along and across the release line on open ground.
A crowded group, course wind, a different release or a worn landing can
change where the kubb ends up.

With the 16.5 MPa/m grass response and 30 mm layer, `node tools/courtaim.mjs grass` produces
the two `grass` entries in `tune/drillaim.lua`. Its 4,032 releases use the
ordinary kubb and 12 terrain seeds (1000–1011). At every combination of
spin, loft and carry, four of the 12 trials use each scene. Both signs of
a nonzero spin see the same terrain. Each release starts on fresh grass
and runs to sleep. At each interior carry the table averages the measured
centroid and the linear prediction from its neighbouring carries. This single
smoothing pass preserves the range trend while reducing sensitivity to the
few contact attitudes sampled per pitch. For a marker at (0.3, 6) m and a
47° loft, the largest required speed change for a quarter-tap of spin falls
from 0.167 to 0.126 m/s. The swing and its spin mapping keep their calibration.

`node tools/courtaim.mjs check day` compares the previous grass aim with
the measured one on the same 160 held-out markers. Repeat with `night` and
`tournament`. These checks cover 3.70–7.69 m, 28–56° loft and spins of both
signs on seeds 1100–1119. Desktop Lua and Wasmoon 1.16 gave the following
distances in metres, rounded to centimetres. Every throw settled.

| Scene | Median miss, previous → measured | 90th percentile | Mean forward error | Mean sideways error |
| --- | ---: | ---: | ---: | ---: |
| Park | 0.37 → 0.33 | 0.80 → 0.75 | +0.14 → −0.04 | +0.01 → −0.05 |
| Camping | 0.39 → 0.34 | 0.84 → 0.83 | +0.11 → −0.02 | −0.03 → −0.05 |
| Tournament | 0.37 → 0.32 | 0.91 → 0.82 | +0.16 → −0.05 | −0.02 → −0.04 |

`lua5.4 tools/courtaim.lua repeat day` (also `night`, `tournament`) sends
the same release onto seed 1019 with grass compression disabled, then onto
fresh compressible grass, then onto the marks the second trial left. With
5 m planned carry, 40° loft and 22 rad/s planned spin, first contact on
rigid and fresh grass occurred on the same step in all three scenes.
Compression changed the fresh rest by 13 mm in Park and about 1 mm in
Camping and Tournament. Repeating onto the marks displaced the rest by
128, 226 and 62 mm respectively. This single release per scene checks that
wear reaches the next throw. The marker calibration averages fresh landings.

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

One or two buried roots lift the forest floor inward from the wooded sidelines.
The seed sets their position, length and bend. A root raises a smooth ridge in
the same height grid used to place pieces, collide with them and draw the pitch.
The design dimensions are a 10–18 mm crest and a soil shoulder about 0.2–0.28 m
on either side. The ridge tapers back into the surrounding ground at both ends.
The ground uses the grass contact material here.

`lua5.4 tests/lua/run.lua tests/lua/test_pitchground.lua` compares the same
seeded floor with and without its roots. On seed 77 the default client grid
shows a 13 mm rise at (1.25 m, 7.00 m). From the same release a kubb first
touches the ridge at 0.11250 s and the underlying floor at 0.11667 s.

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
the contact pose, slope and material under the piece. A rock or another piece can
intercept the throw.

`lua5.4 tools/courtaim.lua mars` measures 4,032 clean, fixed launches without
fixtures on the faithful set, over regolith pitch seeds 1000–1011. All reached
rest within the 12 s limit. `lua5.4 tools/courtaim.lua check mars` checks 160
other markers on terrain seeds 1100–1119. On desktop Lua, aiming first contact
at the marker finished a median 2.13 m away, with a mean overshoot of 2.10 m.
The measured aim finished a median 0.75 m away (90th percentile 1.49 m), with a
mean forward error within 1 cm of zero. The uncalibrated core retains the
first-contact marker. Neither aim changes the physics after release.

InSight found 1–2 cm of loose sand and dust over duricrust at its landing site.
The scene assumes a 1.5 cm layer that costs 0.30 J/kg of normal contact energy to
cross (a constant resisting acceleration of 20 m/s²). The crust's restitution
coefficient of 0.4 applies to the remaining energy. The resisting acceleration,
wood–crust restitution, friction of 0.6 and rolling resistance lever of 6 mm are
design estimates. There are no measurements of a wooden kubb striking this soil.
The model uses one contact surface and a loss of energy through the top layer.
It has no penetration geometry, displaced dust or lasting tracks. The 0.8% fall
and 14 mm relief describe a cleared patch chosen for play.
[DLR's InSight soil cross-section](https://www.dlr.de/en/latest/news/2024/explanation-found-for-encrusting-of-the-martian-soil/structure-of-the-martian-soil-directly-below-the-insight-landing-site)

Five embedded rock boxes occupy different strips between the king and baselines.
Their size, position and exposed height come from the pitch seed. Three are about
a kubb's width, and two are roughly 25 cm across. Ground geometry supplies the
height beneath each. A client's `ground` call exposes the same boxes in side A's
coordinates. Bodies collide with them. The raising and punishment searches also
respect their footprints. The player can aim around a rock; the computer's target
selection has no rock-avoidance strategy. The rover, NASA set art and suspended
dust are for clients to draw.

## Trying the Playdate pieces in Black & White

An offline host can select `monochrome` in its first `useTune` call. In Black &
White, a baton weighs 250 g and has rounded ends, a kubb weighs 400 g with
square edges, and the king weighs 1.2 kg. They use the core's flat-pitch
contacts and the core's drag and inkast aiming tables on grass, sand and snow.
The touch controls continue to use the pointer tune. A world keeps its own
piece and contact settings, including while another scene's throw is sliced.

With the same releases and target positions under Wasmoon, 64 trajectories per
surface matched the Playdate's vendored core and device settings at every
sampled pose and final rest. An independent 64 Park trajectories matched the
ordinary pointer host. The comparison exercises identical physical inputs.
Crank and touch still produce their own strokes. Two hosts playing or
rebuilding the same experimental match must select the same tune.
