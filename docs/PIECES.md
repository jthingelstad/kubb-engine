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
can be inferred. In 180 isolated drills the old 14 bevel and two end rests
became zero bevel and five end rests. Three were high spin (seeds 228, 233, 257).
For those three the first impact step left 3.2–3.6 rad/s of 25 rad/s axial spin.
Check the contact torque and dig response before drawing conclusions. Zero on
the control dial still gives 3 rad/s. There is no rule to force drilled pieces down.

The rounded run of `lua5.4 tools/physfuzz.lua --set body.rounded=1 --n 300 --seed 1
--only energy,penetration,rest,finite --surface grass` flags 1:297, a tilted baton
at the King (+0.0064 J in a step). Repeat on sand and snow. Evaluate per-case
failures even when the existing aggregate gate passes.
