# Piece model and checks for 3.2

The default release profile stays at the control while the development build is evaluated.
Use [U.S. Championship Rules v4.0, section I.B](https://www.usakubb.org/_files/ugd/3aa048_8c85ba7f0ffd4381b1d463d766307189.pdf#page=2)
for the envelopes. The King uses the upper size. Weights are recommendations.
Photos inform the profiles where the rules leave them open.

| Piece | Millimeters | Recommended g | Session control g | Study assumptions |
|---|---|---|---|---|
| Kubb | 70 × 70 × 150 | 300–500 | 460 | 6 mm long edges, 1.5 mm returns at the ends |
| Baton | Ø44 × 300 | 200–300 | 320 | flat ends, 7 mm rim |
| King | 90 × 90 × 300 | 800–1,300 | ~1,521 | nine tips, legacy 7.3% groove depth |
| Pin | Ø19 × 150 exposed in control | — | fixed | estimated exposed length 130–135 mm on one set |

The radius estimates still need verification. The control values were wrongly described
as scale readings. The King uses the Kubb density over a full box. Keep mass fixed
in the shape comparison. The baton and King control weights exceed the recommendations.

## Ownership

- Define physical sizes once in `core/piece.lua`. Rules, launch dimensions, rigid bodies
  and drawings read them. The Playdate can use the inexpensive box and capsule.
- The rounded block is an inset box plus a disk and a ball. Its analytic support
  gives rest height, ground contacts and projected extent. Its signed distance
  gives the gap and normal for a baton, pin or block. Release clearance calls
  the same rim and shaft contact routine as flight.
- `core/roundcontact.lua` samples the inset boundary of both blocks, including
  edge interiors. Six chords per quadrant miss at most 0.039 mm radially on the
  inset arc. This bounds that approximation only. Deep overlaps, fast grazing
  contacts, contact selection and substep sensitivity need separate checks.
- `core/wood.lua` tessellates the profile for `wood.piece`. The flat clients can
  project the same vertices through `wood.geometry`. A convex silhouette bounds
  the paint and shadows. Crown grooves still require drawing detail.
- Known approximations include the King's uncut contact top, a fixed capsule for
  the pin, sampled baton rims and a capsule in parts of baton pair contact. Inertia
  still uses uniform boxes and a cylinder. Mass centers are at the model origins.
  The inspector shows ideal surfaces. It does not claim a perfect collision mesh.

## Reproduce from the engine root

Run `lua5.4 tools/inspect-pieces.lua > build/pieces.html` after creating build/.
Open the result locally. The end view queries the solver at one-degree intervals.
The old 7 mm cuts create a 9.90 mm face. The separate 10 mm baton allowance was
a contact approximation. Exactly balanced at 45 degrees, the rounded piece has
a single line of support. Do not add a kick to force an outcome.

Run `node tools/geometrycheck.mjs rounded drops`. Substitute `control` for the
old shape. Use modes `groups`, `flat`, `matches` and `terrain` separately. The
native reference harness takes `tools/geometrycheck.lua touch rounded drops`
and likewise for the other modes except terrain. Compare the emitted fields
byte for byte. Spin rows bracket the first full step with a ground impulse.
The flat experiment changes just the nominal lean to horizontal on the original
zero-turn throws. It is a causal control, separate from the player implementation.

| One meter, 42 group throws | Wood first | Total down | Three or more |
|---|---:|---:|---:|
| Control | 0 | 106 | 22 |
| Control, horizontal | 42 | 163 | 36 |
| Rounded | 0 | 106 | 23 |
| Rounded, horizontal | 42 | 156 | 34 |

These are paired simulations of seven layouts in two pitch frames at lateral
offsets −30, 0 and 30 mm. Exclude the six single controls. No match frequencies
can be inferred. With only the geometry changed, in 180 isolated drills the old 14 bevel and two end rests
became zero bevel and five end rests. Three were high spin (seeds 228, 233, 257).
For those three the first impact step left 3.2–3.6 rad/s of 25 rad/s axial spin.
Check the contact torque and dig response before drawing conclusions. Zero on
the control dial still gives 3 rad/s. There is no rule to force drilled pieces down.

The rounded run of `lua5.4 tools/physfuzz.lua --set body.rounded=1 --n 300 --seed 1
--only energy,penetration,rest,finite --surface grass` flags 1:297, a tilted baton
at the King (+0.0064 J in a step). With the development profile, check grass 1:297 and 1:126
and sand 1:157. Add `--set world.contactOnPressure=1` to the command above.
Inspect individual cases even when the aggregate gate passes.

## Play the development build

Run `node tools/development.mjs --field` in this checkout. It builds
`build/development` with the rounded pieces and the flat hand on for both
pointer and touch. Omit `--field` for the ordinary practice layout. Never
distribute these bundles or use their recordings with a released client.
The version in their local manifest identifies the source branch only.

In the web preview checkout, run `npm run build`, then
`PORT=4392 node tools/engine-preview.mjs /path/to/build/development`.
Open http://127.0.0.1:4392/practice/ in a fresh browser profile. The five
field Kubbs have 10 mm gaps. Throw normally from the advantage line.
RESET restores the group. KUBBS switches to drills and BATONS brings it back.
For the Apple host, from ThrowingWoodKit run
`KUBB_DEVELOPMENT_ENGINE=/path/to/build/development KUBB_FIELD_PRACTICE=1 swift test --filter developmentPieceProfile`.
Neither host changes the vendored engine.

The ordinary hand and the short hand use the same ARC input. The short
hand holds a level baton with zero turn through 1.1 m, including on a
mistimed or weak release. Release timing still changes the line. The grip
eases into the regular wrist by 2 m. These distances and a nominal speed
of 7 m/s are design choices. At one meter the default line descends 3.1°.
A horizontal baton can travel downward. No power mode has to be selected.

Solve the carry to the leading end. For a level blast the center of the end
is aimed one rim radius below the top of a standing Kubb. This is a provisional
high strike, independent of the number of pieces behind the first one.
The vertical aim transitions to the usual target height with the arm.
Aiming the center at the marker throughout the change of grip caused
grazes. Lowering the whole end onto the face reduced the torque arm.
The low hand stays back from midfield even when the marker is behind the
front row. Its clearance comes from the stance, marker and pitch geometry.
The hand can release behind the feet. When it does, automatic stance checks
whether the trailing end can descend onto the thrower's own line Kubb.
It uses the default arc and carry, leaving manual stance and the marker alone.
Weak swings respect the same minimum turn as their plans. The recorded
action is checked against the same model.

Free aim uses a Kubb-height reference across gaps. Crossing the 25 cm snap
radius used to change the power target even at a fixed distance. Only an
explicit tap snaps in mixed practice. A King-only objective uses King height.
Drills and targetless throws have separate plans.

## Verify the playable profile

`tools/development-profile.lua` supplies the switches for the local build
and both host probes. Run `node --test tests/node/development.test.mjs`
to play the same saved timed input through the bundled session on both
pointer and touch tunes. The test also runs in the regular Node suite.
It checks this particular row, including reset. There are no gameplay
rules for how many pieces fall.

Run `node tools/geometrycheck.mjs development sweep` for the full profile,
or use `development player` for one meter. Compare with `control groups`
(original), `rounded groups` (shape only) and `control sweep` (hand only).
Each cell totals fallen Kubbs on 42 throws, excluding the single targets.
ARC 45 is a slider setting. The actual launch angle varies with distance.

| m | Control | Development | Control ARC 45 | Development ARC 45 |
|---:|---:|---:|---:|---:|
| 1 | 106 | 159 | 16 | 49 |
| 1.5 | 130 | 136 | 58 | 29 |
| 1.75 | 123 | 108 | 66 | 24 |
| 1.8 | 128 | 104 | 78 | 24 |
| 1.85 | 124 | 108 | 84 | 28 |
| 1.999 | 120 | 107 | 23 | 22 |
| 2.001 | 100 | 101 | 32 | 24 |

At one meter, 42/42 reached wood first, 36/42 took at least three and
none blanked. The six packed-row trials took 27 of 30, up from 7.
Intermediate distances and higher arcs remain open concerns. The legacy
wrist still switches half-turns as the ARC setting passes 90. A continuous
release across two meters does not guarantee continuous rotation over ARC.

### Ground contact

A candidate contact is a prediction. The development solver keeps free
flight until the velocity solve produces a positive normal impulse. It
only records a turf lever when a piece presses the ground. For a regression
test, compare the same spinning piece a few millimeters off the surface and
300 mm higher. Until the first impulse the paths must differ only in height.

For a second sample, run `node tools/geometrycheck.mjs development drops --held-out`
and repeat with `control` and `rounded`. Count the single rows. The spin rows
bracket the first full step with ground pressure. The native harness takes
`tools/geometrycheck.lua touch development drops --held-out`.

| Seeds 261–460 | Edge rests / 600 | End rests / 600 | Strong-spin end rests / 400 |
|---|---:|---:|---:|
| Control | 41 | 10 | 6 |
| Rounded only | 0 | 12 | 10 |
| Development | 0 | 14 | 8 |

The two hosts agreed on the 672 launches, all 780 drill cases, the six
terrain fixtures and the three Pro match traces. All drills came to rest.
The solver still leaves too many spinning pieces upright. On uniform turf,
rotating the throw and wind together can change the rebound in the player's
frame. A common friction step removed the heading dependence in the first
impact check but created other energy increases in stress tests. That change
is excluded. Check the friction solve and dig resistance separately.
