# The computer player

How the engine decides what to do with a kubb or a baton, at each level, and what it asks
of a game surface. A design, written 2026-11-21 for engine 0.11.0; the sections say which
parts exist. Since 0.11.1 three of the four parts do (Read, Choose, Throw, with the plays
table); Value does since after 1.5.0, read only by plays built switched off ("Value and the
turn planner"). Since 0.12.0 Choose also raises, by level, and carries out
two attacking plays, `field.line` and `inkast.depth`. Read `docs/reference/README.md` first: the plays this design
carries out live there, each with the players who said it.

## The aim

Jamie, 2026-11-21: the engine should play kubb the way an amazing player does, and work
for beginners, club players and pros (`docs/reference/observations/owner-2026-11-21.md`).
The engine is the brains and the strategy. A game surface (the Playdate, the web, the
iPhone) is the experience: it shows the pitch, takes a person's inputs and hands them
over. So the engine says what inputs it needs, and a surface works out how to collect
them.

## Where 0.11.0 stands

`core/autothrow.lua` made four choices, the same at every level (since 0.11.1
`core/cpu.lua` makes them, unchanged):

1. which corner to inkast to: the one with more field kubbs near it;
2. where each kubb should rest: at the basket (beginner) or in a row beside the last
   (club and pro);
3. which field kubb to throw at: the one with the most kubbs straight behind it;
4. where to stand: straight behind the target, as far forward as allowed.

The levels differ in the hand, not the head: how steady the swing is and how far a
release scatters. It never throws deep, never aims at a line for the rethrow, never moves
along the throwing line to line two kubbs up, never chooses how a baton should meet a
kubb, and never weighs one choice against another. Raising takes the end farthest from
the nearest kubb; a punishment kubb goes deep and away from the others.

Against real play (Gym, 300 matches a level, 2026-11-21) the pro computer is short where
groups are taken: 4.9% of its field batons take three or more against 12 to 18% for the
top third of tournament teams, it clears 77% of its fields against 87 to 94%, and its
games run 12 turns against 6 to 10. The inkast is not the main gap. The baton at a group
is.

## Four parts

The computer player is four parts, each a module in `core/`, pure Lua like the rest.

| Part | Module | Answers | Exists |
| --- | --- | --- | --- |
| Read | `core/read.lua` | What is the situation? | 0.11.1, what 0.11.0 read |
| Value | `core/value.lua` | What is a position worth, in batons? | built after 1.5.0, read only by plays built switched off |
| Choose | `core/cpu.lua` | Which play, and why? | 0.11.1, the choices 0.11.0 made; raising by level, 0.12.0 |
| Throw | `core/autothrow.lua` | What does the hand do with that intent? | yes |

0.11.1 cut them out of `autothrow.choose` with no change in play: `test_cpu_regression`
holds `autothrow.choose` to 0.11.0's results over 480 setups, field for field, and the
golden hashes held. What exists of each:

- **Read** has what `autothrow` worked out about the pitch: the field kubbs near each
  basket (`read.basketCounts`), the lying kubbs near one and their middle
  (`read.lyingNear`), the innermost of them (`read.innermostLying`), the clear spot test
  (`read.spotClear`) and a front kubb's lane (`read.lane`); since 0.12.0 also the lane
  along the true line from any stance (`read.lineLane`, for `field.line`: the kubbs in
  it, the same lane weighed as `raise.par` weighs a pair, and whether the king, a kubb in
  front or a kubb of the thrower's own half rules the stance out). Its tune numbers stay
  in `autothrow.tune`, where the Gym and the session's tune files set them.
- **Choose** is `cpu.decide(s, r, level)`: the basket (`cpu.basket`), the spot
  (`cpu.spot`), the spin, the field target by lane, the stance line and the arc, with
  `why`. It draws from the throw's stream only for the basket's coin on a tie, as 0.11.0
  did. 0.12.0 changes play, but neither of its plays draws (a level knows a play or does
  not), so Choose still has no stream of its own: it comes with the first play a level
  uses only some of the time, or a beginner's random raise. `cpu.last` holds the last
  decision: the session exposing it to a client is a later step.
- **Choose's plays** (0.12.0) sit in `cpu.tune`, each switched by level and off entirely
  (`on = 0`), with its numbers beside its switches, so the Gym reaches them
  (`--set cpu.tune.line.pro=0`). `field.line` (pro): for each standing field kubb, the
  stance straight behind it and, for each kubb beyond it, the point on the throwing line
  that puts the two one behind the other (and a step or two along the line when straight
  behind is no good); each scored by its lane times the chance of hitting the front kubb
  from there. `inkast.depth` (pro): the kubbs end to end in columns down the baton's path,
  four to a column, held 4.35 m from the baseline. Club knows neither and, but for
  `field.drive` (0.18.0), plays as in 0.11.2 (Jamie, 2026-11-21: it is to be retuned as a whole against its new target).
- **Choose raises** (0.12.0): `cpu.raising` is the level table (pro `par`, club `apart`,
  beginner `first`) and `cpu.raise(dec, ctx, level)` the decision, kept in `cpu.last`
  with `kind = "raise"` and, at pro, `why.play = "raise.par"` (facts: the level, the
  policy, the ends, how much each leaves in line, whether it was a tie). `cpu.advice`
  (`par`) is a person's side. Which side is which is the match's:
  `match.raisePolicy(m, side)` (docs/notes/rules-engine.md). A beginner's `first` stands
  in for a random end, which needs Choose's own stream.
- **The plays table** (`core/plays.lua`) holds the three plays 0.11.0 carries out:
  `inkast.corner`, `inkast.roll` and `field.roles`, and since 0.12.0 `raise.par`,
  `field.line` and `inkast.depth`, and since 0.18.0 `field.drive`. A baton at a base kubb and the king
  shot carry out no play in the reference, so their `why` has facts and no play.
- **Throw** is `autothrow.choose`: Choose, then the stance, the solve, the swing and the
  launch.

**Read** turns a match setup into the quantities `docs/reference/SITUATIONS.md` names:
kubbs in hand, field kubbs and the groups they form, the lines a baton could take through
them from any stance, which thrown kubbs lie on a line, how many the defender will have a
choice on (`raising.options`), batons left, the score. It decides nothing.

**Value** is the yardstick (`levels.value`): what a position is worth to a level, in
batons and in the chance the turn ends the game. A table per level, counted from that
level's own Gym games (`tools/value.mjs`, `make value`) and printed beside the table counted
from the scored tournament games (`tools/batonvalue.mjs`). Choose compares two options by
what each leaves to be done. Built after 1.5.0 ("Value and the turn planner" below).

**Choose** holds the plays. For the action in front of it, it lists the candidate
intents the level knows, scores each with Read and Value, and picks one. It returns the
intent and the reason.

**Throw** is what `autothrow` already does well: stand, solve the plan for the intent,
and make a swing with the level's mistakes in it. It stops deciding.

`autothrow.choose(setup, rng, scale, level)` keeps its signature and its meaning, since
the Playdate and the session call it: it is Choose then Throw (0.11.1). Its result does
not carry `why`: that table goes into the session's aim, its actions and its checks, so
the reason is kept beside it, on `cpu.last`.

## A decision

Choose returns one table:

    { kind = "toss",                       -- or "baton", "raise", "punish"
      intent = { ... },                    -- the inputs below
      why = { play = "inkast.deep",        -- an id from docs/reference/plays
              facts = { inHand = 7, clearCount = 5 },
              over = "inkast.corner" } }   -- what it chose against, when it weighed two

`why` is data, not prose. `core/plays.lua` holds each play's id, phase, the levels that
know it and one plain sentence a surface can show as it is ("Threw deep: seven kubbs to
face and five it could clear."). A surface with an on-device language model may put
that into its own words for a coach or a review. The model only rephrases facts the
engine gave it; it never chooses a throw, because a throw has to be the same on every
client and repeatable from a seed.

`make refcheck` holds the two ends together: every play id in `core/plays.lua` is a play
in `docs/reference/plays/` (0.11.1). The other end, that a play whose `Engine` line says
it is modelled is in `core/plays.lua`, is still to come: several plays are modelled in
part by choices that have no entry of their own yet.

## Levels

A level is three things.

- **The hand** (exists): swing mistakes, release scatter, nerves, tumble. `plan.levels`,
  `autothrow.tune`.
- **What it knows:** for each play, how often the level uses it when the situation comes
  up, from 0 to 1. A beginner knows almost none. Club knows the common ones and applies
  them unevenly. Pro knows them all.
- **How well it judges:** the error in its reading of a position. A club player's count
  of the batons a group needs is rougher than a pro's. Built switched off with the turn
  planner (`cpu.tune.plan.use` and `.err`, "Judgment by level").

Kid is a fourth level, below beginner (0.15.0; Jamie, 2026-11-21: "kid level is for kids to
have fun with kubb"). Choosing it makes a Kid match (docs/notes/kid-mode.md). The Kid
computer has the hand (`plan.levels.kid`: `nervesDeg` 1.8, `swingScale.kid` 1.5,
`drillScatter` 2.5), a beginner's inkast with no spin (`inkast.kid`) and a beginner's
raising (`first`); it knows no play (`field.line`, `inkast.depth`, the row are pro's and
club's), never raises `apart` or `par`, and places no punishment kubb (the Kid rules have
none). Its tune is set in the Gym so a child (the human thrower on the Kid meter, hand x3)
wins about 75 games in 100 (docs/notes/kid-mode.md "The Kid computer").

A level's numbers are not chosen by feel. Each is set so the level's Gym scorecard sits
in its range in `docs/reference/play-levels.json`, and so a level beats the one below it
by a margin we state.

## The inputs

An intent is what a thrower means to do. A person's surface and the computer produce the
same table; the hand then adds the mistakes. Every field has a default, so a simple
surface may send only a target.

| Action | Field | Meaning | Today |
| --- | --- | --- | --- |
| toss | `spot` | where the kubb should rest | the circle (`setTarget`) |
| toss | `roll` | which way and how far it rolls after landing | `setSpin`, in taps |
| toss | `arc` | how high it flies | `setArc` |
| toss | `stance` | where along the baseline the thrower stands | `setStance` |
| baton | `target` | the piece or point aimed at | the circle |
| baton | `stance` | where along the throwing line | `setStance` |
| baton | `arc` | how flat and so how hard | `setArc` |
| baton | `tilt` | the spin plane tipped | `setTilt` |
| baton | `height` | how high on the piece the baton should meet it | fixed at 0.3 of the height |
| baton | `turn` | how far the baton has turned when it arrives | fixed by the level |
| raise | `end` | which end, for a kubb with a choice | the `raise` action's choice |
| punish | `spot` | where it stands | the `punish` action |
| punish | `facing` | which way it is turned | fixed, square to the pitch |
| any throw | `hand` | right or left | none: the thrower has no hands |

So most of what the plays need can already be said by a person. The computer does not
say it. Four inputs are new: a baton's `height` and `turn` (`field.corner`, Q14), a
punishment kubb's `facing` (`punish.safe`) and the thrower's `hand`, which decides the
corner (`inkast.corner`), where the arm is over the line (`field.line`) and which side is
the off side (`punish.king`).

A new input reaches a surface through the session (`docs/SESSION.md`) and goes by
`docs/VERSIONING.md`: fields a client may leave out go with a minor version; a format an
older client cannot read is a major one. Each client moves to the tag when its own work
is scheduled.

## Rules this design keeps

- **Same seed, same game.** Choose draws from its own random stream, never the throw's,
  so adding a decision cannot shift a throw that did not change.
- **Bounded work.** A decision may run on a Playdate. Candidates are few (a dozen stances
  by the front kubbs; the raise looks ahead a set depth), and no decision allocates per
  physics step. `core/world` and `core/collide` are not touched.
- **No play without a source.** A choice in `core/cpu.lua` names a play, and the play
  cites its observations.
- **No play without a result.** A play is switched on for a level only after the Gym has
  played it side against side and it won, or moved the level toward real play without
  losing.

## How a play gets in

1. The play is in `docs/reference/plays/` with its sources.
2. The Gym has the row that measures it.
3. It is built in Choose, switched off at every level. Nothing a seeded match does
   changes, the golden hashes hold, and it ships as a patch.
4. `gym versus` plays the level with it against the level without.
5. If it earns its place it is switched on at the levels that know it: a minor version,
   `make golden`, the play's `Engine` line and the scorecard in the pull request.

## The order of work

First the split itself, with no change in play: Read, Choose and Throw cut out of
`autothrow.choose`, `why` returned, every golden hash as recorded. Done in 0.11.1.

Then plays, by what `gym versus` shows matters most. Its first results (2026-11-21,
0.11.0, docs/notes/gym.md "Versus") reordered this list:

1. **Raising by the attacker's batons** (`raise.par`, `raise.across`). The largest effect
   measured so far: the engine's `apart` policy loses about three games in four to any
   policy that keeps a row a row. It comes first because every inkast result depends on
   it (Q6 and Q7 are one contest). Built switched off in 0.11.2
   (`raising.policies.par`) and proven side against side: it beats `apart` 77 to 23
   against the row and matches it against the line (docs/notes/gym.md, "Raising by the
   attacker's batons"). Switched on by level in 0.12.0: pro `par`, club `apart`, beginner
   `first`, a person's automatic raising and by-hand default `par`; `match.settle` raises
   with the defender's policy (`match.raisePolicy`). Done; the scorecard is in
   docs/notes/gym.md, "Raising by level". Played again against 0.12.0's attacker: `par`
   and `apart` are now level at pro (the 77 to 23 was the old attacker's blind spot), and
   `par` beats the same-end policies 55 to 57, so it stays. What it leaves: a beginner's
   random end (Choose's own stream, which exists from 1.5.0).
2. **The baton at a group** (`field.line`, Q14). The reason `apart` loses is a blind spot
   in the attacker: the computer cannot take two kubbs standing flank to flank, and takes
   a tight fence one baton a kubb. This is also where the pro computer is furthest from
   real play. The Gym has ruled one idea out: hitting the top front corner with the baton
   half turned (`field.corner`) takes fewer kubbs in this physics, not more. And it has
   found three causes of the gap (Q16): the groups stand too loose once `apart` has
   spread them; the computer throws softer and higher than the flattest throw a person
   can make, which wins about two games in three side against side; and a blow passes
   from kubb to kubb less readily than in the reference engine. `field.line` is built and
   on at pro in 0.12.0: it wins 54.8% and 56.9% alone and 59.5% and 61.4% on top of
   `inkast.depth`; at club it adds nothing, and club knows neither play. Left: the flatter
   throw by level, and the kubb-to-kubb transfer.
3. **The inkast's shape, played again** against a defender who raises well: row, line and
   a wall in depth along the sideline. Against `par` the 0.10 line beat the row, about 55
   to 45; `inkast.depth`, columns down the baton's path landed with the row's dead landing
   and roll, beats the row 74.5% at pro and 59 to 62% at club. It is on at pro only in
   0.12.0: at club it moved the computer away from real play (longer games, more doubles)
   and further from the owner's new target for club (a typical online player wins about
   four in ten; owner-2026-11-21#s6), so club plays as in 0.11.2 until it is retuned as a
   whole (Jamie, 2026-11-21). With both plays the pro computer is back where 0.11.2 had it
   on took two, turns cleared and turns a game, and ahead on three or more (6.8% against
   4.9%), still short of real play on cleared turns (78.5% against 87 to 94) and game
   length (12.3 turns against 6 to 10); it beats 0.11.2's pro 79 and 81 games in 100
   (docs/notes/gym.md, "The attacker's plays"). The wall right on the
   sideline waits for a computer that aims at a line.
4. **Club, retuned as a whole** against its target: a typical online player wins about
   four games in ten against it (0.12.0: about 16 in 100). `inkast.deep` at club and
   `inkast.chase` at pro.
5. `inkast.first` and `inkast.steer`.
   `field.drive`, built switched off in 0.16.0 and on at club and pro in 0.18.0: every
   baton but the king shot on a person's default line; the king shot by level
   (`autothrow.tune.kingScale`, into every level's king row). The Gym's person at club
   wins 61.3% against the club computer (68.8% on 0.16.0, 48.5% on 0.15.1): open,
   docs/notes/gym.md "Where 0.18.0 stands".
6. The punishment plays, and `king.corner` as a Gym experiment.

The levels are far apart: pro beats club 97 games in 100 and club beats beginner 94
(0.12.0, seeds 1 and 2). The owner's targets (owner-2026-11-21#s6): a new player wins
about two games in three against beginner, a typical online player about four in ten
against club, and pro is left hard, with no extra level yet. In 0.12.0 the human thrower (the Gym's
person, at the same level) wins about 98 in 100 against beginner, 16 against club and
none against pro.
Whether a level should beat the one below it that often is a product question (Q11 and
the levels) and is not settled here.

## The row's depth (1.3.0)

From a played online game (the owner, 2026-11-26): the club computer's drilled kubbs
rested 1.2 to 2.2 m past the centre line, where real players drill near it. In one turn
the rests went 5.21, 5.43, 5.77 and 6.23 m from the baseline. The cause was the row
(`cpu.spot`): the first kubb aims at the basket and runs on a little, and each later kubb
was aimed beside the innermost kubb lying at that kubb's depth, so every overshoot added to
the last. 1.2.0 moved only where the row starts.

The play is `inkast.first` with `inkast.roll`: the first kubb is the marker the rest are
thrown off, and a later kubb lands just short of the group and rolls into it, so the kubb
already down is the backstop, not a depth to copy. With
`autothrow.tune.inkast.<level>.rowCap = 1` a later row kubb is aimed beside the innermost
lying kubb as before, but no deeper than `rowPast` (0.15 m, about a kubb's width and a
gap) past the level's basket (`core/cpu` rowDepth). A kubb lying short of that is still
laid level with. A pro column is laid deep on purpose and grows forward toward the
line, so the cap does not reach it; a beginner throws every kubb at the basket.

Built switched off, then proven in the Gym (grass, 300 seeds each played both ways
round, turn limit 40):

| team A | team B | B's score (95%) |
| --- | --- | --- |
| club | club, rowCap 1, rowPast 0 | 61.8% (58.4 to 65.3) |
| club | club, rowCap 1, rowPast 0.15 | 60.6% (57.3 to 63.8) |
| club | club, rowCap 1, rowPast 0.3 | 57.1% (53.8 to 60.4) |
| club, rowCap 1 (seed 2) | club, rowCap 0 | 35.8% (32.7 to 39.0) |

Where the club computer's drilled kubbs rest past the centre line (kubbs in the far half
only; `gym run --out`, 300 matches of the computer against itself, read from each drill's
`restY` in the throw lines, as the Gym has no row for it yet; the versus runs agree):

| | median | 90th percentile | over 1 m |
| --- | --- | --- | --- |
| club, 1.2 (every kubb) | 0.54 m | 1.25 m | 18.7% |
| club, 1.2 (the last of an inkast of 3 or more) | 0.69 m | 1.47 m | 28.4% |
| club, rowPast 0.15 (every kubb) | 0.51 m | 0.86 m | 5.6% |
| club, rowPast 0.15 (the last of 3 or more) | 0.55 m | 0.87 m | 5.2% |
| pro (columns; unchanged) | 0.45 m | 0.72 m | 1.3% |
| beginner (the basket; unchanged) | 0.49 m | 1.23 m | 17.0% |

The median stays where the basket puts it (club 4.45 m, 1.2.0); what goes is the tail
that grew kubb by kubb. The groups do not fall apart (versus, without the cap against
with it): lying kubbs touching another after an inkast of three or more 0.42 against 0.41
(inside the noise; 0.43 against 0.41 at rowPast 0, just past it), three or more touching
in a chain 29.0% against 27.1%, kubbs rethrown 0.9% against 1.0%, kubbs resting outside
the far half 1.3% against 1.4%. The group is tighter: its farthest two kubbs 1.02 m apart
against 0.82. rowPast 0 puts the kubbs nearer still (median 0.44 m, p90 0.78) but loses a
little touching, so 0.15 is the one switched on, at club (and pro, where only a pro with
`inkast.depth` off lays a row).

What it costs: the club computer is stronger, and its games against itself are longer
(17.3 turns against 15.3; real club games 8 to 14). The owner's target has a typical
online player winning about four in ten against club, so club's strength wants measuring
against the Gym's person again with the rest of 1.3. It was: "Club against a typical player (1.3.0)" below.

## Club against a typical player (1.3.0)

The owner's target (approved 2026-11-26): "the computer levels retuned so a typical player
wins about 4 in 10 against club". The typical player is the Gym's human thrower (the
recorded people, fit 2, hand x1) on the honest Standard meter. Measured first, with 1.3's
meter and the aim by the baton's turn in (docs/notes/throw.md "The bars' corners"): it won
20.3% (17.3 to 23.4) against club. Club's field batons missed 18% (club's measured row is 30
to 40) and it cleared 80% of its fields against the person's 54%: the gap was club's close
throws, not its base kubbs (26% from 8 m, the person 27%).

Each lever alone, the person against club with one number changed (150 seeds unless said;
the person's score, paired by seed, with its 95% interval):

| club's change | person's score | club's field batons missed | base kubbs from 8 m | illegal |
| --- | --- | --- | --- | --- |
| none (300 seeds) | 20.3% (17.3 to 23.4) | 17.8 | 26.3 | 2.6 |
| `nervesDeg` 0.8 | 25.2% (20.1 to 30.2) | | | |
| `nervesDeg` 1.1 | 37.7% (31.9 to 43.4) | 19.4 | 14.2 | 2.0 |
| `nervesLen` 0.05 | 23.2% (18.5 to 27.9) | | | |
| `tumbleSd` 0.1 | 24.7% (20.1 to 29.3) | 19.2 | 26.0 | 2.4 |
| `kingScale.club` 2.2 | 22.8% (18.6 to 27.1) | 17.2 | 25.8 | 4.4 |
| `inkast.club.hand` 0.45 | 19.3% (15.2 to 23.5) | 18.6 | 25.5 | 2.4 |
| `swingScale.club` 1.4 | 33.5% (28.5 to 38.5) | 20.5 | 23.8 | 2.7 |
| `swingScale.club` 1.5 | 38.0% (32.3 to 43.7) | 23.5 | 23.0 | 3.5 |
| `swingScale.club` 1.8 | 87.7% (84.2 to 91.2) | 33.2 | 19.2 | 19.1 |
| `swingScale.club` 2.2 | 96.7% (94.7 to 98.7) | | | |

The nerves grow with the throw's effort, so they barely reach a field throw: 1.1 took the
base kubbs from 8 m to 14% (club's row is 19 to 27) before the person reached 40. The swing
scale reaches the close throws, but past 1.5 it is a cliff: a steady swing's shake (up to
`shakeMax` 0.22 times the scale) passes 0.33, a 30-degree tilt (`legalTiltDeg`), and the
batons helicopter (19% of them illegal at 1.8). So the swing scale goes to 1.5, the edge,
and the tumble's spread makes up the rest:

| club | person's score, seed 1 (300) | seed 2 (300) |
| --- | --- | --- |
| 1.2 and the first 1.3 draft: `swingScale` 1.3, `tumbleSd` 0.06 | 20.3% (17.3 to 23.4) | |
| `swingScale` 1.5 | 38.5% (34.5 to 42.5) | |
| `swingScale` 1.5, `nervesDeg` 0.65 | 41.7% (37.8 to 45.5) | |
| **`swingScale` 1.5, `tumbleSd` 0.08 (shipped)** | **40.3% (36.6 to 44.1)** | **43.6% (39.7 to 47.5)** |

The nerves row also lands but takes club's base kubbs from 8 m to 19.9%, the bottom of its
row, so the tumble is the one shipped. Beginner, pro and Kid are not touched.

Every matchup, before (club 1.3 / 0.06) and after (grass, 300 seeds both ways round;
the first team's score):

| team A | team B | before | after |
| --- | --- | --- | --- |
| person, Standard | club | 20.3% (17.3 to 23.4) | 40.3% (36.6 to 44.1) |
| person, Easy | club | 91.3% (89.1 to 93.6) | 95.6% (94.0 to 97.1) |
| person, Hard | club | 5.8% (4.0 to 7.6) | 12.5% (10.0 to 15.0) |
| person, hand x2 (a newcomer) | beginner | 57.8% (54.3 to 61.4) | the same |
| person, hand x1 | beginner | 98.2% (97.1 to 99.2) | the same |
| person, hand x1 | pro | 2.6% (1.3 to 3.8) | the same |
| person, hand x0.5 (a master) | pro | 62.3% (58.5 to 66.1) | the same |
| club | beginner | 100.0% | 100.0% |
| pro | club | 97.0% (95.7 to 98.3) | 98.8% (97.9 to 99.6) |

The ladder holds. The aim by the baton's turn is neutral for the computer: club with it
against club without, 51.1% (49.8 to 52.4); pro 48.9% (47.2 to 50.6).

Club's scorecard against the real games (`gym run --full --levels club`, 300 matches of the
computer against itself; club's row from `docs/reference/play-levels.json`):

| row | before | after | club's row | all real games |
| --- | --- | --- | --- | --- |
| turns a game | 17.6 | 18.7 | 8 to 14 | 8.9 |
| field batons: missed | 18.4 | 21.8 | 30 to 40 | 24.7 |
| field batons: took two | 17.2 | 15.7 | 8 to 13 | 16.0 |
| turns with field kubbs: cleared them | 71.0 | 66.3 | 68 to 80 | 83.4 |
| turns from an advantage line | 25.8 | 29.9 | 15 to 22 | 14.4 |
| base kubb from the baseline (8 m) | 25.0 | 23.6 | 19 to 27 | 32.7 |
| base kubb from an advantage line | 69.0 | 63.2 | 33 to 45 | 51.7 |
| king shots that toppled it | 71.1 | 63.2 | 62 to 75 | 83.8 |
| illegal throws, of batons | 2.1 | 3.5 | | |
| kubbs rethrown, of kubbs thrown in | 0.9 | 0.9 | 11 to 18 | 14.1 |

Field misses and base kubbs from the advantage line move toward club's row; turns a game
move away from it (17.6 to 18.7). None of the levers measured shortened club's games: each
makes club weaker, and a weaker club leaves more standing and takes longer to finish. What
else is off in the rows (not measured as causes): club clears its fields less often than
real club players (66% against 68 to 80), throws from an advantage line twice as often (30%
against 15 to 22) and almost never rethrows a kubb (0.9% against 11 to 18). Those belong to
the inkast's and the field's plays, a change of how club plays rather than of its hand, for
the play reference and the Gym in their own pull request.

## The king in the line (field.king, built switched off in 1.4.3, on at every level in 1.5.0)

In kubb, toppling the king before the field and base are cleared loses the game (I.D).
Until now only pro's `field.line` read the king (`read.lineLane`, `lineKing` 0.2 m), and when
straight behind its kubb was no good it tried two steps of 0.35 m either way, then fell
back to `field.roles`, whose lane read has no king in it; club and beginner never read it.
With a field kubb straight behind the king every level threw straight through it
(docs/reference/plays/field.md `field.king` has the probe).

`field.king` (`core/cpu` kingWide, `read.kingMargin`, `cpu.tune.king`) checks every baton
at a field or base kubb, whatever play chose it: the line from the stance to the aim
point must pass the king by the king's reach across the line, which grows near the kubb
and past it, and every field kubb of the thrower's own half by `lineOwn` (II.B.11). When
it does not, the whole throwing line is tried (`step` 0.15 m, the stakes' width), scored as
`field.line` scores a stance; then the other targets of the same kind; then the line that
passes widest, with `why.facts.kingSafe` false. Its facts: `kingClear` (the margin of the
level's own line, at every level, switched on or not), `kingBy`, `kingMargin`, `retarget`
and `wide`. The king shot is never weighed. Built with every level at 0 in 1.4.3, by "How a
play gets in"; switched on at kid, beginner, club and pro in 1.5.0 (`cpu.tune.king`, its own
pull request), on the table below and the probe in docs/reference/plays/field.md. Cost, ten field kubbs huddled behind the king (the worst case:
every stance at every kubb tried), on a desktop: about 1 ms a decision against 0.01
to 0.09 ms with it off; at ten kubbs whose line is clear it costs one margin read.

The Gym, `gym versus --a "level=L;cpu.tune.king.L=1" --b "level=L"`, 300 seeds both ways
round, grass, the switch on against off (on's paired score; each team's rows: on / off):

| level, seed | on's score (95%) | lost on an early king, of games | turns a game | field kubbs a field baton | own line not safe, of field batons | ... the king |
| --- | --- | --- | --- | --- | --- | --- |
| beginner, 1 | 51.0% (49.3 to 52.7) | 0.0 / 0.0 | 13.1 / 13.1 | 0.733 / 0.726 | 12.4 / 11.7 | 2.0 / 1.5 |
| beginner, 2 | 51.2% (49.7 to 52.8) | 0.0 / 0.0 | 13.4 / 13.4 | 0.724 / 0.722 | 12.1 / 11.7 | 1.0 / 1.7 |
| club, 1 | 54.7% (52.5 to 56.9) | 0.0 / 0.0 | 9.1 / 9.0 | 1.022 / 1.009 | 8.7 / 8.7 | 0.7 / 0.8 |
| club, 2 | 54.2% (51.8 to 56.6) | 0.0 / 0.3 | 9.7 / 9.7 | 1.016 / 1.002 | 8.8 / 8.5 | 0.7 / 0.5 |
| pro, 1 | 49.2% (47.8 to 50.5) | 0.0 / 0.0 | 5.3 / 5.4 | 1.324 / 1.327 | 0.2 / 0.3 | 0 / 0 |
| pro, 2 | 49.3% (47.7 to 50.9) | 0.0 / 0.0 | 5.5 / 5.5 | 1.317 / 1.321 | 0.5 / 0.4 | 0 / 0 |
| stress, both baskets 0.5 m from the middle, seed 1: | | | | | | |
| beginner | 62.7% (59.9 to 65.5) | 13.2 / 42.3 | 8.9 / 9.1 | 0.657 / 0.658 | 26.2 / 19.4 | 60.3 / 44.0 |
| club | 73.7% (70.6 to 76.7) | 5.3 / 51.3 | 6.2 / 6.4 | 0.964 / 0.945 | 19.5 / 15.5 | 70.1 / 57.3 |
| pro | 50.6% (48.4 to 52.8) | 3.0 / 4.5 | 6.0 / 6.0 | 1.215 / 1.219 | 4.4 / 2.9 | 93.9 / 90.0 |

"The king" is the share of the unsafe lines the king made unsafe (the rest: a kubb of the
thrower's own half). So in the Gym as shipped the position hardly arises: about one field
baton in 600 at beginner and one in 1800 at club has the king in its line, because the
computer's baskets are by the sidelines; a person who throws in by the middle (the two
reports) makes it common. What does arise is a club or beginner line over a kubb of its own
half (8 to 12% of field batons), and moving off it is club's 54 to 55%. Pro's `field.line`
already reads both, so pro's own line is unsafe at 0.3 to 0.5% of field batons and the
play neither wins nor loses; even with the kubbs by the king pro loses few games early
(4.5%), where no stance clears the king for about one moved baton in five. The `k.*` rows
and "lost by toppling the king early" (`g.kingEarly`) are the Gym's (docs/notes/gym.md).

**Switched on (1.5.0)** at every level. In the 1.5.0 release, which also switches on the
square arrival at club and pro and gives Choose its own stream (below), each level against
itself with 1.4.2's settings (`cpu.tune.king.L=0;cpu.tune.stream.on=0`, and
`plan.levels.L.square=0` at club and pro), 300 seeds both ways round, grass: kid 48.7% (45.3
to 52.1, Kid rules), beginner 49.0% (45.6 to 52.4), club 66.0% (62.4 to 69.6), pro 67.5%
(64.0 to 71.0). At kid and beginner, which gain only this play and the stream, it neither
wins nor loses, as above.

## Choose's own stream (1.5.0)

"Same seed, same game" (Rules this design keeps) says Choose draws from its own stream,
never the throw's. Until 1.5.0 the inkast's coin (`cpu.basket`, a tie between the baskets)
drew from the throw's: where the Gym and `tools/physmatch.lua` run one stream a match, a
decision that changed (a coin drawn or not) moved every later swing. `cpu.decide` now forks
a stream of its own from the throw's (`r.fork(cpu.tune.stream.purpose)`: `plan.rng` seeded
from where the throw's stream stands mixed with Choose's purpose, drawing nothing from it),
so the throw's draws are the same whatever Choose draws, and the coin is the same on every
client. The session's per-throw stream (`rngFor(seed, 1, throws)`) gives Choose a stream per
throw the same way. `cpu.tune.stream.on = 0` is 1.4's: the coin from the throw's stream (the
0.11 fixture's engine). The raise does not take a stream yet; a beginner's random end can
now use one.

## Value and the turn planner (built switched off after 1.5.0)

Until now Choose decided one throw at a time: `decideBaton` never read the batons left or
the base kubbs behind the field, and never looked past the throw in front of it. This adds
the part the design names Value and the first plays that need it, every one switched off,
by "How a play gets in". Nothing a seeded match does changes: the golden hashes hold and
`tests/fixtures/cpu/choose.txt` is as it was.

### The value table (`core/value`, `core/valuedata`)

A position is five numbers, read from a baton's setup (`value.features`): the line (0 the
baseline, 1 an advantage line), `n` field kubbs standing in the half thrown at (0 to 10),
how they are grouped (`g`: 0 none has another within 0.30 m centre to centre, 1 some do, 2
two thirds or more do), `b` base kubbs standing (0 to 5) and `k` batons left (0 to 6, this
one among them). It ignores where on the pitch the kubbs stand and how far off, which way
they were raised, the king's place, the score and the turn, and the other half.

The data is per level (beginner, club, pro; Kid has none), counted by `tools/value.mjs`
(`make value`) from 300 Gym matches a level of the computer against itself (grass, seed 1,
turn limit 40, the shipped computer, the core's default pieces; `--faithful` makes it for
the faithful pieces, tune/faithful.lua with tune/faithfulplan.lua, and the file says which
set it holds): for each (line, `n`, `g`) the outcomes of one field
baton, as (`n'`, `g'`, chance) with the king toppled early as an outcome of its own; the
chance a base baton topples a base kubb, from the baseline and from an advantage line, and
that it topples the king; the chance a king shot topples the king, an illegal shot counted
as a baton spent (club's king shots are 40% illegal in the Gym: 35% of its king batons
topple the king, though 59% of its legal ones do). A state with few batons
is shrunk toward its `n` over every grouping (10 pseudo-batons), and that toward both lines;
a state no baton reached borrows the nearest smaller `n`'s, kubbs taken capped. The file is
30 KB of Lua, 66 states a level. From it, on a level's first lookup, `value.level` builds
`W` (the chance the turn ends the game: field and base cleared and the king toppled with the
batons left, at the level's own king rate), `P` (the field and base cleared with a baton left
for the king), `L` (field kubbs expected standing when the batons run out) and `C` (the field
cleared within `k`), 6,468 numbers, in 2.2 ms on a desktop; `E` (the batons to clear the
field, the real-games chain) on its first call. A lookup is an index into a flat array: 0.14
to 0.17 µs on a desktop, and it makes no table (`test_planner`).

Against the real games (`tools/value.mjs` prints the whole table; the engine's chain is
`tools/batonvalue.mjs` over the same matches' game files, 95% intervals from resampled
games; pro beside the top third of tournament teams, club beside the low third):

| batons to clear, from the baseline | 2 | 4 | 6 | 8 | base kubb, 8 m | king |
| --- | --- | --- | --- | --- | --- | --- |
| pro (Gym) | 1.94 (1.90-1.98) | 3.10 (3.03-3.17) | 4.04 (3.97-4.13) | 4.92 (4.82-5.03) | 2.52 (2.44-2.59) | 1.11 (1.07-1.16) |
| top third (real) | 2.25 (2.10-2.39) | 3.52 (3.29-3.73) | 4.21 (3.92-4.46) | 4.91 (4.61-5.17) | 2.28 (2.13-2.44) | 1.18 (1.08-1.28) |
| club (Gym) | 2.67 (2.62-2.72) | 4.53 (4.47-4.61) | 6.04 (5.96-6.13) | 7.35 (7.25-7.46) | 3.83 (3.67-4.00) | 1.70 (1.59-1.84) |
| low third (real) | 3.50 (3.23-3.81) | 5.51 (4.98-6.10) | 7.28 (6.46-8.14) | 7.83 (7.07-8.80) | 4.45 (3.77-5.16) | 1.45 (1.15-1.76) |
| beginner (Gym) | 5.97 (5.78-6.17) | 10.47 (10.20-10.75) | 14.06 (13.74-14.43) | 17.17 (16.65-17.82) | 16.65 (15.35-17.90) | 1.87 (1.72-2.03) |
| all teams (real) | 2.72 (2.58-2.86) | 4.23 (4.03-4.43) | 5.17 (4.91-5.42) | 5.88 (5.52-6.18) | 3.06 (2.85-3.25) | 1.19 (1.11-1.27) |

Pro clears small fields faster than the top third (two to four kubbs by 0.3 to 0.4 batons)
and matches it from six; from an advantage line it is slower (five kubbs 4.43 against 2.88),
where its rare advantage-line turns are the hard ones. Club clears faster than the low third
everywhere but the king. Beginner takes about twice what the low third takes and hits 6% of
its base kubbs from 8 m. Grouping matters as it should: club clears six grouped kubbs in 5.90
batons and six apart in 6.86. After a change to the physics (group outcomes are about to
move: the faithful pieces 1.6.0 is to switch on take more a field baton) the table is made
again with `make value` (`VALUE_ARGS=--faithful` for that set) and `make manifest`; the tests hold its shape
(chances in range, more batons never hurt, pro faster than club faster than beginner), not
its figures.

### The turn planner (`cpu.tune.plan`, field.sure, king.spare)

Before a baton at the field (never the king shot, never a base kubb), at a level that knows
it, `planField` weighs every standing front kubb from straight behind it and, at a level
that knows `field.line`, from that play's stances along the line. Each is scored by what it
leaves: after a hit (the front kubb alone, or the whole lane with a share of the lane's
weight, `carry` 0.6) and after a miss, weighted by the level's hit chance from its nerves
(`lineHit`), the worth of a position being `W` with one baton fewer, less `lambda` (0.03) for
each field kubb `L` expects standing when the batons run out. So when the field and base can
be cleared with batons to spare it orders the batons to keep one (or two, at a level that
misses the king) for the king; when they cannot, it takes whatever leaves fewest standing,
the sure kubb when the group is far and batons are short, the group when the batons are
there to take it. Today's choice is weighed the same way and kept unless the best reads
`margin` (0.002) better. The change names the play it carries out (`king.spare` when the
game this turn is why, `field.sure` for a surer kubb in a lane of fewer, `field.roles` for a
lane of more, `levels.value` otherwise), with its facts in `cpu.last.why` (`planned`,
`batons`, `fieldN`, `grouped`, `baseN`, `worth`, `win`, `kingBaton`, `hit`, `take`,
`planLane`, and the same of today's choice as `over*`; `kept` when it kept it). Base kubbs:
the table prices them alike and every base kubb's line from straight behind it is the same
length, so the planner leaves their order as it is (the nearest first); taking them in the
order that leaves the best position needs a hit chance by stance at an angle
(`baseline.angle`), which `plan` does not give yet.

Cost (desktop, `tests/lua/test_planner.lua` and a bench): ten field kubbs huddled, the worst
case (every stance at every kubb tried), a pro decision 0.26 to 0.29 ms with the planner on
against 0.10 ms off; club 0.06 against 0.01; three kubbs 0.04 against 0.02. The loops are
fixed: at ten kubbs at most 10 x (1 + 4 + 9) lane reads, each with two grouping reads of at
most 100 pairs, and a decision makes no table but its result and facts. On a Playdate a pro
`autothrow.choose` of 0.07 to 0.14 ms on a desktop takes about 55 ms, about 400 to 800 times
as long; by that ratio the planner adds about 70 to 130 ms at ten huddled kubbs and the
table's first build about 1 to 2 s, once per level. Both are estimates, not measured on a
device; if the build is too slow there, the tool can write the built tables (6,468 numbers a
level) instead of the outcomes.

### Judgment by level

A level uses the planner on a share of its batons (`use`: club 0.6, pro 1) and reads each
position's worth with an error (`err`, in the same units: club 0.04, pro 0.01), both drawn
from Choose's own stream, so club is a worse judge than pro without being random, and the
throw's stream is untouched. Kid and beginner do not know it and keep today's choice (no
`use` names them; Kid has no table). The figures are estimates, set before the Gym.

### inkast.deep (`cpu.tune.deep`)

Built the same way. At the inkast, next turn's field is the far half's field kubbs standing,
those lying in bounds from this turn and the kubbs still in hand; the level's clear count is
the most field kubbs, grouped, it clears in six batons with a chance of at least `sure` (0.6)
by its table (`C`; from an advantage line when a field kubb of the thrower's own half stands),
read with the level's error (club 0.08, pro 0.02). A kubb past the clear count goes deep, 6.9
m from the baseline by the basket's sideline, the next beside it. As generated club's clear
count is six and pro's ten, so at pro it hardly arises. `inkast.chase` was the other choice;
`inkast.deep` is the one the reference ties to the value table (levels.value: "the arithmetic
behind inkast.deep").

### The Gym (2026-11-28)

`gym versus --a "level=L;cpu.tune.<play>.L=1" --b "level=L"`, grass, 300 seeds each played
both ways round (600 games), turn limit 40, seed 1, the engine as built (the table as
generated; the club planner rows with the king rate as Codex corrected it on #78, the pro rows
and inkast.deep's with the first count, whose pro king rate and clear counts are the same).
The machine was shared, so one seed set a matchup; the score is the on side's,
paired by seed, with its 95% interval:

| matchup | on's score (95%) |
| --- | --- |
| pro, planner on (use 1, err 0.01) | 49.5% (46.6 to 52.4) |
| club, planner on (use 0.6, err 0.04) | 47.3% (44.2 to 50.5) |
| club, planner on, a perfect judge (use 1, err 0) | 49.2% (46.2 to 52.1) |
| club, inkast.deep on (sure 0.6, 6.9 m) | 30.3% (27.4 to 33.2) |
| club, inkast.deep on, fewer and shallower (sure 0.35, 6.2 m; 3.9% of kubbs deep) | 40.8% (38.4 to 43.3) |
| pro, inkast.deep on | 49.8% (49.1 to 50.6) (0.2% of kubbs went deep) |

Each side's rows (on / off; ± is the 95% half width of the on side's figure) against the
level's range in `docs/reference/play-levels.json`:

| row | pro, planner | pro's range | club, planner (perfect judge) | club, planner (as built) | club, inkast.deep | club's range |
| --- | --- | --- | --- | --- | --- | --- |
| batons to clear, when cleared | 3.35 / 3.33 (±0.07) | | 4.05 / 3.98 (±0.05) | 4.02 / 3.96 | 3.66 / 3.73 | |
| turns with field kubbs: cleared them | 89.2 / 89.1 (±1.3) | 87 to 94 | 66.1 / 63.3 (±1.2) | 65.3 / 64.5 | 62.1 / 79.1 | 68 to 80 |
| field batons: missed | 7.7 / 7.7 | 12 to 19 | 15.7 / 16.8 | 15.9 / 16.2 | 22.1 / 17.1 | 30 to 40 |
| field batons: took three or more | 12.2 / 11.9 (±0.7) | 12 to 18 | 3.3 / 3.5 (±0.2) | 3.3 / 3.4 | 2.7 / 3.7 | 3 to 7 |
| turns from an advantage line | 9.3 / 9.1 | 8 to 15 | 33.0 / 30.2 | 31.9 / 31.0 | 19.1 / 33.0 | 15 to 22 |
| base kubb from the baseline (8 m) | 40.5 / 40.2 (±1.3) | 39 to 48 | 26.9 / 27.0 (±1.1) | 26.6 / 26.6 | 26.8 / 26.9 | 19 to 27 |
| king shots that toppled it | 89.2 / 89.4 | 84 to 96 | 55.7 / 61.5 | 60.5 / 63.2 | 60.1 / 56.3 | 62 to 75 |
| cleared field and base: a baton left for the king | 54.1 / 56.1 (±4.0) | | 54.0 / 54.7 (±2.9) | 56.0 / 54.0 | 60.8 / 71.5 | |
| ... two or more left for it | 5.7 / 2.4 | | 26.3 / 29.0 | 21.9 / 28.4 | 27.7 / 40.2 | |
| lost by toppling the king early | 0.0 / 0.0 | | 0.0 / 0.0 | 0.0 / 0.0 | 0.0 / 0.0 | |
| kubbs rethrown, of kubbs thrown in | 0.3 / 0.3 | 8 to 17 | 1.0 / 1.0 | 0.9 / 1.0 | 1.5 / 1.0 | 11 to 18 |
| turns a game | 4.61 / 4.61 | 6 to 10 | 10.2 / 10.2 | 9.89 / 9.92 | 8.34 / 8.53 | 8 to 14 |
| the planner changed today's choice, of field batons it weighed | 34.9 | | 22.7 | 49.4 | | |
| ... of those, field.sure / king.spare | 11.9 / 13.9 | | 3.5 / 24.1 | 6.3 / 5.3 | | |
| kubbs thrown deep, of kubbs the play weighed | | | | | 11.4 | |

**What it shows.** The planner does what it is built to do and does not win. A perfect
judge at club clears more of its fields (66.1% against 63.3%, three points toward club's
row, past the noise) and misses fewer field batons, but takes a little longer to do it and
leaves the result even; as built (club planning 60% of its batons with an error of 0.04) it
changes about half the batons it weighs, mostly between kubbs the table cannot tell apart,
and scores 47.3%, inside the noise but on the losing side. At pro it changes a third of
the batons it weighs and neither wins nor loses: field.line's choice already takes the lane
it is likely to take most from, and pro clears 89% of its fields, so a choice the table
prefers is rarely worth a game. The rows the play reference would move are not moved: a
baton left for the king is as common with it as without, and "two or more" is no higher.

`inkast.deep` loses clearly at club (30.3%). The deep kubbs are hard for club to reach:
its field batons miss more (22.1% against the other side's 17.1%) and take three or more
less often, so it clears its fields no more often than before (62.1%) and knocks fewer
kubbs over a game; the other side then has fewer to throw in and clears 79.1% of its
fields, and the deep side throws from an advantage line less (19.1% of its turns against
33.0%). The line a deep kubb left standing gives the other side is by its own baseline,
the play's whole point (the row counts a line wherever it is), but in this physics that is
worth far less than the kubbs the play costs. It hardly raises the rethrows (1.5% against 1.0%: the deep
spot is aimed inside the far baseline). At pro the clear count is ten and it does nothing.

**Not switched on.** None of the three meets "it won, or moved the level toward real play
without losing": the planner is level at pro and level to slightly behind at club (it moves
club's cleared fields toward its row as a perfect judge, and its advantage turns away from
it); `inkast.deep` loses. They stay built, switched off, with the value table they read and
its generator, for a later pull request: the table is the piece other plays need (it is the
first measure the engine has of what a position is worth), and the planner's objective is
the part to change. Where it falls short: the table knows a position's kubb counts and
grouping, not where the remaining kubbs stand, so after a hit it prices what is left at the
level's average; and it values only this turn (the game this turn, and kubbs left standing
at a fixed 0.03 each), not what the other side's next turn is worth. What would make it
judge better: a hit chance per stance and target that includes the throw's length error,
not only its angle (`lineHit` reads the nerves at the stance), and the kubbs a hit at a lane
takes, measured, from `plan` (both are `core/throwplan`'s, which another pull request is
changing); and, for `inkast.deep` and `inkast.chase`, the chance a drill to a spot goes out.



## Rare helicopters (the tilt apart, built switched off 2026-11-28, on in 1.7.0)

**Where it stands (2026-11-28).** **Switched on at every level in 1.7.0**
(`autothrow.tune.tiltApart = 1`, with the retuned hand in `tune.apart`, on the core's
pieces): `make golden` and `tests/fixtures/cpu/choose.txt` rewritten on purpose. The switch
stays (0 plays 1.5's hand exactly) so the Gym can still play one against the other; the
numbers stay in `tune.apart`, not the level tables, so off is the hand before it. It was
built switched off (below) and proven in the Gym; 1.7.0's own measurements, the two
difficulty figures and every level's rows against play-levels.json, are in
docs/notes/gym.md "Rare helicopters", "1.7.0: switched on": the recorded people win 41.1 in
100 against club (38.3 to 43.9, 600 seeds), a newcomer 62.0 against beginner (58.4 to 65.6:
an open product question, the alternative beginner and its cost are there), a child 86.0
against the Kid computer (85.8 before). The number 1.6 is not used: the owner releases
everything in progress together as 1.7.0. **The faithful pieces were not part of this
switch-on**; they came later in 1.7.0, for the web and the iPhone, with the sliced throws, and
with them club, beginner and pro take their own numbers on the real pieces ("The hand on the
real pieces (1.7.0)" below; "With the faithful pieces" below is what was measured first).

**The defect.** A level was made weaker by scaling its swing's mistakes (`swingScale`, and
`kingScale` on the king shot), and the swing's shake both pulls the line and tilts the baton
(`plan.launch`: `shakeTiltDeg` x the shake as it counts). So a weaker hand tilted more, and
past `legalTiltDeg` (30 degrees) threw helicopters, an illegal throw (II.B.1): everything is
put back and the baton is spent. Measured with `lua5.4 tools/heliprobe.lua --n 4000 --throws
400` (a lone target, `autothrow.choose` as a match calls it): beginner's king shots 53.5%
helicopters, club's 40.1%, beginner's other batons 34.8%. In the Gym (300 matches a level)
illegal throws were 34.2% of beginner's batons and 53.8% of its king shots, 40.2% of club's
king shots. The owner (`owner-2026-11-28#s19`): "Helicopters throwing at the king are very
rare. Helicopters in general are very rare." The 150 scored games record no illegal throw
(`Z`) in 5,610 batons (none in 129 at the king). The recorded people on the meter
(`tools/gym/human-model.json`, 133 batons) give no rate: the fit keeps the shake's
quantiles, not a count of illegal throws. Its largest recovered shake, 0.36, tilts a baton
about 9 degrees on the Standard meter before any over-swing; the Gym's human thrower, drawn
from the fit, throws 1.0% of its batons illegal (hand x1), by over-swinging.

**The hand with its tilt apart** (`tiltApart = 1`). A weaker hand misses by line (the
swivel pull, the nerves in degrees), by length and power (the backswing, the flick, the
nerves in length) and by how well it holds the turn (`tumbleSd`): the swing's shake still
does all of those, as before. Its sideways tilt is its own small quantity
(`autothrow.handTilt`, three draws after the swing's, passed to `plan.launch` as
`handTilt`): a normal of sd `apart.tiltSd` (kid 7, beginner 7, club 5, pro 3.5 degrees), and
with chance `apart.heli` (kid 2%, beginner 1.5%, club 0.3%, pro 0.1%) a botched release
tilted 32 to 55 degrees, a helicopter. The king shot's pressure (`apart.kingScale`) widens
the line and the length, not the tilt, so the king shot helicopters no more than any other
baton. The rates: club and pro well under 1% (the owner's "very rare", and zero in the
scored games, which are tournament play); beginner and kid a little over 1% (newer players
botch a release now and then; a Kid match counts a helicopter as thrown anyway). A player's
own tilt (B and left/right, `tiltMaxDeg`), a person's swing, `check.throw`'s bounds and every
meter are untouched: `plan.launch` takes `handTilt` only from `autothrow.choose`, and
`tools/meterprobe.lua --parts perfect,honest,hand` (Standard and Kid meters) prints the same
output to the digit with `--set autothrow.tune.tiltApart=1` as without.

What the old tilt did besides helicopters: a legal baton tilted 0 to 30 degrees sweeps a
wider strip across the line than one turning upright, so the shake's tilt was also hitting
for the computer. With the tilt apart and nothing else changed, club's king shots fell 61
-> 41% and beginner's 54 -> 35% (200 matches). So the retune lowers the king's pressure
and raises the field's: the batons no longer thrown away become misses long, short and wide.

The retuned numbers (all in `tune.apart`; the shipped numbers beside them):

| level | swingScale | kingScale | nerves | tiltSd | heli |
| --- | --- | --- | --- | --- | --- |
| kid | 1.5 (1.5) | 1 (1) | x1 | 7 | 2% |
| beginner | 2.55 (2.2) | 1 (1.4) | x0.6 | 7 | 1.5% |
| club | 1.6 (1.5) | 1.15 (1.6) | x1 | 5 | 0.3% |
| pro | 1 (1) | 1.3 (1.3) | x1 | 3.5 | 0.1% |

Beginner's nerves go to 0.6 of its level's: the nerves grow with a throw's effort, so they
weigh most on the 8 m base kubb, which the higher swing scale had taken to 6% (row 7 to 13).

A lone target (`tools/heliprobe.lua --n 4000 --throws 400`, grass, core pieces; heli and hit
of batons, misses of batons thrown; long: crossed the target's line in the air, over it;
turf: on the ground first, then by or into it; wide: crossed it more than 0.25 m across):

| level, target | heli off / on | mean tilt | hit | misses on: short / long / wide / turf |
| --- | --- | --- | --- | --- |
| beginner, king | 53.5 / 2.0 | 32.6 / 6.3 | 24 / 42 | 2 / 28 / 0 / 23 |
| beginner, base 8 m | 34.8 / 2.0 | 23.1 / 6.3 | 5 / 10 | 14 / 27 / 24 / 24 |
| beginner, field 2 / 4 / 6 m | 34.8 / 2.0 | 23.1 / 6.3 | 50 / 35 / 18 -> 66 / 29 / 18 | 4 m: 2 / 35 / 0 / 30 |
| club, king | 40.1 / 0.2 | 25.2 / 4.1 | 34 / 56 | 3 / 16 / 0 / 20 |
| club, base 8 m | 2.5 / 0.2 | 15.7 / 4.1 | 23 / 20 | 14 / 24 / 6 / 36 |
| club, field 2 / 4 / 6 m | 2.5 / 0.2 | 15.7 / 4.1 | 93 / 81 / 50 -> 95 / 72 / 40 | 6 m: 4 / 22 / 0 / 32 |
| pro, king | 1.7 / 0.1 | 13.6 / 2.8 | 85 / 85 | 0 / 4 / 0 / 8 |
| pro, base 8 m | 1.4 / 0.1 | 10.5 / 2.8 | 41 / 38 | 8 / 20 / 0 / 33 |
| pro, field 2 / 4 / 6 m | 1.4 / 0.1 | 10.5 / 2.8 | 98 / 96 / 74 -> 100 / 96 / 72 | 6 m: 2 / 12 / 0 / 12 |
| kid, king | 2.5 / 2.4 | 15.7 / 6.5 | 78 / 78 | 0 / 11 / 0 / 6 |
| kid, base 8 m | 2.5 / 2.4 | 15.7 / 6.5 | 8 / 8 | 9 / 23 / 37 / 20 |
| kid, field 2 / 4 / 6 m | 2.5 / 2.4 | 15.7 / 6.5 | 85 / 66 / 30 -> 89 / 58 / 31 | 6 m: 2 / 36 / 2 / 26 |

The Gym's rows (`node tools/gym.mjs --throwers cpu --levels kid,beginner,club,pro --n 300`,
the computer against itself, grass, core pieces; off, then `--set
autothrow.tune.tiltApart=1`; each row's range from `docs/reference/play-levels.json`):

| row | beginner | club | pro | kid |
| --- | --- | --- | --- | --- |
| illegal throws, of batons | 34.2 -> 1.4 [0-3] | 3.1 -> 0.3 [0-1] | 1.2 -> 0.1 [0-0.5] | 2.3 -> 2.0 |
| illegal at the king, of king shots | 53.8 -> 1.4 [0-3] | 40.2 -> 0.2 [0-1] | 1.8 -> 0.0 [0-0.5] | 1.2 -> 3.2 |
| turns a game | 27.0 -> 19.3 [14-24] | 19.3 -> 16.2 [8-14] | 9.0 -> 9.6 [6-10] | 22.6 -> 23.3 |
| field batons missed | 35.9 -> 56.6 [45-60] | 16.2 -> 23.5 [30-40] | 7.8 -> 8.6 [12-19] | 31.7 -> 33.2 |
| field batons, two | 7.6 -> 4.5 [1-5] | 18.2 -> 15.2 [8-13] | 27.4 -> 26.9 [17-23] | 9.0 -> 8.7 |
| field batons, three or more | 0.8 -> 0.4 [0-1] | 3.6 -> 2.9 [3-7] | 12.2 -> 12.2 [12-18] | 0.9 -> 0.9 |
| turns with field kubbs cleared | 50.7 -> 56.7 [35-55] | 66.3 -> 72.3 [68-80] | 90.9 -> 88.3 [87-94] | 74.5 -> 74.1 |
| batons to clear | 3.3 -> 3.1 | 3.9 -> 3.6 | 3.3 -> 3.4 | 3.3 -> 3.3 |
| turns from an advantage line | 39.2 -> 34.2 [30-50] | 30.1 -> 24.2 [15-22] | 7.7 -> 9.9 [8-15] | 21.0 -> 21.1 |
| base kubb from 8 m | 9.0 -> 9.2 [7-13] | 26.8 -> 21.9 [19-27] | 40.1 -> 39.9 [39-48] | 7.9 -> 7.2 |
| king shots that toppled it | 53.5 -> 50.8 [40-60] | 58.7 -> 64.4 [62-75] | 89.8 -> 87.0 [84-96] | 81.3 -> 81.7 |
| lost by an early king, of games | 0 -> 0 | 0 -> 0 | 0 -> 0 | 0 -> 0 |

Club comes into its rows for turns cleared and the king, and nearer them for turns a game
and turns from an advantage line; beginner into its turns a game and stays in every other
row but turns cleared (56.7 against 35 to 55). Still out, and out before: club's field misses
(23.5 against 30 to 40) and two-kubb batons, every level's base kubbs from an advantage
line, pro's field misses and two-kubb batons. Club's field misses cannot reach 30 while the
person-against-club row holds (below): at swing scale 1.8 (nerves x0.8, kingScale 1) club
misses 29.5% of its field batons and the recorded people win 62 in 100 (200 matches, 200
seeds).

The person against the computer (`gym versus`, grass, seed 1, 300 seeds both ways round;
the person's score):

| row | off (as shipped, today) | on |
| --- | --- | --- |
| the recorded people (hand x1), Standard meter, against club | 25.1% (21.7 to 28.5) | 41.5% (37.5 to 45.5) |
| a newcomer (hand x2), against beginner | 64.6% (61.0 to 68.2) | 62.0% (58.4 to 65.6) |

Neither row is where its note last left it (40.3 and about 52 to 58): 1.4 and 1.5 (the
square arrival, field.king) made club stronger and the newcomer's game different. Club on
is set to the owner's approved target ("a typical player wins about 4 in 10 against club",
2026-11-26); beginner on holds today's newcomer score. Beginner at swing scale 2.35,
kingScale 1.1 and its own nerves gives the newcomer 50.0% (45.4 to 54.6, 200 seeds) but
clears 59% of its fields (row 35 to 55) and takes 6.2% of base kubbs from 8 m (7 to 13): the
switch-on picks, a product call.

The strength gate's pairs with the switch on (both teams on; 300 seeds, grass, seed 1, turn
limit 40): club over beginner 100.0%, pro over club 99.5% (98.9 to 100.0), the child (hand
x3, Kid rules) over the Kid computer 86.0% (83.3 to 88.7; off 85.8%). The floors 90, 85 and
65 stand with the switch on.

**With the faithful pieces** (`--faithful` on every Gym command: tune/faithful.lua and
tune/faithfulplan.lua as on main after the piles and columns, 150 matches or seeds each,
grass, seed 1). The same switch, off then on: beginner's illegal throws 34.4 -> 1.5% and at
the king 57.5 -> 1.7%, club's 3.5 -> 0.2% and 42.9 -> 0.4%, pro's 1.1 -> 0.1%. Beginner's rows
on: turns 20.8, field misses 56.3, cleared 54.8, base kubbs from 8 m 8.4, the king 40.3 (the
bottom of 40 to 60); the newcomer against it 66.0% (61.0 to 71.0; off 63.2%). Club's on:
field misses 26.6, cleared 74.3, base 21.7, the king 61.6 (row 62 to 75); the recorded
people against it 50.5% (44.9 to 56.1; off 33.0%). So the faithful pieces want a stronger
club: at swing scale 1.45 and kingScale 1.05 the people score 35.2% (29.8 to 40.5) and
club's king is 75.0, cleared 77.6, base 23.3, field misses 21.9. About 1.5 and 1.1 would put
the people at 40 on the faithful pieces; 1.6 and 1.15 does on the core's. Beginner, pro and
Kid want the same numbers on both. The strength pairs with both switched on: club over
beginner 100.0%, pro over club 98.7% (97.4 to 100.0), the child over the Kid computer 89.0%
(85.5 to 92.5): over the floors 90, 85 and 65.

`tests/lua/test_helicopters.lua` pins the rates as the game throws (since 1.7.0 the default
tune, no switch set; over seeds 1 to 2,000 kid 1.85%, beginner 1.50%, club 0.40%, pro 0.20%,
the same at every target): each level's
helicopters over seeds 1 to 2,000 at the king, a base kubb and field kubbs 2, 4 and 6 m out
under 3.5% (kid), 3% (beginner), 0.8% (club) and 0.5% (pro), measured over 20,000 seeds a
cell at 2.2, 1.7, 0.3 and 0.1%; the king's tilt the field's; and off, beginner's and club's
king shots helicopter as shipped. The Gym's new row `g.kingIllegal` (illegal throws at the
king, of batons thrown at it) and the targets `g.illegal` and `g.kingIllegal` in
play-levels.json show it on every scorecard.

## The hand on the real pieces (1.7.0)

The web and the iPhone play the faithful pieces since 1.7.0 (docs/notes/physics.md "1.7.0:
switched on"); the Playdate keeps the core's. The pieces fell more for the same hand (a
heavier baton, the islands passing a blow down a group, the seated base), so on them a level
the owner set lands elsewhere: with the core's numbers the recorded people won 50.5 in 100
against club (150 seeds, "With the faithful pieces" above) and a newcomer 67.6 against
beginner (300 seeds). So the levels take numbers of their own on the real pieces, in
`tune/faithfulplan.lua`'s `tune.hand` (put into `autothrow.tune.apart` by its apply, which
only the pointer and touch tunes run); the core's `tune.apart` keeps the Playdate's.

| level | number | core (Playdate) | faithful (web, iPhone) | why |
| --- | --- | --- | --- | --- |
| club | `swingScale` | 1.6 | 1.52 | the recorded people at 4 in 10 |
| club | `kingScale` | 1.15 | 1.12 | the same |
| beginner | `swingScale` | 2.55 | 2.45 | the newcomer where it is on 1.7's core pieces, about 62 |
| pro | `nerves` | 1 | 0.85 | pro's base kubbs from 8 m and its cleared turns into their ranges |
| kid | every number | | the core's | the child where it was |

Measured (`gym versus`, grass, seed 1, 300 seeds both ways round, turn limit 40; the
person's score paired by seed, 95%; desktop Lua 5.4, every Gym run on the faithful pieces,
the default since 1.7.0):

| the person | against | core pieces (1.7.0 before this) | faithful, the core's hand | faithful, the hand above | the owner's figure |
| --- | --- | --- | --- | --- | --- |
| the recorded people (hand x1), Standard meter | club | 41.1% (38.3 to 43.9, 600 seeds) | 50.5% (44.9 to 56.1, 150 seeds) | 40.8% (36.8 to 44.7); seed 2: 37.2% (33.4 to 40.9); the 600 seeds 39.0% (36.3 to 41.7); at 1.5 and 1.1: 37.6% (33.6 to 41.6) | about 40 ("4 in 10", 37 to 43) |
| a newcomer (hand x2) | beginner | 62.0% (58.4 to 65.6) | 67.6% (64.0 to 71.2) | 62.2% (58.4 to 66.0) | open (owner question; held at today's 62) |
| a child (hand x3, Kid rules) | the Kid computer | 86.0% (83.3 to 88.7) | 88.3% (85.7 to 91.0) | 88.3% (the same: Kid takes the core's numbers) | where it was |

Club's two numbers move together, as the 1.7.0 retune moved them; 1.52 and 1.12 put the
people at 40.8 on seed 1 and 37.2 on seed 2, 39.0 over the 600 seeds, inside the owner's
band (1.5 and 1.1 at 37.6 on seed 1).
Beginner's swing scale alone brings the newcomer back to 62.2; its king scale and nerves stay.
The newcomer's own target is still the owner's to choose (docs/notes/gym.md "Rare
helicopters": about 52 at 2.35 and its own nerves on the core's pieces).

**Every level's rows** (`node tools/gym.mjs --throwers cpu --levels kid,beginner,club,pro
--n 300`, the computer against itself; core, then faithful with the hand above; the row's
range from docs/reference/play-levels.json; out: outside it on the faithful pieces):

| row | beginner | club | pro | kid |
| --- | --- | --- | --- | --- |
| illegal throws, of batons | 1.4 -> 1.5 [0-3] | 0.3 -> 0.3 [0-1] | 0.1 -> 0.1 [0-0.5] | 2.0 -> 2.1 |
| illegal at the king, of king shots | 1.4 -> 1.4 [0-3] | 0.2 -> 0.7 [0-1] | 0.0 -> 0.0 [0-0.5] | 3.2 -> 1.5 |
| turns a game | 19.3 -> 20.1 [14-24] | 16.2 -> 15.3 [8-14] out | 9.6 -> 8.8 [6-10] | 23.3 -> 23.1 |
| field batons missed | 56.6 -> 55.7 [45-60] | 23.5 -> 23.8 [30-40] out | 8.6 -> 8.0 [12-19] out | 33.2 -> 36.4 |
| field batons, two | 4.5 -> 5.0 [1-5] | 15.2 -> 17.0 [8-13] out | 26.9 -> 27.7 [17-23] out | 8.7 -> 8.0 |
| field batons, three or more | 0.4 -> 0.5 [0-1] | 2.9 -> 3.7 [3-7] | 12.2 -> 14.5 [12-18] | 0.9 -> 1.0 |
| turns with field kubbs cleared | 56.7 -> 57.2 [35-55] out | 72.3 -> 75.5 [68-80] | 88.3 -> 93.7 [87-94] | 74.1 -> 74.4 |
| turns from an advantage line | 34.2 -> 34.0 [30-50] | 24.2 -> 21.4 [15-22] | 9.9 -> 5.3 [8-15] out | 21.1 -> 21.0 |
| base kubb from 8 m | 9.2 -> 8.7 [7-13] | 21.9 -> 21.9 [19-27] | 39.9 -> 40.3 [39-48] | 7.2 -> 6.6 |
| base kubb from an advantage line | 25.6 -> 24.7 [20-32] | 58.9 -> 57.6 [33-45] out | 92.2 -> 81.7 [58-82] | 46.7 -> 41.9 |
| king shots that toppled it | 50.8 -> 44.5 [40-60] | 64.4 -> 67.1 [62-75] | 87.0 -> 89.3 [84-96] | 81.7 -> 71.4 |
| kubbs rethrown, of kubbs thrown in | 4.6 -> 4.2 [15-30] out | 0.9 -> 0.9 [11-18] out | 0.3 -> 0.2 [8-17] out | 5.3 -> 5.4 |
| punishment kubbs, of kubbs thrown in | 0.4 -> 0.3 [3-8] out | 0.0 -> 0.0 [1-2.5] out | 0.0 -> 0.0 [0.5-1.5] out | 0.3 -> 0.4 |

(The core column is this branch run with `--core`: 1.7.0's own figures to the digit, the
core's hand and pieces unchanged. Pro's faithful column is with `nerves` 0.85; with the core's
1 it was base kubbs from 8 m 36.7 (out), cleared 94.4 (out), from an advantage line 4.7 and
88.1 (both out); at 0.7, 44.0, 93.1, 5.8 and 93.9, and the king's illegal throws 0.6.)

Out on the faithful pieces, and why:

- club's field misses, two-kubb batons, turns a game and base kubbs from an advantage line:
  out on the core's pieces too, for the reason there (a club that misses 30% of its field
  batons lets the recorded people win about 6 in 10; the owner's figure wins over the
  estimated rows). Its three-kubb batons and turns from an advantage line come into range.
- beginner's turns cleared, 57.2 against 35 to 55: out on the core's pieces too (56.7);
  bringing it in is the newcomer question.
- pro's field misses and two-kubb batons: out before 1.7 and since; pro's turns from an
  advantage line, 5.3 against 8 to 15 (9.9 on the core's): pro clears its field in 94 turns of
  100 on the real pieces, so few turns start from an advantage line; a weaker field would
  take its cleared turns and its base kubbs out again.
- every level's rethrown and punishment kubbs: out at every level on every engine since
  the rows were set (the computer's inkast rarely runs a kubb short).

**1.7.0 on the faithful pieces against 1.5's hand on them** (`gym versus --a "level=L" --b
"level=L;autothrow.tune.tiltApart=0"`, 300 seeds both ways round, grass; 1.7.0's score
paired by seed; a versus cannot put the faithful pieces against the core's, so 1.5's hand
plays on the same pieces): beginner 65.9% (62.4 to 69.5), club 41.0% (37.1 to 44.9), pro
56.2% (52.3 to 60.1), kid 44.7% (40.7 to 48.6, Kid rules). Beginner stops throwing batons
away and beats its 1.5 self, club is weaker on purpose (the owner's 4 in 10), pro a little
stronger (its nerves), and the Kid computer a little weaker than 1.5's on these pieces, where
the child it is tuned against wins 88.3 in 100 (86.0 on the core's).

**The strength gate** on the faithful pieces (300 seeds, turn limit 40): club over beginner
100.0% (600 of 600), pro over club 99.3% (98.7 to 100.0), the child over the Kid computer
88.3% (85.7 to 91.0). The floors 90, 85 and 65 stand; `tests/node/strength.test.mjs` plays its
40 seeds on the faithful pieces, and on the core's (`--core`) as well, since the Playdate's
levels are the core's.

`tests/lua/session/test_faithfulon.lua` pins that the pointer tune applies these numbers and
`tests/lua/test_coredefaults.lua` that the core keeps its own.

## The hand on the grass pitch (1.8.0)

The grass pitch retains impressions and its inkast aim uses measured travel. On that pitch the recorded Standard-meter newcomer (hand ×2) scored 59.0% against Beginner with the 1.7 faithful hand. Increasing only the Beginner computer's swing scale from 2.45 to 2.55 puts the newcomer at 68.0%. The larger swing variation uses the existing core value. It applies to the computer's baton hand on the faithful pieces on every surface. The comparison used Grass. The 1,800 baseline matches took 18 min 26 s across five native workers, including a brief pause. The 600-game Beginner comparison took 7 min 28 s. All 278,960 baseline throws and 97,232 comparison throws settled before the physics time limit. These are simulated matches drawn from the recorded hand model.

| Person on the Standard meter | Computer | Paired seeds | Wins / losses / turn limits | Person's score (95%) |
| --- | --- | ---: | --- | --- |
| Recorded hand ×1 | Club | 600 | 422 / 753 / 25 | 36.2% (33.5–38.9) |
| Newcomer, hand ×2 | Beginner at 2.45 | 300 | 329 / 221 / 50 | 59.0% (55.3–62.7) |
| Newcomer, hand ×2 | Beginner at 2.55 | 300 | 379 / 163 / 58 | 68.0% (64.6–71.4) |

Each seed was played twice, trading sides and the opening throw. A game at the 40-turn limit awards a half point. The interval uses the standard error over paired seeds. Comparing Beginner on those same seeds gives a +9.0-point change (95% +4.3 to +13.7). On a separate seed-3 group of 60 pairs, the newcomer scored 57.5% at 2.45 and 63.3% at 2.55 (paired difference +5.8 points, −5.4 to +17.1). Club's seed-1 score was 35.9% and seed-2 score was 36.5%. The combined interval overlaps its 37–43% target and the change in this release is confined to Beginner.

Reproduce with `node tools/gym.mjs versus --a 'level=club;thrower=human;hand=2;throw=standard' --b 'level=beginner' --surfaces Grass --n 300 --seed 1 --maxturns 40 --probe 0`. For the control, use `--b 'level=beginner;autothrow.tune.apart.swingScale.beginner=2.45'`. For Club, use hand 1 and `--b 'level=club'` with 300 pairs each at seeds 1 and 2.

## Computer players in teams (0.17.0)

Since 0.17.0 the computer is a player, not only a side: a team may hold people and
computers together, each computer at its own level (docs/SESSION.md "Computer players").
Nothing in Choose or the hand changed: autothrow.choose already threw at the thrower's
level, and a computer player's throw is that, in the team's throwing order (core/order).
What is new is who decides what the rules give the team: a team with a person on it by its
people, a team of computers at its strongest player's level (`match.strongestLevel`, then
`cpu.raising` of that level). That is a choice of which level's existing play applies, not
a new play, so it did not go through "How a play gets in". One change to the order: in a
team with a computer player the kubbs go round the team turn by turn (core/order
`rotateInk`), because the deal opens every turn of six batons with the same player in a
team of 1, 2, 3 or 6, and a computer cannot be handed the kubbs by the `thrower` action. The Gym plays such teams with
`gym versus --a "team=club+club+pro"` (docs/notes/gym.md "Versus").

## Not decided here

When each client takes a new tag. (The Kid level and mode were decided and built in 0.15.0:
docs/notes/kid-mode.md.) Whether a surface uses a
language model, and for what.
