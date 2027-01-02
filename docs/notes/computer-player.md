# The computer player

> These engineering notes include earlier experiments and core-only behavior.
> For 3.2 web and Apple sessions see [the release model](../PIECES.md#release-320-december-17)
> and [the control values](../SESSION.md#the-controls).

> The engine's levels are Beginner, Club and Pro. The Kid columns in some tables below
> measure the Kid computer, which went with Kid mode in 2.1.1 (Jamie, 2026-12-09;
> docs/notes/kid-mode.md "Removed (2.1.1)").

How the engine decides what to do with a kubb or a baton, at each level, and what it asks
of a game surface. The design has four parts; three exist (Read, Choose, Throw, with the
plays table) and Value does not yet. Choose also raises, by level, and carries out the
attacking plays in the plays table. Read `docs/reference/README.md` first: the plays this
design carries out live there, each with the players who said it.

## The hand in preview games (4.0.18)

Baseball 3, Power 2 and Speed 2 use [the timed hand](../SESSION.md#timed-hand).
Choose keeps its plays. The hand times POWER from the start, then RELEASE
from the actual backswing. Both errors come from the throw stream forked with
purpose 231223. A let-down uses the next two errors without changing the
choice, tilt or spin. A race also counts the elapsed stroke and reset time.
The Gym can opt in with `autothrow.tune.pressHand=1`. Ordinary Kubb keeps its hand.

On grass, `node tools/gym.mjs versus --a 'level=pro;autothrow.tune.pressHand=1' --b 'level=club;autothrow.tune.pressHand=1' --seed 1 --n 40`
gave Pro 77 of 80 and the same comparison with Club against Beginner gave
Club 80 of 80. Both clear the existing strength floors. In same-level matches
against the previous hand (omit the override on B, seed 231223, 12 pairs),
the new hand took 6/24 at Beginner and 5/24 at both Club and Pro. This is a
more beatable computer. These games measure the hand in the Gym's Kubb
matches, not win rates for people in the preview games.

## The aim

Jamie, 2026-11-21: the engine should play kubb the way an amazing player does, and work
for beginners, club players and pros (`docs/reference/observations/owner-2026-11-21.md`).
The engine is the brains and the strategy. A game surface (the Playdate, the web, the
iPhone) is the experience: it shows the pitch, takes a person's inputs and hands them
over. So the engine says what inputs it needs, and a surface works out how to collect
them.

## Four parts

The computer player is four parts, each a module in `core/`, pure Lua like the rest.

| Part | Module | Answers | Exists |
| --- | --- | --- | --- |
| Read | `core/read.lua` | What is the situation? | yes |
| Value | `core/value.lua` | What is a position worth, in batons? | not yet |
| Choose | `core/cpu.lua` | Which play, and why? | yes, with raising by level |
| Throw | `core/autothrow.lua` | What does the hand do with that intent? | yes |

They were cut out of `autothrow.choose` with no change in play: `test_cpu_regression`
holds `autothrow.choose` to 0.11.0's results over 480 setups, field for field, with the
plays added since switched off. What exists of each:

- **Read** has what `autothrow` worked out about the pitch: the field kubbs near each
  basket (`read.basketCounts`), the lying kubbs near one and their middle
  (`read.lyingNear`), the innermost of them (`read.innermostLying`), the clear spot test
  (`read.spotClear`), a front kubb's lane (`read.lane`) and the lane along the true line
  from any stance (`read.lineLane`, for `field.line`: the kubbs in it, the same lane
  weighed as `raise.par` weighs a pair, and whether the king, a kubb in front or a kubb of
  the thrower's own half rules the stance out). Its tune numbers stay in
  `autothrow.tune`, where the Gym and the session's tune files set them.
- **Choose** is `cpu.decide(s, r, level)`: the basket (`cpu.basket`), the spot
  (`cpu.spot`), the spin, the field target by lane, the stance line and the arc, with
  `why`. It draws from its own stream ("Choose's own stream", below) for the basket's
  coin on a tie; `field.line` and `inkast.depth` do not draw (a level knows a play or
  does not). `cpu.last`
  holds the last decision: the session exposing it to a client is a later step.
- **Choose's plays** sit in `cpu.tune`, each switched by level and off entirely
  (`on = 0`), with its numbers beside its switches, so the Gym reaches them
  (`--set cpu.tune.line.pro=0`). `field.line` (pro): for each standing field kubb, the
  stance straight behind it and, for each kubb beyond it, the point on the throwing line
  that puts the two one behind the other (and a step or two along the line when straight
  behind is no good); each scored by its lane times the chance of hitting the front kubb
  from there. `inkast.depth` (pro): the kubbs end to end in columns down the baton's path,
  four to a column, held 4.35 m from the baseline. Club knows neither; it plays
  `field.drive`, as pro does.
- **Choose raises**: `cpu.raising` is the level table (pro `par`, club `apart`,
  beginner `first`) and `cpu.raise(dec, ctx, level)` the decision, kept in `cpu.last`
  with `kind = "raise"` and, at pro, `why.play = "raise.par"` (facts: the level, the
  policy, the ends, how much each leaves in line, whether it was a tie). `cpu.advice`
  (`par`) is a person's side. Which side is which is the match's:
  `match.raisePolicy(m, side)` (docs/notes/rules-engine.md). A beginner's `first` stands
  in for a random end, which is still to come.
- **The plays table** (`core/plays.lua`) holds the plays the engine carries out:
  `inkast.corner`, `inkast.roll`, `inkast.depth`, `field.roles`, `field.line`,
  `field.drive`, `field.king` and `raise.par`. A baton at a base kubb and the king shot
  carry out no play in the reference, so their `why` has facts and no play.
- **Throw** is `autothrow.choose`: Choose, then the stance, the solve, the swing and the
  launch.

**Read** turns a match setup into the quantities `docs/reference/SITUATIONS.md` names:
kubbs in hand, field kubbs and the groups they form, the lines a baton could take through
them from any stance, which thrown kubbs lie on a line, how many the defender will have a
choice on (`raising.options`), batons left, the score. It decides nothing.

(Since 2027-01-01 the Gym has position values of its own, the chance of winning from a
position, `tools/gym/value.mjs`: docs/notes/gym.md "The Gym that looks for better play". They
are not in the engine.) **Value** is the yardstick (`levels.value`): the average batons a team at a level needs
to finish a position. A table per level, counted from that level's own Gym games with
`tools/batonvalue.mjs`, and checked against the table counted from the scored tournament
games. Choose compares two options by what each leaves to be done.

**Choose** holds the plays. For the action in front of it, it lists the candidate
intents the level knows, scores each with Read and Value, and picks one. It returns the
intent and the reason.

**Throw** is what `autothrow` already does well: stand, solve the plan for the intent,
and make a swing with the level's mistakes in it. It stops deciding.

`autothrow.choose(setup, rng, scale, level)` keeps its signature and its meaning, since
the Playdate and the session call it: it is Choose then Throw. Its result does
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
in `docs/reference/plays/`. The other end, that a play whose `Engine` line says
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
  of the batons a group needs is rougher than a pro's.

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
  cites its observations, or the Gym run that found it (Basis `gym`: docs/reference/README.md
  rule 3). One the Gym found is switched on only after the owner has watched it.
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

The split came first, with no change in play: Read, Choose and Throw cut out of
`autothrow.choose`, `why` returned, every golden hash as recorded.

Then plays, by what `gym versus` shows matters most (its first results: 2026-11-21,
0.11.0, docs/notes/gym.md "Versus"):

1. **Raising by the attacker's batons** (`raise.par`, `raise.across`). It comes first
   because every inkast result depends on it (Q6 and Q7 are one contest): against the
   0.11 attacker the engine's `apart` policy lost about three games in four to any policy
   that keeps a row a row, and `par` beat `apart` 77 to 23 against the row and matched it
   against the line (docs/notes/gym.md, "Raising by the attacker's batons"). On by level:
   pro `par`, club `apart`, beginner `first`, a person's automatic raising and by-hand
   default `par`; `match.settle` raises with the defender's policy
   (`match.raisePolicy`). The scorecard is in docs/notes/gym.md, "Raising by level".
   Against 0.12.0's attacker `par` and `apart` are level at pro (the 77 to 23 was the old
   attacker's blind spot), and `par` beats the same-end policies 55 to 57, so it stays.
   Left: a beginner's random end.
2. **The baton at a group** (`field.line`, Q14). The reason `apart` won so much was a
   blind spot in the attacker: a computer without `field.line` cannot take two kubbs
   standing flank to flank, and takes a tight fence one baton a kubb. The Gym has ruled
   one idea out: hitting the top front corner with the baton half turned
   (`field.corner`) takes fewer kubbs in this physics, not more. And it has found three
   causes of the gap to real play (Q16): the groups stand too loose once `apart` has
   spread them; the computer throws softer and higher than the flattest throw a person
   can make, which wins about two games in three side against side; and a blow passes
   from kubb to kubb less readily than in the reference engine. `field.line` is on at
   pro: it wins 54.8% and 56.9% alone and 59.5% and 61.4% on top of `inkast.depth`; at
   club it adds nothing, and club knows neither play. Left: the flatter throw by level,
   and the kubb-to-kubb transfer.
3. **The inkast's shape, played again** against a defender who raises well: row, line and
   a wall in depth along the sideline. Against `par` the 0.10 line beat the row, about 55
   to 45; `inkast.depth`, columns down the baton's path landed with the row's dead landing
   and roll, beats the row 74.5% at pro and 59 to 62% at club. It is on at pro only: at
   club it moved the computer away from real play (longer games, more doubles) and
   further from the owner's target for club (a typical online player wins about four in
   ten; owner-2026-11-21#s6) (Jamie, 2026-11-21). With both plays the pro computer is
   where 0.11.2 had it on took two, turns cleared and turns a game, and ahead on three or
   more (6.8% against 4.9%), still short of real play on cleared turns (78.5% against 87
   to 94) and game length (12.3 turns against 6 to 10); it beats 0.11.2's pro 79 and 81
   games in 100 (docs/notes/gym.md, "The attacker's plays"). The wall right on the
   sideline waits for a computer that aims at a line.
4. **Club, retuned as a whole** against its target: a typical online player wins about
   four games in ten against it ("Club against a typical player", below). `inkast.deep`
   at club and `inkast.chase` at pro.
5. `inkast.first` and `inkast.steer`.
   `field.drive`, on at club and pro: every baton but the king shot on a person's default
   line; the king shot by level (`autothrow.tune.kingScale`, into every level's king
   row). The Gym's person at club wins 61.3% against the club computer (68.8% on 0.16.0,
   48.5% on 0.15.1): open, docs/notes/gym.md "Where 0.18.0 stands".
6. The punishment plays, and `king.corner` as a Gym experiment.

The owner's targets (owner-2026-11-21#s6): a new player wins about two games in three
against beginner, a typical online player about four in ten against club, and pro is left
hard, with no extra level yet. Whether a level should beat the one below it as often as
it does (see "Club against a typical player" and "The hand on the real pieces") is a
product question (Q11 and the levels) and is not settled here.

## The row's depth (1.3.0)

From a played online game (the owner, 2026-11-26): the club computer's drilled kubbs
rested 1.2 to 2.2 m past the centre line, where real players drill near it. In one turn
the rests went 5.21, 5.43, 5.77 and 6.23 m from the baseline. The cause is the row
(`cpu.spot`) without a cap: the first kubb aims at the basket and runs on a little, and
each later kubb is aimed beside the innermost kubb lying at that kubb's depth, so every
overshoot adds to the last.

The play is `inkast.first` with `inkast.roll`: the first kubb is the marker the rest are
thrown off, and a later kubb lands just short of the group and rolls into it, so the kubb
already down is the backstop, not a depth to copy. With
`autothrow.tune.inkast.<level>.rowCap = 1` a later row kubb is aimed beside the innermost
lying kubb, but no deeper than `rowPast` (0.15 m, about a kubb's width and a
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
online player winning about four in ten against club, so club's strength is measured
against the Gym's person in "Club against a typical player (1.3.0)" below.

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
Without `field.king` only pro's `field.line` reads the king (`read.lineLane`, `lineKing`
0.2 m), and when straight behind its kubb is no good it tries two steps of 0.35 m either
way, then falls back to `field.roles`, whose lane read has no king in it; club and
beginner never read it. With a field kubb straight behind the king every level threw
straight through it (docs/reference/plays/field.md `field.king` has the probe).

`field.king` (`core/cpu` kingWide, `read.kingMargin`, `cpu.tune.king`) checks every baton
at a field or base kubb, whatever play chose it: the line from the stance to the aim
point must pass the king by the king's reach across the line, which grows near the kubb
and past it, and every field kubb of the thrower's own half by `lineOwn` (II.B.11). When
it does not, the whole throwing line is tried (`step` 0.15 m, the stakes' width), scored as
`field.line` scores a stance; then the other targets of the same kind; then the line that
passes widest, with `why.facts.kingSafe` false. Its facts: `kingClear` (the margin of the
level's own line, at every level, switched on or not), `kingBy`, `kingMargin`, `retarget`
and `wide`. The king shot is never weighed. It went in by "How a play gets in" and is on
at every level (`cpu.tune.king`), on the table below and the probe in
docs/reference/plays/field.md. Cost, ten field kubbs huddled behind the king (the worst case:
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
never the throw's. Were the inkast's coin (`cpu.basket`, a tie between the baskets) drawn
from the throw's, then where the Gym and `tools/physmatch.lua` run one stream a match, a
decision that changed (a coin drawn or not) would move every later swing. `cpu.decide`
forks a stream of its own from the throw's (`r.fork(cpu.tune.stream.purpose)`: `plan.rng` seeded
from where the throw's stream stands mixed with Choose's purpose, drawing nothing from it),
so the throw's draws are the same whatever Choose draws, and the coin is the same on every
client. The session's per-throw stream (`rngFor(seed, 1, throws)`) gives Choose a stream per
throw the same way. `cpu.tune.stream.on = 0` is 1.4's: the coin from the throw's stream (the
0.11 fixture's engine). The raise does not take a stream yet; a beginner's random end can
use one.

## Rare helicopters (the tilt apart, built switched off 2026-11-28, on in 1.7.0)

**Where it stands.** On at every level (`autothrow.tune.tiltApart = 1`, with the retuned
hand in `tune.apart`, on the core's pieces). The switch stays (0 plays 1.5's hand exactly)
so the Gym can still play one against the other; the numbers stay in `tune.apart`, not the
level tables, so off is the hand before it. It was built switched off (below) and proven in
the Gym; the switch-on's own measurements, the two difficulty figures and every level's rows
against play-levels.json, are in docs/notes/gym.md "Rare helicopters", "1.7.0: switched on":
the recorded people win 41.1 in 100 against club (38.3 to 43.9, 600 seeds), a newcomer 62.0
against beginner (58.4 to 65.6: an open product question, the alternative beginner and its
cost are there), a child 86.0 against the Kid computer (85.8 before). Those are on the
core's pieces; on the faithful pieces (the web and the iPhone) club, beginner and pro take
their own numbers ("The hand on the real pieces (1.7.0)" below; "With the faithful pieces"
below is what was measured first).

**The defect it fixes.** A level is made weaker by scaling its swing's mistakes
(`swingScale`, and `kingScale` on the king shot), and the swing's shake both pulls the line
and tilts the baton (`plan.launch`: `shakeTiltDeg` x the shake as it counts). With the tilt
off a weaker hand tilts more, and past `legalTiltDeg` (30 degrees) throws helicopters, an
illegal throw (II.B.1): everything is put back and the baton is spent. Measured with `lua5.4 tools/heliprobe.lua --n 4000 --throws
400` (a lone target, `autothrow.choose` as a match calls it): beginner's king shots 53.5%
helicopters, club's 40.1%, beginner's other batons 34.8%. In the Gym (300 matches a level)
illegal throws were 34.2% of beginner's batons and 53.8% of its king shots, 40.2% of club's
king shots. The owner (`owner-2026-11-28#s19`): "Helicopters throwing at the king are very
rare. Helicopters in general are very rare." The 150 scored games record no illegal throw
(`Z`) in 5,610 batons (none in 129 at the king). The recorded people on the meter
(`tools/gym/human-model-0.13.json`, 133 batons) give no rate: the fit keeps the shake's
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

What the shake's tilt does besides helicopters: a legal baton tilted 0 to 30 degrees sweeps a
wider strip across the line than one turning upright, so with the switch off the shake's
tilt also hits for the computer. With the tilt apart and nothing else changed, club's king shots fell 61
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

`tests/lua/test_helicopters.lua` pins the rates as the game throws (the default
tune, no switch set; over seeds 1 to 2,000 kid 1.85%, beginner 1.50%, club 0.40%, pro 0.20%,
the same at every target): each level's
helicopters over seeds 1 to 2,000 at the king, a base kubb and field kubbs 2, 4 and 6 m out
under 3.5% (kid), 3% (beginner), 0.8% (club) and 0.5% (pro), measured over 20,000 seeds a
cell at 2.2, 1.7, 0.3 and 0.1%; the king's tilt the field's; and off, beginner's and club's
king shots helicopter as shipped. The Gym's new row `g.kingIllegal` (illegal throws at the
king, of batons thrown at it) and the targets `g.illegal` and `g.kingIllegal` in
play-levels.json show it on every scorecard.

## The hand on the real pieces (1.7.0)

The web and the iPhone play the faithful pieces (docs/notes/physics.md "1.7.0:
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
the default):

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

Each seed was played twice, trading sides and the opening throw. A game at the 40-turn limit awards a half point. The interval uses the standard error over paired seeds. Comparing Beginner on those same seeds gives a +9.0-point change (95% +4.3 to +13.7). On a separate seed-3 group of 60 pairs, the newcomer scored 57.5% at 2.45 and 63.3% at 2.55 (paired difference +5.8 points, −5.4 to +17.1). Club's seed-1 score was 35.9% and seed-2 score was 36.5%. The combined interval overlaps its 37–43% target, and the 1.8.0 change is confined to Beginner.

Reproduce with `node tools/gym.mjs versus --a 'level=club;thrower=human;hand=2;throw=standard' --b 'level=beginner' --surfaces Grass --n 300 --seed 1 --maxturns 40 --probe 0`. For the control, use `--b 'level=beginner;autothrow.tune.apart.swingScale.beginner=2.45'`. For Club, use hand 1 and `--b 'level=club'` with 300 pairs each at seeds 1 and 2.

## Computer players in teams (0.17.0)

The computer is a player, not only a side: a team may hold people and
computers together, each computer at its own level (docs/SESSION.md "Computer players").
Choose and the hand are the same as for a side: autothrow.choose throws at the thrower's
level, and a computer player's throw is that, in the team's throwing order (core/order).
What teams add is who decides what the rules give the team: a team with a person on it by its
people, a team of computers at its strongest player's level (`match.strongestLevel`, then
`cpu.raising` of that level). That is a choice of which level's existing play applies, not
a new play, so it does not go through "How a play gets in". One difference in the order: in a
team with a computer player the kubbs go round the team turn by turn (core/order
`rotateInk`), because the deal opens every turn of six batons with the same player in a
team of 1, 2, 3 or 6, and a computer cannot be handed the kubbs by the `thrower` action. The Gym plays such teams with
`gym versus --a "team=club+club+pro"` (docs/notes/gym.md "Versus").

## Not decided here

When each client takes a new tag. Whether a surface uses a language model, and for what.

## Six or seven on grass (3.2)

With the faithful pieces Pro plays `inkast.corner`, `inkast.first` and
`inkast.roll` on grass when the number on the far field plus the number
left in hand is six or seven. This includes carryover and counts rethrows
once. Keep the usual basket choice and the same hand. In that corner the
first rest target is 20 cm inside the sideline and 12 cm beyond midfield.
Use the closest raiseable lying kubb within 30 cm of that mark. Aim 7 cm
inside it, bounded to 20–34 cm inside the sideline and 12–20 cm past
midfield. For rethrows aim 55 cm in and 55 cm past midfield, regardless
of the marker. Other group sizes keep the usual play, including
`inkast.depth`. The switch `autothrow.tune.inkast.pro.corner` is 1
with the faithful tune and 0 in the core.

On 429 matched grass starts (desktop Lua, seed 7919 × 950 plus game
201–360 to find the turns, then game × 100000 + turn × 100 plus toss
number or 50 plus baton number), opening with three or more rose from
100 to 178. A closer retry target cost 40 penalties in 2791 first throws.
The safer one cost four against two for the old play. On 256 separate
starts (games 701–780) three or more rose from 62 to 108 and six-baton
clears from 225 to 229. On the 42 with a line, 40 clears became 39,
while spare batons rose from 62 to 83. Several starts share a game.
This measures computer turns with matched swing errors. Human game
length remains unmeasured.

### Paired Pro comparison

From the off state at ebfaa86, run

    node tools/gym.mjs versus --a 'level=pro;autothrow.tune.inkast.pro.corner=1' --b 'level=pro' --n 300 --seed 1 --probe 0 --jobs 5 --surfaces Grass

The Gym checked the active setting on each team's turn. Each seed was
played in both orders, with a 40-turn limit. All 600 games ended on the
king. With the switch on, Pro won 315 games (170 starting and 145 going
second), against 285 with it off. The paired score was 52.5% with a 95%
interval of 49.4–55.6%. The win advantage is uncertain.

| Grass, Pro | On | Off |
| --- | ---: | ---: |
| Field batons taking three or more | 8.5% | 6.9% |
| Field batons missing | 8.4% | 8.0% |
| Field kubbs taken per field baton | 1.34 | 1.32 |
| Field turns cleared | 90.6% | 89.3% |
| Kubbs rethrown per kubb thrown in | 5.7% | 0.9% |
| Punishment kubbs per kubb thrown in, rounded | 0.1% | 0.1% |

Use the play for the increase in multiples and the observed trade of
more retries for a tighter group. The penalty rates round to the same
value. The grouped turns share games and the extra throws take time.
This comparison does not establish faster human matches.

On 20,000 fresh games (2027-01-01, engine 4.3.5, grass, seed 910002, 10,000 seeds
both ways round, `gym versus --fast`: `level=pro` against
`level=pro;autothrow.tune.inkast.pro.corner=0`) the corner play won 50.1%
(49.6 to 50.7). It opens bigger and wins no more often: whatever it gains is under
about half a game in a hundred. It stays on as a real play that costs nothing, and the 600 games
above are what too few games look like.

## The timing, set again (4.4.0)

Since 3.2 the computer throws with the timed presses a person does, and 4.1 gave them their
numbers (`autothrow.tune.presses`, ms). Those were played computer against computer only. On
2027-01-01 the Gym's people (docs/notes/gym.md, fitted to recorded throws) played them: they won
48% against Beginner, 7% against Club and under 1% against Pro. A newcomer (hand x2) won 4% against
Beginner. Club should lose about 4 games in 10 to a typical player, and Beginner about half to a
newcomer (docs/notes/gym.md; before the presses a newcomer won 62 to 72%). `swingScale`, `nerves` and `apart` no longer reach a computer that presses.

| ms (power, release) | 4.3 | 4.4 | inkast's share | king shot's share |
| --- | --- | --- | ---: | ---: |
| Beginner | 100, 90 | 200, 180 | 1 | 0.7 |
| Club | 50, 32 | 90, 57.6 | 0.6 | 0.75 |
| Pro | 24, 17 | 33.6, 23.8 | 0.45 | 1 |

One number for every throw did not do: loosened until people could win, it scattered the inkasts
too, and batons taking three or more kubbs all but went. So an inkast and the king shot have a
share of the errors of their own.

Club also learned `inkast.depth`, `field.line` and `raise.par`. Side against side, at the old
timing, each won more at Club than it lost: 66.2%, 58.1% and 53.3%. Without `inkast.depth` people
beat the new Club 45.8% of the time, and with it 37.9%.

On fresh seeds, against the rows of `docs/reference/play-levels.json`:

| | Club | Real club | Pro | Real pro |
| --- | ---: | ---: | ---: | ---: |
| Turns in a game | 17.7 | 8-14 | 9.2 | 6-10 |
| Field batons that miss | 34.3% | 30-40 | 10.3% | 12-19 |
| Field batons taking two | 14.1% | 8-13 | 23.9% | 17-23 |
| Field batons taking three or more | 3.4% | 3-7 | 11.0% | 12-18 |
| Turns that clear the field | 66.7% | 68-80 | 88.8% | 87-94 |
| Turns from an advantage line | 29.6% | 15-22 | 9.4% | 8-15 |
| Base kubbs hit from 8 m | 21.2% | 19-27 | 40.7% | 39-48 |
| Base kubbs hit from a line | 48.8% | 33-45 | 67.6% | 58-82 |
| King shots | 65.9% | 62-75 | 96.8% | 84-96 |
| Kubbs thrown in again | 7.7% | 11-18 | 8.7% | 8-17 |

People win 37.9% (34.8 to 40.9) of 1,000 games against Club. The levels keep their order over 300
games each: Pro beats Club 99.3%, and people beat Pro 3.0%.

Over 1,000 games each on fresh seeds, a newcomer beats Beginner 50.7% (47.7 to 53.7), the recorded
people beat it 93.2%, and Club beats it 99.7%. Against real beginners' rows it clears 41.3% of
fields (35-55), takes two with 3.8% of field batons (1-5), hits 25.1% from a line (20-32) and 45.9%
of king shots (40-60). It misses 65.2% of field batons (45-60) and hits 18.9% from 8 m (7-13).

A press outside the marks is let down and wound up again, and looser hands do that more: a Club
throw could take over 10 seconds. Kubb now shows the last two tries (`autothrow.tune.pressTries`),
so Club and Pro throw within about 4 seconds and Beginner within 8. The modes that time a race keep
every try.

Still off: Club's games are long, it throws from an advantage line too often, and it throws too
few kubbs out.

This is Kubb on the web and the apps (`tune/faithfulplan`). The modes with a hand of their own
(Power, Baseball, Speed) keep the numbers they were measured with, and so does the Playdate.

## Trying a throw first (built switched off)

`core/rehearse`, `cpu.tune.rehearse` (`field.sure`): at two standing field kubbs or more,
club and pro try a few throws in the physics before choosing.

- **The list.** The level's own choice, each field kubb from straight behind it and from
  0.6 m to either side, and the lines through two kubbs within a metre of each other; never a
  line `read.kingMargin` calls unsafe.
- **The short list.** A fitted rule (`rehearse.rule`: what a standing kubb adds by how far it
  is across the baton's line and past the aim point) picks three. On its own the rule is
  worth nothing side against side (club 50.1%, pro 51.0%): it only says what to try.
- **The tries.** Each throw 12 times with the same mistakes, drawn from a stream forked from
  the throw's, so the computer knows nothing of the throw to come. Another throw is taken
  when it fells more kubbs on average by more than one standard error.
- **Worth,** side against side in the Gym with the timing of 4.4.0, C physics: club 60.8%
  (57.6 to 64.0), pro 56.8% (54.0 to 59.7). Twenty tries of four throws: 61.7% and 57.3%.
- **Confirmed as built.** The engine's own version, three throws of twelve tries, on seeds it
  was never tuned on (`gym versus --fast --n 300 --seed 52001`, `cpu.tune.rehearse.on=1`
  against off): club 58.4% (55.2 to 61.7), pro 55.7% (52.8 to 58.5).
- **Count, not position.** Judging each try by how good the position it leaves is (a value fitted
  from the Gym's own games) did no better than counting the kubbs felled: 61.6% and 57.7% for
  the same four throws and twenty tries. So it counts, and carries no table of positions.
- **The same everywhere.** The decision is made from the set-up and the seed alone, so a
  watched match, a fast one and a shared match's check make the same throw
  (`tests/lua/session/test_rehearsing.lua`). The session keeps it beside the set-up, never in
  the snapshot. A frame thinks for `tune.throw.cpuTry.budgetMs` and goes on in the next.
- **A lower throw wins, and is not taken.** The same throws planned 12 degrees of release lower won
  63.1% at club and 54.8% at pro over 600 games each (20 lower: 64.2% and 56.2%), against the
  level's own line. It is no better choice of throw. The plan throws a lower arc faster, a baton
  that lands short then runs on into its kubb (1.68 m against 1.22 at club), and the computer's
  mistakes are timed in milliseconds, so the harder throw costs it no accuracy. Real players say
  it does (ko-2017-blasting#p1.5, #p1.6). To settle first, in the throw and not in Choose: what
  power costs the hand, and how far a flat baton runs on grass.
- **Not tried:** inkasts, the king, a game mode's throws with boxes, and the scenery's
  matches (`session/neighbours`).

## Playing the attack out first (built switched off)

`core/foresee`, `cpu.tune.foresee` (`raise.ahead`): before a side of computers stands the
turn's kubbs, it plays the other team's first batons against each way of standing them.

- **The ways.** The level's own (`raising.policies`), and the same with one kubb at a time on
  its other end.
- **The tries.** Each way 8 times, two batons deep, in the physics, with the level's own
  mistakes. The way that leaves the most field kubbs standing is kept; a tie keeps the level's own.
- **Worth,** side against side in the Gym with C physics, 3,000 games a level against the same
  bot without it: club 54.3% (52.8 to 55.8), pro 54.3% (53.0 to 55.6). One baton deep: 53.3% and
  52.6%. Three: 54.4% and 55.9%. Three times the tries, against 8: 51.0% and 51.3%.
- **The same everywhere.** The tries are drawn from a stream made from where the kubbs lie, on
  copies of the match, so nothing of the throws to come is known.
- **Whose.** Never a side with a person on it, nor one whose policy is named (`m.raising`).
- **What it costs.** In the web's engine on a fast Mac (three matches a level, `cpuPlay`): a
  median of 119 ms a turn at club and 184 ms at pro, 501 ms at the most. Opening a saved match
  does not do it again (40 snapshots a level, one after each throw: 2 ms at the most, and the
  same hash), since the snapshot holds the kubbs as they were stood. A match made again from its
  log (`rebuild`, a shared match's check) does, once a turn.
- **Before it is switched on.** It runs inside `match.settle`, in one piece. On a phone that is a
  pause a player could see, so the session has to spread it over frames, as it does for a throw
  tried first. Not timed on a phone yet.
