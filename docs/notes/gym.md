# The Kubb Gym

A measuring tool (2026-11-20). One command plays hundreds of seeded physics matches, thrown
the way the computer throws and the way people throw, reads every throw with forensics,
lists the odd throws with a command that replays each one, and puts it all on one page beside
the 150 real games. It changes nothing in the engine; what to tune from it is Jamie's call.
Paths are from the repo root.

## Commands

| command | what it does |
|---|---|
| `make gym` or `node tools/gym.mjs` | the scorecard, quick: 40 matches a configuration, about a minute |
| `node tools/gym.mjs --full` | 300 matches a configuration (about 6 minutes on a 10-core Mac) |
| `node tools/gym.mjs compare <A> <B>` | two scorecards (`--json` files), engine folders or git refs; prints only what moved |
| `node tools/gym.mjs sweep <path> <v1,v2,...>` | the scorecard once per value of one tuning number |
| `node tools/gym.mjs versus --a "<spec>" --b "<spec>"` | two teams that play differently: games won, and each team's rows side by side (below) |
| `node tools/gym.mjs versus --fast ...` | who wins and nothing else, about twenty times as fast ("Results only", below) |
| `node tools/gym/value.mjs --level pro --n 20000 --out <file>` | what a position is worth ("Position values", below) |
| `node tools/gym/search.mjs --hours 9 --out <dir>` | tries the computer's choices one at a time and keeps what wins ("The search", below) |
| `node tools/gym.mjs fit <records> [--write]` | recovers recorded swings and fits the human thrower |
| `node tools/gym.mjs bank <records>` | throws every recorded swing again (also `--records <dir>` on a run) |
| `lua5.4 tools/gym/match.lua ... --repro M:T` | plays match M up to throw T and prints that throw in full |

Run options: `--throwers cpu,human`, `--levels beginner,club,pro`, `--surfaces Grass`,
`--n 40`, `--seed 1`, `--set path=value` (repeatable), `--jobs N` (default: every core),
`--json file`, `--real <pk-kubb-score>/games` (default: `$PK_KUBB_SCORE` or the sibling
checkout; without it the reference column is left out), `--gate` (exit 1 on a hard
defect, below). `make gym GYM="--full --json build/gym.json"` passes options through.

The JSON (`"tool": "kubb-gym"`) carries the engine version and commit (and whether core,
session, tune or pitch had local changes), the mode, seed, sets, the human model's version
and fit counts, every counter (so `compare` can do its statistics) and the anomaly clusters
with their repro commands.

## What is played

- **Configurations**: thrower x level x surface, by default the computer and the human
  thrower at beginner, club and pro on grass. Each match is both teams of that thrower at
  that level, raising as the engine raises such a side (the computer by its level, pro
  `par`, club `apart`, beginner `first`; the human thrower `par`). Match `i` of
  seed `s` is the same match whichever process plays it; the computer's matches are
  `tools/physmatch.lua`'s to the bit (its game files are identical; it raises by the level
  too), so the computer's column is the one `docs/notes/real-games.md` reports.
- **The computer** is `core/autothrow` as the game plays it.
- **The human thrower** (`tools/gym/human.lua`) is a person at the meter. It picks the
  target and stance as the computer does, plans the throw on the person's meter as the
  session plans a player's (`plan.meter()`: the bars for the distance, the default arc
  for the distance, no tilt or spin; on an engine before 0.13 the level's gauge), draws a
  swing from the fitted model, and makes the launch as `throw.playerLaunch` does, nerves
  seeded by the swing. So it plays through the same forgiveness and nerves a person gets;
  only the swing is drawn instead of cranked. Its level picks only which fitted part of the
  model the swing is drawn from (on an engine before 0.13 it also picks the gauge).
- **Desktop Lua 5.4** plays the matches (stock `lua5.4`, many processes). Results are
  statistics, so the few-ulp differences from the reference do not matter. Everything
  compared with a recorded hash uses wasmoon, the reference (`docs/DETERMINISM.md`): the
  bank's hash checks do.

## Forensics (`tools/gym/forensics.lua`)

Every throw is stepped as `world.run` steps it, with `w.onContact` listening, and the
narrow phase called between steps to find where a touched piece was met.
`lua5.4 tools/gym/match.lua --selftest` throws a few matches with and without forensics and
checks that every body ends bit for bit the same; it does (665 throws). Cost: about 10% over
a bare match. Per throw it records:

- the ground first or a piece first; where it landed against its target's centre (along the
  throw: short or past; across: wide), its speed landing and how far its centre ran on
  (centre at the landing step to centre at rest: from the contact point, a nose-first
  landing's tip would read as the baton going back)
- the first standing piece it touched: top face, top edge, body or bottom, how high, the
  baton's speed, its lean from vertical and how steeply it came down, the speed it kept
  0.05 s later, and the kubb's fate (toppled, rocked, slid, nudged, did not move)
- a baton's arrival at its first kubb (below)
- how many fell, and how each fell: touched by the projectile, or only by another kubb
- every hard touch (3 m/s or more) and its fate; kubbs that moved and rest standing tilted
  past 10 degrees (propped); the time to rest; the largest rise in the world's energy
- a drill's rest against its mark; the field group's spread at the turn's first baton
- the group as a thrower reads it (2026-11-21, from the inkast videos: judge a group by
  the batons it needs). Standing, at the first baton, for groups of 3 or more: the
  batons it takes at best (chains of kubbs within 20 cm of each other), the share
  touching another (within 11 cm) and the longest touching chain. Lying, after an inkast
  of 3 or more and before the kubbs are raised: the share touching another (each kubb
  as three 7 cm discs along its long axis, within 2 cm), the longest chain, and how
  often 3 or more and 5 or more touch. Raising spreads a tight lying group, so the two
  are counted apart. Batons that toppled three or more and four or more are rows too.

Engines before 0.4.1 have no `onContact` (the bank throws on them): forensics finds touches
by the narrow phase each step, and the landing only when the ground was the first contact.

How the page counts a miss: a baton at a field or base kubb that left it standing touched
it, or landed short or past (more than 0.15 m along) or wide (more than 0.10 m across),
whichever is the larger share of its limit. "Meter all good" is power and release on target
and steady (the verdicts a player sees).

### Arrival

Where on the kubb the first contact point is (within 1 cm of the top, the face, the body)
does not say what the baton was doing: a baton's end coming down onto the top and its
shaft meeting the upper front corner as it travels both read as "top". So a baton's first
touch of a kubb also records its arrival: the part of the baton that met it (from its
lower tip, 0, to its upper tip, 1), its signed lean (+ the upper end ahead of its travel),
its descent, the contact normal's vertical share, its turn since release (read in the
throw's plane; the half turn is 180), its lowest point as its centre passes the target's
near face, and where its centre would have come down with nothing in the way (the hit
window). From these, one class each, the names a kubb player uses:

| class | when |
|---|---|
| came down on top | the contact is within 1 cm of the top and its normal is within about 45 degrees of vertical |
| clipped the top going over | within 1 cm of the top, the normal mostly sideways |
| body hit, upright | on the body, the baton within 45 degrees of vertical (the intended hit) |
| body hit, flat or sideways | on the body, the baton leaning more |
| ground first, then the kubb | it had met the ground before |

The page gives each as a share of throws and of touches, beside an "owner (est.)" column:
an experienced player's estimates from play (a baton comes down on top at most 1 in 20 to
30 throws; the throw makes a half turn and the hand end meets the kubb; a top hit topples
some of the time). The engine releases a baton upright and turns it upper end forward, so
after its half turn the end that was up at release is the lower one.

## Anomalies

Each is counted per 1000 throws, clustered by kind, piece, where and distance band, ranked,
and listed with a command that replays the throw (`--dump file` adds every body's state each
step, as physfuzz's dump):

| kind | what | gate |
|---|---|---|
| hardUnmoved | a touch at 3 m/s or more left the kubb unmoved | no |
| topVault | a touch within 1 cm of the top at 3 m/s or more, the kubb stood | no |
| propped | a kubb moved and rests standing, tilted past 10 degrees | no |
| deadStop | a baton landed at 4 m/s or more and went under 0.15 m | no |
| energy | the world's energy rose more than 0.02 J above its low | no |
| unsettled | still moving when the throw ran out of time (12 s) | yes |
| broken | a body's state is not a number, or a body sank under the ground | yes |

Only `unsettled` and `broken` are hard defects; `--gate` fails on them. The rest are rates:
some of each is real kubb, and whether a rate is too high is a judgement, never a gate.

## The recorded hand on the meter (fit 2, 2026-11-22)

On engine 0.16's meter the people recorded so far throw better than a club player: the
recorded hand (fit 2) fells an 8 m base kubb 43% of the time against a real club row of 19
to 27% (real games, all teams: 32.7%), lands a thrown kubb dead 78% of the time (the club
computer 56%), and beats the club computer in 86 games of 100 (`gym versus`, 300 seeds both
ways round). The club computer has since been set to the owner's figure of about 4 in 10
(see "1.7.0: switched on" and the measurements after it).

The basis is thin: 212 recorded throws (133 batons, 79 thrown kubbs) from 6 matches and 4
players, one match 35% of them, all on engine 0.13.1 and its wider kubb bars (0.16 narrowed
a thrown kubb's bars to a baton's). The person's bars have not been narrowed on this
evidence: that waits for the owner's word (Q19 in docs/reference/QUESTIONS.md) and for more
recorded matches, about 200 throws a cell from 10 or more matches and 5 or more players.
Gym runs use fit 3 by default (`tools/gym/human-model.json`, "Fitting the human thrower"
below); the tests written on fit 2 keep it (`tools/gym/human-model-0.13.json`), and the meter's
tuning still judge against fit 1 (`tools/gym/human-model-0.7.json`), the hand the bars were
tuned with.

Fit 2's basis, how thin each cell is and the rows it moves are in "Fitting the human
thrower" below.

## Fitting the human thrower

**Fit 3 (2027-01-01, model 3, the default)** is people on the controls of 3.2 and later:
`node tools/gym.mjs fit <records> --since 3.2 --write`. It rests on 2,045 of 2,045 throws
(1,244 batons, 801 thrown kubbs) by 59 people in 49 matches of plain kubb on Earth, 3.2.0 to
4.3.4, each match counted once (a browser's record sent twice is the same start and actions).
A person here is one player in one match: the records do not say who plays twice. Other modes
and Mars are left out by what the snapshot says (`opts.variant`, the ground). Each
throw is planned again and matched on the engine it was played on.

Three things were wrong before it, and the first was the largest:
- **The Gym's person was still throwing 3.1's throw.** Since 3.2 a session launches a
  person's throw with `plan.timedLaunch`, and since 3.3 a kubb is aimed where it lands.
  `human.choose` now plans and launches that way on an engine that has it.
- **Everyone was the same person.** `people` in the model says how people differ: one is
  steadier or looser in everything (one standard deviation is 1.46 times the usual miss, or
  that much less), and releases a little early or late by habit (5.6 degrees with a baton,
  2.5 with a kubb). Each side of a Gym match is now one person drawn from that
  (`human.person`), the same all match. A person's misses are also drawn by what they throw
  at: people release about 10 degrees late at a field kubb and 3.5 at a base kubb or the king.
- **Everyone spun their kubbs as the computer does.** 44% of people (19 of 43) never or
  seldom spin one, and the rest spin nearly every one, 1.3 taps in the middle, three times in
  four the way of the mark's side. With the computer's spin the same person threw 18 to 20%
  of kubbs again; with a person's own, 11%.

A person's swing is also kept inside the timed control's limits (`human.timedBounds`), as the
player's and the computer's are.

Club, 40 matches a run (fit 3: two runs, seeds 5101 and 6101; the scored games were not used
in the fit, so that column is a test of it):

| | before (fit 2, the old throw) | fit 2, today's throw | fit 3 | 150 scored games |
|---|---|---|---|---|
| turns a game | 21.1 | 21.4 | 10.1, 10.7 | 8.9 |
| base kubb from 8 m, % | 35.0 | 25.8 | 30.0, 24.4 | 32.7 |
| base kubb from an advantage line, % | 29.9 | 34.3 | 56.8, 51.1 | 51.7 |
| king shots that toppled it, % | 80.5 | 79.5 | 85.7, 90.0 | 83.8 |
| field batons: missed, % | 50.9 | 38.1 | 39.5, 42.8 | 24.7 |
| kubbs thrown again, % | 50.7 | 26.6 | 10.8, 11.4 | 14.1 |
| punishment kubbs, % | 37.9 | 12.1 | 3.4, 3.1 | 1.3 |

Beside the recorded people themselves (plain matches, 3.2 on): they throw 10.8% of their kubbs
again (70 of 650) and this person 11; they topple the field kubb they aim at 52.7% of the time
(636 throws) and this person 54 to 57; a base kubb from 8 m 32.8% (317 throws, give or take 5)
and this person 24 to 30, so it may be a little weak there. People who play the game miss field
kubbs more than the scored teams do, and that is most of what is left between the last two
columns. The person still takes the computer's mark for a kubb; people's own marks have the
same middle and vary more.

`node tools/gym.mjs fit <records> --write` reads a folder of recorded online matches (the
web repository's `npm run games:pull` writes one). The records are private: names and room
codes. The tools take the folder as an argument and never copy it; the snapshots and actions
go to the workers in a temporary folder that is removed before the command ends, and
`tools/gym/human-model.json` holds only counts and quantiles. Test play is left out: the
four pitches of a QA pass on 2026-11-22 (`TEST_PITCHES` in `tools/gym/records.mjs`, the
web's list) and everything under `dev/` (the web's dev Worker's pushes), whose "people"
are scripts.

For each person's throw (`tools/gym/invert.lua`): restore the snapshot before it, plan it as
the player's session did (stance, target; the arc and tilt or spin the player set, which a
record names since 0.9 and are otherwise solved for: the release whose loft is the recorded
one, the planned tilt that keeps the STEADY verdict as recorded), then recover the rest from
the launch: the backswing and stop are recorded; the shake comes from the tilt, the pull from
its sign, the side draw from the swivel, and the flick and the length and tumble draws from
the speed and the tumble (the flick with the smallest draws). The launch rebuilt from these
must match the recorded one to a relative 1e-6.

Every tagged engine and the checkout are tried. Any engine whose plan is close enough
rebuilds a launch exactly (the draws absorb the difference), so the error cannot choose:
the engine is the one the record names, or, for records that name none (they predate the
first tag), the oldest. With that choice the recovered nerve draws come out as a standard
normal, as the engine's nerves model them (side mean -0.05, sd 1.03; length 0.07, 0.97;
tumble 0.06, 0.94), which says the inversion and the choice are right. Choosing the oldest
for every throw gave the length and tumble draws a mean of 1.5 and -2.8.

Fit 1 (2026-11-20, `tools/gym/human-model-0.7.json`): 418 of 420 recorded throws by people (273 batons, 145 drills) from 6
matches, club 327 and beginner 91, web and iPhone. There is no pro play recorded; pro uses
club's swings (on pro's tighter gauge). The model keeps, per level and projectile, 21
quantiles of: the backswing past the power target's centre, the stop past the release
target's centre, the flick's share of the power when it was not full (with the share of
full flicks), the shake, and the share pulled right. Each part is drawn on its own; the fit
prints their correlations, which are small (backswing and release -0.16, the rest under
0.07).

Fit 2 (2026-11-22, model 2, `tools/gym/human-model-0.13.json`; fit 1 is kept as `tools/gym/human-model-0.7.json`,
selected with `--model` on any run, `versus` and `tools/meterprobe.lua`). Fit 1 rests on
throws made before the person's meter (0.13), so it says nothing about how people swing at
it. Reading the meter-era records takes three things:
- **The pitch server's records** (`pitch/<code>/<made>/<n>-<seq>.json.gz`, the signed push
  byte for byte; the web's backend/api/API.md "Pushes"): a `start` carries the first
  snapshot and an `act` its action and the snapshot after it (backend/pitch-server/
  PROTOCOL.md), so `records.mjs` pairs each throw with the snapshot of the push one seq
  before it.
- **The browser's records** are replayed under wasmoon on the engine they name
  (`tools/gym/wasmreplay.mjs`, the tag's sources loaded as a client loads the bundle):
  344 of 344 actions give the recorded hash. Under stock Lua a match can be judged only
  until its first last-bit difference, which leaves 14 of 153 throws.
- **The inversion** bisects on the tilt. From 0.13 the tilt grows with the shake as it
  counts (`plan.shakeCounts`: a person's steady shake is forgiven), so a shake found by
  proportion to its tilt comes back 1e-3 to 1e-1 off on every meter-era throw. `lua5.4 tools/gym/invert.lua --selftest N [--engine DIR]` throws
  N known swings from the engine's own session, records them as the session does and
  inverts them: 200 of 200 on this checkout and on 0.13.1, 100 of 100 on 0.9.0, the shake
  and pull exact; the flick within 0.05 to 0.1 (it and the length draw make one product,
  and the inversion takes the smallest draws, as before).

What fit 2 rests on: 212 of 212 recorded throws by people (133 batons, 79 thrown kubbs), from
6 matches (4 in one browser, 2 on the pitch server; 75, 57, 53, 19, 6 and 2 throws), 4
players named, every one on engine 0.13.1, web, pointer. By kind: batons at base kubbs from 8
m 48 (closer 3), at field kubbs under 2.5 m 10, 2.5 to 4.5 m 27, 4.5 to 6.5 m 30, 6.5 m and
out 11, at the king 4, no drives (0.13.1 had none); thrown kubbs under 5 m 58, 5 to 6.5 m 19,
over 6.5 m 2. A person's throw has no level, so there is one cell per projectile
(`levels.club`, `use` beginner and pro -> club): what the levels' hands differ by is the
Gym's hand scale (x2, x1, x0.5), not a fit. The recovered nerve draws are a standard normal
(side 0.01 sd 0.98, length 0.19 sd 0.83, tumble 0.13 sd 1.02). Against fit 1's club cell
(5% / median / 95%): baton backswing past the power target -15.9 / -1.7 / +4.6 degrees (fit
1 -13.2 / -1.1 / +10.8), stop past the release target -15.2 / +2.1 / +25.9 (-27.7 / +3.4 /
+25.3), shake 0.01 / 0.03 / 0.09 (0.01 / 0.03 / 0.24), full flick 44% (42%), pulled right
14% (7%); a thrown kubb's backswing -8.4 / -1.8 / +6.1 (-9.2 / +1.0 / +16.4), stop -26.4 /
-6.8 / +13.9 (-24.7 / -2.1 / +19.0), shake 0.01 / 0.04 / 0.11 (0.01 / 0.03 / 0.19), full flick
95% (80%). People at the meter swing steadier and seldom over-power: the long right tail of
fit 1's backswing is gone.

How thin it is: one cell of 133 batons and one of 79 thrown kubbs, most from one or two
players and one match holding 35% of the throws. A median is good to a few degrees; the 5% and
95% tails rest on 6 to 7 throws a side for batons and 4 for thrown kubbs. To trust a cell's
tails, about 200 throws a cell from 10 or more matches and 5 or more players (no match over a
fifth of a cell); for thrown kubbs, at about 13 a match, some 15 matches. Nothing of fit 1
is mixed in: it is a different input (before the meter), kept beside it, not under it. The
thrown kubbs were thrown on 0.13's wider kubb bars (0.16 narrowed them to a baton's), and the
errors are kept in degrees, so they cost what the current bars charge.

What fit 2 changes (main at 285e9d6, engine 0.16.0; 300 matches, seed 1, grass). The human
thrower at club, fit 1 against fit 2 (`gym compare`, every row here past 99%): field batons
that missed 29.6 -> 24.7%, took two 11.3 -> 13.7%, three or more 1.6 -> 2.5%, four or more
0.1 -> 0.2%; turns a game 14.0 -> 12.3; base kubbs from 8 m 29.1 -> 43.4% (real games 32.7),
from an advantage line 55.7 -> 67.9%; the king 83.6 -> 86.3% (inside its interval); the
meter all good 30.1 -> 45.6% of batons; illegal throws 0.1 -> 1.0% of batons (a helicopter:
fit 2's pull and over-swings tilt more often past the limit); a drill rests 0.59 -> 0.31 m
from its mark, over 0.3 m 43 -> 30%, past the mark along the throw 0.37 -> 0.05 m; the field
group 0.67 -> 0.51 m from its centre on average and 1.96 -> 1.55 m between its farthest two,
25% of its kubbs touching another (17%), 5.1% of groups of three or more one baton could take
(3.5%); kubbs lying after the inkast touching another 30 -> 42%, three or more in a chain 14
-> 25%; kubbs rethrown 8.4 -> 8.7% (real 14.1). `tools/meterprobe.lua --parts hand,drill`:
the recorded hand fells a lone kubb at 4 / 6 / 8 m 74 / 53 / 27% -> 76 / 60 / 44% (x2 39 /
19 / 10 -> 52 / 32 / 22%, x0.5 94 / 81 / 63 -> 88 / 79 / 67%); its one-tap drill onto the
basket's spot rests at a median 16 -> 6 cm, within 0.3 m 62 -> 79%, dead 62 -> 78%.

`gym versus --a "level=club;thrower=human;hand=<k>" --b "level=<level>"` (300 seeds both
ways round; the person's score):

| hand | vs beginner | vs club | vs pro |
| --- | --- | --- | --- |
| x2, fit 1 / fit 2 | 70.3 / 92.8% | 0.2 / 4.8% | 0.0 / 0.2% |
| x1, fit 1 / fit 2 | 99.7 / 98.5% | 68.8 / 86.4% | 6.3 / 19.7% |
| x0.5, fit 1 / fit 2 | 100.0 / 99.8% | 99.5 / 99.3% | 67.4 / 67.3% |

So the people recorded since the meter win about 86 games in 100 against the club computer
(fit 1 said 69) and 20 against pro (6), and drill about as well as the computer at club:
their thrown kubbs group and touch as the owner reported (people now drill too well). The
groups are still looser than real play's (25% touching against the owner's 60 to 90), and the
rethrows half the real rate: a person on the meter does not drill short into a group and pay
for it. Read every number of fit 2 with its basis above: two players' worth of throws.

Validation is the bank's columns (below): what recorded throws did, beside the human
thrower's own throws at the same level.

## The recorded-throw bank

`--records <dir>` on a run (or `bank <dir>`) throws every recovered swing three ways, with
forensics:

- **played**: the recorded launch on the engine that planned it: what happened
- **launch now**: the recorded launch on this checkout's physics
- **re-planned now**: the same misses (counted from this checkout's targets), the same
  nerve draws, planned and thrown by this checkout

beside the human thrower's columns at the same levels. It also replays each room throw from
its snapshot under wasmoon on its own engine and checks the recorded hash, and does the same
on desktop Lua to show how far desktop agrees with the reference.

## Compare and sweep

`compare` takes two `--json` scorecards, or two git refs: it writes each ref's engine (core,
session, tune, pitch, version.lua) to a temporary folder, plays it with this checkout's gym
tools (`match.lua --engine DIR`), and removes the folder. With `--json` or `--keep` the
engine goes to `build/gym/engine-<commit>` and stays, so the saved replay commands still
run. An engine folder (a prototype
copy holding core, session, tune, pitch (room before 0.13) and version.lua) is played as it is; `run`, `bank`
and `--records` take one too (`--engine DIR`), so a candidate that is not a commit can be
scored, compared and banked. It prints only the figures whose
difference is past 2.58 standard errors (99%: a page has about 80 figures, so at 95% four
would move by chance). Both sides use the same seed, so the matches start alike.

`sweep` sets one number per run (`--set`). What can be swept: any number reachable by a
path from `tw` in a tune or level table that is read when a throw is made: `plan.tune.*`,
`plan.levels.<level>.*` (a level's nerves and tumble also go to the computer's copy of the
level), `autothrow.tune.*` (`swingScale.pro`, ...), `world.tune.*`, `flight.tune.*`,
`drill.tune.*`, `forensics.tune` is not in `tw` and is not a game number. What cannot: code;
strings and booleans; a number a module copies into a local when it is imported (it keeps the
old value; the sweep still runs, and nothing moves); the session's tunes (`tune/pointer`: the
gym does not play through the session); the human model (fit again, or pass `--model`).

## Versus

`run` plays one configuration against itself, so it can say a variant clears the field
more often but not whether it wins. `versus` plays two teams that play
differently against each other:

    node tools/gym.mjs versus --a "level=pro" --b "level=pro;autothrow.tune.inkast.pro.row=0"

A spec is one team: `level=` (beginner, club, pro; default club), `thrower=` (cpu or
human; default cpu), `hand=` (the human thrower's recorded misses times k), `throw=` (easy, standard or hard, the person's throw level, the meter the human thrower plans on; default standard), `raise=` (the policy it raises the other team's kubbs with when it
defends; default, what the engine does for such a side: the computer by its
level, pro `par`, club `apart`, beginner `first`, and the human thrower, a person whose
kubbs the engine raises, `par`; on an engine before 0.12, `apart`) and any number of `path=value` tune settings, the paths `--set`
takes. Parts are split by `;` or `,`. Options: `--n` (seeds, default 300), `--seed`,
`--surfaces`, `--maxturns`, `--jobs`, `--json`, `--set` (for both teams), `--probe N`
(below), `--engine`.

`team=club+club+pro` makes the team a team of computers at mixed levels: one
player a level, in throwing order, each throwing at its own (the engine's computer players
in a team, docs/SESSION.md "Computer players"), the team raising at its strongest level
unless `raise=` names another; it takes the place of `level=` and needs `thrower=cpu`.
Such a team has as many players as it names, every game; a plain team keeps the sizes that go
round one to six. The page then reports, for each such team, each level's share of the
players, of the batons thrown (and its hit rate) and of the inkasts (turns it threw the
kubbs in).

Teams of computers at mixed levels (0.17.0; grass, 150 seeds each played both ways round,
seed 1, turn limit 40), team A's paired score:

| team A | team B | A's score (95%) | the levels' shares in team A |
| --- | --- | --- | --- |
| club+club+pro | club+club+club | 79.0% (74.6 to 83.4) | pro: 33% of the players, 32.6% of the batons (hit 76.0%), 33.1% of the inkasts |
| club+club+pro | pro+pro+pro | 11.0% (7.7 to 14.3) | pro: 31.7% of the batons (hit 74.1%), 31.6% of the inkasts |
| pro+pro+pro | club+club+club | 93.3% (90.6 to 96.1) | |
| club+pro | club+club | 89.7% (86.4 to 92.9) | pro: 48.9% of the batons (hit 59.1%), 52.7% of the inkasts |
| beginner+pro | club+club | 26.2% (21.6 to 30.7) | beginner: 50.2% of the batons (hit 40.1%), 48.9% of the inkasts |

A mixed team sits between its members' levels: two club and a pro beat three club four
games in five and lose to three pro nine in ten, where three pro beat three club 93 in 100.
The batons go by the share of players, as core/order deals them. In a team of two the
first in order throws the turn's first three batons (the field kubbs, from the advantage
line when there is one) and the second the last three, so a pro second hits less often than
a club first (59% and 70%): the order, not the level. The kubbs go round the team turn by
turn (core/order `rotateInk`).

**What a team's spec reaches.** Its level and thrower make its throws (`autothrow.choose`
or the human thrower at that level, so its target, stance, arc and swing). Its raising
policy is given to the engine (`game.raisePolicy`) just before it raises; the Gym raises
and places punishment kubbs itself, with that team's numbers in force, before
`match.setup` (whose own settle then has nothing to do). Its tune settings are in force
while it acts: its setup (with the settling of tilted pieces before its throw), its throw's
plan, swing and physics, and the ruling on it; and, as the defender, its raising and its
punishment kubb placement.

**How the settings are switched** (`tools/gym/versus.lua`). Each set key is taken out of
its table and served by the table's `__index`: the acting team's value, or the shipped one
when that team does not set it or no team acts. No module can read the other team's number,
whatever local it holds the table in. A `plan.levels.<level>` nerve or tumble goes to the
computer's copy of the level too, as with `--set`. Every read is counted by team, and the
run prints the counts.

**What is refused.** Before the matches it plays `--probe` seeds (default 2) both ways
round without forensics and refuses a spec that sets a number nothing reads while that
team acts: a number copied at import (core/body copies `piece.legacy.cut` to
`body.tune.bevelSize`), or one that team never reaches (`autothrow.tune.inkast.pro.row` on a
club team). It also refuses a value equal to the shipped one, an unknown policy and a path
that is not a number. A number read only rarely (a punishment kubb's grid) may need a larger
`--probe`. What cannot be switched by team at all: code, strings and booleans, the session's
tunes (the Gym does not play through the session), and anything the engine reads outside a
team's action (none in a match today: the counts print reads outside an action, and they
are 0).

**Raising policies.** The engine's (`tw.raising.policies`: `par`, the pro computer's and
a person's automatic raising; `apart`, club's; `first`, beginner's; `together`) and two the Gym adds, which keep a row across the pitch
a row: every kubb with a choice goes up on the same end, `away` on the end away from the
centre line (deeper in the defender's half), `toward` on the end toward it. A kubb with
one choice goes where the rules put it.

**How the teams are swapped.** Every seed is played twice. In the first game team A
plays side A and team B side B; in the second they change sides. The side that opens
(match `i` of physmatch's rule) and the random stream are the seed's in both, so team A
opens one game of the pair and team B the other, from the same pitch with the same draws:
the opener's edge and the seed's luck fall on each team once. Two teams with the same
spec play the same game both ways round, bit for bit (the game files match; the page says
how many did), and come out at exactly 50%.

**What it reports.** Games won by A and by B and games that hit the turn limit (the
attacker resigns there). The interval is paired: each seed's two games give team A a
score of 0, 0.5 or 1 (a game at the turn limit counts half), and the 95% interval is the
normal one of the mean score over seeds; beside it, Wilson on the decided games as if they
were independent. Then the same split by who opened. Then each team's own scorecard rows
side by side: the `g.*` figures counted over that team's turns only (turns a game is its
turns; ended on the king when it toppled the king), and every forensics row over the
throws it made (its inkast's lying group; the standing group at its first baton, which it
threw in and the other team raised). The z column is compare's: B less A over the two
standard errors, `!` past 2.58. Last, each team's largest anomaly clusters with a
replay command (`match.lua --a ... --b ... --swap 0|1 --repro M:T`).

**What it cannot say.** The z of a scorecard row treats throws as independent; they are
not (throws of one game, and the two teams play the same games), so read only a z well
past 2.58, as compare's "moved". The wins are the measure. A team's turn-level figures
depend on the other team too (the field it throws at is the other team's raise of its own
inkast), so a row says what happened, not why. A game at the turn limit is a draw here,
which a real match never is. The human thrower takes the computer's target, and raises
as a person raised by the engine does (`par`).

### The first versus results (2026-11-21)

Engine 0.11.0, the computer on grass, 300 seeds (600 games) each, seed 1, turn limit 40;
20 to 90 s a pairing on 14 processes. A's score is the paired interval; a team's `raise`
is how it stands up the other team's kubbs.

| A | B | won A / B / limit | A's score |
|---|---|---|---|
| pro | club | 576 / 24 / 0 | 96.0 (94.5 to 97.5) |
| club | beginner | 560 / 36 / 4 | 93.7 (91.8 to 95.5) |
| pro | beginner | 598 / 2 / 0 | 99.7 (99.2 to 100) |
| pro, row | pro, `inkast.pro.row=0` | 404 / 193 / 3 | 67.6 (64.2 to 71.0) |
| club, row | club, `inkast.club.row=0` | 299 / 291 / 10 | 50.7 (47.1 to 54.3) |
| pro, raise apart | pro, raise together | 141 / 455 / 4 | 23.8 (20.8 to 26.9) |
| pro, raise apart | pro, raise first | 164 / 434 / 2 | 27.5 (24.3 to 30.7) |
| pro, raise apart | pro, raise away | 163 / 435 / 2 | 27.3 (24.2 to 30.5) |
| pro, raise apart | pro, raise toward | 146 / 453 / 1 | 24.4 (21.4 to 27.5) |
| row, its kubbs raised away | line, raised away | 219 / 380 / 1 | 36.6 (33.2 to 39.9) |
| row, raised apart | line, raised away | 330 / 268 / 2 | 55.2 (51.8 to 58.5) |
| row, raised away | line, raised apart | 264 / 330 / 6 | 44.5 (41.1 to 47.9) |
| pro | pro (the same spec) | 299 / 299 / 2 | 50.0, every pair split |

- The levels are far apart: the weaker level wins 0.3 to 6% of games.
- **Raising apart loses.** Against the computer, `apart` (the computer's own policy and
  auto raise's) is the worst of the five: the team that raises any other way wins 72 to
  76%. Kept together, a turn's kubbs stand flank to flank across the pitch about 10 cm
  apart (touching another: 57 to 69% of them, against 4% raised apart), and the computer
  takes them one at a time from the front (two with one baton 14 to 15% of field batons,
  against 20 to 22% at a field raised apart; cleared 67 to 70% of turns against 82%).
  The computer's lane (`autothrow.tune.laneHalf`, 7 cm) never joins two kubbs side by side.
- **The row wins only through apart.** At pro the row beats the line 68 to 32 with both
  raising apart, 55 to 45 when only the row is raised apart, and loses 37 to 63 when both
  are raised away; at club it is even. So the row's worth is the defender's staggering,
  as the 2026-11-21 measurement suspected.
- The opener wins about 54.5% at pro (163 of 299 with the same spec both sides).
- The grid inkast (`row=0`) gains energy on about 8 throws in 1000 (the row 1), most of
  them drills (the one replayed came down on a kubb already lying).

### Raising by the attacker's batons (2026-11-21)

Engine 0.11.2, `raising.policies.par` (raise.par; built, used by no level), the computer
on grass, 300 seeds each, seed 1 with seed 2 beside it; `line` is
`autothrow.tune.inkast.<level>.row=0` on that team. A team's `raise` is how it stands the
other team's kubbs.

| A | B | won A / B / limit (seed 1) | A's score, seed 1 | seed 2 |
|---|---|---|---|---|
| pro, raise par | pro, raise apart | 460 / 138 / 2 | 76.8 (73.8 to 79.9) | 75.1 (72.1 to 78.1) |
| pro, raise par | pro, raise away | 326 / 267 / 7 | 54.9 (51.6 to 58.3) | 55.2 (51.7 to 58.6) |
| pro, raise par | pro, raise together | 290 / 296 / 14 | 49.5 (46.1 to 52.9) | 50.6 (47.1 to 54.1) |
| pro line, raise par | pro line, raise apart | 317 / 269 / 14 | 54.0 (50.8 to 57.2) | 52.1 (48.9 to 55.3) |
| pro line, raise par | pro line, raise away | 391 / 204 / 5 | 65.6 (62.0 to 69.2) | 64.3 (60.9 to 67.6) |
| pro row, raise par | pro line, raise par | 277 / 313 / 10 | 47.0 (43.2 to 50.8) | 43.3 (40.0 to 46.6) |
| club, raise par | club, raise apart | 337 / 255 / 8 | 56.8 (53.6 to 60.1) | 59.1 (55.6 to 62.5) |
| club, raise par | club, raise away | 337 / 256 / 7 | 56.8 (53.3 to 60.2) | 60.3 (56.8 to 63.7) |
| club, raise par | club, raise together | 343 / 253 / 4 | 57.5 (54.0 to 61.0) | 60.4 (57.0 to 63.8) |
| club line, raise par | club line, raise apart | 288 / 294 / 18 | 49.5 (46.3 to 52.7) | 53.4 (50.2 to 56.6) |
| club line, raise par | club line, raise away | 372 / 220 / 8 | 62.7 (59.5 to 65.8) | 61.0 (57.6 to 64.4) |
| pro, raise par | the same spec | 290 / 290 / 20 | 50.0, every pair split | |

- **par does what apart did best and what the fence did best.** Against the row it wins
  as the fence policies did against apart (77 to 23), and against `together` and `away`
  it is even at pro and wins 57 to 60% at club. Against the line it is even with apart at
  pro (the policy that did well there; 54.0 and 52.1, both intervals touching 50), even
  to slightly ahead at club (49.5 and 53.4), and beats `away` 61 to 66%.
- **How.** At pro, a field raised by par against one raised apart (the row): field
  batons that took two 14.2% against 21.6%, three or more 2.3% against 4.4%, turns
  cleared 70.0% against 83.1%, batons to clear 3.82 against 3.63.
- **Against par, the line beats the row** (row's score 47.0 and 43.3): Q6's answer under a
  defender who raises by the attacker's batons. The line's attacker clears 72 to 76% of
  its turns against the row's 69 to 70%.
- **What did not matter, against the computer.** par with only the straight-on view
  (`parSide=0`: 77.3, 55.4, 52.0, 65.3 on the first four rows), or with no plan over the
  kubbs still lying (`parSweeps=0`: 77.2, 56.3, 52.5, 65.8), or a wider lane (`parAcrossReach=0.18`:
  76.0, 55.9, 54.6, 65.8): all within the intervals of the shipped numbers. The computer always stands
  straight behind its target, so the side views cannot show against it; they are kept for
  a person who throws from the end of the line.

### Raising by level (2026-11-21)

Engine 0.12.0 against 0.11.2: the computer raises by its level (pro `par`, club `apart`,
beginner `first`) and a person's side raised by the engine by `par`; before, every side
raised `apart`. Grass, seed 1, 300 matches a configuration (600 games a pairing), turn
limit 40. The scorecard is `node tools/gym.mjs --throwers cpu,human --levels
beginner,club,pro --full --seed 1`, the before run on 0.11.2's engine (`--engine`).

The computer's rows that moved past 2.58 standard errors, beside the level's target
(`docs/reference/play-levels.json`). Club raises `apart` as before: none of its rows moved.

| level | row | 0.11.2 | 0.12.0 | target | |
|---|---|---|---|---|---|
| pro | field batons that took two | 22.2% | 13.6% | 17 to 23 (measured) | away: out of range |
| pro | ... took three or more | 4.9% | 1.8% | 12 to 18 (measured) | away |
| pro | turns that cleared the field | 77.0% | 69.5% | 87 to 94 (measured) | away |
| pro | batons to clear, when cleared | 3.70 | 3.96 | | |
| pro | turns from an advantage line | 20.1% | 26.9% | 8 to 15 (measured) | away |
| pro | turns a game | 12.2 | 14.1 | 6 to 10 (measured) | away |
| pro | ended on the king (else the turn limit) | 99.7% | 96.7% | | |
| pro | standing field group: kubbs touching another | 4% | 54% | | |
| beginner | field batons that took two | 6.3% | 8.5% | 1 to 5 (owner) | away (it was above already) |
| beginner | ... took three or more | 0.5% | 0.8% | 0 to 1 (owner) | in range |

The human thrower plays both sides and so raises `par` against itself: field batons that
took two 10.4% to 9.6% at beginner, 8.5% to 6.9% at club (target 8 to 13: now under it),
4.1% to 3.6% at pro.

**Pro moves away from real play, as expected.** With both pro teams raising by the
attacker's batons, each faces a fence the computer's baton cannot take (Q16: it never
joins two kubbs standing flank to flank), so it takes two with one baton 14% of the time
instead of 22%, clears 70% of its fields instead of 77%, throws from an advantage line
more often and needs two more turns a game. The raising is right (Q7); the attacker is
what is short (its plays: "The attacker's plays" below; docs/notes/computer-player.md).

`versus`, 300 seeds each way round (A's score is the paired interval):

| A | B | won A / B / limit | A's score | 0.11.2 |
|---|---|---|---|---|
| pro (par) | pro, `raise=apart` (0.11.2's pro) | 460 / 138 / 2 | 76.8 (73.8 to 79.9) | |
| pro | club | 581 / 19 / 0 | 96.8 (95.5 to 98.2) | 96.0 (94.5 to 97.5) |
| club | beginner | 559 / 37 / 4 | 93.5 (91.6 to 95.4) | 93.7 (91.8 to 95.5) |
| pro | beginner | 595 / 5 / 0 | 99.2 (98.4 to 99.9) | 99.7 (99.2 to 100) |
| beginner (first) | beginner, `raise=apart` | 216 / 334 / 50 | 40.2 (36.8 to 43.5) | |

- The ladder holds: each level beats the one below it about as often as before.
- **A beginner's `first` is a worse defence than `apart`** (40 to 60): standing every
  kubb on the first end the rules list leaves more doubles (its attacker took two with
  8.3% of field batons against 6.6%). That fits a beginner who stands kubbs anyhow; a
  random end, when Choose has its own stream, may land between the two.

The human thrower at each level against the computer at the same level (the person's
kubbs raised by the engine), on 0.11.2 (both `apart`) and on 0.12.0 (the person `par`,
the computer by its level):

| level | 0.11.2: won A / B / limit, A's score | 0.12.0 | the computer's field batons that took two |
|---|---|---|---|
| beginner | 585 / 12 / 3, 97.8 (96.6 to 98.9) | 586 / 13 / 1, 97.8 (96.6 to 98.9) | 6.8% to 6.3% |
| club | 73 / 526 / 1, 12.3 (9.6 to 14.9) | 91 / 503 / 6, 15.7 (12.8 to 18.6) | 11.8% to 9.5% |
| pro | 0 / 600 / 0, 0.0 | 0 / 600 / 0, 0.0 | 16.9% to 9.0% |

At club the engine's advice wins a person about 3 games in 100 more; at pro it halves the
doubles the computer takes but the human thrower at pro (its model's weakest level) wins
none either way. The pro computer's own defence costs the human pro little: its field
batons took two 4.4% to 3.5%.

### The attacker's plays (2026-11-21)

Engine 0.12.0 with `field.line` (pro) and `inkast.depth` (club and pro, as first switched
on; club's was switched off before the release, below), the plays in `cpu.tune`
(docs/notes/computer-player.md). Grass, 300 seeds (600 games) a pairing, seed 1
with seed 2 beside it, turn limit 40. Both pro teams defend with `par`, both club teams
with `apart` (the levels' defaults). "Without" is the level with the play switched off
(`cpu.tune.<play>.<level>=0`).

| A | B | A's score, seed 1 | seed 2 |
|---|---|---|---|
| pro, `inkast.depth` | pro without either | 74.5 (71.3 to 77.7) | 74.5 (71.4 to 77.6) |
| pro, `field.line` | pro without either | 54.8 (51.5 to 58.0) | 56.9 (53.7 to 60.2) |
| pro, both (0.12.0) | pro without either | 79.4 (76.4 to 82.4) | 79.9 (77.0 to 82.8) |
| pro, both | pro, `inkast.depth` only | 59.5 (56.3 to 62.7) | 61.4 (58.2 to 64.7) |
| club, `inkast.depth` (0.12.0) | club without | 58.8 (55.2 to 62.4) | 62.0 (58.3 to 65.7) |
| club, `field.line` | club without either | 53.1 (49.9 to 56.3) | 50.6 (47.4 to 53.8) |
| club, both | club, `inkast.depth` only | 52.0 (48.8 to 55.2) | 50.5 (47.2 to 53.8) |

Each team's own rows, seed 1 (A against B):

| pairing | took two | three or more | cleared | drill rests from its mark |
|---|---|---|---|---|
| pro `inkast.depth` / without | 21.6 / 13.8 | 4.6 / 2.3 | 79.3 / 68.4 | 0.06 / 0.07 m |
| pro `field.line` / without | 14.4 / 13.2 | 2.7 / 2.2 | 74.8 / 72.7 | |
| pro both / without | 22.0 / 14.5 | 5.9 / 2.5 | 85.2 / 68.9 | 0.06 / 0.06 m |
| pro both / `inkast.depth` | 22.3 / 22.0 | 6.8 / 5.4 | 81.6 / 77.3 | |
| club `inkast.depth` / without | 14.6 / 13.2 | 2.6 / 2.0 | 74.9 / 69.2 | 0.18 / 0.21 m |
| club `field.line` / without | 13.8 / 13.4 | 2.1 / 1.8 | 72.0 / 71.6 | |

- **The column is the larger play.** Laid end to end down the baton's path, a turn's
  kubbs stand in one lane whichever ends the defender raises them on, so `par` cannot
  take them apart, and the column's drills rest as close to their marks as the row's
  (closer: 0.06 m against 0.07 at pro, 0.18 against 0.21 at club).
- **`field.line` adds on top of it at pro** (59.5 and 61.4), mostly by three or more and
  by the turns cleared. At club it adds nothing, alone or on top of the column. The club
  hand scatters a column more, which leaves fewer pairs to line up.
- **What it cost to get there.** With both teams laying columns the first build forfeited
  3.6% of the pro's batons (real games: 0.0%), nearly all for touching a field kubb in the
  thrower's own half (II.B.11): the baskets face each other, so two columns grown to the
  centre line stand a hand apart, and the thrower on the advantage line stands among the
  other team's. `field.line` now rules out a stance within 0.3 m of such a kubb and steps
  along the line instead, and a column stops at 4.35 m (`cpu.tune.depth.front`). Pro
  forfeits are back to 1.1%. A column grown to 4.05 m still beats one held back 55.4%
  (52.2 to 58.6), from shorter throws, but with both teams doing it 3.6% of batons are
  forfeit again.

The designs tried, in order (pro against pro, seed 1 unless named):

| design | against | A's score |
|---|---|---|
| `field.line` 1: the lane's count along the true line | pro | 52.8 (50.0 to 55.7); seed 2 53.3 (50.2 to 56.3) |
| `field.line` 2: the lane weighed as `par` weighs a pair | pro | 53.3 (50.2 to 56.5); seed 2 55.0 (51.7 to 58.3) |
| design 2 against design 1 | | 52.2 (49.0 to 55.3) |
| design 2 on top of the column (gap 0.04), before the own-half rule | pro, column | 54.7 (51.3 to 58.1); seed 2 53.5 (50.4 to 56.6) |
| design 2 with the own-half rule and the step aside (shipped) | pro, column | 59.5 (56.3 to 62.7); seed 2 61.4 (58.2 to 64.7) |
| `inkast.depth`, gap 0.02 | pro | 71.3 (67.9 to 74.6) |
| against gap 0.02: gap 0, 0.04; run 3, 5; `x` 2.2; `back` 0.3 | the same, gap 0.02 | 38.8; 57.2; 50.3; 49.8; 52.8; 48.2 |
| against gap 0.04: gap 0.06, 0.08; `x` 2.2 | the same, gap 0.04 | 46.6; 43.7; 49.8 |
| gap 0.04 | pro | 77.8 (74.7 to 80.8); seed 2 75.8 (72.8 to 78.8) |
| gap 0.04, held at 4.35 m (shipped) | pro | 74.5 (71.3 to 77.7); seed 2 74.5 (71.4 to 77.6) |
| held at 4.05 m | shipped | 55.4 (52.2 to 58.6), but 3.6% forfeit when both teams do it |

**Club without the column (Jamie's decision of 2026-11-21).** With `inkast.depth` the
club computer beat the club without it 59 to 62 games in 100, but moved a little away
from real play (turns a game 15.5 to 17.8 against 8 to 14, took two 13.1% to 15.6%
against 8 to 13, turns cleared 73.1% to 70.6%), and a person at club won 10 games in 100
against it where the owner's target for club is about 40 (owner-2026-11-21#s6). So club
lays no column until it is retuned as a whole against that target (`cpu.tune.depth.club =
0`). Pro keeps all three plays.

**The release against 0.11.2.** `node tools/gym.mjs compare v0.11.2 HEAD --throwers
cpu,human --levels beginner,club,pro --full --seed 1`. The computer's rows beside their
target; a 0.12.0 figure in bold moved past 2.58 standard errors from 0.11.2. "Held" is
0.12.0 with the raising only (`par` at pro, no attacking plays).

| level | row | 0.11.2 | 0.12.0 held | 0.12.0 | target |
|---|---|---|---|---|---|
| pro | field batons that took two | 22.2% | 13.6% | 22.2% | 17 to 23 (measured) |
| pro | ... took three or more | 4.9% | 1.8% | **6.8%** | 12 to 18 (measured) |
| pro | missed | 14.6% | 13.9% | **16.9%** | 12 to 19 (measured) |
| pro | turns that cleared the field | 77.0% | 69.5% | 78.5% | 87 to 94 (measured) |
| pro | batons to clear, when cleared | 3.70 | 3.96 | 3.71 | |
| pro | turns from an advantage line | 20.1% | 26.9% | 18.7% | 8 to 15 (measured) |
| pro | turns a game | 12.2 | 14.1 | 12.3 | 6 to 10 (measured) |
| pro | standing field group: kubbs touching another | 4% | 54% | **30%** | 60 to 90 (owner) |
| beginner | field batons that took two | 6.3% | 8.5% | **8.5%** | 1 to 5 (owner) |
| beginner | ... took three or more | 0.5% | 0.8% | **0.8%** | 0 to 1 (owner) |

- **Club: unchanged.** Every row of the club computer is 0.11.2's to the last figure:
  the same games, since club throws and raises as before.
- **Beginner: the raising only.** It knows neither play; its took one, took two and three
  or more moved with `first` (and its field groups with them: 0.96 to 0.88 of a group's
  kubbs each its own baton).
- **A person: the raising only.** The human thrower plays both sides and so raises `par`
  against itself: took two 10.4% to 9.6% at beginner and 8.5% to 6.9% at club (target 8
  to 13: now under it), and at pro missed 56.2% to 54.6% and rethrown 14.2% to 12.9%.
- **Pro: partly toward real play.** The attacking plays win back everything the defence
  cost and a little more on three or more: took two is back in range, three or more is
  higher than 0.11.2 and still half the real figure, and the turns cleared and turns a
  game are back where 0.11.2 had them, still short of real play (78.5% against 87 to 94;
  12.3 turns against 6 to 10).

`versus`, 300 seeds each way round, seed 1 and seed 2, against the same pairings before.
Old pro is 0.11.2's pro as `versus` can stage it: `raise=apart`, both plays off (so the
row).

| A | B | 0.12.0, seed 1 | seed 2 | 0.12.0 held | 0.11.2 |
|---|---|---|---|---|---|
| pro | old pro | 79.0 (76.0 to 82.0) | 81.3 (78.4 to 84.1) | 76.8 | |
| pro | club | 97.0 (95.7 to 98.3) | 97.2 (95.9 to 98.5) | 96.8 | 96.0 |
| club | beginner | 93.5 (91.6 to 95.4) | 94.1 (92.2 to 96.0) | 93.5 | 93.7 |
| pro | beginner | 99.8 (99.5 to 100) | 100 (600 of 600) | 99.2 | 99.7 |
| human beginner | computer beginner | 97.8 (96.6 to 98.9) | 97.6 (96.4 to 98.8) | 97.8 | 97.8 |
| human club | computer club | 15.7 (12.8 to 18.6) | 16.8 (13.7 to 19.8) | 15.7 | 12.3 |
| human pro | computer pro | 0.2 (0.0 to 0.5) | 0.0 | 0.0 | 0.0 |

Club against beginner and the human thrower against club are the held figures exactly,
as they should be: neither side throws a new play. The new pro beats the old 79 and 81
games in 100; its own rows against it (seed 1): took two 22.5% against 14.3%, three or
more 6.9% against 2.2%, turns cleared 84.2% against 70.2%. A person at club wins about
16 games in 100 on 0.12.0, against a target of about 40 (club's retuning: "The person's
meter" below).

**The defence played again** (pro, both teams with the plays; club with `inkast.depth`,
before club's was switched off):

| A | B | 0.12.0, seed 1 | seed 2 | against 0.12.0 held's attacker |
|---|---|---|---|---|
| pro, raise par | pro, raise apart | 50.3 (47.1 to 53.6) | 51.8 (48.7 to 55.0) | 76.8, 75.1 |
| pro, raise par | pro, raise away | 56.8 (53.5 to 60.2) | | 54.9, 55.2 |
| pro, raise par | pro, raise toward | 54.7 (51.5 to 57.9) | | |
| pro, raise par | pro, raise together | 56.8 (53.4 to 60.2) | | 49.5, 50.6 |
| club, raise par | club, raise apart | 53.5 (50.1 to 56.9) | 56.3 (53.2 to 59.3) | 56.8, 59.1 |

`par`'s 77-to-23 win over `apart` was the old attacker's blind spot: against an attacker
that lays columns and stands where the kubbs line up, the two are level. `par` now beats
the policies that keep every kubb on one end (55 to 57), which it only matched before,
and it is no worse than `apart` anywhere. So `par` stays the pro's and a person's
raising; its case is now that it never loses, not that it wins by three games in four.

### The person's meter (2026-11-21)

Engine 0.13.0: every person throws on one meter, the bars by distance and nothing by
level, a degree past the power bar a degree at every range, and a release past its bar
pulling the line (late and HIGH left, early and LOW right; docs/notes/throw.md "The
person's meter"). The meter is set so three hands fell a lone kubb as the reference's
three rows say. The human thrower at club (the model's club parts, most of the recorded
swings) with its misses times `hand` (`human.scale`, `hand=` in a versus spec): 2 a
newcomer, 1 the recorded people, 0.5 a master. The beginner computer's swing scale is 2.2
(was 1.6) and the club computer's `nervesDeg` 0.5 (was 0.8); pro is as in 0.12.0. Grass,
300 seeds each way round (600 games), turn limit 40; A's score is the paired interval.

| A | B | seed 1: won A / B / limit, A's score | seed 2 | target |
|---|---|---|---|---|
| newcomer | beginner | 262 / 244 / 94, 51.5 (47.8 to 55.2) | 274 / 231 / 95, 53.6 (50.0 to 57.1) | 50 to 60 |
| recorded | beginner | 598 / 2 / 0, 99.7 (99.2 to 100) | | |
| recorded | club | 48.5 (44.5 to 52.5) | 49.6 (45.7 to 53.5) | 45 to 50 |
| recorded | pro | 18 / 582 / 0, 3.0 (1.7 to 4.3) | | hard |
| master | club | 596 / 4 / 0, 99.3 (98.7 to 100) | | |
| master | pro | 308 / 290 / 2, 51.5 (47.5 to 55.5) | 331 / 269 / 0, 55.2 (51.2 to 59.1) | |
| computer club | computer beginner | 600 / 0 / 0, 100 | | |
| computer pro | computer club | 567 / 33 / 0, 94.5 (92.7 to 96.3) | | |

On 0.12.0 a person at club (club's gauge and nerves) won 15.7 (12.8 to 18.6) against the
club computer, pro beat club 97.0 and club beat beginner 93.5.

Each hand's own rows beside the reference row it should sit in:

| hand | base kubb from 8 m | field batons that missed | turns cleared | kubbs rethrown | reference row |
|---|---|---|---|---|---|
| newcomer (vs beginner) | 7.8 to 8.2 | 64 to 65 | 42 to 44 | 23 to 24 | beginner: 7 to 13, 45 to 60, 35 to 55, 15 to 30 |
| recorded (vs beginner, club, pro) | 28.5 to 29.5 | 30 to 35 | 60 to 64 (club, pro), 94 (beginner) | 7 to 8 | club: 19 to 27, 30 to 40, 68 to 80, 11 to 18 |
| master (vs club, pro) | 61.5 to 63 | 12 to 13 | 66 (pro), 94 to 96 (club) | 0.2 to 0.4 | pro: 39 to 48, 12 to 19, 87 to 94, 8 to 17 |

The computers, before (0.12.0's tune) and after:

| computer | base kubb from 8 m | field batons that missed | turns cleared | kubbs rethrown | reference row |
|---|---|---|---|---|---|
| beginner, swing scale 1.6 | 9 to 10 | 33 | 88 | 4.7 | 7 to 13, 45 to 60, 35 to 55, 15 to 30 |
| beginner, 2.2 | 7.9 to 9.2 | 43 to 49 | 47 to 52 | 4.1 to 4.9 | |
| club, nervesDeg 0.8 | 19.1 to 19.5 | 26.7 to 27.5 | 68.2 to 70.1 | 1.1 to 1.4 | 19 to 27, 30 to 40, 68 to 80, 11 to 18 |
| club, 0.5 | 24.5 to 25.6 | 25.8 to 29.5 | 66.4 to 71.7 | 1.5 | |
| pro (unchanged) | 34 to 35 | 15.5 to 16 | 94 to 96 | 0.3 | 39 to 48, 12 to 19, 87 to 94, 8 to 17 |

- The newcomer sits in beginner's rows (field misses a few over), the recorded people in
  club's (8 m two points over in games, though 27% on a lone kubb), the master in pro's
  field row and far over it from 8 m (most of a master's releases stay inside the 8 m
  bar, so the pull rarely reaches it).
- Neither the recorded people nor the master rethrow as many kubbs as real players do:
  the human thrower drills at the computer's spot with the computer's spin and takes no
  risks, and pro's real rethrow rate is the reference's open question. The computers'
  rethrows are under their rows too; the inkast was not changed.
- The beginner computer's win rate is steep in its swing scale (newcomer, seed 1: 2.15
  44.4, 2.2 51.5, 2.25 59.3, 2.35 69.5); club's nerves are noisier (0.45 gave 51.1 and
  52.8, 0.5 gave 48.5 and 49.6). The club computer's field game hardly moves with its
  nerves (small at field range).
- Turns cleared depend on the field the other side leaves: against the beginner computer
  the recorded people clear 94%, against club and pro 60 to 64.
- Newcomer against beginner runs to the turn limit in 16% of games (both sides miss most
  of their field), counted as halves.
- The ladder between the computers is steeper than in 0.12.0: club beats the new
  beginner every game, pro beats the new club 94.5 in 100.

## The Gym that looks for better play (2027-01-01)

The owner, 2027-01-01: the engine playing itself should make the engine better, "not bug
hunting, instead driving improvement". Four tools, none of which changes the engine.

**Results only.** `versus --fast` (and `match.lua --fast`) plays the same matches, to the
byte of the game file, with the physics in C (`make native` first; docs/NATIVE.md) and no
forensics: eight pro matches took 1.5 s against 34.5 s, one process. It answers one question,
who won, so it has no rows; run `versus` without it to see how the play differs. `--from N`
starts at match N of the seed, so games nobody has looked at yet are the next ones.

**Position values** (`tools/gym/position.lua`, `tools/gym/value.mjs`). The chance the team
about to throw wins, counted from a level's own games. A position is read as a few counts:
the throws left, the field kubbs standing and the batons they take at best (kubbs within
20 cm stand in one chain), the base kubbs of each side, how far forward the team may stand,
and for an inkast how many heaps the kubbs already down lie in. A rare position leans on
coarser readings of itself. One game in ten is held back, and the tool prints how often the
team won beside what the table said. A table that is right on average can still be wrong about
one choice: the first ones left out what a turn leaves standing in the thrower's own half and how
far off a field kubb is, and called laying a group deep a gain when it lost two games in three.
Both are counted now. Confirm what a table says in whole games.

**Looking ahead** (`tools/gym/ahead.lua`, `ahead=N` in a spec, with `--value <table>`). Before
each baton the team lists what it could throw at and from where, throws each of them in the
physics with its own level's mistakes, and takes the one that leaves the best position by the
values, when it beats the level's own choice by more than a standard error. It is far too slow for a
game. It says how much better choices are worth at a level, and the match's line lists every
choice it changed, which is where to look for a play. `AHEAD_COUNT=1` judges a throw by the field
kubbs it takes instead, and `AHEAD_FIELD=n` looks only with n or more standing,
`AHEAD_SHORT=n` tries only the level's own throw and the n others a fitted rule likes best
(`AHEAD_TABLE`, its weights), `AHEAD_RULE=1` takes the rule's pick with no throws at all, and
`AHEAD_DUMP=file` writes every throw tried.

**The search** (`tools/gym/search.mjs`). Each of the computer's choices is tried at a few
values against the best found so far, 1,500 seeds both ways round. What looks better plays
10,000 fresh seeds and is kept only if it wins those too, 99 in 100 sure. Each proof uses
seeds no other proof has used. It looks at choices only: a better hand always wins, and how
well a level throws is the owner's. Every result is a line of `log.jsonl`, and a run that
stops goes on where it was.

What these find is a finding and not yet a play: see docs/reference/README.md rule 3. Winning
is also not the only test. A change moves the level's rows
(docs/reference/play-levels.json), and a trick no real player would use is more likely a
fault in the physics than a discovery.

**The judge** (`tools/gym/judge.mjs`, `tools/gym/judge.lua`). Was that the right play? At a
decision it lists what else could have been done, plays each one out many times with the level's own
mistakes to the end of the turn, and reads the chance of winning from the position left. Every option
meets the same mistakes, so it measures the choice and not the throw.

    node tools/gym/judge.mjs --spec "level=club" --value <table> --kind toss|baton|raise \
      --n 200 --tries 24 --nth 8 --jobs 4 --out build/gym/judge.jsonl
    node tools/gym/judge.mjs --read build/gym/judge.jsonl      the report again

`toss` tries other places for the turn's inkasts, `baton` other kubbs, stances and lofts, `raise` each
kubb on its other end and every kubb by the plain policies. "Choosing best" picks the best option on
half the tries and measures it on the other half, because the best of ten measured on the tries that
picked it looks better than it is.

**The judge is only as good as its table, so examine it first.** With a table learned from a level
playing itself it liked deep inkasts for seven kubbs or more at club; full games said club wins 40.8%
of them (38.2 to 43.3). The level never lays deep, so the table had hardly seen such a position.
`value.mjs --mix "a=1;b=2|c=3"` plays half the games against the level with those numbers changed, both
ways round. With tables from 16,000 such games the judge puts deep inkasts at club about 16 to 21
points down a decision, and agrees with full games on laying doubles too. So: put what is to be judged
in the mix, check the judge on a choice full games have settled, and confirm whatever it finds with
`gym versus` on fresh seeds. At club nothing on the list beats its own inkast (choosing best +0.02 ±
0.23 points a decision, 955 decisions).

**What it found at pro (2027-01-02).** Of some 25 other ways to throw in a kubb, over 1,094 decisions,
one is better than the pro's own: aimed nearer the corner of the lines, late in a big group. The
judge lists it as `chase`, but what it does is keep the group in its corner (`inkast.corner`,
`cpu.tune.pack`): kubbs go out no more often. Look at what a change does before naming it. Full games on fresh seeds agree, 51.5% (50.8 to 52.1, 8,000 games).

**A rule that did not hold.** Fitted to 4,000 recorded choices of which end to stand a kubb on, "not
close together, side by side too" looked worth +0.3 points a choice at both levels, on games left out
of the fit. It was the best of some forty curves. On fresh games it was worth +0.06 ± 0.11 at club and
+0.12 ± 0.17 at pro, and in 8,000 full games each club with it won 49.5% (48.6 to 50.4) and pro 50.6%
(49.9 to 51.3). It was taken out again. Picking the best ends is still worth +0.7 points a
choice at club and +1.7 at pro, so where kubbs stand does matter; no rule about distance says how.

**Playing the attack out first does hold** (`tools/gym/look.lua`, `look=N` in a spec). Before it stands
the turn's kubbs a team stands them its own way, then with each kubb in turn on its other end, plays
the other team's first two batons from each N times, and keeps the way that leaves the most kubbs
standing. Its tries have a random stream of their own, so it cannot see the throws to come. With
`look=8`, 3,000 full games on fresh seeds at each level: pro 54.3% (53.0 to 55.6) and club 54.3% (52.8
to 55.8) against the same level without it.

One baton instead of two gives pro 52.6% and club 53.3%; three give pro 55.9% and club 54.4% (3,000
games each). Three times the tries beat eight by about a point (pro 51.3%, 50.1 to 52.5; club 51.0%,
49.4 to 52.7; 2,000 games each). The engine's own (`core/foresee`, `cpu.tune.foresee.pro=1` in a spec)
is two batons and eight tries, and plays the same games as `look=8`.

**Grading one game.** `match.lua ... --judge <tries> --every-nth 1 --grade 1 --from g --to g` judges
every throw of game g and adds who threw, the chance of winning before it and where everything stood.
`--nth-from k` takes only the throws where `(31 * game + throw) % nth` is k: one throw (a big nth), or a
share of the game for each core. Try a doubtful throw again with many more tries before calling it a
mistake: of eight that looked wrong in one pro game on 48 tries, five were luck or too close to call on
400.

## Speed

On a 10-core Apple M4 (4 performance, 6 efficiency cores), one core, 12 matches each:
the computer about 65 matches a minute (beginner 69, club 65, pro 61), the human thrower
66 at beginner, 144 at club (shorter matches) and 87 at pro. About 200 throws a second a
core with forensics on. Quick (240 matches) takes about 50 s, full (1800 matches) about
5.5 minutes, the bank 40 to 75 s (most of it inverting on 17 engines).

## CI

The `gym` check in `.github/workflows/validate.yml` runs the quick scorecard on every pull
request with `--gate`, one job a level (`--levels`; a configuration's matches are seeded by
their number, so the rows are the whole run's), and keeps each level's JSON as an artifact
(`gym-quick-<level>`). It gates on the tool running and
on `unsettled` and `broken`, never on a rate. It has no real games and no records.

## The first full scorecard (2026-11-20)

Engine 0.9.0 (main), full: 300 matches a configuration, seed 1, grass, the computer and the
human thrower (fit 1) at beginner, club and pro, with the bank. 325 s for the matches and
about 40 s for the bank (6 min 7 s in all). Shares in %, each with its 95% half width.

| figure | cpu beg | cpu club | cpu pro | human beg | human club | human pro | real |
|---|---|---|---|---|---|---|---|
| turns a game | 25.2 | 22.4 | 18.3 | 20.8 | 18.9 | 22.8 | 8.9 |
| field batons missed | 49.9 | 41.7 | 24.0 | 36.0 | 49.1 | 62.8 | 24.7 |
| field batons took two | 2.6 | 4.7 | 8.6 | 3.2 | 2.4 | 1.3 | 16.0 |
| took three or more | 0.1 | 0.2 | 0.7 | 0.1 | 0.1 | 0.0 | 10.0 |
| field kubbs cleared | 54.6 | 54.0 | 60.1 | 68.2 | 51.6 | 40.0 | 83.4 |
| base kubb from 8 m | 6.8 | 16.3 | 28.1 | 8.0 | 15.1 | 16.0 | 32.7 |
| base kubb from an advantage line | 31.1 | 32.3 | 52.2 | 39.4 | 40.4 | 30.0 | 51.7 |
| king shots that toppled it | 59.4 | 74.2 | 86.6 | 88.2 | 71.8 | 48.9 | 83.8 |
| meter all good | 41.4 | 60.0 | 84.0 | 83.5 | 52.2 | 21.6 | |
| missed: landed short | 26.8 | 32.1 | 28.1 | 38.7 | 41.6 | 45.3 | |
| short, stopped before the kubb | 39.1 | 12.8 | 7.9 | 47.9 | 36.7 | 46.4 | |
| first touch on the top | 64.0 | 54.6 | 58.0 | 75.3 | 60.5 | 63.5 | |
| touched on the top, stood | 17.3 | 17.0 | 14.8 | 5.8 | 20.8 | 25.5 | |
| first touch, kubb did not move | 6.4 | 2.2 | 1.4 | 2.3 | 3.1 | 4.4 | |

Against `docs/notes/real-games.md`: the computer at pro gives what that note's per-level line
gave (seed 2 there, seed 1 here): turns 18.3 (17.8), field missed 24.0 (24.8), base from 8 m
28.1 (33.5), from an advantage line 52.2 (57.8), the king 86.6 (82.8), illegal 1.1 (1.1).
The base-kubb figures are lower by about the width of their intervals; nothing else moved.
The gaps to real play that note lists are all still here: about twice the turns, two kubbs
with one baton a third as often as people, three or more almost never.

The human thrower against the bank (recorded throws as played; human gym; club):
meter all good 51.9 / 52.2, field kubb toppled 48.1 / 49.2, missed short 34.8 / 41.6,
past 33.9 / 33.4, wide 7.8 / 11.1, touched and stood 23.5 / 13.9, short and stopped
35.0 / 36.7, first touch on the top 61.2 / 60.5; at beginner, meter all good 81.0 / 83.5,
field kubb toppled 68.8 / 63.1. Inside the bank's intervals on everything but "touched it,
it stood", where the recorded throws touch and leave the kubb standing more often (23.5
against 13.9; and the kubb did not move 7.4 against 3.1). That 23.5% is what those throws
did on the engines they were played on (0.2 to 0.7, before the bounce, the bite and the
edge-on-edge contacts), not what kubbs do: no real touched-and-stood rate exists (the scored
games record no touches). Arguments that cite it against lowering kubb-on-kubb friction
(docs/notes/throw.md "The force carried into a group", physics.md "A blow down a column")
or as a cost of the flatter throw (Q16) stand on the other reasons they give, or not at
all. The human thrower at pro is club people
on pro's tighter gauge, so it plays worse than club; that column is a what-if, not a level.

Of the 417 room throws, 339 replay to the recorded snapshot under wasmoon on the engine
that planned them. The matches played before the first tag are recovered on v0.2.0, the
nearest tagged engine to what they ran, so not all of theirs can replay exactly. Desktop Lua gives 265, and the two agree on 343
of 417: desktop Lua is not a hash platform. On this checkout 323 replay unchanged.

What it says about what players notice:

- **Short batons.** Of the batons that miss a field or base kubb, people land 35% short
  (bank, club) and the human thrower 42%; 35 to 48% of those stop before reaching the kubb.
  The computer at pro: 28% short, 8% die before it. The human thrower reproduces the
  recorded rate, so it comes from swings as people make them through the engine's
  forgiveness and nerves; which part of the swing is behind it is not yet split out.
- **Tops.** 55 to 75% of first touches on a kubb are on its top (edge or face) in every
  column, people's too (61%). About one in five of those leaves the kubb standing; the
  `topVault` clusters (top edge, field kubb, 4 to 6 m, the kubb rocked) are the largest
  anomaly at every level, 30 to 39 per 1000 throws.
- **Kubbs that do not move.** Hard touches (3 m/s or more) that leave a kubb unmoved: 6 to
  10 per 1000 throws, mostly on the top face or edge of a field kubb from 4 to 6 m. In the
  recorded throws the first-touched kubb did not move 7.4% of the time, more than twice the
  human thrower's 3.1%.
- **One kubb at a time.** Two or more with one baton: 1.8% (human club) to 7.2% (cpu pro)
  of batons; people in the 150 real games take two 16% and three or more 10% of the time.
  When two fall, about a third of the time the second falls by kubb on kubb.
- **Dead stops.** A baton that lands at 4 m/s or more and goes under 15 cm: 34 per 1000 at
  beginner (mostly base kubbs from 6 m and beyond; the top example tumbles at 1.9 turns a
  second and lands 0.7 m short at 8.6 m/s), 1 at pro. Some go a few centimetres backwards.
- **Energy.** 1 to 4 per 1000 throws gain more than 0.02 J; the largest cluster is
  beginner drills (2.5 per 1000).

Nothing here is tuned or fixed: these are for Jamie.

## Not built

- No pro swings: nobody has played online at pro. The pro human column is club people on
  pro's gauge.
- The human thrower takes the computer's choice of target and stance, never tilts or spins,
  and never sets the arc (the records show 36 of 418 with a set arc, 1 with a tilt).
- The model draws the parts of a swing on their own; a person's misses within a match are
  not correlated (no hot or cold hand).
- Surfaces other than grass are run only when asked (`--surfaces`).
- The bank re-throws only; it does not replay whole recorded matches on the new engine.

## The drive (0.16.0)

What 0.16.0 changed in the Gym (docs/notes/throw.md "The drive", "The thrown kubb on the
person's meter"). `node tools/gym.mjs --full` (300 matches a configuration, seed 1, grass)
on 0.15.1 and on 0.16.0, and on 0.16.0 with `--set cpu.tune.drive.on=1` (the computer's
`field.drive`, built switched off). The computer's columns are bit for bit 0.15.1's: its
throws are planned from the knee up. Field batons that took two, three or more, the share
taking two or more, then base kubbs from 8 m, the king, turns a game and turns cleared:

| | took 2 | took 3+ | 2+ | 8 m | king | turns | cleared | rethrown |
|---|---|---|---|---|---|---|---|---|
| human beginner, 0.15.1 | 7.2 | 0.5 | 7.7 | 37.1 | 88.8 | 13.0 | 63.0 | 10.3 |
| human beginner, 0.16.0 | 9.4 | 1.0 | 10.4 | 36.6 | 88.4 | 13.7 | 64.3 | 19.2 |
| human club, 0.15.1 | 9.1 | 1.1 | 10.2 | 28.9 | 84.2 | 15.3 | 61.3 | 7.6 |
| human club, 0.16.0 | 11.3 | 1.6 | 12.9 | 29.1 | 84.0 | 14.4 | 64.4 | 9.0 |
| human pro, 0.15.1 | 13.3 | 1.6 | 14.9 | 28.3 | 81.8 | 14.5 | 64.6 | 6.2 |
| human pro, 0.16.0 | 16.3 | 2.9 | 19.1 | 28.7 | 85.3 | 13.3 | 69.9 | 7.4 |
| cpu beginner, both | 6.5 | 0.6 | 7.2 | 8.4 | 69.5 | 25.3 | 51.7 | 4.5 |
| cpu club, both | 13.8 | 1.9 | 15.7 | 25.4 | 86.5 | 14.3 | 70.9 | 1.2 |
| cpu club, drive on | 15.2 | 3.1 | 18.4 | 26.0 | 91.7 | 12.8 | 74.7 | 1.1 |
| cpu pro, both | 22.2 | 6.8 | 29.0 | 34.3 | 96.8 | 12.3 | 78.5 | 0.3 |
| cpu pro, drive on | 22.9 | 9.2 | 32.1 | 34.5 | 96.8 | 10.7 | 84.0 | 0.4 |
| real games, all teams | 16.0 | 10.0 | 26.0 | 32.7 | 83.8 | 8.9 | 83.4 | 14.1 |

(The king's 91.7 at club with the drive on is inside its interval of about 4 points.)
The play-levels rows (`docs/reference/play-levels.json`): club's three or more is 3 to 7
and pro's 12 to 18, so the drive takes club into its row and pro half way to its; turns a
game move toward 8 to 14 and 6 to 10. Four or more: the human pro 0.1% to 0.2%, the pro
computer with the drive 0.8% to 1.2% (forensics' "toppled four or more"). Base kubbs from 8
m and the king do not move.

The thrown kubb's narrower bars (owner-2026-11-22#s4) show in the human club column: a
drill rests 0.60 m from its mark on average against 0.45 on 0.15.1, 43% over 0.3 m against
32% (the club computer: 0.21 m, 24%; its median is nearer, its tail shorter), the lying
group touching 30% against 40% (the club computer 40%), three or more touching in a
chain 13% against 21% (24%), and kubbs rethrown 9.0% against 7.6% (club's row 11 to 18).

Who wins, `gym versus`, 300 seeds both ways round:

| A | B | A's score |
|---|---|---|
| club, drive on | club | 62.1% (58.8 to 65.4) |
| pro, drive on | pro | 60.3% (57.1 to 63.4) |
| club, drive on | pro, drive on | 5.3% (3.5 to 7.2) |
| human club, 0.15.1 | club, 0.15.1 | 48.5% (44.5 to 52.5) |
| human club, 0.16.0 | club | 69.2% (65.6 to 72.8) |
| human club, 0.16.0 | club, drive on | 62.8% (59.1 to 66.6) |

The person's drive is the largest change: the Gym's person at club, who won about one game
in two against the club computer on 0.15.1, wins about seven in ten on 0.16.0, and six in
ten once the computer drives too. The owner's target for a typical online player against
club is about four in ten (owner-2026-11-21#s6), so club wants retuning with the drive on
(the order of work's step 4, docs/notes/computer-player.md); that is Jamie's call.

## The computer's drive (0.18.0)

`field.drive` is on at club and pro (docs/reference/plays/field.md). The computer plans
every baton but its king shot on a person's whole default line. That beats a drive for a
close group only (another standing field kubb within 45 cm of the front one, the front one
within 5 m), side against side with both teams driving, 56.0% (52.7 to 59.3) at club and
55.0% (51.9 to 58.1) at pro.

## The king shot (0.18.0)

The computer's king shots fell far more often than real ones: on 0.16.0 69.5% / 86.5% /
96.8% for beginner / club / pro, against rows of 40 to 60 (an estimate), 62 to 75
(measured, 42 shots only) and 84 to 96 (the owner's, over a measured 84.9 from 73 shots;
`docs/reference/play-levels.json` g.kingHit), and the lowered line took club's to 90.4. The
king shot is one throw from the baseline, 4 m to the king in the middle (docs/notes/
rules-engine.md: `throwY` is the baseline for a king shot), that wins the game, or loses
it when a kubb falls with it, under the most pressure of any throw. So the computer throws
it on the line before (`plan.sharedArcFor`, whatever `field.drive` says), and its swing's
mistakes and its nerves are its level's times `autothrow.tune.kingScale`. Swept (300
matches a level, the computer both sides): beginner 1 / 1.5 / 2 / 3 gives 69.5 / 47.5 /
35.7 / 21.7%, club 1 / 1.5 / 2 / 3 gives 90.4 / 74.9 / 61.2 / 41.4%, pro 1 / 1.3 / 1.6 / 2
gives 97.7 / 91.5 / 83.8 / 75.1%. Set to 1.4 / 1.6 / 1.3, each near the middle of its row.

## Where 0.18.0 stands

`gym --full`, 300 matches a configuration, grass. Field batons missed, took two, took three
or more, base kubbs from 8 m, king shots, turns a game, turns cleared, kubbs rethrown;
before is 0.16.0 (the computer on the line before), after 0.18.0; the target is
`docs/reference/play-levels.json`:

| | missed | two | three+ | 8 m | king | turns | cleared | rethrown |
|---|---|---|---|---|---|---|---|---|
| cpu beginner, before | 37.1 | 6.5 | 0.6 | 8.4 | 69.5 | 25.3 | 51.7 | 4.5 |
| cpu beginner, after | 36.2 | 6.9 | 0.7 | 8.4 | 52.5 | 27.6 | 49.6 | 4.4 |
| beginner's row | 45 to 60 | 1 to 5 | 0 to 1 | 7 to 13 | 40 to 60 | 14 to 24 | 35 to 55 | 15 to 30 |
| cpu club, before | 25.5 | 13.8 | 1.9 | 25.4 | 86.5 | 14.3 | 70.9 | 1.2 |
| cpu club, after | 23.8 | 16.7 | 3.7 | 25.3 | 71.5 | 14.0 | 74.7 | 1.3 |
| club's row | 30 to 40 | 8 to 13 | 3 to 7 | 19 to 27 | 62 to 75 | 8 to 14 | 68 to 80 | 11 to 18 |
| cpu pro, before | 16.9 | 22.2 | 6.8 | 34.3 | 96.8 | 12.3 | 78.5 | 0.3 |
| cpu pro, after | 15.0 | 23.4 | 9.9 | 34.7 | 91.5 | 10.7 | 84.5 | 0.3 |
| pro's row | 12 to 19 | 17 to 23 | 12 to 18 | 39 to 48 | 84 to 96 | 6 to 10 | 87 to 94 | 8 to 17 |
| human club (both) | 29.6 | 11.3 | 1.6 | 29.1 | 83.6 | 14.0 | 65.6 | 8.4 |

Into their rows: every level's king shots; club's three or more; club's turns a game
(14.0, the row's top); pro's three or more, turns cleared and turns a game move toward
theirs. A harder king shot lengthens a beginner's game (27.6 turns against 14 to 24, 25.3
before). The person's rows are 0.16.0's (the person's throw is unchanged).

Club's took two (16.7 against 8 to 13, measured from the weaker third of tournament
teams, who throw as they throw, drives included, so the row is sound). What club does that
real club players do not: it misses a field kubb a quarter of the time (23.8%) against
their 30 to 40. The honest lever is its baton's mistakes (`swingScale.club`), swept 1.3 /
1.6 / 1.9 / 2.2: field misses 24.3 / 30.6 / 34.3 / 36.9, took two 16.0 / 14.1 / 12.6 / 11.9,
three or more 3.4 / 2.5 / 2.3 / 1.9, base kubbs from 8 m 25.3 / 21.1 / 18.6 / 16.8, turns a
game 12.5 / 14.3 / 15.9 / 19.3. No value puts took two in its row without taking three or
more, base kubbs from 8 m and turns a game out of theirs, so `swingScale.club` stays 1.3
and took two is left over its row (recommendation: retune club as a whole, its inkast and
its batons together, the order of work's step 4).

The ladder, `gym versus`, 300 seeds both ways round, grass: A's paired score. The recorded
hand is the Gym's human thrower (club part) at x2 (a newcomer), x1 and x0.5 (a master),
against each computer level.

| A | B | 0.15.1 | 0.16.0 | 0.18.0 |
|---|---|---|---|---|
| club | beginner | 100.0 | 100.0 | 100.0 |
| pro | club | 94.5 | 94.5 | 96.0 |
| pro | beginner | 100.0 | 100.0 | 100.0 |
| hand x2 | beginner | 51.5 (47.8 to 55.2) | 70.3 (67.1 to 73.6) | 72.9 (69.7 to 76.1) |
| hand x2 | club | 0.0 | 0.2 | 0.0 |
| hand x1 | beginner | 99.7 | 99.7 | 99.7 |
| hand x1 | club | 48.5 (44.5 to 52.5) | 68.8 (65.2 to 72.5) | 61.3 (57.7 to 65.0) |
| hand x1 | pro | 3.0 | 6.3 | 4.2 |
| hand x0.5 | club | 99.3 | 99.5 | 99.0 |
| hand x0.5 | pro | 51.5 (47.5 to 55.5) | 67.4 (63.6 to 71.2) | 53.0 (49.0 to 57.0) |

Computer players in teams (0.17.0) on the new line, `gym versus --a "team=..."`, 300 seeds
both ways round: club+club+pro against club+club+club 82.0% (79.1 to 84.9; 79.0% on
0.17.0), pro+pro+pro against club+club+club 96.0% (94.5 to 97.5; 93.3%). Each computer
player throws at its own level (`autothrow.choose` reads the thrower's level), so a mixed
team's pro drives and takes pro's king scale while its club players take club's
(`tests/lua/test_autothrow.lua`).

Open: the recorded hand is ahead of the club computer, 61.3% (57.5% with the computer
driving and its old king shot; the harder king shot takes the rest of the drive's gain
back). The owner's target for a typical online player is about four in ten
(owner-2026-11-21#s6). A hard throw's power bar for the person brought it to 48.0% and was
left off (docs/notes/throw.md "A hard throw's power bar"); the balance is to be measured
again when the human model is refitted from matches played on 0.16 and later.

Which of the human thrower's rows to trust (2026-11-22). Its batons are drawn from the
recorded swings and thrown on the current meter, so its baton rows (field batons missed,
base kubbs from 8 m and from an advantage line, king shots) are the person's. Its inkast is
not: its field groups lie loose (about 0.65 m from their centre, 7% of kubbs touching),
where the owner's real groups are tight, and that model is being checked. So its
multi-kubb rows (took two, three or more) and its inkast rows (rethrown, groups) are not
used as truth here, and the ladder's person-against-computer scores carry the same doubt:
a side attacks the field kubbs it threw in itself, so a person whose groups are tighter
than the model's would take more of them a baton and score higher against club than 48.0%. The
computer's rows are measured against `docs/reference/play-levels.json` as they stand.

## The king in the line (1.4.3)

Rows for `field.king` (docs/notes/computer-player.md "The king in the line"):
"lost by toppling the king early (I.D), of games" (`g.kingEarly`: the game kubb.js ends
on an illegal king, counted for the side that lost by it), "field batons: field kubbs taken
a baton" (`g.fieldTake`), and from the computer's reason for each field baton (`cpu.last`,
recorded by `tools/gym/match.lua` as `kc`, `kb` and `kw`), "field batons whose own line
passed too near the king or an own-half kubb" (`k.line`), the share of those the king made
unsafe (`k.byKing`), moved by the play (`k.moved`) and with no safe line (`k.unsafe`).

## The strength gate

`make test` (and CI) pins the order of the computer's levels with `tests/node/strength.mjs`
(run by `strength.test.mjs`, `strength-pro.test.mjs` and `strength-core.test.mjs`): club
against beginner and pro against club, each `versus` on grass over seeds 1 to 40 both ways
round, turn limit 40. The stronger side's paired score must stay at or above its floor: 90%
and 85%. The gate plays every pair twice, on the faithful pieces with the computer's hand on
them (the Gym's default, what the web and the iPhone play) and on the core's (`--core`, the
Playdate's) (docs/notes/computer-player.md "The hand on the real pieces (1.7.0)").

Measured on 1.7.0 (desktop Lua, 300 seeds, 600 games a pair; the computer's tilt apart from
its shake at every level, "Rare helicopters" below). On the core's pieces: club 100.0% (600
of 600), pro 99.5% (98.9 to 100.0); on the gate's 40 seeds 100.0% and 100.0%. On the
faithful pieces: club 100.0% (600 of 600), pro 99.3% (98.7 to 100.0). The floors stand at
90% and 85%: each is still well under its measurement, and a level that no longer beats the
one below scores far under it. The seeds are fixed, so on one platform the gate gives the
same result every run and never fails by chance; the floors leave room for desktop Lua's
libm on another platform and for ordinary tuning, not for a level that no longer beats the
one below. About 10 s alone on a 14-core Mac. To re-measure (and move a floor only with a
reason in the pull request):

    node tools/gym.mjs versus --a "level=club" --b "level=beginner" --n 300 --seed 1 --probe 0
    node tools/gym.mjs versus --a "level=pro" --b "level=club" --n 300 --seed 1 --probe 0

The child figures in the measurements below (a child against the Kid computer, the gate's
third pair) are from before Kid mode left the engine in 2.1.1 (docs/notes/kid-mode.md
"Removed (2.1.1)").

### 1.11.0: the flat pitch

Measured on 2026-12-02 (desktop Lua 5.4, macOS), 1.10.0 → 1.11.0, every pitch flat (CHANGELOG
1.11.0). The strength gate's 40 seeds, both ways round: on the faithful pieces club v beginner
100.0% → 100.0%, pro v club 100.0% → 100.0%, the child v the Kid computer 93.8% → 97.5%; the
core's (the Playdate's plane, unchanged) 100.0%, 100.0% and 88.8% both times. The floors stand.

The difficulty figures (`gym versus`, 300 seeds both ways round, seed 1, turn limit 40, grass;
the person's score paired by seed, 95%):

| the person | against | 1.10.0 | 1.11.0 |
| --- | --- | --- | --- |
| the recorded people (hand x1), Standard meter | club | 39.4% (35.7 to 43.1) | 39.3% (35.2 to 43.3) |
| a newcomer (hand x2), Standard meter | beginner | 67.3% (63.8 to 70.8) | 69.7% (66.1 to 73.3) |
| a child (hand x3, Kid rules) | the Kid computer | 92.3% (90.2 to 94.5) | 93.5% (91.6 to 95.4) |

Club stays inside the owner's 37 to 43. The newcomer against beginner is still the open
product question above (the 0.13 note's 52); it moved 2.4 points, inside both intervals.
Nothing was retuned.

### 1.12.0: the inkast's spin aim and the computer's baton to go

Measured on 2026-12-02 (desktop Lua 5.4, macOS), 1.11.0 → 1.12.0 (CHANGELOG 1.12.0: signed
inkast aim tables for the web's and the iPhone's plan, and the computer's baton to go thrown
with its current hand, beginner aiming 1.8 m short). The strength gate's 40 seeds, both ways
round: on the faithful pieces club v beginner 100.0% → 100.0%, pro v club 100.0% → 100.0%, the
child v the Kid computer 97.5% → 93.8% (88.6 to 98.9); on the core's 100.0%, 100.0% and 88.8%
both times. The floors (90%, 85%, 65%) stand.

The difficulty figures (`gym versus`, 300 seeds both ways round, seed 1, turn limit 40, grass;
the person's score paired by seed, 95%; the commands in docs/notes/computer-player.md):

| the person | against | 1.11.0 | 1.12.0 |
| --- | --- | --- | --- |
| the recorded people (hand x1), Standard meter | club | 39.3% (35.2 to 43.3) | 37.4% (33.6 to 41.3) |
| a newcomer (hand x2), Standard meter | beginner | 69.7% (66.1 to 73.3) | 71.7% (68.2 to 75.1) |
| a child (hand x3, Kid rules) | the Kid computer | 93.5% (91.6 to 95.4) | 92.5% (90.5 to 94.5) |

Every move is inside both intervals. Club stays inside the owner's 37 to 43, at its low edge.
The newcomer against beginner is still the open product question above. Nothing was retuned.

### 1.13.0: the king out of a person's offered line

Measured on 2026-12-02 (desktop Lua 5.4, macOS), 1.12.0 → 1.13.0 (CHANGELOG 1.13.0: the aim the
session offers a person keeps the king out of the line). The Gym's human thrower takes the
computer's choice of target and stance (`tools/gym/human.lua`) and plays through the core,
never the session's offered aim, so nothing it plays changed, and the figures are the same to
the game: the recorded people against club 37.4% (33.6 to 41.3) → 37.4% (33.6 to 41.3), a
newcomer against beginner 71.7% (68.2 to 75.1) → 71.7% (68.2 to 75.1), a child against the
Kid computer 92.5% (90.5 to 94.5) → 92.5% (90.5 to 94.5) (300 seeds both ways round, seed 1,
turn limit 40, grass). The strength gate's 40 seeds read as for 1.12.0: on the faithful pieces
club v beginner 100.0%, pro v club 100.0%, the child v the Kid computer 93.8% (88.6 to 98.9);
it passes on the core's pieces too. Nothing was retuned.
What the change does for a person who swings with the offered aim is measured by
`tools/kingtrap.lua` (docs/notes/throw.md "The king out of the line (1.13.0)").

### 4.4.0: the timed presses, set again

Measured on 2027-01-01 (desktop Lua 5.4, macOS, `--fast`), 4.3.5 → 4.4.0 (CHANGELOG 4.4.0; how the
numbers were reached: docs/notes/computer-player.md "The timing, set again (4.4.0)"). The gate's
40 seeds pass at both pairs, on the faithful pieces and the core's. The floors (90%, 85%) stand.

| the person | against | 4.3.5 | 4.4.0 |
| --- | --- | --- | --- |
| the recorded people (hand x1) | club | 7% | 37.9% (34.8 to 40.9) |
| the recorded people (hand x1) | pro | under 1% | 3.0% |
| the recorded people (hand x1) | beginner | 48% | 93.2% |
| a newcomer (hand x2) | beginner | 4% | 50.7% (47.7 to 53.7) |

And level against level: club beats beginner 99.7%, pro beats club 99.3%.

Club is inside the owner's 37 to 43 again. **The newcomer against beginner is still the owner's to
choose.** 4.4.0 puts it at the 0.13 note's figure, about half, where 1.7.0 to 1.13.0 measured 62 to
72%. Before 4.4.0 nobody had measured people against the presses: the computer's own rows looked right while
a newcomer lost nearly every game. So a change to `autothrow.tune.presses` is measured against
people here, not only level against level.

## Rare helicopters (2026-11-28)

The computer's hand throws with its tilt apart from its shake at every level
(`autothrow.tune.tiltApart`, on since 1.7.0; docs/notes/computer-player.md "Rare
helicopters", with the before and after tables; "1.7.0: switched on" below).
`--set autothrow.tune.tiltApart=0` plays 1.5's hand. What the Gym has for it:

- **A row**, `g.kingIllegal`: illegal throws at the king, of the batons thrown at it (a
  baton thrown with the field and the base cleared), beside `g.illegal`. Off, 53.8% of
  beginner's king shots and 40.2% of club's were helicopters (300 matches a level); on,
  1.4% and 0.2%. play-levels.json gives both rows a target at every level (beginner 0 to 3,
  club 0 to 1, pro 0 to 0.5: the owner's "very rare", `owner-2026-11-28#s19`, over the
  scored games' count of none in 5,610 batons).
- **The faithful pieces**, the default on a run, `versus` and `tools/gym/match.lua`
  (passed to every worker and to each repro command): the pieces the web and the iPhone
  play and the plan's values for them (tune/faithful.lua, tune/faithfulplan.lua;
  `tools/pieces.lua`), applied once before any world, as `tools/aimprobe.lua --faithful`
  does. The scorecard's header says which pieces a run played. They are several times
  slower where pieces touch (the islands' substeps). `--core` plays the core's pieces and
  hand, the Playdate's; `--faithful` is still accepted. An
  engine whose `tune/pointer.lua` does not apply the set (`--engine`, `gym compare` of a
  ref before 1.7.0) plays the core's pieces, as its web did.
- **`tools/heliprobe.lua`**: the computer's batons at a lone king, base kubb or field kubb,
  thrown through `autothrow.choose` as a match throws them: helicopters, the mean tilt,
  the hit, and the misses by kind (short, long, wide, turf, stood). `--set path=value` and
  the pieces (`--core`) as the Gym's.

The recorded people: `tools/gym/human-model.json` keeps the shake's quantiles, not a count
of illegal throws. Its largest recovered baton shake (0.36, of 133 batons) tilts a baton
about 9 degrees on the Standard meter before any over-swing (the overpower multiplier), so
the fit gives no measured rate for people; the human thrower drawn from it throws 1.0% of
its batons illegal (hand x1), by over-swinging.

### 1.7.0: switched on (2026-11-28)

Measured on the 1.7.0 build (the switch on by default; off is `--set
autothrow.tune.tiltApart=0`, which plays exactly 1.5.0's hand: 1.5.0's golden hashes and
main's before this release were the same), grass, seed 1, the core's pieces.

**The Gym's person and the computer's hand.** The human thrower (`tools/gym/human.lua`)
takes its target and stance from `autothrow.choose` thrown clean, which with the switch on
draws `autothrow.handTilt`'s three numbers too: every later swing of the person's then comes
from other draws. Same law, other samples: the recorded people against club scored 44.5%
(40.6 to 48.4) that way against 41.5% with the person's own draws. A person in the game never
throws through `autothrow`, so the Gym's person makes that clean choice with the
switch off, and its draws are the same whichever hand the computer throws with (the paired
comparisons below compare the computer's hand alone).

**The two difficulty figures** (`gym versus`, 300 seeds both ways round, turn limit 40; the
person's score paired by seed, 95%):

| the person | against | 1.5's hand | 1.7.0 | the owner's figure |
| --- | --- | --- | --- | --- |
| the recorded people (hand x1), Standard meter | club | 25.1% (21.7 to 28.5) | 41.5% (37.5 to 45.5); seed 2: 40.7% (36.9 to 44.5); the 600 seeds 41.1% (38.3 to 43.9) | about 40 ("4 in 10", 2026-11-26) |
| a newcomer (hand x2) | beginner | 64.6% (61.0 to 68.2) | 62.0% (58.4 to 65.6) | about 52 (0.13's note) |
| a child (hand x3, Kid rules) | the Kid computer | 85.8% (83.0 to 88.6) | 86.0% (83.3 to 88.7) | where it was |

Club is where the owner set it: inside 37 to 43, so nothing was adjusted. The child is where
it was. **The newcomer against beginner is an open product question.** It measures 62 in
100 on 1.7.0 (and 64.6 on 1.5's hand), not the 52 of the 0.13 note. A beginner
that a newcomer beats about half the time exists: swing scale 2.35, kingScale 1.1 and its own
nerves (`autothrow.tune.apart.swingScale.beginner=2.35`, `apart.kingScale.beginner=1.1`,
`apart.nerves.beginner=1`) give the newcomer 50.7% (46.9 to 54.4, 300 seeds), but beginner
then leaves its own rows: it clears 60.2% of its fields (row 35 to 55; 56.7 as shipped) and
takes 6.5% of base kubbs from 8 m (row 7 to 13; 9.2 as shipped), with turns 21.2, field
misses 52.4, the king 49.0. 1.7.0 keeps beginner where the retune put it (about 62); which
figure beginner should meet is the owner's to choose.

**Every level's rows** (`node tools/gym.mjs --throwers cpu --levels kid,beginner,club,pro
--n 300`, the computer against itself; 1.5's hand -> 1.7.0, the row's range from
docs/reference/play-levels.json, which has no Kid column; out: outside it on 1.7.0):

| row | beginner | club | pro | kid |
| --- | --- | --- | --- | --- |
| illegal throws, of batons | 34.2 -> 1.4 [0-3] | 3.1 -> 0.3 [0-1] | 1.2 -> 0.1 [0-0.5] | 2.3 -> 2.0 |
| illegal at the king, of king shots | 53.8 -> 1.4 [0-3] | 40.2 -> 0.2 [0-1] | 1.8 -> 0.0 [0-0.5] | 1.2 -> 3.2 |
| turns a game | 27.0 -> 19.3 [14-24] | 19.3 -> 16.2 [8-14] out | 9.0 -> 9.6 [6-10] | 22.6 -> 23.3 |
| field batons missed | 35.9 -> 56.6 [45-60] | 16.2 -> 23.5 [30-40] out | 7.8 -> 8.6 [12-19] out | 31.7 -> 33.2 |
| field batons, two | 7.6 -> 4.5 [1-5] | 18.2 -> 15.2 [8-13] out | 27.4 -> 26.9 [17-23] out | 9.0 -> 8.7 |
| field batons, three or more | 0.8 -> 0.4 [0-1] | 3.6 -> 2.9 [3-7] out | 12.2 -> 12.2 [12-18] | 0.9 -> 0.9 |
| turns with field kubbs cleared | 50.7 -> 56.7 [35-55] out | 66.3 -> 72.3 [68-80] | 90.9 -> 88.3 [87-94] | 74.5 -> 74.1 |
| batons to clear | 3.35 -> 3.06 | 3.95 -> 3.64 | 3.33 -> 3.38 | 3.30 -> 3.31 |
| turns from an advantage line | 39.2 -> 34.2 [30-50] | 30.1 -> 24.2 [15-22] out | 7.7 -> 9.9 [8-15] | 21.0 -> 21.1 |
| base kubb from 8 m | 9.0 -> 9.2 [7-13] | 26.8 -> 21.9 [19-27] | 40.1 -> 39.9 [39-48] | 7.9 -> 7.2 |
| king shots that toppled it | 53.5 -> 50.8 [40-60] | 58.7 -> 64.4 [62-75] | 89.8 -> 87.0 [84-96] | 81.3 -> 81.7 |
| lost by an early king, of games | 0 -> 0 | 0 -> 0 | 0 -> 0 | 0 -> 0 |

The same figures as the switched-off measurement (docs/notes/computer-player.md "Rare
helicopters"), to the digit: the switch on by default is the switch set. Out on 1.7.0, and
why:

- beginner's turns cleared, 56.7 against 35 to 55: the batons no longer thrown away become
  close misses and hits; bringing it in (a weaker beginner) is the newcomer question above.
- club's field misses, 23.5 against 30 to 40 (and with them its two- and three-kubb batons,
  turns a game and turns from an advantage line): a club that misses 30% of its field batons
  (swing scale 1.8, nerves x0.8, kingScale 1) lets the recorded people win about 62 in 100,
  against the owner's 4 in 10. The owner's figure wins over the estimated row.
- pro's field misses (8.6 against 12 to 19) and two-kubb batons (26.9 against 17 to 23):
  out before, and pro's hand is unchanged.

**1.7.0 against 1.5.0** (`gym versus --a "level=L" --b "level=L;autothrow.tune.tiltApart=0"`,
300 seeds both ways round, grass; 1.7.0's score paired by seed):

| level | 1.7.0 / 1.5.0 / limit | 1.7.0's score |
| --- | --- | --- |
| beginner | 344 / 191 / 65 | 62.7% (59.3 to 66.2) |
| club | 204 / 374 / 22 | 35.8% (32.3 to 39.4) |
| pro | 311 / 288 / 1 | 51.9% (47.9 to 55.9) |
| kid (Kid rules) | 310 / 290 / 0 | 51.7% (47.9 to 55.5) |

Beginner stops throwing a third of its batons away and beats its 1.5 self; club is weaker
on purpose (the owner's 4 in 10, where 1.5's club let people win 25); pro and Kid play as
before.
