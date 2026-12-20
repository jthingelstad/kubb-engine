# Piece model and checks for 3.2

The 3.2 pointer and touch sessions use this model. The
offline preview adds a practice layout to the same engine. Playdate
uses the core defaults. The [3.2 adoption guide](CLIENTS.md#320) explains
the cutoff for earlier recordings.
Use [U.S. Championship Rules v4.0, section I.B](https://www.usakubb.org/_files/ugd/3aa048_8c85ba7f0ffd4381b1d463d766307189.pdf#page=2)
for the envelopes. The King uses the upper size. Weights are recommendations.
Photos inform the profiles where the rules leave them open.

| Piece | Millimeters | Recommended g | 3.2 g | Earlier session g | Profile assumptions |
|---|---|---|---|---|---|
| Kubb | 70 × 70 × 150 | 300–500 | 400 | 460 | 6 mm long edges, 1.5 mm end returns |
| Baton | Ø44 × 300 | 200–300 | 250 | 320 | flat ends, 7 mm rim |
| King | 90 × 90 × 300 | 800–1,300 | 1,200 | ~1,521 | nine tips, 6 mm flats, 21.9 mm cut depth |
| Pin | Ø19 × 150 exposed | — | fixed | fixed | 2 mm rim, estimated exposure on one set 130–135 mm |

Field masses are nominal choices within the recommendations. Neither column
records scale readings. The historical session derived King mass from the
density of the Kubb over a full box. That and the old baton override exceed
the recommended ranges. Pin dimensions, radii and the crown cuts remain
estimates. About 80 mm of buried pin is separate from its exposed height.

## Release 3.2.0, December 17

- All computer turns, including the opening toss, go through the same
  `plan.timedLaunch` as the player. The computer uses Standard. Beginner,
  Club and Pro choose strategy, tap errors and legal TILT positions. A
  player's Easy, Standard or Hard setting stays independent. Replay a
  noisy throw through the touch reader in `test_shared_hand.lua`.
- The SPIN slider is signed. From zero to one mark, the magnitude rises
  continuously from 0 to 25 rad/s. Each further mark adds 22 rad/s.
  The inverse mapping checks the plan on replay. A neutral release can
  start turning when air or ground applies torque.
- The marker estimates where a clean drill may stop. See
  [the measurement method](#measuring-the-drill-marker). A real throw
  can still run past the marker, go out or hit another piece.
- Loaded contacts now transport angular momentum across the pose update.
  Two saved low, spinning drills both settle on a side at 240 Hz. The
  final positions remain sensitive to which corner lands first.
- Ground drag used to switch abruptly as a block passed about 30°.
  Blend end and side resistance by the squared vertical component of
  its long axis and its complement. Apply resistance at contacts carrying
  pressure, including the slip created by spin. Limit the impulse so the
  combined force and torque cannot add kinetic energy. The blend and
  turf coefficients need field evidence.
- A returned Kubb could overlap a standing neighbor before the next
  launch. Check the occupied space at the return, even on the last throw.
- For a shaft over a crown groove, retain the other flank when it also
  lies in contact range. Otherwise a micrometer either way can reverse
  recoil as the single nearest tooth changes. Tests cover either groove
  axis, reflected setups, gaps, contact order and recoil after one step.

- Use the full two-dimensional friction calculation on wood as well as
  turf. Follow a load through all supporting pieces before letting a
  stack sleep. Two neighbors touching in the air have no ground support.
- Separate distinct corner arrivals on fast drills. Solve the resisting
  torque while updating pressure and slip. A contact that loses all its
  pressure loses the associated torque too.
- Follow each corner around the foot and share fast grass impacts over
  a finite loading distance. See [Grass contact](#grass-contact) for
  the provisional stiffness and limitations.

- Discard unloaded trial impulses before rebound and report only
  contacts that retain a positive net load. In a three-piece drill,
  pressure reaches the second neighbor through the first. It used to
  jump directly to the farther piece when the launch moved 10 µm.
  Compare `test_pair_rotation.lua` and `test_support_symmetry.lua`.
- Measure tangential convergence by vector length. Turning the entire
  contact patch through 45° should leave that decision unchanged.
  On a centered strike, include both equally deep supports where a
  flat baton end meets a rounded edge. Keeping just one gave the baton
  a spurious 0.091 m/s of sideways speed in the 1.8 m regression.
- A set of four contacts on nearly parallel faces can alternate
  between different choices of which points bear a load. At the
  iteration limit a trial still had roughly +0.406, −0.023, 0 and
  −0.382 N·s on those points. Clipping only the negative loads let
  energy grow without bound. When that search fails, solve the small
  subsets for nonnegative loads with no remaining closing point.
  `test_impact_energy.lua` checks each tick of the 2 m strike in both
  directions, including contact with the rear Kubb and natural rest.

Run the focused checks with
`lua5.4 tests/lua/run.lua tests/lua/session/test_{equipment,flat_hand,shared_hand,cpu_guide,packed_impact,support_drag,rim_load,pair_rotation,coupled_dig,ground_split,ground_foot,support_graph,crowded_lower,long_baton}.lua`
in a shell with brace expansion. For a visual comparison generate the
inspector below. Earlier results farther down are checkpoints in the
development history. Reproduce historical controls on their original
commits. Today the shape comparison uses the current session tune.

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
- The rounded profile uses a cylinder with flat ends and a circular lip for
  batons and pins. The field sets the pin height before the final bounding
  radius is computed. Both client meshes use the same dimensions.
- The carved King now uses the same crossed grooves for distance queries,
  crown edges, the mesh and the normalized contour exported to both painters.
  The flat painters simplify the interior when looking down. The ground
  support and broad phase still bound the tips by the outer envelope.
  Rim contacts use finite samples. The inspector shows the ideal surface.
- Compute volume and moments from sections through the rounded stock,
  including the cuts. The simulation still places mass centers at the
  model origins. Uniform wood would put the King's center about 6.19 mm
  below its origin. The inspector reports this separately. Moving the
  reference frame would also affect poses, support, replay and rendering.

## Reproduce from the engine root

Run `lua5.4 tests/lua/run.lua tests/lua/session/test_pin_contacts.lua`.
The old pin was domed in the solver. A direct substitution of the visible
lip still missed contact when the pin fit inside the flat baton end.
Rod pairs now test both lips against the actual surface of the other rod.
A level shaft across an end rests along a chord clipped to both pieces.
The checks include a 0.1 mm gap and overlap in both orders, a custom
pin height override, every mesh vertex and centered drops at four headings.
On 168 drops of a baton or Kubb onto a pin, both math hosts reported the
same results at logged precision. All settled without a timeout. The
largest observed single-step energy gain was 2.6 mJ.

Run `lua5.4 tools/inspect-pieces.lua > build/pieces.html` after creating build/.
Open the result locally. The end view queries the solver at one-degree intervals.
The old 7 mm cuts create a 9.90 mm face. The separate 10 mm baton allowance was
a contact approximation. Exactly balanced at 45 degrees, the rounded piece has
a single line of support. Do not add a kick to force an outcome.

Run `node tools/geometrycheck.mjs rounded drops`. Substitute `control` for the
old shape. Use modes `groups`, `flat`, `matches` and `terrain` separately. The
native reference harness takes `tools/geometrycheck.lua touch rounded drops`
and likewise for the other modes. Compare the emitted fields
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
Check the contact torque and dig response before drawing conclusions. In this earlier experiment zero on
the control dial still gave 3 rad/s. The release gives zero. There is no rule to force drilled pieces down.

With only the shape change, a tilted baton at the King (grass 1:297)
gained 0.0064 J in one step. See the contact checks below for the full profile.

## Play the development build

Run `node tools/development.mjs --field` in this checkout. It builds
`build/development` with the rounded pieces and the flat hand on for both
pointer and touch. The two tunes use the same physics with or without the fixture. Omit `--field` for the ordinary practice layout. Never
distribute these bundles or use their recordings with a released client.
The version in their local manifest identifies the source branch only.

In the web preview checkout, run `npm run candidate` to play a local solo
game. To use a fixed address for practice, run `npm run build`, then
`PORT=4392 node tools/engine-preview.mjs /path/to/build/development`.
Open http://127.0.0.1:4392/practice/ in a fresh browser profile. The five
field Kubbs have 10 mm gaps. Throw normally from the advantage line.
RESET restores the group. KUBBS switches to drills and BATONS brings it back.
For the Apple package host, from ThrowingWoodKit run
`KUBB_DEVELOPMENT_ENGINE=/path/to/build/development KUBB_FIELD_PRACTICE=1 swift test --filter developmentPieceProfile`.
For the web checkout use the same two variables with
`node --test tests/game/field-practice.test.mjs`. Both hosts exercise
timed release, sliced flight and playback from the saved practice
checkpoint. Check the first wood contact against the separate ground
time. A list of piece contacts alone cannot rule out a skip.
The Apple test uses PitchSession on macOS. To build the separate unsigned
Simulator app from the Apple checkout, run
`python3 tools/field-preview.py /path/to/build/development`. This tests
the package and builds the preview without installing it. Launch on
demand with `python3 tools/field-preview.py --play iPhone`. The regular
app still loads its bundled release. Neither host changes the vendor.

The ordinary hand and the short hand use the same ARC input. The short
hand holds a level baton with zero turn through 1.1 m, including on a
mistimed or weak release. Release timing still changes the line. The hand stays low through 2 m. The grip
allows more turn as the lower end gains clearance over standing wood.
The hand returns to full height by about 2.89 m. These distances and a nominal speed
of 7 m/s are design choices. At one meter the default line descends 3.1°.
A horizontal baton can travel downward. No power mode has to be selected.
Both the 3.2 session and the offline preview report `aim.plan.flatBaton`
on baton throws. True means the baton stays horizontal without turning
at planned power. A low ARC alone cannot tell the client whether that
happens. Drills omit the field.

The guide, shoulder camera and fallen-piece warning now use the same
sampled path. The earlier parabola joined the right endpoints but missed
the middle of a high shot by up to 36 mm at 8 m. The new guide steps the
baton center with the world's drag and free motion. It still leaves wind
and the actual stroke to the player. Run
`lua5.4 tests/lua/run.lua tests/lua/session/test_height_switch.lua` to
compare the samples with a free body within 1 mm in both pitch frames.
This checks the guide through first contact, without predicting a bounce.

Solve the carry to the leading end. For a level blast the center of the end
is aimed one rim radius below the top of a standing Kubb. This is a provisional
high strike, independent of the number of pieces behind the first one.
Keep this line through 2 m. The wrist transition previously lowered the
reference from 143 to 105 mm and reduced the speed required to reach it.
At 1.8 m the default speed is about 7.05 m/s. As the hand rises
back to full height, the reference returns to 105 mm. An overpowered drive can graze the top. Test different powers.

Choose the number of half-turns from the default posture at this range.
Holding the target fixed and adjusting ARC previously changed the leading
end. At 1.8 m, moving the setting from 89.99 to 90 took the predicted
arrival from 90° to 247°. Both now predict a level arrival. The launch
still responds to the slider. Range still selects a discrete technique
on longer throws. Check those boundaries separately.
The low hand stays back from midfield even when the marker is behind the
front row. Its clearance comes from the stance, marker and pitch geometry.
Automatic stance checks whether the tail can descend onto the thrower's
own line Kubb, even if the centre starts ahead of the feet. It projects
the rotated piece along and across the throw and checks the default carry
past the far edge. If the usual inward step is blocked it also tries
outward. Manual stance and the marker stay where the player put them.
Weak swings respect the same minimum turn as their plans. The recorded
action is checked against the same model.

Free aim uses a Kubb-height reference across gaps. Crossing the 25 cm snap
radius used to change the power target even at a fixed distance. Only an
explicit tap snaps in mixed practice. A King-only objective uses King height.
Drills and targetless throws have separate plans.

### Reachable POWER on the timed meter

On a flat grass pitch, stand 0.8 m behind the baseline and aim straight
at a base Kubb. At ARC 15 the previous plan put the centre of POWER at
181.74° while both clients let the throw down at 175°. The development
session raises only the lower limit of ARC until the solved backswing
fits, leaving at least one touch tick before letdown. Here the limit
becomes ARC 18.46, or about 8.15° of physical loft. The centre is
reachable. Part of the late side of the bar can still be past letdown.
The limit is independent of the human meter's band width.

Moving the stance back up to the baseline restores a previously chosen
lower ARC. A drill retains its own ARC range. The Playdate and 3.1
session plans retain their existing limits. Run
`lua5.4 tests/lua/run.lua tests/lua/session/test_timed_power.lua tests/lua/session/test_throwlevel.lua`
for stance, validation, replay and the two difficulty settings.

## Verify the playable profile

`tune/faithful.lua`, `tune/faithfulplan.lua` and `session/throw.lua`
supply the session defaults for the standard build and both host probes. Run `node --test tests/node/development.test.mjs`
to play the same saved timed input through the bundled session on both
pointer and touch tunes. The test also runs in the regular Node suite.
It checks this particular row, including reset. There are no gameplay
rules for how many pieces fall.

The same suite runs `node tools/geometrycheck.mjs development contacts`.
These 16 group throws check for wood before grass, pair contacts only
after the baton arrives, natural rest and the post-impact energy limit.
Earlier solvers fail this check on the touching row at 1.8 m (10fe091)
and the offset pairs at 1 m (f790d47).

### A centered drive at 469397a

A level baton can arrive with its leading end dropping fast. At 1.8 m
the earlier throw hit the front of the row as hard as an isolated target.
The next block pushed back. The tail hit grass soon enough that the
baton then pressed low on the first block, helping it stand back up.
In a row with 10 mm gaps the first four rocked back and the last fell.

Use the release height at the end of the level grip (1.1 m) through 2 m.
Solve the shallow launch angle for the existing speed, gravity and drag.
That sets the initial ARC. Players can change it. A release tap adjusts
direction only. Limit wrist travel so the baton clears the player's own
standing wood. Neither target count nor spacing enters the calculation.
The height is a model assumption. There is no change to mass, friction,
the contact solver or the ruling for a fallen Kubb in this fix.

Run `node tools/geometrycheck.mjs development drive` for 140 centered
throws on both sides and two pitches. Read the five digits front to back,
with 1 for down. On side A, practice seed 2086116039, 1.8 m, 10 mm gaps,
nearest power tick and exact release, both versions reached wood at
228.1 ms at the same launch speed of 7.0485 m/s.

| Quantity | 9057793 | 469397a |
|---|---:|---:|
| Release height | 519 mm | 256 mm |
| Initial trajectory | −4.38° | +5.10° |
| Rotation | 5.55 rad/s | 1.39 rad/s |
| First normal impulse | 1.239 N·s | 1.205 N·s |
| Wood to grass | 31.8 ms | 49.5 ms |
| Front block peak lean | 17.1° | 25.8° |
| Fallen | 00001 | 11111 |

Each gap below has 24 throws from 1.5 through 2 m at 10 cm intervals,
excluding the 1 m control. Totals count fallen pieces.

| Gap | Touching | 5 mm | 10 mm | 20 mm | 40 mm |
|---|---:|---:|---:|---:|---:|
| 9057793 | 24 | 24 | 24 | 24 | 104 |
| 469397a | 24 | 26 | 68 | 95 | 113 |

The touching row still moves together until the last piece separates.
Small changes of pitch and release can change which pieces fall.
In `development ticks`, 64 of the 96 longer 10 mm trials took multiple
pieces, 32 took one. Total down rose from 96 to 258. The equivalent
touching rows still took 96. The regression tests check clearance,
impulses, ground timing and natural rest without awarding a multiple.

### Group comparisons

Run `node tools/geometrycheck.mjs development sweep` for the full profile,
or use `development player` for one meter. Compare with `control groups`
(original), `rounded groups` (shape only) and `control sweep` (hand only).
Each cell totals fallen Kubbs on 42 throws, excluding the single targets.
ARC 45 is a slider setting. The actual launch angle varies with distance.

| m | Control | Field | Control ARC 45 | Field ARC 45 |
|---:|---:|---:|---:|---:|
| 1 | 106 | 142 | 16 | 42 |
| 1.5 | 130 | 129 | 58 | 55 |
| 1.75 | 123 | 130 | 66 | 59 |
| 1.8 | 128 | 146 | 78 | 62 |
| 1.85 | 124 | 148 | 84 | 60 |
| 1.999 | 120 | 137 | 23 | 66 |
| 2.001 | 100 | 137 | 32 | 62 |

At 469397a all 294 default group shots reached wood first. The 42 at
one meter stayed at 142. The other 252 took 827, with at least three
down on 188 throws. ARC 45 took 364 across the same longer layouts.
The breakdown above includes misses and single knockdowns.

At 9f81224 all 294 default group shots reached wood first. At 1 m,
35/42 took at least three. The default took 142 at 1 m and 734 over
the longer distances, up from 133 and 731 at 44e2ab7. ARC 45 stayed
at 42 close up and dropped from 222 to 206 farther out. An older
preview took 159 and 867, with 51 and 263 at ARC 45. Keep the losses
visible. The reflected cases and repeated layouts are controlled
comparisons, not independent samples of tournament play.

Use `node tools/geometrycheck.mjs development sweep --legacy-masses` to
restore the historical mass overrides alone on the current profile.
In the earlier isolated mass comparison, moving to the in-range values
took totals from 159 to 140 and from 867 to 740. The set of fallen pieces
changed on 124 of 294 default group shots. The new inertia and turf work
came afterwards. Do not attribute the full difference to one change.

Older `tools/arrivalprobe.lua` sweeps could label both trials differently
while using 460 g and 320 g in both. The tool now switches the override and
checks both orders in the development suite.

Run `node tools/geometrycheck.mjs development ticks` for 224 paired
direct shots. Hold release fixed and compare ideal power with the nearest
touch tick and its two neighbors. These probes isolate power rounding.
Actual timed controls run in the two client tests. Compare the raw ground
seed 0 and practice seed 2086116039 on both sides.

### Earlier centered throws at 9f81224

On practice seed 2086116039 from
side A, 1 m, the three power ticks in increasing order took five, five
and three. The earlier saved 7.0034 m/s throw clears five. At 1.8 m
the centered packed throw took only the rear Kubb. On the raw pitch, impact propagated from the
first piece at 228.1 ms to the last at 250.5 ms. ARC 45 reached the
first at 407.8 ms. Its peak kinetic energy was 726 mJ against 2,312 mJ
on default. None fell on that arc.

At 1.8 m with the same swing, the first impact time, energy and impulse
match a single target in both pitch directions at default and ARC 45,
90 and 165. The baton reaches wood before grass. The next Kubb can
reverse the front one's rotation. After the baton hits grass, a later
push below center can help the front piece back up. In mobile Chromium,
a 15 mm drag took three, two and three at 1.5, 1.8 and 2 m respectively.
Center took one at each distance.
The offsets were right, left and right.
There is no automatic offset or additional knockdown force.

### Contact checks at 9f81224

- Rotate an isolated strike around the normal to the face. The
  two off-center friction directions affect each other. Solving them
  independently and clipping their sum made the result depend on the
  axes. A square end also needs the same physical supports after rotation.
  Choose them in the face frame and retain the same feature on numerical
  ties. Across two striking pieces, three tilts, two speeds, six rotations
  and both pitch frames, both bodies' velocities agree within 1e-8 after
  undoing the rotation. The original discrepancy reached 27 rad/s.
- Five identical blocks approach a common velocity of 0.2 m/s after
  one moving at 1 m/s compresses a touching row without rebound or
  gravity. Four passes left the outer pieces at 0.294 and 0.133 m/s.
  The test requires every speed to be within 0.002 m/s of the
  momentum prediction. Check impulse convergence per connected group
  through both stages even inside the 0.5 mm position tolerance.
  Stop at the usual tolerance or 32 passes. The limit can bind.
- A baton tip sliding over sand could alternate between an excessive
  impulse and zero load. The first 300 sand trials included 12 excessive
  penetrations and three energy failures. A slanted rim couples the
  pressure and friction impulses. Let k = μ ‖Knt‖ / Knn bound the ratio
  of their effects on normal speed. Divide the correction by sqrt(1+k²).
  For aligned sliding the magnitude of the remaining error
  factor is at most sqrt(2)−1. Test against an analytical sliding tip
  at gains 0.99, 1, 1.01 and 1.6 in three orientations. This changes
  the iteration, leaving the friction limit intact.
- Applying the turf couple after the solve could turn sticking into a
  skid. In the ten previously upright spinning trials, solving it with
  the ground reaction reduced the worst first-contact slip from
  1.09 m/s to under 0.0001 m/s in the isolated correction test.
  A separate timing error could treat two arriving corners as one
  edge. In each nominal substep estimate their arrival using gap,
  point velocity and gravity. Split just past the first arrival only
  when the difference exceeds the estimated second-order error.
  Allow one split per connected group. Verify the signed spin against
  512 subdivisions and check equal pressure on a simultaneous edge.
  A distant landing formerly reversed +21.42 rad/s to −1.25 rad/s.
  Running separate intervals preserves both impulses and spin.
- A four-piece stack in a prior match stayed awake for 12 seconds.
  Each upper piece remembered the other as its last contact, losing
  the two pieces carrying their weight. Trace positive vertical force
  through actual net pressure, including friction, to the pitch or a
  fixed or sleeping body. The same turn settled after 2.075 seconds.
  The sleep duration, thresholds and time limit are unchanged.

### Earlier checks and implementation notes

The tests below document the steps leading to the current profile.
The historical counts and timings apply to their respective builds.

The circular end used to pick contact points from the baton's own
orientation within five degrees of a square hit. Rolling the wood around
its long axis could even make a 0.05 mm ground overlap disappear.
The rounded profile takes the support toward the other surface, with a
fixed transverse direction for a perfectly square hit. The launch uses
one coordinate frame for a level baton without turn. TILT still records
the selected plane. At −20°, 0° and +20° the same one-meter timed input
used to take three, five and two. Now its entire timeline is identical
at all three settings, including the contacts after impact.

As the baton rocks through vertical the lowest point can move across
the whole end in one step. Keep each cached ground load on the nearest
sample of the rim. A change of 0.002° previously moved a load about
30 mm to the other side. Only the world step updates this history.
Preview and collision queries leave it alone.

Rule II.B.1 permits a straight throw from the advantage line at field
Kubbs ([rules notes, p5.1](reference/observations/web-us-rules-v4.md)).
In that situation, a 20° TILT setting plus 11° of finger cant used to
produce a helicopter call on an end-on baton with zero angular velocity.
Keep both numbers in the action. The validator reconstructs the grip and
uses the receiving pitch to check the exception. The same 31° on a
turning baton is still illegal. At 1.5 m and ARC 90 the wrist can cancel
the turn at planned power. Extra power can start it again. Check rotation
at the recorded speed and reject even a small change that would switch
the verdict or select a different physical frame.

Both clients check POWER against the engine's 30° backswing threshold.
The development dial supplies the last safe tick below 180° for accepted
timed releases. At ARC 165 a stop of 179.9996° used to round onto the
crank overrun. The emitted stroke now stays inside the band and launches
at 51.3° from 1.8 m. Feedback still uses the tap time.

Keep the comparisons separate. Commit 88d933c took 159 at 1 m and 104 at
1.8 m. After the wrist and height changes alone (b4223ac), those totals
were 159 and 131. Solving ground friction in both directions and correcting
contact history reduced them to 137 and 130 at 07a1859. Removing premature
wakes and repeated impacts changed individual throws in both directions.

Read `peak_mJ` as sampled kinetic energy for each Kubb, in layout order.
Sampling only at 240 Hz missed fast transfers. The probe now also samples
after the solver on substeps with a pair contact. For example, the first
two impacts of the centered A-side packed row at 1.999 m were only 2.1 ms
apart. The first Kubb reached 2,936 mJ, compared with 2,937 mJ at 2.001 m.
Both now lose just the last piece. In `lean_deg` the first three settled
around 23.7° and 23.1° respectively. This records the final pose only.
`first_wood_z_mm` is the first reported contact point. The axis and
the rest of the contact patch may be at other heights.

### Contact surfaces

A block corner touching the flat end of a baton used to fall between
sampled rim points. Test the block's support against the end disk and
extend the shaft to the start of the rim. Discard the temporary capsule
domes there. The checks include both ends, with 0.1 mm overlaps and gaps.
For each block pair use each piece's own surface for the friction lever.
A midpoint misplaced each lever by half the gap.

An edge can be skipped when both endpoints project beyond the opposing
support plane plus the search margin and the generator radius. Keep both
ends for a possible crossing. As deeper samples arrive, the 0.15 mm band
of eligible contacts moves inwards. Tighten the remaining search to that
band. The tangent planes at both ends also bound the entire edge from
below. Skip bisection if the combined bound already excludes the edge.
The geometry suite compares every selected feature, gap, normal and point
to full sampling in 1,760 poses and pair orders, including close-to-parallel
faces and larger search margins (seed 6253).

Time the same offline practice stroke on the desktop web host, changing
only the search above. In two runs of five timed throws per build, the
one-meter median fell from 272–279 ms to 203–204 ms. At 1.8 m it fell from
278 ms to 214 ms. Individual slices still exceeded the 4 ms target. These
figures measure solve time on one machine, with other tests running.

Within one contact step, the normals, lever arms and inverse masses are
fixed. Build the pressure matrix and factor it once. Solve a smaller
system separately when a point lifts. A rounded edge search also returns
its normal with the distance, using the same inset sizes throughout.
The full-precision body states matched the previous solver at every step
of the 12 contact cases and the three Pro matches. In two paired desktop
runs of five timed throws per build, the 1.8 m median went from 181–183
to 165–170 ms on default and from 127–128 to 108–110 ms at ARC 90.
These are compute times, excluding the screen's wait between frames.
The Node development test reports the one-meter solve with a 4 ms
budget and compares its timeline to single steps and uninterrupted play.

### Motion between impacts

Under zero external torque the implicit gyro step dissipated transverse
rotation. In two airborne intervals from Pro seed 901, the attitude
drifted 7.53° in 204 ms and 32.25° in 319 ms. On the first of these a
Kubb lost 6% of its rotational energy before its next contact.

For a body with equal transverse inertias the long axis turns about the
fixed angular momentum vector. Combine that turn with the remaining spin
about the long axis. The 48 cases in `test_free_turn.lua` check energy,
momentum and attitude on each step in both integration paths. Start from
the original spin only when the contact solve finds no load and there is
no air torque. An impact still uses the loaded solver.

### Rotation of the faces in flight

With four normalized first-order turns per frame, a free spin of 69 rad/s
rotated the faces about 1.7° too little in a second. Normalizing each
quaternion advanced it by `2 atan(ωh/2)` per step. The long axis alone
can point the right way even when the wrong corner arrives first.

The development build applies half the aerodynamic impulse, advances
the exact free motion, then applies the other half using the new pose.
The existing wind, geometry, launch speeds and contact rules stay fixed.
The time step is still 1/240 s. The release profile retains its original
integration for replays.

Run `lua5.4 tests/lua/run.lua tests/lua/session/test_air_turn.lua`.
The test checks the faces against a known free spin and compares full
orientation and angular speed with 16 subdivisions of the air step for
both ends of the pitch. The largest discrepancy in 22 one-second trials
on the native math host was under 0.001°. The cost per flight step on
that host rose about 3% for a single body and 6% on the full path.
These checks measure integration accuracy. They leave the size of the
air torque and the response of the ground open to physical measurement.

### Impact and ground contact

Relaxation and rebound run after the pose update. The individual points
already use the original contact arms and inverse inertia. The baton end
used to recompute those values at the new pose when solving slip and
twist. The development profile keeps them fixed together for that solve.
An off-centre strike on a spinning Kubb in midair used to leave a
1.48e-7 N·m·s residual about the face normal in the contact frame.
All eight mirrored impact checks now agree within 1e-12 N·m·s. This
checks the impulse calculation separately from free rotation.

A nearly parallel baton can press both edges of a Kubb even when its
closest point lies just beyond one edge. Project the span of the inset
face onto the contact normal and test the other edge if it fits inside
the remaining contact depth. Each candidate still has to reach the
rounded surface. At 0.001 rad tilt and 0.1 mm overlap the previous test
lost the shallow 0.0265 mm contact. The shaft could rock between supports.

In the development build, a rounded block on flat ground shares its
normal reaction across the contact points. Solve the pressure together
and use the same pre-friction velocities for all the tangents in a pass.
Weight the corrections by the normal loads and limit friction separately
at each corner. Their moments already include the twist. A struck block
that loads a patch uses the same convergence check as a connected row.
Ignore a separated corner's transient load after rebound as well as
before it when reporting a ground touch.

The old sequential corner order could push a centred shot sideways.
On a uniform pitch, mirror the release across the centre of the target
and compare both bodies at the first wood impulse. Lateral speeds and
angular velocities around the forward and vertical axes must reverse.
The other three components must agree. Run
`lua5.4 tests/lua/run.lua tests/lua/session/test_support_symmetry.lua`
for the 1.8 m case, individual friction limits and a spinning landing.
The pitch in a game can have different resistance under each corner.

The development solver preserves free flight until there is a positive
normal impulse. A turf lever belongs to the patch where the piece pressed
the ground. Clear it after a step without pressure once the piece is above
the contact margin. A bounce that cleared the surface by over 50 mm used to
carry resistance from the first contact into the next one.

For a block on a flat ground contact, a push in one horizontal direction
can change the contact velocity in the other. Solve both components of the
effective mass together, subject to the friction limit. Previously, rotating
the throw and wind together changed the response even on uniform turf.
The first loaded step now agrees in the thrower's frame within 1e-8 across
168 fixtures (both sides, three spin magnitudes in each direction, seven
headings, with and without wind). This check covers the initial response.
It does not establish rotational invariance of a full match.

For both ground and piece contacts, skip the cached push when the contact
is already opening. A separate problem appeared on sand in case 9237:39.
On the third step of a slide, friction lifted the corner enough to cancel
the entire normal load on the next pass. That also removed all friction,
reloading the corner. For this cycle, solve for the load between zero and
the trial pressure, recomputing friction at each trial. The isolated drill
previously gained 5.01 mJ in the step. It now loses 215 mJ and settles.

Only a loaded corner can receive a bounce. In drill 276 a provisional
solver pass had given 0.28 N·s of bounce to a corner still 8.7 mm up.
Use the same adaptive stepping on fast approaches to the ground whether
or not another piece is nearby. A stationary bystander 18 cm behind the
drill used to change the remaining spin from −0.23 to −36.11 rad/s.
The isolated and bystander cases now agree in 36 comparisons.

The search margin used to wake untouched rows early. In 66 of 672 shots
a pair of Kubbs registered contact before the baton reached either one.
Wait for the closing motion to span the gap before waking the row. No
such events remain in these shots. Wake touching neighbors in that solve.

Discard the ground reaction after a landing or an impact through wood.
When the step grows, cap the initial guess for ground and pair impulses
at the old scale. A slower squeeze can also carry a short-lived load.
In the B-side pairs at one meter, 30 mm right, the largest post-contact
energy gain fell from 12.817 to below 0.001 mJ per step.

With free rotation corrected, three fallen Kubbs could stack up and
overlap by several millimeters. At 1.75 m on side B, pairs 30 mm right,
the normal four passes to push them apart and one to remove the push
left an extra 23.717 mJ in one step. The first fix for a pair past the overlap tolerance
carried both corrections through its connected contacts, using the row
impulse tolerance and a limit of 32 passes per stage. Disconnected sliders
kept their original passes. The worst of those 672 shots gained
0.188 mJ in a step, under the 5 mJ check in physcheck.

Sand drill 1:154 exposed a separate sleep error. A moving neighbor has a
zero sleep timer. Ignoring that value put its support to sleep every
250 ms while still loaded. The support now waits for the neighbor. The
drill came to rest at 2.27 s. The wake check stays in place.

Run the following on grass, sand and snow. Repeat with `--n 400 --seed 9237`.
All 2,100 cases passed. An additional `--n 250 --seed 33017` passed 747 of
750. Throw 154 exceeded the 20 m travel check on all three surfaces and
settled naturally. Control also exceeded it on grass and snow. Leave that
limit as a diagnostic. A legal full-power miss at ARC 135 also travels
beyond 20 m, settles and survives strict restore in both pitch frames.
The command below now uses the current convergence setting.

```sh
lua5.4 tools/physfuzz.lua --n 300 --seed 1 --surface grass \
  --set body.rounded=1 --set world.contactOnPressure=1 \
  --set world.groundDisk=1 --set world.warmClosing=1 --set world.releaseDig=1 \
  --set world.groundSub=1 --set world.contactFrame=1 --set world.supportPatch=1 \
  --set world.freeTurn=1 --set world.contactIterations=32 \
  --only energy,penetration,rest,finite
```

For a second sample, run `node tools/geometrycheck.mjs development drops --held-out`
and repeat with `control` and `rounded`. Count the single rows. The spin rows
bracket the first full step with ground pressure. The native harness takes
`tools/geometrycheck.lua touch development drops --held-out`.

| Seeds 261–460 | Edge rests / 600 | End rests / 600 | End rests at ±25 rad/s / 400 |
|---|---:|---:|---:|
| Control | 41 | 10 | 6 |
| Rounded only | 0 | 12 | 10 |
| Development | 0 | 3 | 0 |

The following spin counts predate neutral SPIN, the new marker table and
the loaded rotation fix. Run `node tools/geometrycheck.mjs development spin` for 200 fresh marks
(seeds 461–660) at each whole SPIN setting. Both directions use the same
marks. The aim includes the planner's usual roll compensation. The zero
setting still has a natural 3 rad/s spiral. Count an end within 2° of
vertical at rest. The thresholds only classify the output.

| Absolute SPIN setting | Initial rad/s | Throws | Control ends | Development ends |
|---:|---:|---:|---:|---:|
| 0 | 3 | 200 | 3 | 2 |
| 1 | 25 | 400 | 9 | 0 |
| 2 | 47 | 400 | 0 | 0 |
| 3 | 69 | 400 | 1 | 1 |

Across the three isolated sets at 9f81224, one of 1,720 nonzero dial
throws stood on end, down from ten at the last checkpoint. Four of
460 neutral throws stood. None of the 2,180 rested on a long edge.
The spinning exception (639, +3) still has substantial spin after the
first hit and tumbles through further contacts. No rule forces a
particular resting pose. Test the grip of real grass and measure spin
before using these frequencies to predict games.

In three Pro games, two of 167 releases stood on end on the actual
boards, both from seed 903. Neither stood when replayed alone. Seven
further poses were neither flat nor upright. The same 167 launches
on empty grass all came to rest on a side. Keep this test separate
from the isolated player-hand panel.

To check real match layouts in the simulation, run
`node tools/geometrycheck.mjs development matches --paired`. Every
computer toss is followed by the same release on the same patch of
grass without surrounding wood or posts. Compare the two rows. Column
seven now reports actual launch spin in rad/s. The second landing
cannot affect the match. Each pair asserts identical launch position,
orientation, velocities and air coefficients before the two flights.

At 1edc067 four of 118 Pro inkasts finished upright. Only one of their
paired releases did so in isolation. All three differences came from
seed 903, including two related outcomes in the same group. Another
piece rested at 44.2° roll against a neighbor. Restarting the pose with
that support left it at 44.17°. Removing the support let it roll flat.
Treat these as reproducible cases to inspect, not independent samples.

### What survives the next throw

The grass model grants extra grip to a Kubb pressed into the ground.
It used to grant that grip again whenever a new throw started with an
upright Kubb. An inkast that rolled onto its end acquired the same grip
as a hand placement. A base that had slid 19 mm could also get the grip
back. The current profile keeps the original seat position until the
base moves 5 mm or lifts 3 mm. A fresh placement starts a new seat.
A loose piece stays loose. This uses the existing coefficients.

The seat now travels with the exact pose through changes of ends,
match saves and practice replay. Even a shift below the rules' 2 mm
movement threshold can contribute to tearing the seat loose. A throw
that the rules put back preserves the original support. An early base
stood up again gets a new seat. The saved tipping and ground clearance
checks use the same rounded shape as the live contacts.

With that history enabled at ecbb54b, four of 87 Pro inkasts stood
on end. The first change in the drill log with the new rod contacts
is the strike against the third pin in turn 5 of seed 902. This time
there were 105 inkasts across the same three seeds. Three stood on
end, just one on empty grass. All 210 rows matched on both hosts.
These match paths differ, so the counts cannot measure improvement.
The 672 shots and 224 power checks were unchanged. Seed 901, turn 9
deserves a closer look. At 33.8° nose down it passed through the grass
model's 30° cutoff for drag on a lying block. This is a material
assumption to measure. The two other ends involved surrounding wood.
Paired throws can establish the effect of the surroundings in a given
case. Changing a coefficient to eliminate every end would conceal that.

Run `node tools/geometrycheck.mjs development resume` or use the native
harness with `tools/geometrycheck.lua touch development resume`.
Two scripted matches on seeds 739 and 991 restored a strict snapshot
before each action. Across 154 throws, 26 raises and six penalties
the uninterrupted and restored recordings and states agreed. Web and
Apple math hosts produced the same hash after every action.

### Between throws

A legal placement happens after the last recorded physics frame. Test
the next starting position as well as the final frame. In 100 Pro games
at 5f4a71f, four throws reached the 12 s deadline. In game 12, II.B.7
put a Kubb back into a fallen one. Games 17 and 72 placed a Kubb that
bridged two supports inside one of them when lowering it (II.D.6).
When the next throw woke the group, an interior point could find the
wrong way out of the other Kubb. An upright pair overlapping by 10 mm
could get only sideways contact normals.

In the field build, preserve a returned piece and the score. Give
obstructing loose wood clearance using the shapes' projected extents.
Check the actual bodies again, including pins, before accepting the
placement. This also covers a fouled drill hitting the thrower's own
half (game 95). Lowering checks the rest of the pitch while seeking
a touch on the original support. The solver separately checks for a
contact point inside its own piece. For a deep overlap, resample after
a virtual separating translation and map both surface points back.
This changes neither the clock nor the rest criteria.

A second failure happened even without a deadline. In game 35 a
supported drill just inside the 45° drawing convention turned upright
between throws. The next throw started with 16 mm of penetration.
Use the rounded tipping calculation for the inkast, preserve the exact
body, and let it settle again if a rethrow or a lowering takes away
its prop. Keep even a sub-2 mm movement of a struck target field Kubb.
The support and its neighbors must come from the same instant.
The low end of a lean is checked against the saved orientation.

For a raise the rules still use the nominal two-corner footprint.
The field build projects a leaning piece about that edge for the raise
and obstruction check. It does not yet reconstruct the low corner
of a rolled piece at a boundary. The defender's sequencing when the
low end is out (II.D.5d) remains approximate. The lean alone does not
identify the supporting piece.

For II.D.6 lower along the original line first. If blocked, check the
continuous boundary of placements touching the support, including pitch
limits, pins, neighboring footprints and their intersections. One test
has only a 2 mm opening. Another used to leave a 71 mm gap. If necessary
try the fewest legal raises of obstructing field Kubbs first. The search
never moves a support. The engine chooses among equal alternatives in
pitch and end order. This still approximates the defender's choice.
If fixed obstacles prevent all touching placements, seek a clear position.

Run the five cases with `node tools/geometrycheck.mjs development rulings`.
Append `--hundred` for the whole sample. The equivalent Apple math command
takes `tools/geometrycheck.lua touch development rulings --hundred`.
Columns give the game, turn, action count, final state hash and cumulative
worlds, unfinished worlds, strict restores and worst initial penetration
in micrometres. The command checks each starting pair, including batons
and the pitch fixtures. It fails on an unfinished world or a starting
overlap of twice the normal 0.5 mm solver allowance.

At d77ae52 both math hosts matched all 100 final state hashes and
completed 11,593 worlds with zero deadlines, 658 strict restores and
a largest initial overlap of 0.548 mm. This checks for regressions. In the
separate three paired Pro games one of 106 drills stood on end and none
of the same releases did on empty grass. Keep the earlier cases above
for diagnosis. The seeds now reach different positions.

## Removing a support before a rethrow

A resting bridge records only one support. The nearest one can be
out. The development judgment now checks the projected footprint
against the lying field Kubbs already judged in before clearing the
support. When another remains underneath, apply the regular lowering
beside that Kubb. A clear lift keeps its position and still adds no N.
Two full-game fixtures previously started the next throw with overlaps
of 43.25 and 32.81 mm. The tests in `tests/lua/test_rules.lua` also
remove the second support to check the ordinary clear lift. This uses
the rules layer's two-dimensional footprints, so it does not reconstruct
the loads shared across a stack.

## The timed release

The computer still decides where to stand, which piece or gap to aim at
and which ARC and SPIN to use. Its seeded length and lateral errors
become POWER and RELEASE offsets on the same bars a person sees. The
bars judge the resulting taps, including in-band forgiveness. Full flick
and an unshaken hand are the properties of both clients' timed stroke.
No additional length, wobble, turn or scatter is drawn after the taps.
The random stream still advances over retired draws. A diagnostic
zero-error throw uses exact bar centers. Ordinary computer throws are
rounded to 1/1024 degree and constrained to the playable stroke.
The ordinary profile retains its previous hand for replay compatibility.

## Loaded rotation

Contact impulses, relaxation and rebound are calculated in the contact
frame from the start of the interval. Keeping angular velocity after
rotating the body changes world angular momentum when the axial and
transverse inertias differ. Subtract the solver's free gyro prediction,
convert the solved velocity to momentum with the old inertia, then
convert it back with the new inverse inertia. This applies to all loaded
axisymmetric inertia tensors in the development build. Free flight uses
its own turn. Check an independent single-corner impulse, free rotation
and the two frozen launches in `test_contact_momentum.lua`. No code
chooses a resting face. Stability at one timestep cannot establish the
real frequency of upright landings.

## Low-gravity observation time

On Mars the long low drill in terrain fixture 1010 was still moving
at 12 s. On an empty pitch its center was over 77 m downrange. It
settled at 14.74 s with the new neutral release. The development build
scales the maximum waiting time by the free-fall time ratio for lower
gravity, about 19.5 s on Mars. Normal gravity stays at 12 s. This is
a guard against cutting a moving flight short. A true deadline is
still reported separately from sleep. Check the six isolated throws
with `node tools/geometrycheck.mjs development terrain`.

## Measuring the drill marker

Since 3.3.0 a person's drill marker is the landing and needs no table; the table still
turns the computer's chosen rest into the landing it aims (`autothrow.solve`).

The field build has an independent landing table. Rebuild from the
engine root with Wasmoon or run the same Lua workers in a field bundle
with the native reference math host. Each worker writes only completed
flights. The extra time allowed to observe long rolls in these scripts
does not change the game clock. Keep the worker diagnostics on stderr.

```sh
out=$(mktemp -d)
for name in detail sand snow grid foam regolith; do
  for worker in 1 2 3 4 5 6; do
    node tools/drill-aim.mjs measure "$name" "$worker" 6 > "$out/$name-$worker" || exit 1
  done
done
node tools/fieldaim.mjs "$out" > "$out/map.lua" && cp "$out/map.lua" tune/fieldaim.lua
node tools/development.mjs --field
for surface in grass sand snow grid foam regolith; do
  node tools/drill-aim.mjs check "$surface" 24
done
```

Each cell specifies a signed spin, launch loft and unadjusted carry.
The 13 spin positions include both hands and quarter steps up to the
first mark. The nine lofts span 7–57°. The five non-grass surfaces use
eight carry distances and 32 launches per cell. The grass pass
(`detail`) uses 38 distances and 12 launches per cell, including
12.5 cm intervals at 3–5.5 m. Small offsets sample nearby carries,
headings and lofts on both ends of a pitch. The generator pools opposite
spins by reflecting lateral travel. Zero spin has no preferred side.
It preserves local means on grass and smooths the coarser surfaces in
range. An optional `measure grass` runs the older coarse grid for
comparison and is excluded from the final table.

The holdout uses new pitch seeds, stances, targets and intermediate
lofts with centered timed taps. It alternates only the planner's table
and measures straight-line distance from each marker to the actual
rest. All contacts use the same solver. Fixtures and other pieces are
excluded from this prediction check. A separate crowded-throw test
is needed to evaluate strategy. These are measurements of simulation
behavior. No tournament scores enter the table.

## Block impacts in the field build

The rounded blocks use the same surface for a thrown Kubb and its
neighbors. Three details of the solve mattered even at 1/1920 s.

* The two surface searches can describe one end of a contact with
  slightly different normals. Choosing the most distant point for the
  second end of a line could prefer a shallower sample on a curved rim
  over the face. Now distance selects the region and the deepest sample
  within its existing 0.1 mm spacing supplies the contact. For convex
  blocks the extra normals must also agree with the supporting planes
  within the contact band. Measure spacing halfway between the two
  surface points so exchanging body order preserves the chosen contacts.
  The solver still takes moments on each body's own surface.
  Carved crowns and deep overlap recovery
  retain their separate geometry checks.
* With `blockSplit`, a closing pair above rebound speed can split an
  island substep. Estimate arrival from the normal velocity at each
  witness, including both bodies' rotation. Advance to one ring chord
  error short of the first arrival (about 0.039 mm for these profiles)
  and rebuild contacts. An advance smaller than that error is skipped.
  The existing ground and block predictions share one cut per connected
  group. A prediction alone delivers no impulse. Another impact during
  this interval can still change an arrival.
* With `blockPatch`, aligned normals between the same two blocks are
  solved together. Each loaded point gets a friction disk with its own
  slip and both bodies' effective masses. All points read the same
  velocity snapshot. Weight the corrections by normal load as on turf
  and use the length of the tangential correction to test convergence.
  Otherwise the first endpoint can turn a symmetric hit sideways or a
  rotation of the coordinate basis can change the last solver pass.

The two switches are enabled in field practice. Friction, restitution,
gravity, sleep, aiming and the leaner rule keep their previous values.
A crowded drill can still stand upright. A line of five blocks with
10 mm gaps tests solver timing and makes a poor proxy for a match.
Check the underlying forces and motion before counting toppled pieces.

```sh
lua5.4 tests/lua/run.lua tests/lua/session/test_packed_impact.lua tests/lua/session/test_pair_rotation.lua tests/lua/session/test_ground_split.lua
node --test tests/node/development.test.mjs
node tools/geometrycheck.mjs development matches --paired
```

The edge regression compares the impulse and timing with finer steps,
swaps body order and reverses travel, checks momentum and energy and
rejects sideways motion in a symmetric strike. It also includes the two
endpoint normals from a captured 1.8 m transfer. Keep the timing test
short enough to exclude a second collision between the opposite ends.

## Grass contact

Only the offline profile enables a finite loading distance on grass.
The rounded Kubb and King use it on every impact, including after a
wood collision. The baton keeps its own rim contact. No pitch height,
permanent indentation, aiming offset or correction to the final pose
is involved.

**The foot.** Previously the downhill offset of a single support point
moved all four positions across the base. Reversing a tiny tilt moved
the support pattern by 9 mm on a Kubb. Each corner now samples its own
outer quadrant. In the nearly vertical case, use the diagonal as the
common limit of that quadrant. The lowest point differs from the analytic
support by at most one micrometre in this transition. Discard a trial
pressure that vanishes in the final solve even when the point is on the
plane. Run the same convergence test when the dig lever rounds to zero.

**The estimate.** [Low and Dixon, 2014](https://journals.sagepub.com/doi/10.1177/0020294014546942)
report 80 and 102 g mean peak deceleration for a 0.5 kg hammer dropped
from 30 cm on natural turf. They recorded the fifth drop. For a linear
spring with no damping, equating incoming kinetic energy and spring
energy gives a scale `k = m (a_peak / v)^2`, with
`v = sqrt(2 g h)`. This gives about 52 and 85 kN/m. Use the stiffer
end as a provisional, smaller deformation in the offline build. The
tester, contact area, turf preparation and velocity differ from a Kubb
striking undisturbed grass. We have no measured stiffness for a wooden
corner. This assumption needs a field check.

**The approximation.** After an actual load reaches the plane, find
the remaining gap of each closing corner at that first arrival. With
normal effective mass m, closing speed v and local yield factor Y,
use `d = v sqrt(m Y / k)` as the compression scale. Interpolate the
corner's requested change in normal speed from `(1 + e) v` at zero
gap to zero at d. Preserve the existing constraint against penetration.
The shared pressure solve can unload a candidate completely. Include
the full possible patch in the search even at short substeps. Recompute
it at each impact. This approximates loading in impulse space without
integrating a deforming soil or storing spring energy across steps.

**Checks.** Run `lua5.4 tests/lua/run.lua tests/lua/session/test_ground_foot.lua`.
These cover surface locations, both pitch frames, a sliding foot, a
disabled stiffness, separate impacts and a second bounce at two time
resolutions. In a 32-pitch open grass comparison at neutral SPIN, median
velocity difference against a 16× finer clock about 25 ms after impact
fell from 0.601 to 0.045 m/s. On the same 320 crowded launches, upright
finishes rose from 15 to 19. The improvement in numerical consistency
does not establish real-world accuracy. With the pressure and rotation
corrections above, 17 of those 320 throws rested upright. Refining from
the free approach to eight times the time resolution produced 13 such
finishes, seven in common. The final pose is stable even with sleep
disabled in the 17 selected cases. The preceding impacts remain
sensitive to timing. Keep this comparison separate from real match rates.
