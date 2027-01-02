# Plays: batons at the field kubbs

Which kubb, from where, and how the baton should meet it. Mostly from Kyle Weakland's
piece on blasting (`ko-2017-blasting`), with the roles piece and the inkastare who place
kubbs for these throws. Several of his points rest on video clips nobody has watched yet.

Every `Levels` line is a proposal of ours, not a source's.

## field.sure: One sure kubb before three hoped for

- **When:** field, any baton at a group.
- **Play:** Throw at the power you can hit with. Take the kubb you are sure of before
  the throw that might take three.
- **Why:** A complete miss is the worst result of a baton: it costs the kubb, unsettles
  the next throw and spreads to the team. He throws at light to medium power and accepts
  leaving a kubb a harder throw would have taken. A baton has a value that depends on the
  kubbs in play, and none should be thrown away.
- **Says who:** ko-2017-blasting#p1.6, ko-2017-blasting#p1.7, ko-2017-blasting#p1.8,
  ko-2017-blasting#p1.9, ko-2017-blasting#p1.23 (Kyle Weakland)
- **Basis:** player
- **Against:** nothing found. `levels.value` puts numbers on what a baton is worth.
- **Levels:** Proposed: club and pro. A beginner throws as hard at one kubb as at five.
- **Engine:** built switched off (`core/rehearse`, `cpu.tune.rehearse`). At two field kubbs
  or more the computer tries its own choice and a few others in the physics, each several
  times with its own level's mistakes, and takes another only when it fells clearly more
  kubbs on average, misses counted. docs/notes/computer-player.md "Trying a throw first".
- **Gym:** `g.fieldMiss`.

## field.line: Stand where the kubbs line up

- **When:** field, two or more kubbs that could stand one behind another from somewhere
  along the throwing line.
- **Play:** Move along the line until they are straight ahead, then throw through the
  front one. If no stance lines them up, hit the front kubb on the side that sends the
  baton on toward the next.
- **Why:** The baton carries on along its line, over or off the first kubb and into the
  one behind. The inkastare builds for this throw: a wall along the sideline that the
  baton thrower throws down.
- **Says who:** ko-2017-blasting#p1.17, ko-2017-blasting#p1.18, ko-2017-blasting#p1.20
  (Kyle Weakland); yt-Io-rxbSB3Ns#1:30 (Eric Anderson); kn-drill-2012#p4.13 (Björn
  Görlitz). The rules let a thrower stand anywhere along the throwing line between the
  sidelines (web-us-rules-v4#p5.3, web-us-rules-v2#p11.1, web-vm-rules-2003#p5.1).
- **Basis:** player, coach
- **Against:** nothing found. At a lone kubb the engine's default stance, straight
  behind it, is what `field.angle` argues against.
- **Levels:** Proposed: club and pro. It is the difference between a group and a double.
  Since 0.12.0 the pro computer knows it; club does not (the Gym found no gain there,
  and club plays as in 0.11.2 until it is retuned as a whole: owner-2026-11-21#s6). It was
  retuned in 4.4.0, and knows it now.
- **Engine:** modelled at pro (0.12.0, `core/cpu` lineChoice; `cpu.tune.line`), and since
  4.4.0 at club in Kubb on the web and the apps (`tune/faithfulplan`): with the timing set
  again it is worth 58.1% there (docs/notes/computer-player.md "The timing, set again"). For each
  standing field kubb the computer tries the stance straight behind it and, for each kubb
  beyond it within 1.2 m, the point on its throwing line (the baseline or the advantage
  line, inside the stakes) that puts the two one behind the other. It reads the lane along
  that true line (`read.lineLane`: within 7 cm across, to 0.6 m beyond), weighs the kubbs
  behind the front one as `raise.par` weighs a pair, and scores the stance by that times
  the chance of hitting the front kubb from there (the nerves and the swing's pull at that
  range), never a line through the king, past a kubb in front, or within 0.3 m of a field
  kubb in its own half (II.B.11, web-us-rules-v4#p6.3: touching one forfeits the baton);
  when straight behind
  is no good it steps along the line. At ten field kubbs a decision makes at most 55 lane
  tests, and four more for each kubb whose straight stance is no good. In the Gym (300
  seeds, seeds 1 and 2) it wins 54.8% and 56.9% alone at pro and 59.5% and 61.4% on top
  of `inkast.depth`; at club it adds nothing (52.0% and 50.5% on top of `inkast.depth`,
  53.1% and 50.6% alone), so club does not know it. The second half of the play (hit
  the front kubb on the side that sends the baton on) is not modelled.
- **Gym:** `g.field2`, `g.field3`, first-baton take by field size.

## field.angle: Step aside to see a lone kubb corner-on

- **When:** field, a single kubb with no other in line behind it, standing square to the
  pitch or at a slight angle.
- **Play:** Step along the throwing line, about a metre at a field kubb 4 m out, until the
  kubb is seen across a corner rather than face-on, and throw from there.
- **Why:** A kubb seen corner-on is a wider target than one seen face-on (his example: 9 cm
  against 7 cm, about 30% more), and the step adds little length: a metre aside at
  4.25 m makes the throw 4.36 m, 11 cm longer. Kids want to throw straight at what they
  see; he tells them to come over and find the wider view, above all at a single kubb.
- **Says who:** yt-KnLTnKVVPMg#0:18, yt-KnLTnKVVPMg#0:21, yt-KnLTnKVVPMg#1:06,
  yt-KnLTnKVVPMg#1:29 (an unnamed coach in a Team Kubboom vest). The rules allow any
  stance along the line between the sidelines (web-us-rules-v4#p5.3). Every number is
  his arithmetic, worked aloud; none is measured on the pitch, and no throw from either
  place is shown. Our own check: a square kubb seen from a metre aside at 4.25 m is
  turned about 13 degrees and shows about 8.4 cm, some 20% more than face-on (his 9 cm
  needs about 20 degrees); at 8 m, 2 m aside gives about 14 degrees and 21%, close to
  his 15 to 20% (yt-KnLTnKVVPMg#1:50, yt-KnLTnKVVPMg#2:09). A wider target is not by
  itself a surer topple.
- **Basis:** coach, estimate
- **Against:** nothing found. The engine's straight-behind stance (`field.line`'s Engine
  line, `field.roles`) is the default this argues against. Raised kubbs keep the facing
  they lay with (Q15, answered), so how square a lone kubb stands is set by the inkast's
  bounce, not by the defender.
- **Levels:** Proposed: club and pro; the coach teaches it to beginners. The same step
  at a base kubb from 8 m is `baseline.angle`.
- **Engine:** not modelled (0.13.0). At a single kubb the computer stands straight behind
  it (`plan.stance`); `field.line` moves the stance only to line two kubbs up. The
  physics has the kubb as a box, so a corner and a face already meet a baton
  differently.
- **Gym:** needs a row: first-baton hits on a lone field kubb, by the angle the kubb is
  seen at from the stance (the same row `inkast.single` needs).

## field.corner: Meet the kubb high, with the baton half turned

- **When:** field, a baton at the front kubb of a group.
- **Play:** Hit the top front corner of the kubb with the baton about halfway between
  upright and flat.
- **Why:** The baton then tumbles over the top and whips round into the rest, and the
  kubb is driven back into the group. Hit square with the baton's end, or low, the baton
  stops dead and takes one kubb. The top is where a kubb is easiest to move.
- **Says who:** ko-2017-blasting#p1.3, ko-2017-blasting#p1.12, ko-2017-blasting#p1.13,
  ko-2017-blasting#p1.14, ko-2017-blasting#p1.15, ko-2017-blasting#p1.22 (Kyle Weakland);
  ko-2017-dickinson#p1.11 (Phil Dickinson)
- **Basis:** player
- **Against:** Q14. PLAY.md has the half-turn throw arriving low, with top hits one in
  twenty or thirty (owner). ko-2017-dickinson#p1.10 trains a full turn with the head
  striking square.
- **Levels:** Proposed: none. In the Gym this arrival took fewer kubbs at a group than
  the upright body hit the engine already makes (Q14). It stays here as what a strong
  player says, not as something to build until the physics has been checked.
- **Engine:** not modelled (0.11.0). The baton's centre is aimed through the kubb at 0.3
  of its height (`plan.tune.aimHeightShare`), the same for a single and a group, and the
  tumble is set by the level, not by the shot.
- **Gym:** the forensics already record how a baton arrives at a kubb (docs/notes/gym.md,
  "Arrival"); needs take-two-or-more by arrival height and baton angle.

## field.power: Hard at a tight group, soft at a loose one

- **When:** field, choosing how hard to throw at a group.
- **Play:** A tight group needs power. A loose one needs placement and a baton that
  turns into it.
- **Why:** Kubbs that touch pass the blow on. Kubbs apart have to be reached by the
  baton itself.
- **Says who:** ko-2017-blasting#p1.5 (Kyle Weakland)
- **Basis:** player
- **Against:** nothing found. One sentence from one player.
- **Levels:** Proposed: pro, and not before a second source.
- **Engine:** not modelled (0.11.0). The arc and speed come from the distance alone.
- **Gym:** nothing yet.

## field.drive: Low and hard into a close group

- **When:** field, a baton at the front kubb of a group (another standing field kubb within
  about 45 cm of it), the front kubb within about 5 m of the stance: from the advantage
  line above all, and at a group 4 to 5 m out from the baseline.
- **Play:** Throw low and hard, flat or a little down, the baton straight out of the hand
  without a flip, into the front kubb's face, so the struck kubb is driven into the ones
  behind it and the baton carries on into the group.
- **Why:** A tight group passes a blow on; the harder and lower the baton meets the front
  kubb, the more it carries into the next. At a group close in a soft lob meets one kubb
  and stops. The owner's two reports are of the default arc failing exactly there.
- **Says who:** owner-2026-11-22#s1, owner-2026-11-22#s2, owner-2026-11-22#s3 (Jamie);
  owner-2026-11-28#s11 (the owner: some players "spear" the baton low and hard from an
  advantage line, with no flip at all); ko-2017-blasting#p1.5 (Kyle Weakland: power matters most against a tight group);
  ko-2017-roles#p1.5 (a blaster photographed crouched low in his follow-through)
- **Basis:** owner, player
- **Against:** ko-2017-blasting#p1.6, ko-2017-blasting#p1.23: Weakland throws at light to
  medium power because he cannot throw hard and still hit, and a miss is the worst result
  (`field.sure`). ko-2017-blasting#p1.3: his damage comes from the baton whipping round
  after contact, not from one kubb driven into another. `field.corner` and `field.power`
  are the finesse half of the same choice. Q18 (closed: one line for every target,
  lowered).
- **Levels:** club and pro for the computer from 0.18.0 (`cpu.tune.drive`), not beginner
  or kid. A person gets it as the default close in from 0.16.0 (one line for every
  target), at every level.
- **Engine:** the person's throw from 0.16.0 (docs/notes/throw.md "The drive": ARC under
  half past 5, the floor, no flip, the lowered default line). The computer's from 0.18.0 at
  club and pro (`core/cpu` decideBaton, `cpu.tune.drive`): every baton but the king shot on a
  person's default line (`plan.arcFor`) instead of the line before (`plan.sharedArcFor`),
  named `field.drive` when the arc at a field kubb is a drive. Built in 0.16.0 for a close
  group only; the whole line beat that. On two hand-written positions after the owner's
  reports (`tools/driveprobe.lua`, 300 jittered throws) the drive fells 1.93 and 1.95 kubbs
  a baton against 1.60 and 1.67 on the old default; the MuJoCo reference agrees on what
  such throws fell (docs/notes/throw.md "The force carried into a group").
- **Gym:** `gym versus`, 300 seeds both ways round, grass. 0.16.0 (the group drive,
  switched off): club with it against club without 62.1% (58.8 to 65.4), pro 60.3% (57.1 to
  63.4). 0.18.0: the line for every baton against the group drive, both teams driving,
  56.0% (52.7 to 59.3) at club and 55.0% (51.9 to 58.1) at pro. Switched on (with the king
  shot by level): club's three or more 1.9% to 3.7% (3 to 7), cleared 70.9% to 74.7%; pro's
  three or more 6.8% to 9.9% (12 to 18), turns 12.3 to 10.7, cleared 78.5% to 84.5%;
  club's two 16.7% (8 to 13) stays over its row. The recorded hand beats club 61.3%:
  open (docs/notes/gym.md "Where 0.18.0 stands").

## field.square: Meet the kubb level and head on

- **When:** field, a baton at a kubb or at the front kubb of a group; and baseline, the
  same throw at a base kubb.
- **Play:** Time the baton's turn so that it meets the kubb head on and parallel with the
  ground: half a turn at about 4 m, one whole turn at 8 m, from a release whose attitude
  goes with where the hand lets go (lower, more upright; at 3 or 4 o'clock, flat).
- **Why:** What a hit passes on depends on how the baton meets the kubb. Level and head
  on, more of its energy goes into the kubb; mid-turn, or spinning fast and landing on an
  end, it passes on only some and the kubb moves less. Done right, one baton can take 4
  or 5 kubbs of a tight group.
- **Says who:** owner-2026-11-28#s6, owner-2026-11-28#s7, owner-2026-11-28#s8,
  owner-2026-11-28#s9 (the owner); ko-2017-dickinson#p1.10 (Phil Dickinson: a full turn,
  the head striking square)
- **Basis:** owner, player
- **Against:** `field.corner` and Q14: Kyle Weakland meets the top front corner with the
  baton halfway between upright and flat (ko-2017-blasting#p1.13, ko-2017-blasting#p1.14).
  The owner's half turn at 4 m against a coach's half turn or whole one at 8 m
  (`baseline.rotation`, yt-Rl8PNnjDidQ#0:32) is a difference of distance, not of kind.
- **Levels:** club and pro aim for it, and a person's Easy, Standard and Hard meters plan it;
  a beginner and the Kid computer arrive as the turn falls, and so does a child on the Kid
  meter (1.5.0).
- **Engine:** switched on in 1.5.0 for the club and pro computers and a person's three
  meters, off for kid, beginner and the Kid meter (`square` in `plan.levels` and
  `plan.meters`, `plan.squareFor`; built switched off on 2026-11-28 behind
  `plan.tune.square`; docs/notes/throw.md "The square arrival"). Which end leads follows
  from the turn: the held end at 4 m after about half a turn, the far end at 8 m after one
  turn from a flat release, as the owner says of the 8 m throw ("The far end",
  owner-2026-11-28#s18; the held end that "hits the kubb squarely" in owner-2026-11-28#s7 is
  the 4 m throw's). In the 1.5.0 release (with field.king and Choose's own stream) pro beats
  itself with 1.4.2's settings 67.5% (64.0 to 71.0) and club 66.0% (62.4 to 69.6), 300 seeds
  both ways round (docs/VERSIONING.md "1.5.0"); the fuzz gate's baton-in-kubb penetration on
  grass, sand and snow fell from 17, 19 and 13 throws in 300 to 0, 1 and 2. The baton leaves the hand leaning as its release lets go of it
  (`plan.releaseTip`: upright at 6 o'clock, flat from 4), the plan turns it to arrive
  level and end on (of the turns that do, the one nearest one turn in 8 m), and aims its
  leading end at the kubb's face. Switched on, 91 to 99% of the pro computer's first
  touches arrive within 20 degrees of level, and pro and club beat themselves switched
  off about 7 games in 10; kid and beginner lose to themselves (they arrive as the turn
  falls, below). Before it (1.4.2): the baton left the hand upright at every release
  (`world.batonLaunchState`; a lean only on a short throw, `flight.handAt`), and the plan
  asks half a turn at club and pro (`plan.levels`, `tumbleTurns`), so from 5 m out it
  arrives upright again. Measured (`tools/arrivalprobe.lua`, 2026-11-28; docs/notes/throw.md
  "How batons arrive"): of the pro computer's first touches of a lone kubb 0 to 11% arrive
  within 20 degrees of level end on, by distance; a person's dead-centre swing none. In
  the same engine a level, head-on arrival into a touching column of five at 8 m/s fells
  4.3 to 5.0 kubbs against 1.3 to 1.5 upright and 1.0 to 1.3 mid-turn with the lower end leading,
  and gives a lone kubb 0.43 of the baton's energy against 0.24 upright.
- **Gym:** `gym versus --a "level=pro" --b "level=pro;plan.levels.pro.square=0"` (docs/notes/throw.md
  "The square arrival"). Still wanted: kubbs taken per baton at a group by the attitude at
  first touch (the forensics record the arrival, docs/notes/gym.md "Arrival").

## field.double: The last field kubb and a base kubb with one baton

- **When:** field, a field kubb standing close in front of a base kubb; and the inkast before
  it, when one can be laid there.
- **Play:** Lay the turn's last kubb deep, right in front of a base kubb. Clear the others
  first, then throw through that one so the base kubb goes with it.
- **Why:** A base kubb counts only once every field kubb is down, or falls with the last of
  them (II.B.4a), so the pair is worth two kubbs for one baton only if it is taken last. Set up
  by the inkast, it is what deep is usually for.
- **Says who:** pk-deep#p1.2 (Garrick van Buren); ko-2023-referee#p1.2 (Jesse Fraim), who says
  it is called a field/base double, there by the field kubb rolling back. Taking it last is our
  reading of the rule, not a source's.
- **Basis:** player, estimate
- **Against:** the deep kubb is thrown at from farther back and, left standing, is no help to
  the thrower. In the engine a baton that fells the front kubb at 8 m fells both in most throws
  with the kubbs up to 30 cm apart, in half at 45 cm and in under a quarter at 1 m.
- **Levels:** Proposed: pro. Club lost games by it in the Gym.
- **Engine:** in `core/cpu` (`cpu.tune.double`): the kubb of an inkast of one is laid 14 cm in
  front of a base kubb. A double that is already there is taken whatever the turn was.
- **How good the drill must be:** the figures below were measured with a Pro who drilled as well at
  8 m as at the basket and lined the two up 98 times in 100. At twice the error (65 in 100) laying
  one in a turn of up to three breaks even (51.0%, 46.2 to 55.8, 150 seeds), and at three times (37
  in 100) it loses (45.3%, 41.0 to 49.7). A drill near the baseline now misses three times as much
  (`autothrow.tune.deepDrill`, an estimate from the owner's doubt that many drillers can place one
  at 7.5 m), and laying one only in a turn of one kubb neither wins nor loses (50.7%, 48.1 to 53.2,
  and with the built drill 49.2%, 46.7 to 51.7, 300 seeds each).
- **Gym:** `gym versus` with against without, and `tools/gym/match.lua --plays` for the count. At
  pro it wins 52.5% (51.4 to 53.6, 2,000 seeds) for turns of one or two kubbs, and as much for up
  to three. Without it pro never takes a field and a base kubb together (none in 150 games); with
  it 1.3 times a game. Laid 25 cm in front it wins no more than without, and with every size of
  turn 43.6%. At club, for a turn of one kubb, it neither wins nor loses (49.8%, 48.2 to 51.3).
  Beside trying throws first (`field.sure`, both sides with it), for turns of one to three: pro
  53.0% (50.0 to 56.0, 300 seeds), club 40.9% (36.8 to 44.9), and club laying only a turn of one
  kubb 46.1% (43.2 to 49.0). Told to take a double but never lay one, club plays the same games:
  its own inkasts do not come near a base kubb, so none is there to take. So it is for pro alone.

## field.through: A lone field kubb driven back to the baseline

- **When:** field, a single field kubb thrown at from an advantage line, base kubbs
  standing behind it.
- **Play:** Hit it hard and square, so it rolls back to the baseline and fells a base kubb
  too: a field-and-baseline combination.
- **Why:** The owner has seen it; he says it is rare and needs a hard hit.
- **Says who:** owner-2026-11-28#s10 (the owner)
- **Basis:** owner
- **Against:** `field.sure`: a hard throw that misses costs more than a sure one.
- **Levels:** Proposed: none. An outcome to look for in the Gym, not a choice to build,
  until it is seen there.
- **Engine:** not modelled (1.4.2). In the arrival sweep (docs/notes/throw.md "How batons
  arrive") a lone kubb struck at 10 m/s travels up to 3 m at the best attitudes, so the
  physics can carry one that far; nothing aims for it.
- **Gym:** needs a count: field-and-baseline combinations per game from an advantage line.

## field.roles: The group first, then the ones left

- **When:** field, a group and one or more single kubbs.
- **Play:** The first batons go at the group. The single kubbs left are taken after, one
  baton each, by the thrower who does not miss.
- **Why:** Teams divide the throws this way: a blaster who takes several at once, then a
  cleanup thrower for the must-hit singles, then the 8 m thrower. Groups of three or four
  come up more often than big ones, and taking one with a baton or two early saves the
  batons that decide a game.
- **Says who:** ko-2017-roles#p1.4, ko-2017-roles#p1.6, ko-2017-roles#p1.7 (Christopher
  Jones); ko-2018-practice#p1.3 (Kyle Weakland)
- **Basis:** player
- **Against:** nothing found.
- **Levels:** Proposed: every level.
- **Engine:** modelled in part (0.11.0). The lane with the most kubbs is thrown at
  first, with the nearest front kubb on a tie. Every thrower on a team throws alike:
  there are no roles.
- **Gym:** `g.btc`.

## field.king: Throw wide of the king

- **When:** field (and baseline), a baton at a field or base kubb whose line from the
  thrower's stance passes near the king, short of the kubb or beyond it, or over a field
  kubb standing in the thrower's own half.
- **Play:** Move along the throwing line until the baton's line passes wide of the king
  (and of the kubbs in your own half), and throw from there at the same kubb. When no
  stance along the line is wide enough, throw at another kubb. When every kubb's line is
  too near, throw the line that passes the king widest.
- **Why:** A team that topples the king with a baton before every field and base kubb is
  down loses at once (web-us-rules-v4#p2.2, I.D; web-vm-rules-2003#p4.2). Chris Hodges
  found no game in his data or his simulations where the better team lost except by
  toppling the king early (ko-2014-advantage2#p1.31), and ranks it the move that most
  drains a team (ko-2011-punishment#p1.1). A baton that touches a field kubb in the
  thrower's own half is forfeit (web-us-rules-v4#p6.3, II.B.11). The rules fix only that
  the feet stay behind the line and between the sidelines, so any stance along it is
  open (web-us-rules-v4#p5.3).
- **Says who:** the rules (web-us-rules-v4#p2.2, web-vm-rules-2003#p4.2,
  web-us-rules-v4#p6.3, web-us-rules-v4#p5.3); Chris Hodges on what an early king costs
  (ko-2014-advantage2#p1.31, ko-2011-punishment#p1.1). The nearest thing a player says
  about where to throw is about the inkast, not the baton: throwing kubbs in away from the
  king lowers the chance of knocking it over early (pk-drilling#p1.8). No observation
  covers choosing a baton's stance around the king, so the stance search and how wide is
  wide enough are ours: the rule plus engineering. How far the king's reach runs across
  the line was measured in the engine's physics (below), not taken from players or
  scored games.
- **Basis:** estimate
- **Against:** nothing found.
- **Levels:** every level: kid, beginner, club and pro (1.5.0). The Gym showed it does not
  lose at any of them.
- **Engine:** switched on at every level in 1.5.0 (`cpu.tune.king`, every level 1; built
  switched off in 1.4.3; `core/cpu` kingWide, `read.kingMargin`). In the 1.5.0 release (with
  the square arrival and Choose's own stream) each level against itself with 1.4.2's
  settings, 300 seeds both ways round: kid 48.7% (45.3 to 52.1, Kid rules), beginner 49.0%
  (45.6 to 52.4), club 66.0%, pro 67.5% (docs/VERSIONING.md "1.5.0"); kid and beginner,
  which have only field.king and the stream, neither win nor lose. At a level that knows it, every baton at a field or base
  kubb (never the king shot) is checked: the line from the stance to the aim point must
  pass the king by its reach across the line, which depends on where along the line the
  king stands (0.12 m well short of the kubb, rising to 0.3 m at it, 0.4 m up to 1 m past
  it, falling to 0.18 m at 1.5 m and held to 2.5 m), and every field kubb of the thrower's
  own half by 0.3 m (`lineOwn`). Those reaches were measured with the club and pro computer
  throwing at a kubb 0.3 to 2 m short of or past the king from stances along the baseline
  (60 throws each): at them the king fell in about 5 throws in 100 or fewer. When the
  level's own line is not safe, the whole throwing line is tried 0.15 m apart, scored as
  `field.line` scores a stance (the lane along that line times the chance of hitting from
  there); then the other kubbs; then the widest line, said in `why` (`kingSafe` false).
  Probe, the king at the centre and one field kubb straight behind it, 100 seeded throws
  from the baseline, king toppled off / on: gap 0.3 m beginner 54 / 18, club 85 / 18, pro
  99 / 12 (no stance is safe there: the widest); gap 0.6 m 41 / 5, 56 / 4, 75 / 0; gap
  1.0 m 26 / 6, 24 / 4, 15 / 0.
- **Gym:** `gym versus` with `cpu.tune.king.<level>=1` against the level without, the
  rows "lost by toppling the king early" (`g.kingEarly`) and "field batons whose own line
  passed too near the king" (`k.line`). 300 seeds both ways round, grass (on's paired
  score; docs/notes/computer-player.md "The king in the line" has the rows): beginner
  51.0% (49.3 to 52.7) and 51.2% (49.7 to 52.8), club 54.7% (52.5 to 56.9) and 54.2%
  (51.8 to 56.6), pro 49.2% (47.8 to 50.5) and 49.3% (47.7 to 50.9). In the shipped game
  the king almost never stands in a computer's line (the baskets are by the sidelines):
  club's gain is the kubbs of its own half. With both teams' baskets 0.5 m from the middle
  (a stress test), early king losses a game fall from 42% to 13% at beginner, 51% to 5% at
  club and 4.5% to 3.0% at pro, and on wins 62.7%, 73.7% and 50.6%.
