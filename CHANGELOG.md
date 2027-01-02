# Changelog

Every release of the Kubb Engine, newest first. What each part of a version means, which
releases play a match together, how clients carry several engines and how a release is
vendored are in [docs/VERSIONING.md](docs/VERSIONING.md); what each client changes to take a
release is [docs/CLIENTS.md](docs/CLIENTS.md).

Each release opens with three lines:

- **Throws**: whether a golden hash (`tests/golden/hashes.json`, docs/DETERMINISM.md) moved
  against the release before, so whether a seeded match plays as it did.
- **Shares a match with**: the other releases of the same major.minor, the only ones a match
  is shared with (docs/VERSIONING.md "Playing together").
- **For clients**: what a client must do, or nothing; docs/CLIENTS.md has the detail.

The notes under them are the release notes as they were written at the time. The date is
the tagged commit's. A docs/CLIENTS.md section a note names for a release before 1.8.0 is in that
release's tag (docs/CLIENTS.md keeps the sections from 1.8.0 on, and those code cites).

## 4.4.0 (2027-01-01)

- **Throws** change for the computer in Kubb, at every level. A person's throw and the other modes
  are as 4.3.5. Golden hashes move.
- **Shares a match with** 4.4.x.
- **For clients** sync as usual and carry 4.3 beside it. See docs/CLIENTS.md "4.4.0".

The computer throws like the teams its levels are modelled on. Since 3.2 the computer times its throw as a
person does, and the numbers it got were only ever played computer against computer. Simulated
people, who throw as recorded players do, beat Club 7 times in 100 and Pro less than once. The
target for Club is about 40, and it is now 38. A newcomer, who misses by twice as much, beat
Beginner 4 times in 100, and now wins about half.

- **Timing.** Beginner's presses are twice as loose, Club's 1.8 times and Pro's 1.4 times. An inkast has its own share
  of those errors, and so does the king shot: one number for everything scattered the kubbs as it
  loosened the batons.
- **Club learns three plays Pro has:** it lays its kubbs one behind another (`inkast.depth`), stands
  where kubbs line up (`field.line`) and raises to cost the other team batons (`raise.par`). They
  were kept from Club on 2026-11-21 until it was retuned as a whole. This is that retune.
- **No long waits.** A press too early or too late is let down and wound up again. In Kubb the
  computer shows one let-down at most (`autothrow.tune.pressTries`); a loose hand could take five,
  and stand there for over 10 seconds. The throw is the same one.
- **Only in Kubb, on the web and the apps.** Power, Baseball and Speed Kubb keep the computer they
  were measured with (`autothrow.tune.modePresses`, `cpu.modes`). The Playdate, which takes `core/`
  alone, plays as before.

- **The C physics and the Lua write a snapshot the same.** A kubb stood on a whole number of metres,
  nudged and back on its spot, was `1` after a throw in C and `1.0` after the same throw in Lua: the same
  place, another hash. The C now hands a moved piece's whole place back, as the Lua writes it. Take the
  native physics or the web runtime with this release.
- **Trying a throw first, switched off.** Club and Pro can try a few throws in the physics before
  choosing one (`core/rehearse`, `cpu.tune.rehearse`). It changes nothing until it is switched on.
- **Looking ahead before standing kubbs, switched off.** Club and Pro can play the other team's first
  two batons out in the physics before they stand the turn's kubbs (`raise.ahead`, `core/foresee`,
  `cpu.tune.foresee`). It changes nothing until it is switched on.
- **Packing the corner, switched off.** Late in a turn of seven kubbs or more Pro can keep its group
  in the corner, where now it grows inward (`inkast.corner`, `cpu.tune.pack`). It changes nothing
  until it is switched on.
- **Chasing a double, switched off.** Pro can lay the last kubb of a small turn in front of a base
  kubb and take the two with one baton once the others are down (`field.double`, `cpu.tune.double`).
  It changes nothing until it is switched on.

The numbers are in docs/notes/computer-player.md, "The timing, set again".

## 4.3.5 (2026-12-29)

- **Throws** as 4.3.4, but for one rare crowded collision in C (below). No golden hash moves.
- **Shares a match with** 4.3.x.
- **For clients** sync as usual, with the native physics or the web runtime. See docs/CLIENTS.md "4.3.5".

The C physics gives the Lua's result again when a thrown piece is driven deep into kubbs that
stand close together. The Lua told "the two pieces keep their order" (false) from "nothing to recover"
(nil); the C has one value for both and threw a good recovery away. In a test of 1,500 crowded throws five differed.
The generator now refuses Lua that compares a true or false with nil.

A restore, new, practice restore or replay load that fails leaves the session there was. A
damaged save could replace it and then return an error.

## 4.3.4 (2026-12-27)

- **Throws** as 4.3.3. No golden hash moves.
- **Shares a match with** 4.3.x.
- **For clients** sync as usual. See docs/CLIENTS.md "4.3.4".

The session reuses exact launch speeds and flight times. Drills use the flight
time the solver already found. Rounded pieces share collision geometry and
each body allocates its contact arrays at their initial size. JSON encoding
reuses temporary storage. Saving a match builds a field path only on error.

## 4.3.3 (2026-12-27)

- **Throws** as 4.3.2. No golden hash moves.
- **Shares a match with** 4.3.x.
- **For clients** sync as usual. See docs/CLIENTS.md "4.3.3".

Kubb 99 settles a lane directly from its snapshot table. The web runtime releases
source text after compiling a module. Plain JSON strings take a shorter path.
A crowded throw that falls back to Lua drops any rolled-back poses and gets past
the crowded step before trying C again.

## 4.3.2 (2026-12-27)

- **Throws** as 4.3.1. No golden hash moves.
- **Shares a match with** 4.3.x.
- **For clients** sync as usual. See docs/CLIENTS.md "4.3.2".

The native physics context uses less memory and skips repeated landing notifications
the throw has finished listening for. Session hashes run in C when available. The JSON
writer reuses the spelling of common snapshot keys.

## 4.3.1 (2026-12-27)

- **Throws** as 4.3.0. No golden hash moves.
- **Shares a match with** 4.3.x.
- **For clients** sync the Lua and its C or WebAssembly together. See docs/CLIENTS.md "4.3.1".

The physics in C sends each impact once even when Lua takes over a crowded step. A counted
slice uses its full step budget in one call. Kings with the same crown share its edges, saving
about 2 MiB of reserved space per physics context before impact buffers. The generator now
checks changes to the Lua functions whose C is maintained by hand.

## 4.3.0 (2026-12-27)

- **Throws** as 4.2.0, in Kubb and in every mode. Every golden hash moves, because a snapshot names its engine's
  minor (`make golden-as REF=v4.2.0`).
- **Shares a match with** 4.3.x.
- **For clients**: a team lobby for Baseball and Power Kubb, races of up to twelve, and the throw to go together
  where a server runs the match. docs/CLIENTS.md "4.3.0".

**Every mode takes up to twelve players on a pitch.** Baseball and Power Kubb are played by teams of up to six a
side, people and bots, as Kubb is. In Power Kubb a side has one store of power, and whoever is throwing may spend
it. Kubb 99 and King Race have a lane each for up to twelve. In Kubb 99 computers still fill the first eight
lanes; in King Race one joins only a person who would race alone.

**A pitch plays any mode.** The host changes the mode, the game and the scene between matches (`pitch.setGame`), and
everyone stays. A pitch of any mode may be open.

**The throw to go, both at once.** With `togoTogether` both sides swing after one count of 3, 2, 1. Nothing is
sealed: whoever runs the match holds each baton until both are in. A thrower who lets the swing go by loses the
throw to go (`togoMiss`), and with neither side good both throw again (at the third
time neither swings, Team A goes first).

## 4.2.0 (2026-12-27)

- **Throws** as 4.1.8 in Kubb, King Race, Baseball and Power Kubb. A seeded Kubb 99 plays differently. Every
  golden hash moves, because a snapshot names its engine's minor (`make golden-as REF=v4.1.8`).
- **Shares a match with** 4.2.x. A client that carries 4.1 too plays its matches on 4.1.
- **For clients**: one that shows Kubb 99 draws kubbs as they land. docs/CLIENTS.md "4.2.0".

**Kubbs land between throws in Kubb 99.** A kubb sent to a player landed only after that player's next baton. It
now lands when it is due, one at a time: every 5 seconds at first, faster as the pressure rises. A player's aim
and swing carry on when one lands. A player who stops throwing is out in about three minutes, where they used
to stay in to the end.

**A match can run on a server.** One session plays the whole race, with every computer, every landing and the clock,
and each app plays its own lane and is told the rest. The
calls are `serve`, `serveAct`, `serveGone` and `take`: docs/SESSION.md "A race on a server". In a match of turns a
server plays the computers' throws one at a time (`cpuPlay { most: 1 }`), and is told how long each throw lasts.

## 4.1.8 (2026-12-27)

- **Throws** as 4.1.7. No golden hash moves, of Kubb or of any mode.
- **Shares a match with** 4.1.x, as 4.1.7 does.
- **For clients** nothing beyond the sync, and nothing changes until a client builds the C:
  docs/CLIENTS.md "4.1.8".

**The physics in C.** `native/` holds the world's step in C, made from the Lua by `make native-gen`, so the
Lua is still the one source. A host that builds it and opens it before the engine loads has whole throws
run in C, about a tenth of the time, to the same last bit. Without it the engine runs as before: the
Playdate and stock wasmoon need nothing. `native/web/` has it built for the web and for a server. How it works, and what holds it to the Lua: docs/NATIVE.md.

## 4.1.7 (2026-12-26)

- **Throws** as 4.1.6. No golden hash moves, of Kubb or of any mode.
- **Shares a match with** 4.1.x, except a match with two or more people on a team: an older 4.1
  does not know its start (`drillTurns`), so everyone in it needs 4.1.7.
- **For clients** nothing beyond the sync.

**Teammates take turns drilling.** On a team of two or three people the player listed first threw in every
turn's kubbs. They now go round the team, turn by turn, as they already did on a team with a computer
player. `matchOptions` asks for it with `drillTurns` when a team has two or more people, and the start keeps
it, so a match already played or under way goes on as it was.

## 4.1.6 (2026-12-25)

- **Throws** as 4.1.5. No golden hash moves, of Kubb or of any mode.
- **Shares a match with** 4.1.x only, as 4.1.5.
- **For clients** nothing beyond the sync. Take this one, not 4.1.5.

**The view while the other side's baton for first is awaited is the player's own on a pitch too.** 4.1.5 told
whose view it was from `control.togo`, which `seats.controlFor` leaves empty once the baton is in, and a host
controls both sides: on a pitch its fix did nothing. The side is now the one `setView` shows the pitch from,
else the only one controlled, and a `setView` that comes after the restore is followed. Display only.

## 4.1.5 (2026-12-25)

- **Throws** as 4.1.4. No golden hash moves, of Kubb or of any mode.
- **Shares a match with** 4.1.x only, as 4.1.4.
- **For clients** nothing beyond the sync.

**A session restored while the other side's baton for first is awaited shows the pitch as its thrower saw
it.** It was set up for the side that still owed a baton, or for none, so with `setView` the thrower's own
pitch came turned: the far end, and sky. `restore` with a control, and `setControl`, now set the view up from
the one side this client plays (`Session:togoWait`). Display only: no snapshot, hash or action changes, and a
session that was never restored shows what it did.

## 4.1.4 (2026-12-25)

- **Throws** as 4.1.3. No golden hash moves, of Kubb or of any mode.
- **Shares a match with** 4.1.x only. Kubb 99 on a shared pitch needs 4.1.4 on every device.
- **For clients** Kubb 99 can be played on a shared pitch. See [docs/CLIENTS.md](docs/CLIENTS.md#414).

**Kubb 99 on a shared pitch, for one to eight people.** The race always took eight lanes; the pitch
seated one a side. Its lobby now holds up to four people a side. At START they take lanes A, B, C,
... in the order they came and computers fill the rest to eight, at a level the host picks. The match's
players are then by lane, `A` to `H`, and the calls that say who acts answer by lane. Its rules are as
they were (4), and King Race and every other game are unchanged.

On a pitch the host may also put out a person who has gone (`leave`), so nobody waits ten minutes for
them and nobody wins by being away. The pitch server judges who has gone.

A replay made from a race's options, not its first snapshot, now passes the names check when the race
lists its own racers. Renaming a race's start also renames the two sides that carry the first racers' names.

## 4.1.3 (2026-12-25)

- **Throws** as 4.1.2. No Kubb hash moves. Baseball Kubb has new rules (rev 4) and a new golden game.
- **Shares a match with** 4.1.x only. Baseball Kubb needs 4.1.3 on every device.
- **For clients** a side may owe a kubb to place in Baseball Kubb. See [docs/CLIENTS.md](docs/CLIENTS.md#413).

**Baseball Kubb, rev 4: the defender places a kubb left standing.** This is the rule of the game's
creator. Until now a field kubb left standing went to the nearest free place of the attacked baseline
by itself. Now the side whose half it stood in stands it anywhere legal on that baseline, before it
throws, one kubb at a time. The computer takes the place a person is offered first.

A kubb placed by hand in Baseball Kubb, left standing or a penalty kubb, may not touch another
(`baseball.tune.placeClear`). In Kubb a penalty kubb still only may not overlap one.

`need().variant.first` names the field kubbs standing on or by the baseline: they look like base
kubbs, score nothing and must fall first, so a client can mark them.

## 4.1.2 (2026-12-24)

- **Throws** as 4.1.1. No Kubb hash moves. Kubb 99 has new rules (4) and a new golden game.
- **Shares a match with** 4.1.x only. Kubb 99 needs 4.1.2 on every device.
- **For clients** sync play and replay together. See [docs/CLIENTS.md](docs/CLIENTS.md#412).

In Kubb 99 a player who never threw could win. A kubb sent to a lane lands only after that lane's
own baton, so a lane that did not throw never took a crack, and at the 10-minute limit the fewest
cracks wins. Now every kubb still waiting for a lane at the limit counts as landed. The place shown
during a game is worked out the same way.

A throw from another player whose `input` is not text could be applied and then fail the call,
leaving the match a throw past the client. Such an `input` is now left off the recording. No client
sends one.

## 4.1.1 (2026-12-23)

- **Throws** as 4.1.0.
- **Shares a match with** 4.1.x only, with matching revisions for modes.
- **For clients** sync; nothing else to change. See [docs/CLIENTS.md](docs/CLIENTS.md#411).

A client that takes over a throw from a player who went away now has its own dial at once,
with the marks the timed hand needs. Before, it kept the last dial that player had shown,
and THROW could not start.

## 4.1.0 (2026-12-23)

- **Throws** change in ordinary Kubb. The core defaults and mode rules stay the same.
- **Shares a match with** 4.1.x only, with matching revisions for modes.
- **For clients** use 4.1 for new app 4.0 games once play and replay support it. See [docs/CLIENTS.md](docs/CLIENTS.md#410).

On the pointer and touch tunes the computer now times POWER and RELEASE on
the same hand as a person in Kubb, from the opening throw through the last
king attempt. With the version held at 4.0, changing the hand alone changed
32 of 35 golden games and four winners. The 4.1 fixtures also include the
new minor in every snapshot. Earlier games still require their own engine.

## 4.0.18 (2026-12-23)

- **Throws** as 4.0.17 in Kubb. The preview modes have new revisions and golden games.
- **Shares a match with** 4.0.x in Kubb. All four modes require the new revisions.
- **For clients** sync play and replay together. See [docs/CLIENTS.md](docs/CLIENTS.md#4018).

The computer now times both presses on the same hand a person uses, including
the opening throw and throwing kubbs back in. A race counts time spent swinging
and starting over. Both parts of the first field lesson start at 40 degrees.

## 4.0.17 (2026-12-23)

- **Throws** as 4.0.16. All mode revisions and Kubb hashes hold.
- **Shares a match with** the same releases as 4.0.16.
- **For clients** no change. See [docs/CLIENTS.md](docs/CLIENTS.md#4017).

The Gym can give a computer the same three presses as a person. The
measurement, let-downs and launch are shared. No game opts in yet.

## 4.0.16 (2026-12-23)

- **Throws** as 4.0.15. Kubb plays as 3.3.4.
- **Shares a match with** 4.0.x, subject to the same mode minimums as 4.0.15.
- **For clients** optional three-press hand and single field kubb in practice.
  See [docs/CLIENTS.md](docs/CLIENTS.md#4016).

A timed client can draw both marks from the plan and give the session the hand's
two raw angles. The session measures the same timed stroke the game already records.
No change to computer throws, old inputs, actions, checks or saved games.

## 4.0.15 (2026-12-22)

- **Throws** as 4.0.14: no golden hash moved, Kubb's or a mode's. Kubb plays as 3.3.4.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.15 on every client in the game.
- **For clients** nothing to change beyond the sync for Kubb; a client that offers game modes, and a
  service that checks races on a pitch, see [docs/CLIENTS.md](docs/CLIENTS.md#4015).

**A race the line alone decided has no winner.** `modeFacts` with `lateness` judges a race between people
by their own times and again by when their last throws reached the pitch. When the two differ it says
`tooClose: true`, and every seat is tied, `how: "too-close"`.

**A lost baton to go no longer holds the match.** In a blind throw to go, `togoRetract` takes a side's
commitment back while no other person's side has committed, and it throws again. Once one has,
`togoForfeit` gives the throw to go to the other side. Announced as `togoRetract` and `togoForfeit`
([docs/SESSION.md](docs/SESSION.md#a-lost-baton-to-go)).

**A resignation can end a game mode's match at once.** `resign` with `now: true` ends it in every
phase, where it used to wait for the side's own turn. Kubb is as before. Announced as `resignNow`.

**A game of a mode has one version, and one place decides whether it can be played.** `modes` gives it
as `version`: the mode's `rev`, and after it a game's own rules number ("1.3" for Kubb 99). A client
announces that number and START needs it, so two versions of Kubb 99 can no longer begin a match that one
of them then refuses. The modes' golden games now hold Kubb 99 and Power Kubb at Pro, and each match may
move only when its own game's version goes up.

**Kubb 99 says what a baton did with the kubbs sent to its lane, and what the next one brings.** Two
additions to each lane's view, `next` and more in `last`, so no client works the landing rules out again.

## 4.0.14 (2026-12-22)

- **Throws** as 4.0.13: no golden hash moved, Kubb's or a mode's. Kubb plays as 3.3.4.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.11 or later on every client in the game.
- **For clients** nothing to change beyond the sync; a service that checks games kept by one device, see
  [docs/CLIENTS.md](docs/CLIENTS.md#4014).

**A Kubb 99 game kept by one device is checked as that device played it.** With `oneDevice: true`,
`modeFacts` and `replayLoad` hold its throws to the order of their times, a person's throw to the
kubbs that had reached them, and a computer's rival to the seed's. Without it every answer is as before.
A page back from a long pause sends every computer throw that was due before the person's own throw or mark.

## 4.0.13 (2026-12-22)

- **Throws** as 4.0.12: no golden hash moved, Kubb's or a mode's. Kubb plays as 3.3.4.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.11 or later on every client in the game.
- **For clients** nothing to change beyond the sync; see [docs/CLIENTS.md](docs/CLIENTS.md#4013).

[3.3.4](#334-2026-12-22) merged forward: a thrown kubb judged in is never left where it cannot be
raised, which stopped the match. It is the same in the modes that throw kubbs in, Power Kubb and
Baseball Kubb. A resignation that ends a match already stuck moves no inning or effect on.

## 4.0.12 (2026-12-22)

- **Throws** as 4.0.11: no golden hash moved, Kubb's or a mode's. Kubb plays as 3.3.3.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.11 or later on every client in the game.
- **For clients** nothing to change beyond the sync, unless a client offers Speed Kubb; see [docs/CLIENTS.md](docs/CLIENTS.md#4012).

**A computer's throw in a race no longer stops the picture.** A race's `frame` worked out each
computer's throw whole in the frame it was due, 40 ms at the middle and 270 ms at worst in a Kubb 99
game under wasmoon on a desktop, several times that on a phone.

- With `frame { slice }` it is worked out from the moment the lane's last throw is recorded, seconds
  before it is due, a slice a frame ([docs/SESSION.md](docs/SESSION.md) "Throws worked out ahead"). The
  frame it is due only records it. This client's own throw has its slice first.
- Every action, its order and its hash are those of throws worked out whole: King Race's recorded
  matches and a Kubb 99 game, at slices from one step up, and with eight throws in progress at once.
- A race's hash writes only the lane that changed, not all eight.

## 4.0.11 (2026-12-22)

- **Throws** as 4.0.10: no golden hash moved, Kubb's or a mode's. Kubb plays as 3.3.3.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.11 on every client in the game.
- **For clients** nothing to change beyond the sync, unless a client offers Kubb 99; see [docs/CLIENTS.md](docs/CLIENTS.md#4011).

[3.3.3](#333-2026-12-22) merged forward: a person's circle starts the baseline's kubbs at one end
and works across, in Kubb and in every mode thrown at Kubb's baseline (Power Kubb, Baseball
Kubb and the lanes of Speed Kubb).

**Kubb 99: kubbs that happen to line up go down together.** A kubb sent lands anywhere in an area 1.2 m
square, touching nothing, where 4.0.9 kept it 0.35 m from the others in the whole field.

- A baton at two or more field kubbs takes two or more 12% of the time at Beginner, 21% at Club and
  23% at Pro, from 2% at Beginner. Every kubb counts toward cancelling and attacking, with no
  bonus on top: tried over 30 games a level, one made no clear difference.
- The `multi` event and a lane's `last.took` say how many one baton took.
- A finished game's seats have `cracksTaken`, `ko`, `mostDown` and `clears` (`modeFacts`).
- The game's rules number is 3: every client in a Kubb 99 game needs 4.0.11.

## 4.0.10 (2026-12-22)

Never released on its own: it ships in 4.0.11.

- **Throws** as 4.0.9: no golden hash moved, Kubb's or a mode's. Baseball Kubb's `rev` stays 2, and
  its games under way go on.
- **Shares a match with** 4.0.x. A Baseball Kubb game longer than six innings needs 4.0.11 on every
  client in it.
- **For clients**: nothing, unless a client offers Baseball Kubb's innings; see
  [docs/CLIENTS.md](docs/CLIENTS.md#4010).

**Baseball Kubb is six, seven, eight or nine innings**, chosen before the game
(`variantOptions.innings`). Six is the default, and the same game to the hash as before. Every rule
about the last inning follows the number: batons without limit, home not batting when it leads,
the walk-off, then kings and the throw-off.

- `modes` describes a mode's options (`options`: each with its name, default, and choices with
  their words), so a client draws them all with one piece of code. A definition gives them as data,
  `choices` (core/modes); the engine checks what is chosen and never writes a default.
- Each option is a feature a client announces (`variant:baseball:2:innings`). START is refused, with
  `why: "variant"`, while a player's client lacks an option the host chose.
- `mayPlay` and restore refuse a game whose options this engine does not have.
- A finished game's seats have `length`, the innings the game was to have.
- `tools/baseballgames.lua --innings` measures games of any length.

## 4.0.9 (2026-12-22)

Never released on its own: it ships in 4.0.11.

- **Throws** as 4.0.8: no golden hash moved, Kubb's or a mode's. King Race plays as it did.
- **Shares a match with** 4.0.x, except Kubb 99, which needs 4.0.11 on every client in the game.
- **For clients**: nothing, unless a client offers Kubb 99; see
  [docs/CLIENTS.md](docs/CLIENTS.md#409).

**Kubb 99: a kubb sent to a lane lands in its field.** In 4.0.8 it stood one of the lane's own base
kubbs back up, so nobody could tell what had been sent, and there was never a reason to aim
anywhere but the baseline.

- A kubb lands standing between the middle line and the far baseline, at a spot drawn from the
  seed, clear of everything there. No base kubb a lane has knocked down stands up again before
  a clear.
- The field goes first, by Kubb's own rule: a base kubb struck while a field kubb stands is stood
  up again and worth nothing. The king is open when all are down.
- A field kubb is worth what a base kubb is. The pressure (now x2 from 45 s, one more every
  30 s) multiplies what a throw cancels and sends, and one more kubb may land on a baton with
  each step.
- A field holds five. One more cracks the lane and sweeps the field. Three cracks or an early
  king is out, as before.
- The view gives every kubb sent its sender, where and when it lands, what waits, and each
  lane's place while it is still in; events for landing, crack and out say who did it.
- A game of 4.0.8's rules is refused on restore, in words and with `code: "rules"`. Kubb 99's
  rules have their own number (`variantOptions.rules`, and `rules` in `modes`' entry for the
  game), so King Race's games under way are untouched.

A mode's definition may have `spareKubbs`, kubbs beside the ten. The race has a new optional
hook, `laneProblem`.

## 4.0.8 (2026-12-22)

- **Throws** as 4.0.7: no golden hash moved, Kubb's or a mode's. King Race plays as it did.
- **Shares a match with** 4.0.x. Speed Kubb's new game needs 4.0.8 on every client in it: an
  earlier 4.0 engine refuses it ("Speed Kubb has no game many"), so offer it only where every
  member runs 4.0.8 or later.
- **For clients**: nothing, unless a client offers the new game; see
  [docs/CLIENTS.md](docs/CLIENTS.md#408).

**Kubb 99 (working title), Speed Kubb's second game** (`game = "many"`). Two to eight lanes race at
once, each on King Race's lane, and the kubbs a lane knocks down land on its rivals.

- A throw's kubbs, times the pressure (×1, then ×2 from 90 s and one more every minute), first
  cancel the ones waiting for its lane; the rest go to one rival, landing 1.5 s later.
- After every baton, up to two waiting kubbs land. Each stands a knocked base kubb back up,
  or cracks a full baseline (never in the first 20 s).
- Three cracks, or an early king, and the lane is out. A clear (the five, then the king) sends
  two more, heals a crack and sets the pitch up fresh. The last lane in wins.
- Every number is in `RULES` in `modes/speed/many.lua`, and the name is in one place, `MANY.name`.
- The view gives each lane its cracks, kubbs incoming and in flight, clears, kubbs sent, the
  lanes it put out (`ko`) and who put it out (`by`), when it went out (`outAt`) and its place
  (docs/CLIENTS.md "4.0.8").

A throw action carries `to` (the rival, drawn from the seed among the lanes its sender saw
still in) and `got` (the kubbs it has seen arrive). With those, what lands on a lane is a
function of its own actions: every order of the log gives one hash, and no history is kept.
The race fills both fields in `frame` and for the computer.

An eight-lane game's snapshot stays near 34 KB in measured games (the pitch allows 64 KB). A lane's score sheet
keeps no batons, and the exact pose of a piece that never moved is dropped.

The race has new optional hooks for a game (`record`, `stamp`, `actProblem`, `initRec`,
`recFields`, `recProblem`, `liveKey`). King Race declares none of them.

**Late throws, reported** (both race games): `modeFacts { verify, lateness = true }` refuses
no throw for being late. For each lane it gives `late` = { most, over, last }: the ms its
stamps were after its own `t` at worst, how many were over 2 s, and its last throw's.
`sameWinner` says whether the winner holds once each finish is moved back by its last throw's
lateness past 2 s. The limits are the check's. Without `lateness`, a throw over 2 s is
refused as before.

**Kubb 99: `got` has a lower bound at the end.** A replay (and so `modeFacts` with verify)
holds a throw's `got` to every kubb due 20 s before it (`RULES.lag`) whose sender's throw
is earlier in the log. A live peer never asks it, so a slow line is never refused while it
plays.

**Only computers left**: the race view says `computersOnly` once every person's lane is done
and computers are still racing. The host may then play the rest at once with `cpuPlay`, in
slices or in one call. Every computer action comes out the same, in the same order.

**Bot names to 7, and `cpu` in a race's facts.** A level's bots are numbered up to 7
(`botnames.MAX`, a race's most computers), so "Beginner Bot 7" is a bot's name and the names
check takes it: a race of eight against seven computers can be checked and paid.
`names.botRules` says `max = 7`. Each seat of a race's facts (`modeFacts`) has `cpu = true`
when the computer plays that lane, from the race's own seating (absent on a person's), so the
check can tell a person's lane from a computer's in a race of more than two.

A new test plays both race games at 2, 4 and 8 lanes in mixes of their lanes, with no hash
per action, to one snapshot byte for byte (`tests/lua/session/test_mode_speed_shuffle.lua`).

## 4.0.7 (2026-12-22)

- **Throws** as 4.0.6 in Kubb, Power Kubb and Speed Kubb: none of their golden hashes moved.
  Baseball Kubb's rules changed: its `rev` is 2 and its golden hashes moved.
- **Shares a match with** 4.0.x. A Baseball Kubb match is shared only at the same `rev`.
- **For clients** that show Baseball Kubb: six innings, a new ending and new events; the rest
  need nothing. See [docs/CLIENTS.md](docs/CLIENTS.md#407).

**Baseball Kubb, rev 2: the rules changed.** Six innings (`tw.baseball.INNINGS`, read as the game is
played); what the ninth had is the last inning's: the unlimited batons to three strikes, home not
batting when ahead, the walk-off.

- *An early king* (the king down while a kubb of the defender's stands) is no longer a strike: the
  throw counts for nothing, the other side gets a run and a king in its own cell for that inning,
  the pitch is set up fresh and the half is over. If it puts home ahead in the top of the last
  inning, home does not bat; in the bottom of the last it gives away the game.
- *A king on the rebound* counts: when one throw knocks down everything the defender had left and
  then the king, struck after the last of those kubbs, the bases score, then a run and a king.
- *The last field kubb and a base in one throw*: the base counts only when the baton struck a field
  kubb before it struck any base; otherwise it is stood up again, the field kubb stays down, and it
  is not a strike.
- *Tied after the last inning*: more kings wins (`how` "kings"), then the throw-off as before.
- The computer can keep its lines further from the king (the mode's `kingFear`, through the
  setup's `kingTune`, which core/cpu's field.king reads in place of its own margins). Built
  switched off (1): 1.5 measured no different, with no early kings at either.

**The world records the baton's own first touches**: each body's `batonT` (world.result), the first
moment the thrown piece itself struck it, beside `touchT`; the baton outcome carries both as maps
(`touchT`, `batonT`; docs/notes/rules-engine.md "Baton outcome"). Kubb's rules do not read them, and
`tools/physdump.lua`'s output is bit-identical.

- `showAim` ignores an aim it could not draw (no finite `x` and `y`, or another number that is
  not finite, or a `phase` or `on` that is not text) and answers `{}` with nothing changed.
  An aim without `x` used to leave the session's stance unset: every later `frame` and `view`
  failed until a whole aim came, and in a race a `frame` failed after it had applied the
  computer's throws.
- A throw whose predicted landing is not a finite number (a launch speed of thousands,
  backwards) answers in JSON: its recording has no `landing`. It used to be taken and then
  answer `json: NaN`, so the caller saw an error for a throw the session had applied.
- A throw whose `how` is not the one set up is refused (`ok = false`, the session as it was):
  a baton is `"baton"`, a kubb `"lob"` or `"drill"`. Any other `how` used to fly as a kubb.

## 4.0.6 (2026-12-21)

- **Throws** as 4.0.5: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** that play a race: each action a frame makes has its own hash, and a member
  who owns no seat throws for nobody; see [docs/CLIENTS.md](docs/CLIENTS.md#406).

**A race frame's hashes**: a race's `frame` applies every action due before it returns (a computer
catching up after a tab was away, a computer's throw and a mark together), so a client that hashed
after the frame sent the last hash with each. `frame` now returns `hashes`, beside `actions`: the
race's hash just after each action (false for a sliced throw, whose hash comes with the `later`
result as `hash`). The host's close never goes in a frame that starts a sliced throw; it comes on a
later frame, so every hash is one a peer reaches.

**A watcher is no racer**: `setControl { me }` with a `me` that owns no seat left this client
throwing for the first person's lane in its sides; it now throws for nobody. Without `me` or
`lane`, the first person's lane in the list is still this client's.

**Names check**: a forged race lane with no options is refused in the check's own words, not a
plain error.

## 4.0.5 (2026-12-21)

- **Throws** as 4.0.4: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** nothing to change; see [docs/CLIENTS.md](docs/CLIENTS.md#405).

**What a finished game says of a seat** ([docs/MODES.md](docs/MODES.md#what-a-client-does)). `modeFacts`
fills in `result`, `how`, `resigned` and `vsBot` itself for every game of turns, so a service reads
any mode the same way. `vsBot` is the level the other side throws at, wherever the match's options
say it: a side the computer plays whole, with its level on the player and no `computer` option, was
named at the default level. A race gives the same four itself.

## 4.0.4 (2026-12-21)

- **Throws** as 4.0.3: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** that rename a race of three or more players, names by lane; see
  [docs/CLIENTS.md](docs/CLIENTS.md#404).

**A computer lane's actions after JavaScript**: 4.0.3 compared a computer lane's action with its
own by their JSON text, so an action that had been through JavaScript (which writes 22.0 as 22)
was refused: by modeFacts with verify, by a replay's check and by another browser's live check.
They are now compared exactly by value, field by field (`check.firstDiff`, as Kubb's computer
check does: 22 == 22.0), and a refusal names the field that differs. A changed throw or time is
still refused. tests/node/race-json.test.mjs plays a race against the computer and one between
two people under wasmoon, carrying every action as JavaScript does.

**A race against a bot by name**: 4.0.3's names check refused a race against a computer named as
the lobby names one ("Beginner Bot"): lane A carries its rival's name on its side B with nothing
there saying the rival is a computer. A lane's side B is now judged as the next lane judges its own
racer, and held to be exactly that racer's names; a person may still not take a bot's name. The race
restores its lanes without checking their names again, since the whole race has been checked.

**Renaming a race that lists its players**: `renameStart` of a race made from `variantOptions.players`
takes names by lane (`{ C = "<name>" }`) and renames that racer, through the definition's
`race.rename`. A race made from the two sides renames as a match does.

## 4.0.3 (2026-12-21)

- **Throws** as 4.0.2: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** that offer a game played as a race, the race's calls and view; see
  [docs/CLIENTS.md](docs/CLIENTS.md#403).

**Races** ([docs/MODES.md](docs/MODES.md#races), [docs/notes/races.md](docs/notes/races.md)): a game
whose `play` is `"race"` has every player throw at once, each on a lane of their own, a match of the
mode's own inside the race. Lane actions carry `lane` and `t` (ms since GO) and commute, so every
order of the pitch's log gives one hash; an action refused for its `seq` is sent again unchanged;
the race is won on `t`, any number of lanes, and a game may declare events that cross from one lane
to another. A computer lane throws at a pace drawn from the seed. A restore holds the race's own
table to exact keys, types and words, its result to its records and its records to its lanes.
A definition's `throwLevels` lists the throw levels a mode takes; everyone else is held to the first.
`showAt` takes `lane`. `modeFacts` holds a race's actions to the pitch's stamps (`ts`, `started`) and
says `stamped`. Mode goldens gain a race.

## 4.0.2 (2026-12-21)

- **Throws** as 4.0.1: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** that offer game modes, more fields on a recording and a view that may name its
  frame; see [docs/CLIENTS.md](docs/CLIENTS.md#402).

**One throw out of the ordinary** (`world.new`'s `opts.special`, off unless a mode's `setup` hook
puts it on the throw): its own gravity and air, more fixtures on the pitch, a longer baton, a kubb
that nothing moves and that stops the baton dead, and a push outward from where the baton comes to
rest. The computer's Choose goes round such a box (`cpu.tune.round`). Without it a world is what it
was: `tools/physdump.lua` is bit-identical both ways.

A mode may have boxes of its own standing on the pitch (the `boxes` hook): what leans on one is
held up while the pieces settle between throws. A recording's `result` has `blast` and `shieldHit`,
a longer baton has `long` wherever it is drawn from, and a mode's view may name the `frame` its
places are in, turned with the items ([docs/MODES.md](docs/MODES.md)).

## 4.0.1 (2026-12-21)

- **Throws** as 4.0.0: no golden hash moved, Kubb's or a mode's.
- **Shares a match with** 4.0.x.
- **For clients** that offer game modes, `game` beside `variant`; see
  [docs/CLIENTS.md](docs/CLIENTS.md#401).

**Several games in one mode** ([docs/MODES.md](docs/MODES.md#several-games-in-one-mode)): `games` in a
definition, each with its own fields and hooks over the mode's, and `play`, turns or a race. A match
names its game in `game` beside `variant`: its options, saved state, view, pitch document and
`modeFacts`. A mode of one game never has the key.

`docs/MODES.md` also says how a service without the engine reads whose turn it is from a snapshot,
held to `need()` by a test.

## 4.0.0 (2026-12-21)

- **Throws** as 3.3.2. Every hash moved, for one reason: a snapshot names its engine's
  major.minor. Played under 3.3's name the corpus is 3.3.2's, hash for hash
  (`make golden-as REF=v3.3.2`).
- **Shares a match with** 4.0.x. A Kubb match stays on 3.x, whose engine every client carries.
- **For clients** nothing yet: no app takes 4.0. See [docs/CLIENTS.md](docs/CLIENTS.md#400).

**Game modes** (`core/modes`, [docs/MODES.md](docs/MODES.md)). The boundary another game can be
played through on Kubb's pitch, throw and physics: a definition with hooks for its options,
start, throws, own action, computer, view and ending; the match option `variant`; the action
`{ type = "variant" }`; `need().variant`; and the call `modes`. A match without a `variant` is
Kubb, with the snapshot it always had but for the engine it names.

**A game mode's pitch** ([docs/PITCH.md](docs/PITCH.md#a-game-modes-pitch)). The document's
`variant`, written once by `setPitch`; the mode's own seats, scenes and options; always invite
only. START and `mayPlay` refuse, in words, a client without the mode or at another revision;
`pitch.memberFeatures` is what a client announces.

**A finished game's facts**: the mode's hook `facts`, and the call `modeFacts`, which plays a
game again, checks it and gives each seat's. `engine.json` lists the bundle's `modes`.

**Two lines.** `release/3` carries 3.x, what the apps ship; `main` is 4.0
([docs/VERSIONING.md](docs/VERSIONING.md#two-lines)).

## 3.3.4 (2026-12-22)

- **Throws** as 3.3.3: no golden hash moved.
- **Shares a match with** 3.3.x. The one throw it plays differently is one that stopped the match
  on 3.3.3.
- **For clients** nothing to change beyond the sync; see [docs/CLIENTS.md](docs/CLIENTS.md#334).

**A thrown kubb could stop the match.** A kubb thrown onto the baseline beside a standing
baseline kubb is judged with the round, and only then is the baseline kubb stood back up and
the thrown one moved clear of it, a few centimetres. That could move it past the line, to
where neither of its ends stands in bounds. Raised by hand, the defender was asked to raise a
kubb with no end to raise it on, and a resignation waited for a turn that never came. Raised
automatically, the throw failed with "cannot be raised in bounds".

- A kubb judged in stays in: when the nearest clear spot is one it cannot be raised from, it is
  moved to the nearest clear spot where it can be. If there is none in reach it stays where it
  was judged. A throw that worked is not touched: the same place, the same hash.
- A match saved stuck by an earlier release has a way out: a resignation by either side ends it
  at once. The side not throwing resigns on a turn of its own, as the notation asks.
- Made-up games that stuck are fixtures (`tests/fixtures/stuck-raise.json`), and a seeded test
  throws kubbs along the baseline and asks for a legal action after each.

## 3.3.3 (2026-12-22)

- **Throws** as 3.3.2: no golden hash moved.
- **Shares a match with** 3.3.x.
- **For clients** nothing to change beyond the sync; a client's own test that takes the first
  target of a match to be the middle kubb needs a look; see [docs/CLIENTS.md](docs/CLIENTS.md#333).

**The baseline from one end.** A person's circle used to start a turn on the middle baseline
kubb and then take the nearest left, so it went from the middle out. Nobody plays Kubb that
way. The first baton of a turn at the baseline is now offered the leftmost or the rightmost
standing kubb, one flip a turn, and each hit moves the circle to the next one across. A miss
leaves it. A player still picks any kubb, and the order carries on from there, then comes back
for the ones left. Field kubbs, the king, the kubbs thrown in, the throw to go, drills and
practice are offered as they were, and the computer, which already took the baseline from one
end, is untouched. docs/SESSION.md "The baseline from one end" has the rules.

No hash moves because an offer is not part of a match: the aim in a snapshot is the one the
last throw's action carried, and the flip is worked out from the seed and the turn. A 3.3.2
client and a 3.3.3 client play one match hash for hash, each offering its own people their
first target (`tests/node/patch-pair.test.mjs`, both ways round). The golden corpus's people
still aim at the kubb nearest them, as recorded, and a new match, m37, plays the order.

## 3.3.2 (2026-12-21)

- **Throws** as 3.3.1: no golden hash moved.
- **Shares a match with** 3.3.x.
- **For clients** nothing to change; the Playdate may name the `handheld` profile instead of
  setting the engine's fields itself; see [docs/CLIENTS.md](docs/CLIENTS.md#332).

**Tune profiles** (`core/profile`). A client names a profile once at setup,
`tw.profile.use("handheld")`, instead of writing into the engine's tables. `handheld` holds
the Playdate's settings as data: `cpu.raising.pro` `apart`, `cpu.tune.king.step` 0.3,
`names.max` at namegen's 16, and two caches in front of `flight.speedForCarry` and raising's
`options` and `obstruction`, `core/carrycache` and `core/raisecache`. The caches moved here from
the Playdate game with their tests, which check that they give the engine's own answers.
No profile is the default, so nothing the goldens play changes.

Maintenance, no change to play. The physics step's `run` (`core/world.lua`, about 1,540
lines) is now a short driver over named stages, `DRAG.stageForces` through
`DRAG.stageSettle`, one per phase it already had (forces, pairs, ground, prepare, solve,
integrate, relax, restitution, store, settle). Each takes what it reads of the step and
returns what a later stage reads; the code inside each is the old phase moved, not changed.
`tools/physdump.lua` is bit-identical with the core's defaults and with `--web`, sampled and
every step, and both golden corpora are unchanged. One call a stage a step costs about 1% of
a throw under wasmoon by count (234,316 steps in the core corpus, ten calls a step), below
what interleaved timings can see: the core corpus took 8.317 s before and 8.321 s after,
averaged over six runs each.

## 3.3.1 (2026-12-21)

- **Throws** as 3.3.0: no golden hash moved.
- **Shares a match with** 3.3.x.
- **For clients** nothing to change: the sync drops `tune/drillaim.lua`, and `engine.json`
  lists every call (`calls`) to diff wrappers against; see [docs/CLIENTS.md](docs/CLIENTS.md#331).

Maintenance, no change to play. `tune/drillaim.lua` leaves the bundle for
`tools/drillaim.lua`: no engine module had read it since 3.2, whose plan reads
`tune/fieldaim.lua`; its tools (`tools/courtaim.lua`, which had stopped loading it, and
`tools/check-drill-aim.lua`) read it there. A generated table's header names the engine
minor it was generated at, the command and the seeds, and the golden check warns when
hashes move at a later minor (`tests/golden/rule.mjs` `staleTables`); `tune/fieldaim.lua`
(3.2) needed no regenerating for 3.3.0, which changed where a drill is aimed, not where a
release rests. The eighteen world switches marked "development" that every full client turns
on (`tune/faithful.lua`) are marked as such. `world.tune.islandSpeed`, at 0 in every tune and
so never acting, is removed (`tools/physdump.lua`, which takes `--web` now for the faithful
set, is bit-identical before and after, both ways).

**The calls as data.** `engine.json` has `calls`: every method `kubbCall` answers (162: 64 at
the top, `snapshot` among them, and the pitch's, names', neighbours', record mode's, wood's,
the look's and badges' namespaces; `room.` is the pitch's old spelling and not listed again),
each `{ name, namespace?, since }`. `since` was seeded by probing every `v*` tag
(`tools/calls.mjs history`): the first release of the last unbroken run. `make manifest`
writes the list from the engine (`tw.web.api.calls`), keeping each call's `since`;
`make manifest-check` fails when it is not the engine's, and when a call of the base or the
release it contains is gone, or its `since` changed, within a major. `wood.<name>` dispatches
from a table now, with the same results and errors.

**Release gates and docs.** The manifest check requires a `## X.Y.Z` section in
`CHANGELOG.md` and in docs/CLIENTS.md when `version.lua` is above the newest release the base
contains. docs/VERSIONING.md says which engines the clients carry (3.3 beside 3.2, Android
among them) and how a hash-neutral patch to an older minor ships from a `release/<minor>`
branch; docs/DETERMINISM.md points at the count the golden check prints instead of copying it.

## 3.3.0 (2026-12-20)

- **Throws** change for drills: a drill's circle is where the kubb lands (below), so a
  person's and the computer's drilled kubbs fly differently and the golden hashes move.
  Batons throw as on 3.2. Two reference matches with Kubb Stacking on are added (34
  matches).
- **Shares a match with** 3.3.x. A pitch with a player who carries only 3.2 plays 3.2
  (`pitch.engineFor`), and that game plays without Kubb Stacking.
- **For clients** carry 3.3 beside 3.2, add the Kubb Stacking setting and draw a drill's
  circle as its landing spot; see
  [docs/CLIENTS.md](docs/CLIENTS.md#330).

**Kubb Stacking**, a match option, off by default (Jamie, 2026-12-20: "When thrown kubbs
touch in the opposing half, stand them together as a stack where they landed, making them
easier to knock down."). After the inkast is judged, the field kubbs lying in the target
half that touch, through any chain of touches, are one group. A group touching a field kubb
left standing there goes on top of that kubb's stack as the raising begins. Any other group
stands on the first of its kubbs the defender raises: that one is raised as ever and the rest
stand on it, end to end, in id order. The physics decides the rest: a stacked kubb is a body
at its height on the one below, and whether a baton or a thrown kubb takes one kubb or the
whole stack is the world's. `newMatch { stacking: true }`, the pitch document's top-level
`stacking: "on"`, the Playdate's STACKING row. The score sheet notes `N kubbs stacked` and
the game file's header `[Engine:stacking "on"]`. With the option off nothing changes.

**A drill's circle is where the kubb lands** (Jamie, 2026-12-20: "The user should only know
where the Kubb is going to impact the ground. Where the spin eventually puts it should not
be shown to the user."). Until 3.3 the circle was where a clean drill should come to rest:
the throw was aimed short of it by the run on (1.3 to 1.8 m on grass) and aside by the
spin's roll, and its arc ended well short of the circle.
- A person's drill is aimed straight at the circle (`q.landing`: `drill.solveAt` takes
  no run on or roll off), and the live check agrees. Where it runs on and rolls after is
  the throw's to show.
- The computer still chooses where its kubb rests, then aims the landing that brings it
  there as a person would (`autothrow.tune.aimLanding`): its plan's `tx`, `ty` are the
  landing and `a.drill.markerX`, `markerY` the rest it chose, so the same circle, stance,
  arc and spin throw the same throw for either (the shared hand).
- The circle offered is the landing that brings a clean drill to rest at home (about
  3.65 m out on grass, 5.25 m on sand, 4.75 m on snow), and a drill's circle may be as
  near as 1.0 m (`drill.tune.landNear`, `drill.nearFor`; a baton's stays 3.5 m).
- `aim.landing` is true on a drill: draw its marker as a landing spot.
## 3.2.2 (2026-12-22)

- **Throws** as 3.2.1: no golden hash moved.
- **Shares a match with** 3.2.x. The one throw it plays differently is one that stopped the match
  on 3.2.1.
- **For clients** nothing to change beyond the sync; see [docs/CLIENTS.md](docs/CLIENTS.md#322).

[3.3.4](#334-2026-12-22)'s fix on the 3.2 line, from `release/3.2`: a thrown kubb judged in is never
left where it cannot be raised, and a match already stuck ends on a resignation.

## 3.2.1 (2026-12-20)

- **Throws** as 3.2.0: no golden hash moved.
- **Shares a match with** 3.2.x.
- **For clients** optional: [show the bots' emotes](docs/CLIENTS.md#321).

The bots emote (Jamie, 2026-12-20: "Bots at all levels should use emotes when they are
playing against a person. It needs to be smart though!"). `banter` reads the match after
each action and returns the emote a computer player sends, if any: at a king, a king
toppled early, a missed king shot, two or three kubbs with one baton, a base kubb near the
king, a miss that hands over the line, a penalty kubb, a comeback and the opening, and in
answer to a person's emote. Each level has its own manner (beginner friendly, club sporty,
pro sparing), with caps so it never chatters, and draws from the match seed only, so no
hash moves and every client agrees (docs/SESSION.md "Banter"). The engine advertises
`banter` in `features`.

## 3.2.0 (2026-12-17)

- **Throws** change for ARC, automatic stance, close drives, inkasts and contact. The match
  version moves the golden hashes.
- **Shares a match with** 3.2.x.
- **For clients** follow the [3.2 adoption steps](docs/CLIENTS.md#320).
  Web and Apple will carry 3.2 only. Older matches still require their original engine.

Pointer and touch use [the same rounded pieces](docs/PIECES.md) for
contact, rest, aim and the visible mesh. Read `wood.geometry` when the
engine advertises `pieceGeometry`. Grass shares a landing across the
loaded corners. Wood can relay an impact only while carrying pressure.
A short baton leaves level without rotation through 1.1 m. The hand stays
low through 2 m. A drill at zero SPIN leaves without a wrist spiral.
`node tools/development.mjs --field` adds a local practice group.

In a session, ARC sets the launch angle for a person's baton or drilled kubb.
A release before the mark pulls right and one after pulls left. Neither the
tap nor excess power changes the planned elevation. Timed clients mark the
first sample with `timed: true` and show EARLY, ON TIME or LATE. The computer uses
the same timed launch with its own aim and timing errors. The core
alone keeps the crank rules.

A player aiming from the line steps half a metre in toward centre when
the ordinary release would overlap a standing field kubb on their side
or the line runs too close to a centre stake, if the step clears both
and the king. Walking the stance still takes priority.

On grass, when six or seven field kubbs are expected, Pro on the faithful
pieces opens near the corner and builds against a raiseable marker. A retry
aims further in. Other levels and the Playdate keep their existing choices.
A missed baton can now leave an optional aim marker on the fallen kubb it
struck first. The marker only describes the lane.

## 3.1.1 (2026-12-14)

- **Throws** remain the same on Standard and Hard. Every golden hash holds.
- **Shares a match with** 3.1.x.
- **For clients** swing Easy's timed release slower; the engine no longer widens it.

Easy now aims on Standard's targets. Hard keeps its smaller ones.

## 3.1.0 (2026-12-14)

- **Throws** change. A baton close to the line comes out low and hard.
- **Shares a match with** 3.1.x.
- **For clients** start new games on 3.1.0. Keep older matches on their own engine.

Aim at a close group and hit both marks for a drive. Pull farther to put more
speed behind it, or raise the arc for a softer shot. The same distance gives the
same default for a single kubb. How the wood collides and scores stays the same.

## 3.0.5 (2026-12-12)

- **Throws** remain the same. Every golden hash holds.
- **Shares a match with** 3.0.x.
- **For clients** the renderer can collect badge facts during verification.

Replays reuse their own canonical snapshots for computer checks. Badge processing
skips the turn history used for interactive replay.

## 3.0.4 (2026-12-12)

- **Throws** remain the same. Every golden hash holds.
- **Shares a match with** 3.0.x, with the same bot name negotiation as 3.0.3.
- **For clients** the paired snapshot and hash call is optional. Check
  `engineVersion.features` for `"snapshotWithHash"`.

The engine now bounds JSON decoding, excludes resignations from Played for both
seats and returns raised kubbs in the selected view consistently. A single call
can return a canonical save, its byte length and its hash. Projection, opening
throws and recording assembly each have their own module. The sliced test runner
rejects incomplete selections and checks the matches each worker actually ran.

## 3.0.3 (2026-12-10)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 3.0.x. 3.0.0 to 3.0.2 refuse a bot name, so the lineup gives
  one only when every member announces `"botNames"` in `me.features`; else a generated
  name from the seat, which they take.
- **For clients**: announce `"botNames"` (`pitch.announce` adds it); add a seat with no
  seed or name; pass every member and the pitch's engine to `lineup`; the pitch server
  takes bot names where they belong to a computer, deployed before or with the first
  3.0.3 client; docs/CLIENTS.md "3.0.3".

Bot names (Jamie, 2026-12-10): bots are named by their level, "Beginner Bot", "Club Bot",
"Pro Bot", numbered when a side has several ("Club Bot 2"), with no more rolled player
names for a computer seat (docs/NAMES.md section 15).

- **`core/botnames`**: the 18 names; `names.botName { level, n? }` and `names.botRules {}`
  for clients and ports; `names.valid` says `bot`; feature `"botNames"`.
- **The pitch**: `addComputer` keeps no name (its `seed` is no longer needed) unless given a
  generated one; `lineup` names a seat with none by its level, in throwing order, so
  re-levelling, moving or removing a seat renames it, when every member announces
  `"botNames"` in `me.features` (`announce` adds it to its fields and, on 3.0, writes
  `engine` as "3.0.3+engines"; a `features` is believed only while `engine` names 3.0.3 or
  later, so an older client's rejoin cannot leave one behind); otherwise a generated
  name rolled from the seat's number, the same on every client and unique on the pitch;
  with `engine` before 3.0 it names such a seat "Computer", as before. `lobbyOf` drops a stored bot name (the lineup gives
  it). A seat from before 3.0.3 keeps its generated name.
- **The check**: `names.check`, the strict `restore` and `replayLoad` take a bot name only
  where the name belongs to a computer (a seat's record, a header entry with `cpu` or a
  seat id, a snapshot's or setup's computer player, a side the computer plays whole) and
  mark it `bot`. A person's name, a member's and the host's team names refuse it, as typed
  names with "bot" in them are refused already.
- **Unchanged, for the hashes**: `newMatch` still rolls a name for a computer player given
  none and names a side the computer plays whole "Computer"; the pitch's `matchOptions`
  still names an empty side "Computer" (its frozen vectors). A client may name its solo
  computer side with `names.botName`.

## 3.0.2 (2026-12-10)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 3.0.x. A 3.0.0 or 3.0.1 engine keeps a pitch's tag as an
  unknown key; every client of 3.0 takes 3.0.2 to show it.
- **For clients**: check a tag with `names.tag`; the pitch server writes a pitch's tag with
  `setPitch`, clients read it with `pitchOf`; docs/CLIENTS.md "3.0.2".

Tags (Jamie, 2026-12-10): names can be changed and are not unique, so players and pitches
(and, since, games) carry a tag that never changes and no two share: "#" and 8 characters,
from one pool the api keeps (docs/NAMES.md section 14). The engine never makes a tag.

- **`core/tags`**: the form, "#" and 8 characters of `23456789ABCDEFGHJKMNPQRSTVWXYZ`.
- **`names.tag { text }`** -> `{ ok, tag }`: with or without the "#", any case; `tag` the one
  form. **`names.tagRules {}`** -> `{ prefix, alphabet, length }` for a port.
- **A pitch's tag**: `pitch.setPitch` takes `tag` and writes it to the new top-level
  `pitchTag`, once (a bad one is dropped, a second ignored); `pitch.pitchOf` returns `tag`;
  `PITCH_FIELDS` names it. `setOptions` never writes it. Engine 1.13.10's own reducers keep
  it (tests/lua/pitch/test_pitch_tags.lua, against a verbatim copy in
  tests/fixtures/lobby-1.13.10).
- **A player's tag** is in the signed card, not the document: `lineup` never copies it, so
  no match or hash carries it.

## 3.0.1 (2026-12-10)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 3.0.x. A 3.0.0 engine refuses a typed name, so every client of
  3.0 takes 3.0.1 (none has shipped 3.0.0).
- **For clients**: a signed-in player's name and a pitch's name may be typed; check them
  with `names.typed`, send an older engine's pitch `names.fallback`'s name; docs/CLIENTS.md
  "3.0.1".

Typed names (Jamie, 2026-12-10): in 3.0 a signed-in player types their own name and the name
of each pitch they make. The api judges the words (fixed rules and Claude Haiku) and vouches
for them; the engine checks the shape (docs/NAMES.md section 13).

- **`core/typednames`**: 3 to 24 characters of Latin letters (accents included), digits,
  space and `' - . &`, in the clean form (one space between words, trimmed, plain
  apostrophes and hyphens), at least one letter, at most 4 digits, punctuation only between
  letters or digits (a full stop may end it), no `@`, no link, never one of the engine's own
  names, a bot's word, a staff word, the game's name, a house pitch's name (for a pitch) or
  a name the generators never make.
- **`names.typed { kind, text }`** (kind `player` or `pitch`) -> `{ ok, text, why,
  generated }`: the clean form and its check. **`names.typedRules {}`**: the same rules as
  data for a port (the api, the pitch server).
- **The checks take a typed name** where a player's name is shown (`names.check`, the
  strict `restore` and `replayLoad`, each name in the report marked `typed`) and where a
  pitch's is (`pitch.checkName`'s new `typed`, `setPitch`, `pitchOf`). A team's name and a
  bot's stay generated.
- **`names.fallback`** gives a typed player's name a classic generated one and (kind
  `pitch`, with an optional `scene`) a typed pitch's a made pitch name, the same on every
  client, for a pitch on 1.13 or 2.1; its result gains `typed`.
- **A member's name keeps 24 UTF-16 units** (`NAME_MAX`, 16 before), a typed name's
  longest (docs/PITCH.md, difference 15).

## 3.0.0 (2026-12-10)

- **Throws**: the same play. Every golden hash moved only because a match carries its
  engine's major.minor; with 2.1.2's version every hash holds as recorded.
- **Shares a match with**: 3.0.x. Not with 2.1 or 1.13: the web carries both beside it for
  overlap, 1.13 for the App Store's 2.0 apps.
- **For clients**: the pitch's scene, who can join and its name come from `setPitch`, not
  `setOptions` or `setAccess`; docs/CLIENTS.md "3.0.0".

The engine of app 3.0, the social release (Jamie, 2026-12-10: 2.1.2 becomes 3.0). Its nouns
are players, pitches and games: a pitch's scene, mode and PIN are set when it is made and
never change; a game's options are the host's, set before each START.

- **The pitch and the game** (docs/PITCH.md): `pitch.setPitch { doc, pitch = { scene?,
  open?, name? } }` writes the pitch's fields, `pitch.pitchOf { doc }` reads them, and
  `constants` names them (`PITCH_FIELDS`, with where the document keeps each) and the
  game's (`GAME_OPTIONS`). Feature `pitchFixed`.
- **`setOptions` takes no scene.** A document's scene is kept as it stands; surface, set
  and wind still follow it.
- **The document's shape is unchanged.** The scene stays in `settings.scene`, who can join
  in `open` and the name in `pitchName`, where engine 1.13 reads them; unknown top-level
  keys survive as before. `setAccess` stays for a 2.0 host's switch.

## 2.1.2 (2026-12-09)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 2.1.x. Not with 1.13, kept for the App Store's 2.0 apps.
- **For clients**: the api sorts a player's records oldest first before `badges.count`;
  `winStreak` replaces `bestOfFive` in the badge list; docs/CLIENTS.md "2.1.2".

The engine of app 2.1.2, with the same number (Jamie, 2026-12-09: "Lets use 2.1.2 to get the
game and engine in sync"). Win streak (3, 5 and 10 wins in a row) takes Best of five's
place, as the apps drop the Games setting (Jamie, 2026-12-09: "Remove the games setting,
replace it with win streaks"). Best of five's counts are not carried over: 2.1 never
reached the App Store.

## 2.1.1 (2026-12-09)

- **Throws**: the same. Every golden hash holds; the two Kid matches (m18, m19) are retired
  with Kid mode (docs/VERSIONING.md), the one removal the golden rule allows.
- **Shares a match with**: 2.1.x. Not with 1.13, which keeps its Kid level for the App
  Store's 2.0 apps.
- **For clients**: take Kid mode off home and stop reading `need.kid` and `kidY`; a kept
  2.1.0 Kid match is refused by `restore`; docs/CLIENTS.md "2.1.1".

Kid mode leaves the engine (Jamie, 2026-12-09: "remove kid mode from throwing wood
entirely"; docs/notes/kid-mode.md "Removed (2.1.1)"). No other play changes.

- **Gone:** the Kid rules (three base kubbs, the Kid line, the early king stood back up,
  the fair spot, helicopters counted), the Kid meter, the Kid computer, `new { mode =
  "kid" }`, `newMatch`'s `rules`, `need.kid`, `kidY` on the setup, aim, minimap and
  `wood.field`, the Kid rulings and short words, the notation's Kid header and the badge
  facts' `kid`. `computer: "kid"` now plays at club, as any level the engine does not know.
- **Refused cleanly:** a Kid match a 2.1.0 client kept (`restore`), and Kid's door, with a
  sentence that says Kid mode was removed.
- **Kept:** a pitch document an older engine set to Kid still reads and starts as club;
  `wood.palette`'s Kid line cones stay through 2.1.x so a served look agrees with 2.1.0.
- **Tools:** the strength gate's child pair, the Gym's `--rules kid`, `make games-kid` and
  the probes' `kid` level are gone; the Playdate loses Kid from its COMPUTER row when it
  next syncs.

## 2.1.0 (2026-12-09)

- **Throws**: the same play. Every golden hash moved at the start only because a match
  carries its engine's major.minor; with 1.13.13's version every hash holds as recorded.
- **Shares a match with**: 2.1.x. Not with 1.13: a client keeps 1.13 beside it for the
  App Store's 2.0 apps (docs/VERSIONING.md "Versions follow the release").
- **For clients**: offer Kid mode from the home menu, not the level row; the new name,
  pitch-name and badge doors are there to use; docs/CLIENTS.md "2.1.0".

The engine of app 2.1, the social release (Jamie, 2026-12-08). Tagged ahead of the apps so
the web builds the 2.1 screens on it first (Jamie, 2026-12-09); later fixes are 2.1.x.

- **Badges** (docs/BADGES.md): `badges.facts` rebuilds a finished match and gives each
  seat's facts (field kubbs per throw, baseline kubbs, the king, clean turns, comebacks,
  the result, the bots' levels, the date and its season); `badges.count`, `badges.diff`,
  `badges.list` and `badges.adornment` turn stored facts into badges at Beginner, Club and
  Pro and the king's adornment step. `badges.season` is the first-Monday season rule. Bots
  and Kid matches earn nothing; a match on a device earns Throws and Matches only.
- **Names** (docs/NAMES.md): 45 new words in five themes, reached through the name
  builder's reels (`names.parts`, `names.spin`, `names.themes`). The classic lists are
  unchanged, so `names.roll` and every seeded match name as before. `names.fallback` gives
  a name a 1.13 engine accepts. `names.bot` draws a house pitch's bots from the pitch,
  match and seat.
- **Pitch names** (`core/pitchnames`, docs/PITCH.md): a name from each scene's own two
  word lists (`pitch.name`, `pitch.checkName`, `pitch.houseNames`).
- **Kid mode is its own game** (docs/notes/kid-mode.md): the Computer row is Beginner,
  Club and Pro; a 2.1 pitch never plays a Kid match (`setOptions` refuses `kid`, an older
  document's Kid reads as Club, `rebuild` refuses a Kid start); `new { mode = "kid" }`
  starts the Kid match on a device, and `need.kid` tells a client to record, share and
  count nothing.

## 1.13.13 (2026-12-08)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: no integration changes; the web draws the new keys; docs/CLIENTS.md
  "1.13.13".

More of how each scene looks is in the served look: the web's own colours, at the values it
draws them with, so recolouring them needs no release. Each scene's palette gains the sky's
gradient, the Kid line's cones, Camping's glowing king and moonlit batons, Techno's team
lights and batons, and the scenery round the pitch (Park's trees and kite, Beach's sea and
umbrellas, Camping's moon, stars and woods, Techno's sparks and arena, Snow's banks and
pines, Tournament's neighbours and tents). A list of colours in a look is served whole. A
served look must keep every field line readable on the pitch under it (3:1, Mars's kept
2.8:1, the rule the bundled palette has held since 1.13.8), or it is refused whole.

## 1.13.12 (2026-12-08)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: worth taking: the web serves the look, the Apple apps lay it over their
  bundled one (`look.apply`); docs/CLIENTS.md "1.13.12".

How the game looks can be served (Jamie, 2026-12-08: "judiciously move those static
definition items into data that we serve"): the scenes' colours and the pieces' paint (the
kubb sets, the bare wood, the crown, Camping's glow, Techno's light) as one document,
`look.doc`, which a host writes with `look.make` and a client lays over its bundled look with
`look.apply` (docs/SESSION.md "Look"). It is checked strictly: only the scenes, sets and keys
this engine has, colours as integers, alphas 0 to 1, the details and emblems the renderers
draw, and its hash; anything else and the whole look is refused and the look in force
stays. A served look recolours what exists: shapes, surfaces, the sets a scene offers and
everything a match reads stay the engine's, and golden matches under a recoloured look give
every hash. Feature `"servedLook"`.

## 1.13.11 (2026-12-08)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: worth taking: give the engine the web's served name words
  (`names.extend`); docs/CLIENTS.md "1.13.11".

Names from words added after a client shipped no longer refuse a match. Adding words is a
patch, so a web client on a newer patch could make a name an older App Store build refused
("This match has a name the game did not make"). A host can now give the engine a newer
release's `names.words` as data (`kubbCall("names.extend", { words })`, `namegen.extend`);
it is checked strictly (the same rules, shapes and defaults, every bundled word kept, letters
only, size limits, its hash) and ignored when it fails. Checks take the bundled and the
served words; new names are still drawn from the bundled words alone, so clients on one
release roll the same names (docs/NAMES.md "Words from the host"). Feature `"servedNames"`.

## 1.13.10 (2026-12-05)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: no integration changes.

Replay and rebuild share the code that starts a match from its saved options. The golden
tests also check each match's winner and turn count. The test runner validates its worker
count, the notation sync stages its files, and desktop probes share their Lua loader.

## 1.13.9 (2026-12-05)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: no integration changes.

The session dispatches independent API namespaces in one place, and snapshots and generated
names share the same byte-string hash function. Local tests and CI use the same suite lists.

## 1.13.8 (2026-12-05)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: a client that paints scenes from its own table takes the brighter Beach
  and Tournament lines and the shallower crown; the stake, the lines and the set names are
  there to read ([client checklist](docs/CLIENTS.md#1138)).

**1.13.8** (patch). The lines read on every scene (Jamie, 2026-12-05): Beach's are rope
brown on its sand (4.4:1; white was 1.4:1), and Tournament's grass and stripes are 8% deeper
so its white lines read at 3.1:1 on the stripes (were 2.6:1); a test holds every scene's lines
at 3:1 or better on its pitch (Mars keeps the web's 2.85:1). The king's carved crown is a
third shallower, `wood.crownCut` 0.073 (Jamie: "a bit too pointy"). The rest of what a 3D
client typed for itself is the engine's now (the Vision Pro's list): the stake's model
(`wood.piece` kind `stake`), the pitch's painted lines and stakes (`core/field`,
`wood.field`, the web's `lineSegments`), and the sets' order and names (`wood.sets`). Drawn
only: nothing in the physics reads them.

## 1.13.7 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: nothing must change. A client that keeps its own copy of a scene's
  colours reads them from `wood.palette` instead ([client checklist](docs/CLIENTS.md#1137)).

**1.13.7** (patch). The scenes' colours in the engine (Jamie, 2026-12-04, agreeing to fold
the scene colours in with the pieces): `core/palette.lua` holds what each of the nine scenes
paints, its ground (pitch, rough, specks, sky, haze, lines, and a scene's own: Tournament's
stripes, Camping's dark edge and glow, Techno's floor and grid), bare wood's and the stakes'
tones for a flat renderer, the ink and the king's marks. The values are the web's, as it drew
them on 2026-12-04. `kubbCall("wood.palette", { scene })` reads one scene's, with no scene all
of them. Data only: nothing in play reads it.

## 1.13.6 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: nothing must change. A 3D client that builds the king from `wood.piece`
  gets the carved crown ([client checklist](docs/CLIENTS.md#1136)).

**1.13.6** (patch). The king's crown, carved (Jamie, 2026-12-04: "is it possible to get the
crown of the king 3D correct?"). `wood.king` cuts two V grooves across the king's top each
way, 0.11 of its height deep (the web's drawn king), so the top is points at the corners,
the middle of each side and the centre, and each side's top edge runs point, notch, point,
notch, point. The crown is painted in its colour from the notches' bottom up, in place of
1.13.5's four gold squares. Drawn only: the engine plays the king as its flat-topped box,
which the points still reach.

## 1.13.5 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: nothing must change. A client that draws in 3D builds its pieces from
  `wood.piece` ([client checklist](docs/CLIENTS.md#1135)).

**1.13.5** (patch). The pieces as 3D models, in the engine (Jamie, 2026-12-04: "we should
assume there are other real 3D users in the future so the models themselves should be in
the engine"). The Vision Pro drew a kubb and the king as a box with each painted band a
second box laid over it and the crown as four more, so the bands stood proud with hard
seams and the king's top flickered; its batons were cut square. `core/wood` makes each
piece one block in the shape the engine plays (the 7 mm chamfer on the long edges, the
baton's 7 mm rounded rims), with its paint (a set's bands, the king's crown, Techno's and
Black & White's edge lines, the baton's rings) as flat areas on that one surface, behind
`kubbCall("wood.piece")` and `kubbCall("wood.sets")` (docs/SESSION.md "Wood"). The sets'
bands are the web's: NASA's lower bands, which the Apple apps had at other heights, are the
web's 0.87 to 0.97 and 0.66 to 0.72. Nothing in the physics reads it.

## 1.13.4 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: nothing must change. A client may now open live neighbours in the Court:
  `neighbours.open({ scene: "court", layout: "row", count: 2 })`
  ([client checklist](docs/CLIENTS.md#1134)).

**1.13.4** (patch). The Court's neighbours play inside their boards (Jamie, 2026-12-04: a
court either side, "both live just like in tournament... it has the feel of an indoor Kubb
court then"). A neighbour plays on the bare plane, and `world.new` adds a scene's fixtures
only with a pitch, so a Court neighbour's baton ran through its boards (seed 23: 248 frames
of bodies under a board's top outside it in 600 s). `session/neighbours.lua` now stands the
scene's fixtures on each neighbour's plane and never reports them as items or in a
recording. The Tournament has no fixtures, so its neighbours play as before (their pinned
events hash holds). Test: `test_neighbours.lua` "a Court neighbour's throws stay inside its
boards".

## 1.13.3 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: the web and the Apple apps sync and change nothing; the Playdate syncs
  for the timed throw's HOW TO THROW and the watch cameras ([client checklist](docs/CLIENTS.md#1133)).

**1.13.3** (patch). The Playdate's part of the milestone (Jamie, 2026-12-04: "Yes playdate
should get the same").

- **HOW TO THROW walks the timed throw** (`core/howto`): wind the crank back and the arm
  stays, press the D-pad (or A or B) to swing, press again on the solid mark. Eight steps as
  before (wind, wind-press-press, how far back is how far, when you press is the arc, the
  D-pad aims, walking, planning, done); the clock's words are gone, as the clock is from
  every client.
- **The watch cameras are in the core** (`core/watch.lua`, `tw.watch`), so the Playdate
  carries the TV camera for the computer's throws. `session/watch.lua` names it
  `tw.web.watch` as before; nothing the session does changed. The FNV seed is written in hex
  so a 32-bit integer Lua reads it as an integer.

## 1.13.2 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x.
- **For clients**: nothing must change. For the TV camera pass `watch: "tv"` to `setView`
  (not under Reduce Motion, not on the Vision Pro) ([client checklist](docs/CLIENTS.md#1132)).

**1.13.2** (patch). Watch cameras for the other side's throws (Jamie, 2026-12-04: the end
camera is "too far back ... a wide angle ... you really can't see the movement"; of the web's
trial, "TV is great! iPhone and TV for sure should get it"). `session/watch.lua`, behind
`setView`'s new `watch`: `near` (the viewer's end a step in, a 40 degree lens that follows),
`side` (a broadcast camera tracking along the sideline), `target` (low behind the kubbs,
looking back at the thrower) and `tv`, a director that picks a shot list for each throw from
its launch and cuts once, 0.22 s before the strike, so the slow motion plays on the second
angle. Built on the web first (web 1.31.0, `src/game/watch-cam.js`), number for number; the
track is sampled once a recording from `projectileAt` in the viewer's frame. Drawing only:
`tests/lua/session/test_watch.lua` plays a match with and without it and compares every
action and the snapshot.

## 1.13.1 (2026-12-04)

- **Throws**: the same. Every golden hash holds.
- **Shares a match with**: 1.13.x. A 1.13.0 client plays on a pitch with a series; it keeps
  the document's new keys as it finds them, sees each game as a match and its REMATCH
  counts no result.
- **For clients**: nothing must change. To offer best of and play again: pass `pitch: true`
  to `optionRows` in the lobby, pass the winner and `again` to `backToLobby`, show
  `seriesOf`, and start the next match when the document says `again`
  ([client checklist](docs/CLIENTS.md#1131)).

**1.13.1** (patch). Best of and play again on a shared pitch (Jamie, 2026-12-04).

- **Best of 3, 5 or 7.** A pitch's Games row (`optionRows(scene, true)`, `setOptions({
  games })`) sets a series; each game stays its own match with its own replay. The document
  keeps `series: { of, games: [{ n, win }] }`, written by `backToLobby(doc, n, win)`;
  `seriesOf(doc, win?)` gives the standing. The opening alternates (B opens the even games); a new series
  begins after a decided one; a change of team starts it afresh.
- **Play again, anyone's.** `backToLobby(doc, n, win, true)` writes `again: true`, which the
  host's client answers by starting the next match with the same teams; `startMatch` clears
  it.
- `pitch.features` names `series`; `constants` has `SERIES`. A document without either key
  reads and writes as before: every frozen vector holds.

## 1.13.0 (2026-12-02)

- **Throws**: changed, for a person's default aims only. Ten golden matches moved, each at a
  person's throw made with the aim the session offers (m13, m14, m17, m18, m20, m22, m23, m28,
  m29); every match the computer throws alone plays as it did, the computer's choices
  untouched. Every hash also names the new engine.
- **Shares a match with**: 1.13.x only. 1.13.0 neither loads, migrates nor replays a 1.12 or
  older match, save, pitch document or recording: the snapshot's engine tag refuses it.
- **For clients**: sync the tag, and show "the king is in the way" while `aim.kingInLine` is
  true (optional, additive; [client checklist](docs/CLIENTS.md#1130)).

**1.13.0** (minor). Default aims that keep the king out of the line. The iPhone QA of
2026-12-02 found a first-time player who only swung with the aim offered losing on the second
baton of the match, "KING TOO EARLY: GAME OVER": the kubb thrown in went where the circle
starts, on the middle just behind the king, and the next baton's circle started on that kubb,
the nearest target, with the stance straight behind it and the king in between.

- **Kubbs thrown in start to one side.** A person's circle starts 0.495 m from the middle,
  5.5 m out as before: the king's reach (0.245 m: its half width, a baton's half length and a
  5 cm margin) plus how far across its circle a person's kubb comes to rest at the 90th
  percentile (0.25 m, measured). The side is that of field kubbs already standing in the half,
  else away from Mars's rocks, else the right, and is kept for the turn so the kubbs group.
- **A baton at a field kubb is offered a line clear of the king.** The circle starts on the
  nearest field kubb whose line can keep the king out of it, and a stance not set moves along
  the line to the nearest spot that does it when straight behind does not (`throw.autoStance`;
  still a stance not set, which follows the circle). Only when no field kubb can be reached
  clear does the circle start on the nearest, as before, with `need.setup.kingInLine` true.
  A base kubb's line is not held to it (its high arc passes over the king). Nothing a person
  sets is moved; the computer, the throw to go and practice are as before.
- **Two optional fields.** `need.setup.kingInLine`: the aim offered could not keep the king
  out of the line. `aim.kingInLine`: the line as aimed now passes within the king's reach on
  its way to a field kubb. Both absent otherwise.
- **The live check** takes a stance not set at either spot, straight behind the target or
  `throw.autoStance`'s (a 1.12 check would refuse the second; the minors share no match).

The scripted new player (`tools/kingtrap.lua`: a person against club who only swings at the
middle of the power band with the aim offered, every scene, 20 seeds, three turns a side;
docs/notes/throw.md "The king out of the line (1.13.0)"): early kings 26 of 180 matches → 0,
batons at field kubbs offered a line through the king 333 of 435 → 0 of 500, kubbs thrown in
that came to rest in 671 of 671 → 717 of 717; by the Kid rules (where an early king is stood
back up) 9 kings felled → 0. The reply case of `tools/openingking.mjs` on Park: 6 of 64
early losses → 0. The Gym's figures are 1.12.0's to the game (its person takes the
computer's aim): the recorded people against club 37.4%, a newcomer against beginner 71.7%,
a child against the Kid computer 92.5%; the strength gate holds. Nothing was retuned.

## 1.12.0 (2026-12-02)

- **Throws**: changed. Every golden match moved but the record-mode game (34 matches,
  1,287 actions): the web's and the iPhone's inkasts are aimed by new tables, and the
  computer's baton to go throws with the computer's current hand.
- **Shares a match with**: 1.12.x only. 1.12.0 neither loads, migrates nor replays a 1.11
  or older match, save, pitch document or recording: the snapshot's engine tag refuses it.
- **For clients**: sync the tag; no client code change. No session or pitch call, field,
  option row, `ground` answer or snapshot format changed from 1.11
  ([client checklist](docs/CLIENTS.md#1120)).

**1.12.0** (minor). Two QA fixes of 2026-12-02, released together (the owner, 2026-12-02: "I
would be fine getting engine 1.12 out there into the builds just to have everything on the
same level"), and the replay refusal that `main` carried as 1.11.1, which was never tagged:
there is no 1.11.1.

- **The inkast's aim matches what a spun drill does.** The measured aim tables
  (`tune/drillaim.lua`, the web's and the iPhone's plan) averaged each spin with its mirror
  image and gave the roll the spin's sign, but the solver is not exactly mirror-symmetric: a
  spun drill and its mirror image rest a mean 3 to 8 cm apart from mirrored, so every clean
  right-spun drill rested 6 to 12 cm left of its mark on grass (8 to 15 on the Court). Mars's
  table, at 12 launches a cell against a metre of scatter, was mostly noise and aimed a one-
  or two-tap drill 50 to 60 cm aside. The tables are now `signed` (each spin measured that way
  round, `drill.slideFor`'s `spinKey`) and measured from 48 launches a cell
  (`tools/courtaim.lua --per=48`; Mars with `--deadline-ok`). No rule was added: the aim
  allowance is what the launches measured. Held out (the clean person's drill at the default
  arc, 3.7 to 8 m, 261 throws a scene and spin), the largest mean sideways miss of any spin
  falls from 11.6 to 3.5 cm on Park, 12.3 to 4.8 on the Tournament, 8.8 to 1.6 on Snow, 10.1
  to 3.4 on Techno, 3.5 to 1.4 on Beach and 15.4 to 7.1 on the Court (its no-spin drill; every
  spun one within 6 cm), and 53.4 to 10.0 cm on Mars (standard error 3 to 6):
  docs/notes/scenes.md "Aiming on Beach, Snow and Techno". On Mars the computer's inkasts
  out of bounds fall from 34.1% to 17.0% at club (1,097 of 3,214, then 437 of 2,576) and from
  35.2% to 20.0% at pro (1,437 of 4,088, then 670 of 3,357), 40 seeded matches each, the same
  seeds; still several times the Earth scenes' 2 to 4%, which is left for its own look. The
  core's own tables (the Playdate's) and the physics are unchanged (`tools/physdump.lua`
  bit-identical). Two seed-dependent session tests took new seeds (`test_namecheck` 14 → 15,
  `test_neighbours`' crowded corner 136/143 → 78/101), and `test_analog`'s "the same aim for a
  spin either way" allows 0.25 m/s for a signed table (measured 0.06).
- **The computer's baton to go throws with its current hand.** `togo.cpuThrow` kept the hand
  from before 1.7.0: the core's `swingScale` (beginner 2.2, club 1.5) and the swing's shake as
  its sideways tilt, which 1.7.0 took out of every other computer baton because it threw
  helicopters. A beginner computer's baton to go was a helicopter 35.9% of the time (1,000
  batons on grass, the web's pieces; kid 3.4%, club 1.8%, pro 0.7%). It now takes the hand
  `autothrow.choose` uses (`autothrow.batonHand`: `tune.apart`'s swing scale, nerves and
  tumble, and `autothrow.handTilt`), switched with it by `autothrow.tune.tiltApart`: 0.8% at
  beginner (kid 2.5%, club 0.7%, pro 0%). With the steadier tilt the beginner's longer batons
  reached the king more often (1.8% toppled it at the old aim 1.25 m short, against 0.4%), so
  the beginner computer aims 1.8 m short of the king (`togo.tune.short`), the nearest of the
  aims tried (1.3, 1.35, 1.4, 1.6 and 1.8 m) at which it topples the king no more often than a
  newcomer (`tests/lua/session/test_togo.lua`): 0.1% of 1,000, median rest 1.41 m from the
  king (0.85 m before, when a third of its batons were helicopters). `cpu.lua`'s lane estimate
  for `field.line` reads the same hand; pro, the only level that plays it, has scale 1 either
  way. Measured with the QA probes of 2026-12-02 (`togoprobe.lua`, `linehit.lua`). This
  changes the Playdate's computer too (its core plays the hand with the tilt apart).
- **`replayLoad` refuses a replay that names another engine's match.** 1.10.0 and 1.11.0 said
  they neither load nor replay an older minor's recording, and a replay's `start` form was
  refused by its snapshot's engine tag, but the `setup` form (the options, the first hash and
  the log) never read the replay's `engine` field (`pitch.replayOf`'s major.minor), so a
  1.10 replay played every action on 1.11's physics, marked only `differs`. It is now refused
  before anything is set out, with the same words as a snapshot's refusal; a replay that names
  no engine plays as before. Comments in session/throw.lua that still spoke of the ground's
  height are brought up to 1.11.0. A client that loads a kept replay should still check its
  `engine` first and say it was made on an older version, as the web does.

The Gym (docs/notes/gym.md "1.12.0"), 1.11.0 → 1.12.0, 300 seeds both ways round on grass: the
recorded people against club 39.3% → 37.4% (inside the owner's 37 to 43), a newcomer against
beginner 69.7% → 71.7%, a child against the Kid computer 93.5% → 92.5%, each inside both
intervals. The strength gate holds on both sets of pieces (club and pro 100%; the child 97.5%
→ 93.8% on the faithful pieces, 88.8% on the core's, floor 65%). Nothing was retuned.

## 1.11.0 (2026-12-02)

- **Throws**: changed. Every golden match moved but the record-mode game (34 matches,
  1,172 actions), Court and Techno included: on the pitch a box now sleeps only when its
  ground contacts carry it, and a kubb or the king stands plumb.
- **Shares a match with**: 1.11.x only. 1.11.0 neither loads, migrates nor replays a
  1.10 or older match, save, pitch document or recording: the snapshot's engine tag
  refuses it.
- **For clients**: sync the tag; nothing else must change. `ground` answers as in 1.10
  with `flat = true` and every height and slope 0, and a client may delete its height mesh
  ([client checklist](docs/CLIENTS.md#1110)).

Every pitch is flat. Two studies measured the seeded ground shape: at its size it moved a
drilled kubb no more than a 0.1% change in release speed does, players could not see it, and
even a deliberately tilted lattice shifted the mean rest point 4 to 9 cm against about 65 cm
of throw scatter. The owner had set the test and the way out in advance (Jamie, 2026-12-01:
"if your tests suggest the undulations in pitch isn't meaningful you can drop it and real
pitch will simply be the modeled surface characteristics."). From 1.11.0 Real Pitch is how
each surface treats wood (sand stops it, foam damps it, packed snow lets it slide, grass
grips), on the plane z = 0.

Gone: the fall, the relief and Camping's roots, the height field they were kept on, the
contact against it (`collide.groundField`), whole-box terrain support (core/terrainsupport),
`world.restZ`, and their tests and tools (`tools/terrainwitness.lua`). Kept: Mars's rocks
and the Court's boards and pins; each surface's contact and its constants, unchanged; and the
material's patches, which need no height: the grass's thicker and thinner turf and harder and
softer ground on Park, Camping, the Tournament and Black & White, Snow's icy and soft
patches, and Mars's regolith. Beach, Court and Techno are one material everywhere. On the
pitch the texture's hashed cells and bump tilt stay off, as since 1.8.0, and a box sleeps
only when its contacts carry it (1.8.0's test, kept: the plane's face tolerance would let a
kubb balanced beside its chamfer sleep on the edge). The Playdate's plane is unchanged
(`tools/physdump.lua` bit-identical).

The inkast aim tables for grass, sand, snow and regolith were measured again with
`tools/courtaim.lua`; every held-out check moved by a few centimetres
(docs/notes/scenes.md "Aiming on Beach, Snow and Techno"). The strength gate holds, and the
Gym's people against club read 39.3% (39.4% on 1.10.0), inside the owner's 37 to 43
(docs/notes/gym.md "1.11.0: the flat pitch"). A throw costs less a step: under wasmoon the
opening baton at a base kubb on Park (seed 77) takes 13.3 ms against 15.6 on 1.10.0 (490
steps to rest against 506), the opening king shot 10.4 ms against 14.9 (266 steps against
306); the first inkast travels 30 cm farther on the flat ground and takes 7.4 ms against 6.6
(517 steps against 425), 14.2 µs a step against 15.5.

## 1.10.0 (2026-12-01)

- **Throws**: changed. Every golden match moved but the record-mode game (34 matches,
  1,196 actions). Snow, Techno and Mars matches play as on 1.9.1; only the engine tag
  in their snapshots differs.
- **Shares a match with**: 1.10.x only. 1.10.0 neither loads, migrates nor replays a
  1.9 or older match, save, pitch document or recording: the snapshot's engine tag
  refuses it.
- **For clients**: sync the tag, stop using `groundDelta` and `groundRevision`, fetch
  `ground` once a match, show Foam for the Court and no surface choice for Black & White
  ([client checklist](docs/CLIENTS.md#1100)).

The ground does not change during a match (Jamie, 2026-12-01: "The undulations and
differences in the surface are much more meaningful than impacting of cubes or like
depressions as a result of footsteps."). A pitch is its seeded fall and relief,
Camping's roots, Mars's rocks and the Court's boards and pins, with each surface's own
contact. Gone: the depressions grass kept under each impact (1.8.0), the Beach trail of
footprints and its 2 cm grids (1.8.0), the Beach craters and rims (1.9.0), the snapshot's
`wear`, the views' `groundRevision`, the `groundDelta` call and its feature (1.9.1), and
the `beachsand` tune alias. The pitch at the last throw is the pitch at the first.

Beach is loose sand, the same everywhere: the same fall and relief, no packed and loose
patches, and its wind from any direction like every other scene (the onshore bearing is
gone). Kubbs keep resting on the whole face of the wood over its relief.

Black & White plays grass alone (a scene, its surface and its set are one unit). The
Playdate's Surface row now holds Grass alone; a kept choice of sand or snow reads back as
grass.

The Court's floor is a soft, low-rebound 25 mm EVA mat on the hard floor, the kind laid to
protect the pieces and the floor (surface `foam`, shown as Foam; `acrylic` is gone with no
alias). Its numbers, how they were derived and their sources are in docs/notes/scenes.md
"Court"; a box now has a rolling lever on it (`boxRoll`), as a baton has. From the same
releases, a drilled kubb's centre travels a median 0.91 m from first contact to rest (1.59 m
on the acrylic), a baton 0.57 m (1.45 m), and 86% of drilled kubbs rest in the far half (73%).

Court, Techno and now the Tournament are exactly flat: every height and slope is zero
(the owner: "tournament is the one that should be flat because it is a tournament field
that is manicured"). The Tournament's turf keeps its patches.

The inkast aim tables for grass, sand and foam were measured again with
`tools/courtaim.lua`. A throw costs less (fewer steps to rest; the first Park inkast of
seed 77 6.0 ms against 10.2) and a snapshot carries no ground state (a Park match's was a
fifth to a quarter `wear`): docs/notes/physics.md "The ground does not change during a
match".

## 1.9.1 (2026-12-01)

- **Throws**: unchanged. Retains 1.9.0’s 34 matches and 1,353 golden actions.
- **Shares a match with**: all 1.9.x releases.
- **For clients**: Feature-detect `groundDelta` to transfer only the terrain detail
  rectangles that changed since the preceding read. The complete `ground` API is unchanged.

## 1.9.0 (2026-11-30)

- **Throws**: changed. A slow box on terrain goes to sleep with its centre of
  mass over the contacts that support it. A kubb can rock over the edge
  between its broad face and its chamfer while a nearby vertex is still clear
  of the ground. Beach impacts leave permanent craters and raised rims.
  The Wasmoon corpus covers 34 matches and 1,353 actions.
- **Shares a match with**: 1.9.x.
- **For clients**: Sync the tagged engine. Web and iPhone use the same
  recording and pose APIs. Refresh Beach on a committed ground revision.
  Use the optional compact transfer when sending a long live match's head.
  See the [client checklist](docs/CLIENTS.md#190).

During a sliced computer turn, `need` and `view` keep showing the match as it
stood before the first throw until the turn completes. A throw report for an
opening round includes both batons’ final poses and the verdict.

Light and strong wind on Beach blow inland from the water beyond Team B’s
baseline. Gusts vary within that onshore direction, and a calm match stays
calm. A windy Beach match from both ends joins the replay corpus.

## 1.8.1 (2026-11-29)

- **Throws**: unchanged. The 33-match, 1,334-action corpus remains 1.8.0’s.
- **Shares a match with**: all 1.8.x releases.
- **For clients**: Web and iPhone can end a watched raise at the next throw’s
  actual pose. The settled entry carries its terrain-aware orientation and
  absolute centre height (`restZ`). This also covers punishment placements.
  The Playdate core and Pitchside’s record API are unchanged.

## 1.8.0 (2026-11-29)

- **Throws**: changed. Of the 29 reference matches in 1.7, only the scorekeeping
  match keeps its original action sequence and hashes. The corpus adds Camping,
  Court, Mars and a Beach footprint case. Throws use the measured human release,
  slopes of the interpolated pitch, refined support around Beach footprints and
  persistent depressions on grass. Inkast aim uses measured resting positions.
- **Shares a match with**: 1.8.x only. Not 1.7.
- **For clients**: Sync `v1.8.0` and carry 1.7 beside it. The web and the
  iPhone must draw the pitch (`ground()`, feature `"ground"`) and pass a person's throw action
  through as the engine makes it (the new `swing.cant`); the recording's `result.arrival` is
  new and optional to show. The Playdate uses the tagged core and Pitchside retains its
  record API ([client checklist](docs/CLIENTS.md#180)). On a committed view’s `groundRevision` change,
  refresh the pitch for the next aim. Keep the release-time field throughout playback.
  Worn grass uses the same local detail grids as the Beach trail.

Camping gains low, seeded ridges over buried roots in the forest floor.
Beach gains a short seeded trail of shallow footprints with deeper heel impressions.
They are part of the terrain that pieces contact. The ground call includes finer
samples around each print for drawing.
Court adds a flat acrylic floor, six fixed pins and low perimeter boards. Mars adds
scene-specific gravity (3.71 m/s²), vacuum flight, loose dust over crust and five
seeded rocks that obstruct both moving and raised pieces. Both scenes have still air.
The catalogue supplies the three rows of the scene picker and the pitch supplies the
dimensions of its fixed obstacles.

A person's release now uses the measured swing for both projectiles, including in Kid
mode. Drilled kubbs keep the nose angle and angular velocity that the hand gave them.
Beach, Snow and Techno now use each surface’s measured inkast travel in the web and
iPhone aim. The Beginner computer varies its baton swing a little more on these pitches. On grass, the recorded newcomer scored 68% across 600 games, up from 59%. Minnesota is now Snow (`snow`), with the
same Minnesota set. A retired scene id is refused when starting or restoring a game.

**The pitch is a place, and the ground decides how a kubb lands** (on for the web and the
iPhone through tune/faithful.lua; the core's defaults, the Playdate's, are unchanged).
- **One pitch a match** (core/ground; docs/notes/physics.md "The pitch", docs/SESSION.md "The
  pitch"): a height field from the match's seed (`mix(seed, 21, 0)`), a fall across the pitch
  and smooth bumps, that every piece stands on and meets along the ground's own normal; and
  smooth patches of harder and softer ground (and thicker and thinner turf) that set each
  contact's friction, bounce and yield. The scene sets the shape (Tournament nearly flat and
  even, Park lumpier, Camping rough, Beach and Minnesota their own, Techno flat and the same
  everywhere); the surface its material. The same for both sides, every client, restore,
  replay and rebuild. It replaces, where it is on, the texture's per-throw hashed cells, the
  bump's one-step tilt and the seat's hashed lean.
- **No catch.** A drilled kubb that lands nose first and spinning is no longer stopped by rule
  (`world.tune.deadLanding = 0` on the web and the iPhone): it stops, skids, kicks or tumbles
  by its contact with the ground. Measured below: on rigid ground with the dig as it is, most
  carry on 20 to 40 cm (docs/notes/physics.md "The pitch", "What it did").
- **Drawable**: `ground({ step })` returns the pitch sampled on a grid (heights, slopes,
  hardness, thickness, integers), feature `"ground"`.
- The golden throw to go's tie (m22) plays on Techno's flat floor (`m22-grid-off-togo-tie`):
  on a pitch each side's baton meets its own ground and the same swing is no tie.
- Tools: `meterprobe`'s drill part gives the share that stopped within a kubb's length of its
  touch and the group's spread, and with the ground on spreads its throws over `--pitches` of a
  `--scene`'s pitches; the Gym plays each match on its own pitch.

**A person's own hand in how a baton flies** (docs/notes/throw.md "The arm's release"). The
owner: "everything is too perfect. Every baton rotates and lands perfect", and "stop making
rules about physics and object behavior. That needs to be driven by the math." On the web and
the iPhone a person's baton (the Easy, Standard and Hard meters, from `flight.tune.nearM`
out) now leaves a hinged hand, two links, in place of the square plan's chosen lean and turn:
the arm as the swing measured it, its angle at the stop leaning the baton (`plan.armTip`) and
its angular velocity, the launch speed over `armR`, turning it (`plan.armRate`); and the
wrist, the thrower's habitual technique chosen by the plan as the aim is (`plan.wristFor`:
neutral angle, and of the level arrivals the wrist's range allows, from a measured underarm
wrist speed, the one whose turn is nearest the owner's observed habit, `squareTurnsPerM`, as
1.7.0's square plan chose its turn). Nothing forgiven in the rotation, no draw: a
perfect swing arrives square, and a real swing's stop and arm show in the arrival. On a touch
stroke the swing plane's measured tilt (the finger's sideways path at the release) cants the
baton too, carried as the new action field `swing.cant`. The bars still forgive line, length
and loft as before. The check pins the lean, the turn and the tilt to the stop, the speed, the
re-solved plan's wrist and `swing.cant`. The recording says how the baton met the first piece
it touched (`result.arrival { att, turn }`). Off in the core's tables, so the Playdate, the Kid
meter and every computer throw as before (`tests/lua/test_coredefaults.lua`). Measured with
`tools/handprobe.lua` (new): a good swing's baton turns about one turn at 8 m and seven
tenths at 4 m and meets a kubb 0 to 6 degrees off level at 8 m and 0 to 15 at 4 m (0 to 2 and 0
to 5 before), no helicopters without a cant, kubbs felled at every range within a few points of
1.7.0's; a stroke about 28 degrees off its line helicopters. In the Gym (no finger paths, so no
cant) the recorded people score 34.7% against club (39.6% before, 600 seeds), a newcomer 63.1%
against beginner (62.2%), the child against the Kid computer 88.3% (unchanged). The levels are not retuned here: the owner decides.

## 1.7.0 (2026-11-28)

- **Throws**: changed: every golden hash moved (`make golden` at 1.7.0 for the computer's
  hand, and again for the faithful pieces; 29 matches, 1,162 actions).
- **Shares a match with**: 1.7.x only. Not 1.5.
- **For clients**: Sync `v1.7.0` and carry 1.5 beside it while builds on
  1.5 are out. The web and the iPhone must compute every throw in slices (the faithful
  pieces cost too much to compute whole at the release); the Playdate and Pitchside change
  nothing (docs/CLIENTS.md "1.7.0", "1.7.0: sliced throws", "1.7.0: the faithful pieces").

**1.7.0** (minor). The owner releases everything now in progress together as
1.7.0 ("Let's release everything on 1.7.0"), so the number 1.6 is not used: there is no
1.6.0. Three parts, in the order they landed: the computer's rare-helicopter hand, the
session's throw computed in slices (opt in, hash for hash the same: docs/SESSION.md "Sliced
throws"), and the faithful pieces for the web and the iPhone, which need the slices.
- **The computer's tilt apart from its shake, switched on at every level** (kid,
  beginner, club, pro; `autothrow.tune.tiltApart = 1` with the retuned hand in
  `tune.apart`; built switched off on 2026-11-28; docs/notes/computer-player.md "Rare
  helicopters"). A weaker level was made by scaling its swing's shake, and the shake tilted
  the baton sideways, so in 1.5 a third of beginner's batons and 40% of club's king shots
  were helicopters, an illegal throw (the owner: "Helicopters in general are very rare";
  the 150 scored games record none in 5,610 batons). Now the shake still pulls the line
  and roughens the length and the turn, and the tilt is the hand's own small draw, with a
  botched release now and then: on a lone target (`tools/heliprobe.lua --n 4000`) 2.0% of
  beginner's batons helicopter, 0.2% of club's, 0.1% of pro's and 2.4% of the Kid
  computer's, at the king as anywhere (1.5: 53.5% of beginner's king shots, 40.1% of
  club's).
  The retune (beginner swing scale 2.55, king scale 1, nerves x0.6; club swing 1.6, king
  1.15; kid and pro unchanged) keeps each level near its rows: the recorded people on the
  Standard meter win 41.1 in 100 against club (38.3 to 43.9, 600 seeds both ways round; the
  owner's figure is about 4 in 10, and on 1.5 they win 25.1), a newcomer 62.0 against
  beginner (58.4 to 65.6; 64.6 on 1.5; the owner's earlier figure was about 52, an open
  product question: docs/notes/gym.md "Rare helicopters"), a child 86.0 against the Kid
  computer (83.3 to 88.7; 85.8 on 1.5). A person's swing, every meter, `check.throw`'s bounds and a player's own tilt are
  untouched.
- **1.7.0 against 1.5.0**, each level against itself on 1.5's hand, 300 seeds both ways
  round, grass: beginner 62.7% (59.3 to 66.2: its batons are no longer thrown away), club
  35.8% (32.3 to 39.4: weaker, as the owner's 4 in 10 asks), pro 51.9% (47.9 to 55.9) and
  kid 51.7% (47.9 to 55.5, Kid rules): the same.
- **The faithful pieces, on the web and the iPhone** (tune/faithful.lua and
  tune/faithfulplan.lua, applied by the pointer tune and so by the touch tune;
  docs/notes/physics.md "1.7.0: switched on"). What a player will notice: the pieces behave
  like a weighed tournament set. Batons are heavier (320 g) with a flat end, kubbs heavier
  (460 g) with bevelled edges, and a standing kubb sits in the turf until it is really hit. A
  square, end-on hit into kubbs standing close together now passes the blow down the line,
  so a tight group or a column can go over together, where before the front kubb took the
  blow and the rest stood; a grazing touch tips a kubb less often. A clean throw still fells
  what it is aimed at from 1 to 8 m, and every meter feels as before (Easy, Standard, Hard
  and Kid, within a point or two). The computer is retuned on these pieces so each level
  stays where it was: the recorded people still win about 4 in 10 against club, a newcomer
  about 6 in 10 against beginner. A throw costs more to compute, which is why the web and the
  iPhone compute it in slices. **The Playdate keeps its cheaper pieces and its computer
  exactly as they were**: nothing under `core/` changed for this, and a Playdate match plays
  bit for bit as before.
  The hand on the real pieces (tune/faithfulplan.lua's `tune.hand`; the core keeps its own,
  the Playdate's): club swing scale 1.52 and king scale 1.12 (core 1.6, 1.15), beginner swing
  scale 2.45 (2.55), pro's nerves x0.85 (x1); kid unchanged. Measured in the Gym on the faithful
  pieces (300 seeds both ways round, grass; docs/notes/computer-player.md "The hand on the real
  pieces (1.7.0)"): the recorded people win 39.0 in 100 against club (36.3 to 41.7 over 600
  seeds; seed 1 alone 40.8; 50.5 with the core's numbers on these pieces), a newcomer 62.2 against beginner (58.4 to 66.0; 67.6),
  a child 88.3 against the Kid computer (85.7 to 91.0; 86.0 on the core's pieces). Against 1.5's
  hand on the same pieces: beginner 65.9%, club 41.0%, pro 56.2%, kid 44.7% (Kid rules). Pro's
  base kubbs from 8 m come into their range (40.3, 39 to 48) with its cleared turns (93.7).
  The strength gate, now run on both pieces, and the fuzz gate hold with no floor or ceiling
  moved. Cost under wasmoon: a struck pile of seven computed whole takes 304 ms (82 on the
  core's pieces); sliced at 4 ms a frame no session call in two computer matches took over
  6.0 ms, and the worst single physics step is about 10.6 ms (a struck column).
- Also in this part: every measuring tool and the Gym measure the web's pieces by default
  (`tools/pieces.lua`; `--core` the Playdate's); `names.check` allows a kubb lying on another
  piece (`pose.onTop`), which an honest match on these pieces writes; the neighbours' step
  budget is no longer passed by a pitch resumed after others spent it; the Gym's person no
  longer draws a backswing shorter than a swing can record.
- Measuring: the fuzz gate re-counted (sand's energy ceiling 9; docs/notes/physics-fuzz.md
  "1.7.0"); `tools/physfuzz.lua --set autothrow.tune.name=value`; the Gym's person makes its
  clean choice with the computer's tilt apart off, so its draws do not depend on the
  computer's hand.

## 1.5.0 (2026-11-28)

- **Throws**: changed: every golden hash moved (`make golden` at 1.5.0); the corpus grew
  to 29 matches.
- **Shares a match with**: 1.5.x only. Not 1.4.
- **For clients**: Sync `v1.5.0` and carry 1.4 beside it while builds on 1.4 are out. On a
  pitch, apply with `applyFrom`, rebuild instead of adopting (`pitch.decide`'s `verify`)
  and use the blind throw to go, each feature-detected; keep `launch.tip` on a throw
  action (docs/CLIENTS.md "1.5.0").

**1.5.0** (minor, 2026-11-28). What a seeded match does changes on purpose, so the golden hashes
move (`make golden` at 1.5.0) and **1.5 does not share a match with 1.4**: a client
carries 1.5 beside 1.4 while builds on 1.4 are out (docs/CLIENTS.md "1.5.0"). The real
pieces (weighed weights, the baton's flat end, bevels: docs/notes/physics.md "The real
pieces") are in the code switched off and are not part of 1.5.0.
- **field.king, switched on at every level** (kid, beginner, club, pro; `cpu.tune.king`;
  built switched off in 1.4.3; docs/reference/plays/field.md `field.king`): no baton at a
  field or base kubb on a line that passes within reach of the king or over a kubb of the
  thrower's own half; the stance moves along the throwing line, or to another kubb.
- **The square arrival, switched on per thrower** (docs/notes/throw.md "The square
  arrival"; `field.square`): the baton leaves the hand leaning as its release lets go of it
  and is planned to arrive level and end on. On for the club and pro computers and a
  person's Easy, Standard and Hard meters; off for the kid and beginner computers and the
  Kid meter. The switch is data in the level and meter tables (`square` in `plan.levels`
  and `plan.meters`, `plan.squareFor`), not one flag. A baton's throw action carries the
  lean as `launch.tip` (an added field; the engine sets it), and `check.throw` requires it
  exactly where the switch is on for that thrower and refuses it where it is off.
- **Choose's own random stream** (docs/notes/computer-player.md "Choose's own stream"):
  the inkast's coin no longer draws from the throw's stream (`plan.rng`'s `r.fork`,
  `cpu.tune.stream`), so a changed decision does not move later swings.
- **A shared match you do not have to trust** (docs/SESSION.md and docs/PITCH.md, "...
  you do not have to trust"; from a security review that proved, with probes, a throw and
  a resignation for the other team, any throw inside crash bounds, a forged computer
  throw, a forged finished match and an impossible board taken by `restore`, and a baton
  to go seen before the other side chose). Additive calls: `applyFrom` (who sent it, and
  with `check` the dial or the computer's own throw, refused before anything changes),
  `rebuild` (the match made again from its start and log under the same checks; out of
  step at the first refused action), `togoSeal` and the blind throw to go's two actions,
  `togoCommit` and `togoReveal` (SHA-256 commitments, `session/sha256.lua`), `reasons`,
  `pitch.features`, `pitch.decide`'s `verify` ("rebuild" for "adopt"), and
  `engineVersion`'s `name`, `match`, `snapshotVersion` and `features`. **The snapshot names
  its engine**: an added field, `engine: { name, match }` (the major.minor and never the
  patch, so patches stay hash-neutral), with the snapshot's version still 1, so the
  format is the one older engines read: a minor, by docs/VERSIONING.md "What each part means". Every `restore`
  holds its shape first (`session/shape.lua`), `strict` also refusing a top-level field
  the engine never writes, and a snapshot without the field (every one before 1.5) is
  refused with a why that says to restore it on the engine that made it. Every hash
  moves with the field, so `make golden` again at 1.5.0. The corpus grows to
  29 matches and 1173 actions (m28: a match applied again through `applyFrom` with the
  live check, then rebuilt; m29: the blind throw to go), and every throw and baton to go
  of every match is held to the live check as it is played (none refused). A new match's
  `togoBlind` is kept only when asked for, so other starts are as before but for the
  engine field.
- **Gates set again**: the choose fixture rewritten (243 of 480 setups changed); the fuzz
  gate's penetration on grass, sand and snow 17/19/13 -> 0/1/2 in 300, its ceilings
  tightened (docs/notes/physics-fuzz.md); the strength gate re-measured, floors unchanged
  (docs/notes/gym.md "The strength gate"); the golden corpus grown to 27 matches and 1127
  actions (the throw to go with a tie, raising in any order, cpuPlay, frame speed, both
  resignations, a field.king position, a record-mode game).
- **The Gym**, each level against itself with 1.4.2's settings (`cpu.tune.king.L=0`,
  `cpu.tune.stream.on=0`, and at club and pro `plan.levels.L.square=0`: the engine as
  v1.4.2 plays), 300 seeds each played both ways round, grass, turn limit 40; 1.5.0's paired
  score with its 95% interval:

  | level | 1.5.0's score | games won 1.5 / 1.4 / at the limit |
  | --- | --- | --- |
  | pro | 67.5% (64.0 to 71.0) | 405 / 195 / 0 |
  | club | 66.0% (62.4 to 69.6) | 370 / 178 / 52 |
  | beginner | 49.0% (45.6 to 52.4) | 224 / 236 / 140 |
  | kid (Kid rules) | 48.7% (45.3 to 52.1) | 292 / 308 / 0 |

  Each team's own rows, 1.5 / 1.4 (± the 95% half width): pro's field batons that missed
  7.9 / 14.6, took two 27.7 / 23.7, three or more 11.3 / 10.6, base kubbs from 8 m 40.5 /
  35.9, turns that cleared the field 90.5 / 84.3, batons to clear 3.36 / 3.51; club's
  missed 16.3 / 22.4, three or more 3.3 / 3.6, base kubbs from 8 m 24.8 / 22.6, cleared
  70.6 / 63.2, batons to clear 3.80 / 3.96.
- **Against real play** (`node tools/gym.mjs --throwers cpu --levels club,pro --n 300
  --seed 1`, the computer against itself, on v1.4.2's engine and on 1.5.0's; the target is
  docs/reference/play-levels.json's measured range). A team set to 1.4.2's settings gives
  v1.4.2's scorecard to the figure (40 matches, pro), so the versus above is 1.5.0 against
  v1.4.2.

  | level | row | 1.4.2 | 1.5.0 | target |
  | --- | --- | --- | --- | --- |
  | pro | field batons that took three or more | 10.6 | 12.2 | 12 to 18 |
  | pro | base kubbs from 8 m | 35.0 | 40.1 | 39 to 48 |
  | pro | turns that cleared the field | 84.5 | 90.9 | 87 to 94 |
  | pro | batons to clear, when cleared | 3.47 | 3.33 | |
  | pro | field batons that missed | 14.2 | 7.8 | 12 to 19 |
  | pro | ... took two | 22.7 | 27.4 | 17 to 23 |
  | pro | turns a game | 10.8 | 9.0 | 6 to 10 |
  | club | field batons that took three or more | 3.4 | 3.6 | 3 to 7 |
  | club | base kubbs from 8 m | 23.6 | 26.8 | 19 to 27 |
  | club | turns that cleared the field | 66.3 | 66.3 | 68 to 80 |
  | club | batons to clear, when cleared | 3.87 | 3.95 | |
  | club | field batons that missed | 21.8 | 16.2 | 30 to 40 |
  | club | turns a game | 18.7 | 19.3 | 8 to 14 |

  Pro's three or more, base kubbs from 8 m, cleared turns and game length all enter their
  ranges; its misses fall under theirs and its doubles go further over. Club's rows that
  were in range stay in; its cleared turns stay just under, and its misses, already under,
  fall further: the club computer misses less than club players do.

## 1.4.2 (2026-11-28)

- **Throws**: same: no golden hash moved (`make golden-check` passes on the 1.3.0 corpus).
- **Shares a match with**: 1.4.0 and 1.4.1.
- **For clients**: Sync `v1.4.2`; nothing to change for a client that sends what it sends
  today (docs/CLIENTS.md "1.4.2").

**1.4.2** (patch). The session and the pitch refuse what another client should never
send, and the test suite gains three gates (2026-11-28, from a review of the engine and a
security review). No call, argument, field or hash changes for an honest client (`make
golden-check` passes on the 1.3.0 corpus), so 1.4.2 shares a match with 1.4.1 and 1.4.0.
- **An action is checked before anything changes.** A throw's and a baton to go's
  numbers must be finite and inside plain bounds (`session.throwProblem`); every
  action's `at` goes through `stampOf`, a throw's and a resignation's too, and each
  field must be a whole number a clock can show; a resignation's `side` is `"A"`, `"B"`
  or absent. A refused action answers `ok = false` and leaves the snapshot and hash as
  they were. Before, a resignation with a malformed `at` left the session unable to
  answer any later call.
- **A baton to go keeps only typed fields** in each of its parts, so a field a client
  added cannot make every strict restore refuse the match.
- **Names in the pitch path**: `lobby.cleanName` treats invalid UTF-8 as empty and drops
  control, direction-override and zero-width characters (docs/PITCH.md).
- **Game-file headers** go through `notation.cleanName`: a crafted save cannot write a
  second header line.
- **A replay's log** is refused over 10,000 actions and stops at turn 2,001.
- **Gates in `make test`**: `make golden` refuses, and the check fails, when a hash
  moves without a higher major.minor (`tests/golden/rule.mjs`); a fixed-seed strength
  gate holds club over beginner, pro over club and a child over the Kid computer
  (`tests/node/strength.test.mjs`); a fixed-seed physics fuzz holds a ceiling per check
  and surface (`make fuzz-check`, docs/notes/physics-fuzz.md).

## 1.4.1 (2026-11-27)

- **Throws**: same: no golden hash moved (the 1.4.0 corpus passes); view only.
- **Shares a match with**: 1.4.0 and 1.4.2.
- **For clients**: Sync `v1.4.1`. Under Reduce Motion hold a recording's first-frame
  camera (docs/CLIENTS.md "1.4.1").

**1.4.1** (patch). The cameras of a view from one side, from the owner's TestFlight
notes on build 284 (2026-11-27). View only: no call, argument, field, snapshot, action
or hash changes (`make golden-check` passes on the 1.4.0 corpus), so 1.4.1 and 1.4.0
share a match.
- **The other side's throw, from a person on the baseline** ("our view should be from
  the baseline. Now we are far far behind the baseline and almost floating up in the
  air"): the end camera (`camera.tune["end"]`, kind `"end"`) is a person's eyes, 1.6 m
  up and 1.2 m behind the middle of the viewer's baseline, where it was 3.2 m back and
  3 m up (2 m back and 5 m up on a tall box; `.tall` is gone). It turns toward what it
  keeps, and its fit no longer keeps the viewer's own baseline, which is under its
  feet; two ground points a metre in front of it are kept instead (`keep`). A spot
  behind the baseline is kept as one on it (`nearY`).
- **Watching the throw** ("when the computer throws we should be 'watching' the throw,
  so our view isn't totally static"): `showAt` of the other side's recording fits the
  end camera once to the whole throw (where it was thrown from, its flight, where it
  landed and came to rest), then turns it toward the projectile, part of the way
  (`follow`, eased in over `ease` s), with the same eyes, lens and principal point
  (`camera.endFollow`). At t = 0 it is the fitted camera: a client that wants one
  camera for the whole throw (Reduce Motion) holds `showAt { t = 0 }`'s.
- **A raise you can see** ("This POV doesn't work for raising the Kubbs"): the raise
  need's `camera` (kind `"raise"`, `camera.tune.raise`) stands over the lying group
  from the raiser's side and keeps only the lying kubbs and their ends, with at least
  `half` m of ground round them. It kept the whole near baseline and the king before,
  which gave every raise the same far, wide lens: on a 402 x 874 phone a lying kubb
  just short of the middle line was about 5 pt tall and is now about 23 pt tall
  (about 40 pt long).
- **The other side's raise and the throw to go** keep the end camera, from the new
  eyes; their fits leave out the viewer's baseline too.
- **For clients**: take the tag. A client that holds one camera for a recording under
  Reduce Motion holds the first frame's (docs/CLIENTS.md "1.4.1").

## 1.4.0 (2026-11-26)

- **Throws**: same: no golden hash moved; a match that uses none of the four additions
  plays as on 1.3.
- **Shares a match with**: 1.4.1 and 1.4.2. Not 1.3.
- **For clients**: Nothing must change: the throw to go, raising in any order, a view from
  one side and the computer's turn fast are opt in (docs/CLIENTS.md "1.4.0").

**1.4.0** (minor). Four additions, every one opt in. A match that uses none of them
plays and hashes exactly as on 1.3 (`make golden-check` passes with the corpus
untouched).
- **Raise in any order**: the raise need lists every lying kubb (`lying`, each with its
  own choices, ends and default; recomputed after each raise). It also carries one
  camera for the whole raise at the raiser's end (`camera`, kind `"raise"`), the
  raising side's `players`, and `frame`. The action `{ type: "raise", kubb, which }`
  raises any of them. A stale raise (a team-mate raised that kubb first) is refused
  cleanly with the match unchanged. `{ type: "raise", choice }` is as before. Core:
  `Game:lyingKubbs`, `raiseOptions`, `canRaise`, `raiseKubb`, and `need().lying`
  (docs/notes/rules-engine.md "Raising in any order").
- **The throw to go**: `newMatch { togo: true }`, or the pitch setting `togo: "on"`
  with the MATCH_OPTIONS row "Throw to go". Each team throws one baton from its
  baseline at the king before turn 1. The closer baton that leaves the king standing
  wins first throw. A team that topples the king loses. Both toppled, or a tie to the
  millimetre, means throw again. The two batons are blind and simultaneous, and one
  recording shows both. The computer's baton is made by every engine from the seed
  (purpose 5). The phase is in the snapshot, `replay`, `checkThrow` (`type: "togo"`)
  and `checkStart`. The game file adds `[Engine:first "..."]`; `[First]` stays. Never
  in a Kid match or a match with no person. Off when absent: the product default (on)
  is the clients' to set (docs/SESSION.md "The throw to go", docs/PITCH.md "The throw
  to go", docs/notes/rules-engine.md "The throw to go").
- **A view from one side**: `setView { side, box? }`. Every output comes in that
  side's frame, and the other side's throws, inkast and raises come through a camera
  at the viewer's end (`camera.tune["end"]`, `.tall`, `camera.fromEnd`, `camera.fit`).
  A punishment kubb takes `frame` on its action and on `checkPunish`. View only
  (docs/SESSION.md "A view from one side").
- **The computer's turn, fast**: `frame { speed }` (1, 2 or 4; 1 to 8 taken) plays its
  think and swing faster without changing its throw. `cpuPlay { at?, recordings? }`
  plays every computer throw until a person is needed, with no frames; it equals a
  watched turn action for action and hash for hash. Solo only (docs/SESSION.md "The
  computer's turn, fast").
- **Playing together**: as every minor, a 1.4 match shares a pitch only with clients
  on 1.4, and a web on 1.4 carries 1.3 while an iPhone build on 1.3 is live. On a pitch
  whose engine is 1.3 (a player carries no 1.4), that match has no throw to go. A 1.3
  engine's reducers also drop `settings.togo` when they rewrite the document (they keep
  only the settings they know), so after a 1.3 client has joined, the setting reads
  off until a 1.4 host sets it again. A client may say so on its options card.
- **Tools**: `tools/togogames.lua` (in `make games`) plays matches with the throw to go
  to the end and gates their files.

## 1.3.0 (2026-11-26)

- **Throws**: changed: golden hashes moved (`make golden`); the computer's fixture
  rewritten.
- **Shares a match with**: No other release. Not 1.2.
- **For clients**: Nothing must change. A client may offer Easy, Standard and Hard per
  person (`throw`, `me.throw`) (docs/CLIENTS.md "1.3.0").

**1.3.0** (minor). The honest person's meter and a club a typical player can
beat (the owner, 2026-11-26: "no nerves for people, the release pulls batons and kubbs,
release bar 5 at 8 m", "Easy/Standard/Hard player levels as bar widths", "the computer
levels retuned so a typical player wins about 4 in 10 against club"; docs/notes/throw.md
"The honest meter (1.3.0)", "The bars' corners").
- **No nerves on a person's throw**: `nervesDeg`, `nervesLen`, `tumbleSd` 0 on the
  person's meters, so the same swing gives the same throw. The Kid meter and the
  computer's levels keep theirs.
- **The release bar** at 8 m is 5 degrees either side (was 7.5); the power bar is
  unchanged.
- **The release pulls inside its bar** (`edgeM` 0.035: 3.5 cm at the throw's distance
  at the bar's edge; past it `pullPerDeg` 0.25, was 0.15), and **a thrown kubb is
  pulled** too (`kubbPull` 0.15, inside a bar `kubbInGain` 0.3). The recorded hand now
  sits on club's row (69 / 50 / 29 at 4 / 6 / 8 m, was 76 / 62 / 44).
- **Every swing inside both bars fells a lone kubb**, at the bars' corners and edges too
  (`tools/meterprobe.lua --parts corners`: 3 to 10 m, turned 0 to 90 degrees, 840
  throws a meter, none missed on Easy, Standard or Hard; `test_meter` pins it). A 3 to
  4 m baton under release 15 arrives short of a half turn, nearly lying down, and was
  aimed as if upright, so it passed over the kubb, even a perfect swing (1.2.0 too).
  `plan.solve` now lowers the centre's aim by the half length the baton has tipped and
  solves the line again (`plan.tune.aimByTurn`); plans from release 15 up are as
  before. The computer's close drives move with it (neutral in the Gym: club 51.1%,
  pro 48.9% with it against without). The drive floors at 3 and 4 m are 8.9 and 11.6
  (were 9.3 and 12.3).
- **Easy, Standard and Hard for a person**: a player entry's `throw` (`"easy"`,
  `"standard"`, `"hard"`; absent is standard), the meter that person throws on, wider or
  narrower bars only. Kept in the start only when not standard; carried by the pitch as
  `me.throw` into `lineup` and `matchOptions`; written in `[Throw Levels]` as
  `<id> easy` or `<id> hard`; `newPractice` takes it. `pitch.constants` has
  `THROW_LEVELS`. Hard's bars at 8 m are 2.0 / 3.5 (power at the 2-degree floor, the
  release narrower than Standard's 5); Easy's 5.0 / 12.0.
- **Club retuned** (`autothrow.tune.swingScale.club` 1.3 to 1.5, `plan.levels.club.tumbleSd`
  0.06 to 0.08; docs/notes/computer-player.md "Club against a typical player"). The
  recorded people on Standard against club: 20.3% (17.3 to 23.4) to 40.3% (36.6 to
  44.1; seed 2 43.6%). On Easy 91.3 to 95.6%, on Hard 5.8 to 12.5%. Pro beats club
  98.8%, club beats beginner 100%; beginner, pro and Kid are untouched. Club against
  itself: field batons missed 18.4 to 21.8% (club's row 30 to 40), base kubbs from the
  advantage line 69.0 to 63.2% (33 to 45), king shots 71.1 to 63.2% (62 to 75), turns a
  game 17.6 to 18.7 (8 to 14: no lever measured shortens them).
- **Gym**: `versus` takes `throw=easy|standard|hard` for a person's level.
- **`checkThrow`** models the edge and kubb pulls exactly, and with no nerves pins a
  person's swivel, speed and tumble to the swing within rounding.
- **Golden hashes**: golden matches change (`make golden`): those with a person by
  the meter, and the computer's by the aim by turn and club's retune; the computer's
  fixture (`tests/fixtures/cpu/choose.txt`) is rewritten.
- **Playing together**: a 1.3 match shares a pitch only with a client on 1.3.
- **For clients**: optional. A client may offer the throw level and send it as the
  player entry's `throw` (and `me.throw` on a pitch); one that does not plays
  everyone on Standard.
- The computer's row, from
  the same played game as 1.2.0: the club computer's later kubbs were aimed level with
  the innermost kubb lying, so each overshoot added to the last (in one turn they rested
  5.21, 5.43, 5.77 and 6.23 m from the baseline, the centre line at 4).
  - **A cap on the row's depth** (`autothrow.tune.inkast.<level>.rowCap`, `rowPast`;
    `inkast.first`, `inkast.roll`): a later row kubb is aimed no deeper than 0.15 m past
    the level's basket, so the kubb that ran on is the backstop the next one rolls
    toward. Club (and a pro with `inkast.depth` off); pro columns and beginner are
    untouched. Where club's kubbs rest past the centre line (300 matches): median 0.54 to
    0.51 m, 90th percentile 1.25 to 0.86 m, over a metre 18.7 to 5.6%. Lying kubbs
    touching another 0.42 to 0.41, rethrown 0.9 to 1.0% (versus): the groups hold.
  - **Gym**: club with the cap beats club without 60.6% (57.3 to 63.8; seed 2 64.2%).
    Club against itself: field batons missed 20.4 to 18.5%, batons to clear 3.69 to
    3.86, turns a game 15.3 to 17.3 (docs/notes/computer-player.md "The row's depth").
  - **Golden hashes**: changed; the computer's fixture (`tests/fixtures/cpu/choose.txt`)
    rewritten. Two session tests moved to seeds that still raise in a crowded corner
    (neighbours seed 7, settled seed 40).

## 1.2.0 (2026-11-26)

- **Throws**: changed: golden hashes moved (`make golden`); the neighbours hash moved.
- **Shares a match with**: No other release. Not 1.1.
- **For clients**: Nothing in a call or format changes; sync `v1.2.0` (docs/CLIENTS.md
  "1.2.0").

**1.2.0** (minor). The computer's inkast, from a played game (the owner, 2026-11-26:
the computer "drills its kubbs a couple meters back from the midline. That isn't what
real players do", and "its first Kubb in went out of bounds. It then threw kubbs toward
that out of bound Kubb attempting to make a group").
- **Kubbs out for now** (`read.inNow`, `autothrow.tune.inkastSkipOut`): a kubb thrown
  this turn that could not be raised in bounds where it lies (the rules' own test,
  `raising.canRaise`) no longer counts for a basket and is never built beside (row,
  into, column). In 1.1 a club row built on a kubb past the sideline or short of the
  centre line, aiming the next kubbs out too (10 of the 12 kubbs out in 20 seeded club
  matches drew a later kubb within half a metre of them).
- **Baskets nearer the centre line** (`autothrow.tune.inkast.<level>.basketY`): club
  4.45 m from the baseline (was 4.75), pro 4.3, and pro's columns may reach to 4.15 m
  (`cpu.tune.depth.front`, was 4.35). Beginner and kid keep 4.75 and their scatter.
  Where the computer's kubbs rest, past the centre line, median (20 seeded matches a
  level): club 0.85 to 0.54 m, pro 0.67 to 0.45 m (p90 1.71 to 1.34, 0.92 to 0.71).
- **Neighbours** (`session/neighbours`): when a setup differs from the last by no more
  than rounding and so sends no items, the next throw's `after` is baked from what is
  shown, so a client playing the events and `neighbours.view` agree on bodies the throw
  leaves still (they could differ by one rounding step).
- **Gym, 120 matches a level, computer, 1.1.0 to 1.2.0** (only moves past 99%): club
  field batons missed 23.2 to 20.5%, rethrown 1.3 to 0.8%, target toppled 73.3 to 76.4%;
  pro cleared its field kubbs 87.9 to 82.8% of turns (real tournament games 83.4),
  batons to clear 3.34 to 3.60, two or more from one baton 20.4 to 22.4%, kubbs lying
  touching after an inkast of three or more 17.1 to 22.0%, illegal batons 1.0 to 2.3%
  (more throws at about 4 m, where the engine's batons helicopter most at every level).
- **Golden hashes**: changed (`make golden`); the computer's fixture
  (`tests/fixtures/cpu/choose.txt`) rewritten; the neighbours hash moved.
- **Playing together**: a 1.2 match shares a pitch only with a client on 1.2.
- **For clients**: nothing in a call or format changes. docs/CLIENTS.md "1.2.0".

## 1.1.0 (2026-11-24)

- **Throws**: same: no golden hash moved (record mode uses no physics, tune or random
  draw).
- **Shares a match with**: No other release: a 1.1 match plays as a 1.0 match, but a pitch
  is shared on major.minor.
- **For clients**: Nothing must change. Kubb: Pitchside calls `record.<name>`
  (docs/CLIENTS.md "1.1.0").

**1.1.0** (minor). Record mode (docs/RECORD.md): a real game of kubb scored throw by
throw, for Kubb: Pitchside, behind `kubbCall("record.<name>")`. It only adds. There is a
new door, `core/record` and `session/record`, and no existing call, format or hash
changes. The minor is for the new door, as "fields that only add go with the minor"
says. It is not a patch because a client may rely on the door being there.
- **Record mode**: a setup and a log of plain events (toss, punish, pitch, advantage,
  baton, resign, call, capture, note). It is rebuilt from the whole log for an undo or
  an edit. Every call returns the state a scorer's screen needs, with the notation file
  and the score sheet's rows on request. Capture switches (players, pitch, lay, stance)
  choose the lines the file writes. Breaches of the rules come back as warnings. It has
  no Kid rules.
- **`Y` in the inkast token** (`notation.inkastBody`): failed rescues, which only record
  mode writes, go after `P` (`IRPYQN`, the canonical order). The rules engine never has
  a `Y`, so no game file it writes changes. `core/gamefile` reads a token of failed
  rescues alone (`2Y`) as an inkast, not as batons, and `cards.batonCounts` counts `W`
  (a game called) as no baton, as it does `G`.
- **Golden hashes**: unchanged (`make golden-check` passes with no `make golden`). Record
  mode uses no physics, no tune and no random draw.
- **Playing together**: a 1.1 match plays exactly as a 1.0 match (the same hashes). By
  "Playing together", it still shares a pitch only with a client on 1.1. The web
  carries 1.1 alongside 1.0 while an iPhone build on 1.0 is live, or the web and the
  iPhone move together.
- **For clients**: nothing must change. docs/CLIENTS.md "1.1.0".

## 1.0.0 (2026-11-22)

- **Throws**: changed: golden hashes moved; every one of the 21 matches.
- **Shares a match with**: No other release. Not 0.18 (the physics differs).
- **For clients**: Sync `v1.0.0` and drop the `engineFor` computer-seat workaround;
  nothing else must change (docs/CLIENTS.md "1.0.0").

**1.0.0** (major, declared). The owner (2026-11-22): "lets move all four projects to
version 1.0.0 and tag those releases. We will use that version to submit to the App
Store as well." No format changes: the snapshot, actions, the recording, the game file
and the pitch's document read and write as on 0.18, and every call 0.18 answers answers
the same way or gains a field. The number is the declaration that this is the released
engine; under "Playing together" 1.0 shares matches with no 0.18 (the physics differs).
Six changes:
- **`pitch.engineFor` and computer seats** (docs/PITCH.md "Computer seats"): a seat
  (`cpu:<n>`) carries the pitch's engine, so `engineFor` leaves seats out of the players
  it asks and `startCheck` asks no engine of a seat id. In 0.17 and 0.18 a pitch with any
  seat found no engine and START was blocked. No hash moves by it (the pitch is not
  hashed; the vectors are untouched).
- **The drive's floor, cheap for a new geometry** (`core/throwplan`, docs/notes/throw.md
  "The floor"): a line whose drag-free speed is already past the swing's top speed is
  unfit with no carry, the top speed is kept for its tune, and a line that fits keeps its
  carry. A kept drive raised to a new floor costs 0.025 to 0.09 ms in desktop Lua (worst
  0.16; it was 0.47 at 2 to 5 m), a default plan under the knee 0.005 to 0.008 ms (0.017
  to 0.019). Floors over 1 to 8 m move by under 1e-7 degrees but at one geometry where the
  carry speed steps (a kubb 2.21 m away, 7e-4 degrees). Hash-neutral on its own: `make
  golden-check` passed on that commit, and `tests/fixtures/cpu/choose.txt` holds.
- **pairRoll from the first step** (docs/notes/physics.md "A baton rocking in a groove"):
  `pairRollAfter` is gone and the push the lever works on is capped at the baton's weight
  in the step. The Gym against 0.18.0 moved nothing past its noise (6 of 612 figures past
  99%).
- **The seat** (docs/notes/physics.md "The seat"; the owner, 2026-11-22: "yes turn on the
  kubbs too stable"): a kubb standing plumb leans up to its surface's `seat` (grass 2,
  sand 3, snow 1.5 degrees, the grid 0; estimates), seeded from where it stands, the same
  in either side's view. The session draws the pose the throw's world builds, a settle
  leaves a seated kubb alone, and each `setup.settled` entry carries the `seat` it will
  stand at. Off against on (300 matches a configuration): a touch at 3 m/s or more that
  left the kubb unmoved, the computer at beginner 7.4 to 4.8%, at club 2.4 to 1.5; took
  two and three or more barely move.
- **A piece propped on another comes to rest** (docs/notes/physics.md): three contact
  faults (`cornersInto`'s corner beside a box read as inside it; `capsuleBox` dropping a
  pair when its projection stopped just over the margin, and dropping a deeper stretch
  end near the projected point) held seven throws open to the 12 s limit in seeds 1 to 8
  of the Gym's quick gate with the seat on; none now.
- **Golden hashes** (`make golden`: 21 matches, 880 actions, from 854). Every match moves.
  pairRoll alone moves all 21 (first at actions 1 to 10) with no winner, turn count or
  action count changed; on top of it the seat moves every match with kubbs on grass, sand
  or snow at its first action (a kubb stands leaning from the first throw), and m16
  (the grid, no seat) moves at action 4 as pairRoll and the contacts have it. Against
  0.18.0: three winners change (m10 B to A, seven turns where it was five; m18, Kid, A to
  B, four turns where it was three; m19, Kid, A to B, seven where it was eight), and
  eleven matches change their action count (m10 33 to 47, m18 16 to 26, m19 61 to 50, m21
  60 to 69, the others by one to four). The start hashes are as they were (the version
  is not in a snapshot). The pinned neighbours hash moves (`33173648`).
- **The Gym against 0.18.0** (`gym compare v0.18.0 HEAD --full`, 300 matches a
  configuration): 49 figures past 99%, most of them the touches the seat was for (a
  touch at 3 m/s or more that left the kubb unmoved: the computer at beginner 7.4 to
  4.0%, club 2.4 to 1.2, pro 2.5 to 1.4, the person 2.5, 4.5, 2.6 to 1.1, 1.0, 1.2; the
  kubb did not move, beginner 2.8 to 1.3). Took two or more at club 13.4 to 14.4%, three
  or more 2.3 to 2.7; the person at club's illegal batons 1.0 to 0.2% (most likely
  own-half touches the propped contacts no longer make) and their throws that gained
  energy 5.0 to 2.0%.
- **For clients**: sync `v1.0.0`; drop the `engineFor` workaround; nothing else must
  change. docs/CLIENTS.md "1.0.0".

## 0.18.0 (2026-11-22)

- **Throws**: changed: golden hashes moved; every one of the 21 matches.
- **Shares a match with**: No other release. Not 0.17.
- **For clients**: Nothing must change to play; stamp `frame` with `at` and put
  `utcOffset` on the start to get a match's length (docs/CLIENTS.md "0.18.0").

**0.18.0** (minor). The computer's drive (`field.drive`, docs/reference/plays/field.md),
switched on at club and pro as "How a play gets in" asks, the computer's king shot by
level, the baton's blow, a match's length, and a cheap drive floor.
- **The computer**: at club and pro (every computer player at its own level, 0.17.0's
  teams included) every baton but the king shot is planned on a
  person's default line (`plan.arcFor`, the drive close in) instead of the line before
  (`plan.sharedArcFor`). Side against side it beat the group-only drive it was built as
  (56.0% at club, 55.0% at pro) and the computer without it (docs/notes/gym.md "The
  computer's drive"). Beginner and kid throw as before. `core/plays` names
  `field.drive` when the arc at a field kubb is a drive.
- **The king shot** (`autothrow.tune.kingScale`: beginner 1.4, club 1.6, pro 1.3): the
  computer's king shot is thrown on the line before, its swing's mistakes and its
  nerves times the level's scale, set in the Gym so every level's king shots sit in its
  row: 52.5% / 71.5% / 91.5% against 40 to 60 / 62 to 75 / 84 to 96 (docs/notes/gym.md
  "The king shot").
- `tests/fixtures/cpu/choose.txt` is rewritten (`tools/cpufixture.lua`); the 0.11 fixture
  still holds with every play off and every king scale 1.
- **Not shipped**: a hard throw's power bar for a person (`powerSpeed`, built and off:
  docs/notes/throw.md "A hard throw's power bar").
- **The drive floor, cheap**: `plan.solve` finds a floor by Illinois steps from the line's
  geometric limit instead of 24 bisection steps, never computes a carry for a line no
  speed reaches (it ran 3000 carry steps to find out), and keeps the last floor, so a
  plan whose release alone changed, and `plan.arcFloor` after it, reuse it; `arcFloor`
  makes no table. A plan under its floor costs about what a default plan costs (0.02 ms
  in desktop Lua where it cost 0.58 to 0.71 at 2 to 6 m). The floor moves by under 1e-6
  degrees (the bisection's answer was up to 9e-7 over the root; this one is within 1e-7);
  no golden plan sits under its floor.
- **A match's length**: `frame({ at })` and `Session:cpuAction(at)` put the host's time
  stamp on the action they make, a raise or punish action's `at` counts as a throw's
  does, a match no action stamped (or stamped before its start) has no End or Duration
  line and no minutes (it was 0 minutes: the finish fell back to the start), and the
  start keeps the starting host's `utcOffset` (minutes), the clock stamps are on. No hash
  moves without a stamp or an offset; a new match that gives an offset has other hashes.
- **The baton's blow** (docs/notes/physics.md "The baton's blow"): a baton meeting a kubb
  or the king along a face or an edge is held by the two ends of that line only, not also
  by the closest point between them, which held the blow low on the face. An upright
  baton driven level into a lone kubb now sends it off at about 0.96 of MuJoCo's speed
  when struck low, from 0.94 (0.91 on average over the cases measured, from 0.87).
  Nothing in the Gym moves past its noise.
- **A baton rocking in a groove** (docs/notes/physics.md, "A baton rocking in a groove"):
  a baton resting on other pieces feels their rolling resistance (`world.tune.pairRoll`,
  a 2 mm lever, wood on wood) from 4 s into a throw (`pairRollAfter`). A baton lying in
  the groove of two lying batons rocked at the sleep threshold and held the throw open
  to the 12 s limit (the Gym gate's one hard defect on the refitted person, about one
  throw in some thousands); it now rests at 4.3 s. No golden hash moves by it: every
  golden throw settles before 4 s. The term from the first step moves throws that settle
  normally and waits for a minor with its Gym rows.
- **Golden hashes** (`make golden`: 21 matches, 854 actions). By the computer's line:
  every match with a club or pro computer moves at its first baton the line plans
  differently from the line before (the openers from the baseline at 8 m are the same),
  m20 and m21 (0.17.0's computer players) at their computers' first batons on the new
  line; two winners change (m09, m10, ending two turns sooner). By the baton's blow, on
  top of that: sixteen matches move again at their first baton that meets a face along a
  line (m04 and m07 to m10 have none), among them m15 (beginner both sides), m18 and m19
  (Kid), which the computer's line left exactly as 0.17.0 has them; no winner, turn count
  or action count changes by it. No golden match reaches a computer's king shot (the turn
  limit ends them), so the king scale moves none. The corpus's winner records lose
  `minutes: 0` (no stamps). The pinned neighbours hash moves too (`e427782a`: the
  neighbours' club and pro computers drive and their batons' blows move; none of seed 9's
  pitches reaches a king shot in its three minutes).
- **For clients**: nothing must change to play; stamp `frame` and put `utcOffset` on the
  start to get a match's length; the Playdate can drop its floor cache. 0.18 shares
  matches with no 0.17 (the computer's throws differ). docs/CLIENTS.md "0.18.0".

## 0.17.0 (2026-11-22)

- **Throws**: same: no golden hash moved; the 19 matches give every hash as recorded; two
  matches added.
- **Shares a match with**: No other release. Not 0.16.
- **For clients**: Nothing breaks if a client does nothing; offering computer players
  takes the pitch's seat calls (docs/CLIENTS.md "0.17.0").

**0.17.0** (minor). Computer players in teams. Jamie (2026-11-22): "In online play we
should be able to add computer players to the match, with a specified level. I may have
three friends and we want to play a team of three computers (two at club and one at
pro). Or we want to play 2 v 2 where Tyler and I each have a pro computer partner." A
team may hold people, computers or both, up to six, each computer at its own level
(docs/SESSION.md "Computer players", docs/PITCH.md "Computer seats"):
- **Core**: `match.lineupOf` carries a lineup entry's `cpu`; `match.isComputer`,
  `isSeat`, `hasPerson`, `people` and `strongestLevel`; `match.thrower` says `cpu`; a
  team of computers raises at its strongest level (`match.raisePolicy`); the `thrower`
  change refuses a computer player (`"computer"`), and `candidates` lists one as not
  ok; `[Throw Levels]` names every computer player with its level; the hand-off card
  says which throwers are computers. In a team with a computer player the kubbs go
  round the team turn by turn (core/order `rotateInk`, set by `match.new`): the deal
  opens every turn of six batons with the same player in a team of 1, 2, 3 or 6, who
  would otherwise throw every turn's kubbs (in the Gym, a beginner and pro pair had the
  beginner throw all of them). A team of people keeps its order exactly.
- **Session**: a player entry `{ cpu: true, level, name?, key? }` (Beginner, Club or Pro;
  Kid refused, as it is the match's); a computer player's throw is the computer's, at
  its own level, in the team's throwing order; a team with a person raises and places
  by hand, a team of computers by itself; unnamed computer players get generated names
  from the seed and the seat (`mix(seed, 4, seat)`); `need.setup.thrower.cpu`; the mode
  counts a computer partner; a client given `control.cpu` while held at a computer's
  release throws it on the next frame (a host change mid-throw).
- **Pitch**: the document's `computers` and seat ids (`cpu:<n>`) in `teams`; the host's
  `addComputer`, `setComputerLevel`, `moveComputer`, `removeComputer` and `isSeat`;
  seats in `lineup`, `matchOptions` and `match.players`; computer players are not
  members for who acts; `startCheck` (and so `startMatch`) refuses a lineup with no
  person, a team over six or a seat level that is not a seat's, with `why` and `text`.
  `settings.computer` stays the level of the computer on an empty side, and Kid there
  makes a Kid match in which every computer is the Kid computer.
- **Old matches**: the old `cpu` option means what it meant, and only computer
  entries carry `cpu`, so every existing match, snapshot and replay plays as before:
  the 19 golden matches give every hash as recorded. Two golden matches are new: m20, a
  person (scripted near throws) with a pro partner against club and beginner computers,
  raised by hand; m21, two club and one pro against three club, on sand in light wind.
- **The Gym**: `gym versus` takes `team=club+club+pro` (a team of computers, one level
  a player in throwing order) and reports each level's share of the batons, its hit
  rate and its inkasts. `make games` gates game files with computer players in teams
  (`tools/games.lua` one game in five, `tools/physmatch.lua --mixed`).
- **Two fixes from the web's QA pass, output only** (in no snapshot or hash): a Kid
  match's king knocked down early and stood back up is no kubb down in the recording's
  `result` (`down` counts the kubbs, `flag` is theirs or `"KING BACK UP"`, as
  `ruling.short`; it read `"1 DOWN"` for a baton that felled only the king); and a
  rethrown kubb is counted in its own round (`need.setup.n` and `of`, the label and the
  aim's `rail`: two in and one out reads "rethrow 1 of 1", not "kubb 3 of 3"). The
  setup's own `n` and `of` (the turn's count, which the computer's inkast reads) are
  unchanged, so no throw and no golden hash moves.
- **The engine's raises, with their surroundings, output only**: each `setup.settled`
  entry carries `others` and `king` as they stood while it was done, in the raiser's
  view frame (what `raiseInfo` and `punishInfo` give for the same kubb by hand), so a
  client draws the engine's raise as it draws one by hand.
- **For clients**: docs/CLIENTS.md "0.17.0". Shares matches with no 0.16.

## 0.16.0 (2026-11-22)

- **Throws**: changed: golden hashes moved; the four matches with a person's side.
- **Shares a match with**: No other release. Not 0.15.
- **For clients**: ARC's range from `aim.controls.arc`, a side view that draws a falling
  arc, and on the Playdate the projectile passed to `plan.clampRelease` (docs/CLIENTS.md
  "0.16.0").

**0.16.0** (minor). The drive: a baton thrown flat or down and hard into a group, and
a person's thrown kubb held to narrower bars (docs/notes/throw.md "The drive", "The
thrown kubb on the person's meter"; the owner's reports,
docs/reference/observations/owner-2026-11-22.md).
- **The release scale** (`core/throwplan`): under `driveKneeDeg` (15) the planned loft
  falls on a steeper line to `loftAt0` (-15) at a release of 0 (`releaseMinDeg` 0,
  `loftMinDeg` -15). A swing's error about a plan keeps the one line's slope
  (`plan.launchLoft`), so a plan from the knee up launches as before. A thrown kubb has no
  drive (`plan.clampRelease(r, "kubb")`, `plan.loftFor(r, true)`).
- **The floor**: `plan.solve` raises a plan under the knee to the lowest release whose
  line the hand can make and whose speed is at most `plan.speedFor(driveBackMaxDeg)` (140).
  `plan.arcFloor(q)` gives it; ARC keeps a set value no lower than the floor and steps
  from the release as planned, never under the floor (Codex on #47).
- **The turn**: under the knee the planned tumble eases to none by a release loft of
  `driveTurnToDeg` (-4); the tilt and the helicopter rule are as before.
- **The default**: one line by distance for every target, lowered (`plan.tune.arcLine`:
  the drive at 1.5 m, as before at 8 m and out); the line before is
  `plan.sharedArcFor`, the computer's until its drive is on. The king and a Kid match's
  base kubbs hold on it (Q18, closed).
- **The thrown kubb's bars** on the standard meter are a baton's (`kubbPower`,
  `kubbRelease` 1, from 1.35). The Kid meter is unchanged.
- **The computer**: `field.drive` (`cpu.tune.drive`) built switched off; nothing it does
  changes (`tests/fixtures/cpu/choose.txt` passes untouched).
- **The session**: `aim.controls.arc.min` is the throw's floor and `arc.knee` the knee;
  `session/check` admits the drive (releases from 0, the plan the action names first) and
  refuses a launch the plan at its floor could not give.
- **Golden hashes** (`make golden`: 19 matches, 724 actions): the four with a person's
  side move, each at the first throw the person makes on the default arc at something the
  0.15 default and the lowered line plan differently (the corpus's batons at field kubbs
  carry their own release; the computer's throws are bit for bit as before):
  `m13-grass-off-A-near` at action 16, the king shot from the baseline (4 m: release 13.6
  where it was 30); `m14-grass-off-B-auto-pro` at action 22 and
  `m17-neon-grid-off-B-near-pro` at action 6, a circle kept beside a field kubb rather
  than on it (5.7 m: 33.4 where it was 42.5; 4.8 m: 23.2 where it was 36.1), which the
  first build's field-only line missed; `m18-grass-off-A-near-kid` at its first action, a
  base kubb from the Kid line (6 m: 37.5 where it was 45). The winners are the same; m14
  has one hit fewer and m17 ends a turn sooner. 0.16 shares matches with no 0.15.
  `tools/physdump.lua` is unchanged.
- **Output only** (no snapshot or hash moves): the throw need's `setup.settled` lists
  what the engine raised and placed before the throw (it was declared and never filled:
  `core/match` kept a count on the match), in the raiser's view frame, turned to the
  world frame in the wide view; each neighbour `throw` recording carries `hits` and
  `landing` (the pinned neighbours hash moves: `tests/node/neighbours.test.mjs`).
- **Measuring tools**: `tools/driveprobe.lua` (the two group positions), `tools/mjref`
  `--cases drive` and `drive.py` (the drive and a struck column against MuJoCo),
  `tools/meterprobe.lua --arc` and `--king` and the drill part's rms, within a kubb's length
  and out; the Gym passes `--rules kid` to its matches (read and dropped before).
- **For clients**: docs/CLIENTS.md "0.16.0": ARC's range from `aim.controls.arc`, a
  side view that draws a falling arc, and on the Playdate the projectile passed to
  `plan.clampRelease`.

## 0.15.1 (2026-11-22)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: 0.15.0.
- **For clients**: Nothing must change; showing the neighbouring pitches takes a second
  engine (docs/CLIENTS.md "0.15.1").

**0.15.1** (patch). The Tournament's neighbouring pitches (docs/notes/tournament.md):
computer-against-computer matches on the pitches around the player's, as live scenery,
behind `neighbours.open`, `neighbours.advance`, `neighbours.view` and
`neighbours.close` (`session/neighbours.lua`, docs/SESSION.md "Neighbours"), meant for a
Lua state of its own. Each pitch plays the physmatch path in a coroutine cut into slices
at every physics step and every decision, so `advance` keeps to a budget by the host's
clock (`__kubbClock`, a global the host defines, in milliseconds) or a step count; the
pace (a baton every 8 to 15 s, the walk, the raise, 40 to 60 s between matches) is on the
host's clock passed in, and the events come from the seed and that clock alone. Recordings
are thinned (a pose every 0.04 s, to the millimetre, only what moved, trailing still
frames cut): 1.7 KB a throw on average.
- **Core**: two hooks a host may set, nil by default and changing nothing when nil:
  `m.run` on a match (core/match runs the world that settles standing pieces with it in
  place of `world.run`: the same steps in the same order) and `raising.probe`
  (core/raising calls it before each spot it tries in a crowded corner's search). The
  neighbours use them to slice the only long parts of a set-up.
- **Hash neutral**: nothing in the session, its snapshot, actions or recordings
  changes, and the 19 golden matches give every hash as recorded. The neighbours touch
  no state the session keeps; the tests run them beside a session in one Lua state and
  its snapshots and recordings do not move.
- **Two Kid fixes, output only** (found by the web's move to 0.15.0): the wide view
  turns `aim.kidY` and `minimap.kidY` for Team B, as it turns the advantage line (it
  left them in the thrower's frame, so a client could not draw the far side's Kid line);
  and a Kid match's counted helicopter has a recording `result.flag` of what it knocked
  down (`MISS`, `1 DOWN`), not `HELICOPTER`. Neither is in a snapshot or a hash.
- **For clients**: nothing must change. Showing neighbours is docs/CLIENTS.md "0.15.1": a worker with a second engine (web), a second `lua_State` (iPhone); the Playdate
  does nothing.

## 0.15.0 (2026-11-22)

- **Throws**: same: no golden hash moved; the seventeen matches as recorded; two Kid
  matches added.
- **Shares a match with**: 0.15.1. Not 0.14.
- **For clients**: Sync `v0.15.0`, web and iPhone together; Kid on the Computer row and
  the Kid line drawn (docs/CLIENTS.md "0.15.0").

**0.15.0** (minor). Kid mode. Jamie (2026-11-21): "'Kid' would be a super good level to
add: Kid, Beginner, Club, Pro… then we can make a mode for kids to have fun with", and
"kid level is for kids to have fun with kubb". The computer's levels are Kid, Beginner,
Club, Pro, and choosing the Kid computer makes the match a Kid match
(docs/notes/kid-mode.md):
- **The Kid rules** (`core/rules` `rules.kid`, `rules = "kid"` on `rules.new` and
  `match.new`, kept as `g.rules`): three base kubbs a side (x = -1, 0, 1); every kubb
  thrown in and every baton at a kubb, by either side, from the Kid line 2 m in front of
  the baseline, or the advantage line when that is nearer the middle (the king shot from
  the baseline); the king knocked down early, by a baton or a kubb thrown in, stood back
  up where it was and the turn goes on; no punishment kubbs (a kubb out twice is stood by
  the engine at the fair spot, `raising.fairSpot`, 1 m either side of the middle and 1 m
  past the centre line, and nobody is asked); no illegal throws (a helicopter counts).
  Everything else as the standard rules. `match.setup` gives `kid`, `kidY` and
  `forwardY` from the line.
- **The Kid meter** (`plan.meters.kid`): bars about five times the standard's at 6 m,
  an in-bar gain of 0.02, a gentler pull, shake and scatter past the bars, and a soft
  flick forgiven (`flickIn`, read by `plan.launch` only on this meter). A small child
  (the Gym's recorded hand, misses tripled) fells a lone kubb 3 m away 80% of the time
  and 6 m away 54% (31% and 10% on the standard meter). `tools/meterprobe.lua --meter
  kid --hands 3,2,1`.
- **The Kid computer** (`plan.levels.kid`, `autothrow.tune` `swingScale.kid` 1.5 and
  `inkast.kid`, `cpu.raising.kid` `first`): misses by its nerves, tosses its kubbs out,
  raises simply, knows no play. In the Gym (`versus --rules kid`, 300 seeds each way) a
  child on the Kid meter wins 71.8% (68.2 to 75.5) and 77.3% (74.1 to 80.6) on seeds 1
  and 2; a match lasts about five turns.
- **Session**: `newMatch`'s `computer` takes `"kid"`; with a computer side it sets
  `opts.rules = "kid"` (also taken outright as `rules: "kid"`), kept in the snapshot
  only then. A person's throw state carries `meter = "kid"` (`throw.meterFor`), and
  `checkThrow` holds a throw to the match's meter. The view: `need.kid`, `setup.kid` and
  `setup.kidY`, `aim.kidY`, `minimap.kidY`; `aim.advText` reads `KID LINE  2.0 M`; a
  kubb's setup now has its `forwardY` (the baseline in a standard match). Ruling codes
  `kingUp`, `helicopterCounts` and `placed`. `names.check` knows `opts.rules`,
  `save.game.rules` and the Kid notes and rulings.
- **Pitch**: `MATCH_OPTIONS`' Computer row and `optionRows` gain Kid, first; `LEVELS` is
  the four; `setOptions` takes `computer: "kid"`.
- **Game file**: `[Rules "Kid rules, 2-4-6: ..."]` and `[Base kubbs "3"]`; a king stood
  back up, a helicopter that counts and a kubb at the fair spot are written as notes (no
  `E`, no `Z`, no `P`; no pitch line the turn a kubb is placed); `[Throw Levels "... kid"]`.
  The notation has no way to say where a Kid match's kubbs and batons are thrown from,
  a king stood back up or a placed kubb that is no punishment (docs/notes/kid-mode.md
  "What the game file says"). `make games` plays every fourth headless game and five
  physics matches by the Kid rules through the gate.
- **Playdate options** (`core/matchopts`): Kid is the Computer row's fourth value (a
  choice kept before keeps its level) and steps first (`order`); `apply` sets
  `opts.rules = "kid"` with it.
- Golden: the seventeen matches move no hash; two more are Kid matches (`m18`, a person
  against the Kid computer; `m19`, the Kid computer both sides). The cpu fixtures' level
  the engine does not know is renamed `toddler` (it was `kid`); every result is as
  recorded. `plan.LEVELS` is the four, so `checkThrow`'s `levels` lists `kid` too.

For clients: sync `v0.15.0` (it shares matches with no 0.14; web and iPhone move
together). A Kid match needs one more segment on the Computer row and the Kid line drawn:
- **Web**: the solo card's own Computer level row (`OPTION_ROWS` in `src/ui/cards.js`)
  gains `["kid", "Kid"]` first (or the card takes the engine's row from
  `pitch.optionRows`); the lobby, which walks the engine's `MATCH_OPTIONS`, has it
  already. A kept `computer: "kid"` must be a value the card accepts. Draw the Kid line
  at `aim.kidY` (and the minimap's `kidY`) beside the advantage line (`advY`), and say
  "Kid match" from `need.kid`; the stance, its limit and `advText` already come from the
  engine. A Kid match never asks for a punishment kubb.
- **iPhone**: the Computer row is the engine's (`MATCH_OPTIONS`), so Kid appears first
  by itself; `LEVELS` has four. Draw the Kid line from `kidY` in `PitchRenderer`,
  `SceneRenderer` and `PitchMap` (`advantageY` is only the advantage line), word
  `StandPad`'s caption for it (it says "up to the advantage line" whenever the forward
  limit is ahead of the line), and show "Kid match" from `need.kid`.
- **Playdate**: sync the core. The COMPUTER row offers KID first; to make it a Kid match
  the match scene passes `opts.rules` to `match.new` as `rules` and plans the person's
  throw on `plan.meter("kid")` (the throw scene's `plan.meter()`), and draws the line from
  the setup's `kidY`. Until it does, KID plays the Kid computer under the standard rules.

## 0.14.0 (2026-11-22)

- **Throws**: same: no golden hash moved; the fifteen matches as recorded; two grid
  matches added.
- **Shares a match with**: No other release. Not 0.13.
- **For clients**: Sync `v0.14.0`, web and iPhone together; the options card from
  `pitch.optionRows`, scene first, and `scene` sent with the options (docs/CLIENTS.md
  "0.14.0").

**0.14.0** (minor). Scenes become the engine's, and the Techno scene gets a floor of its
own. Jamie (2026-11-21): "a Scene should have an allowed set of surfaces and pitch
types". `core/scenes` (new, so the Playdate has it too) is the catalogue: Park (`day`),
Beach, Camping (`night`), Techno (`neon`), Minnesota, Tournament and Black & White
(`bw`), each with its name, the surfaces and kubb sets it allows (one default each) and
flags a renderer reads (`dark`, `ring`, `mono`); docs/SESSION.md "Scenes",
docs/notes/scenes.md. A scene decides: where a client sets options with a scene named
(`new`, the pitch's `setOptions`, `optionsOf`, `matchOptions`) the surface is the one
given if the scene allows it, else its default, and the set likewise; an id the
catalogue does not have is Park. Options that name no scene stand as given, and
restore, replay, `checkStart` and `renameStart` make a match from its options as
recorded, so every match, save and document from before loads and plays as it was
(tested with a Camping match on sand with the wisconsin set). `MATCH_OPTIONS` gains a
Scene row (first) and `grid`; `pitch.optionRows(scene)` is the card a scene leaves to
the player; `setOptions` takes only a listed scene (a document keeps any well formed id,
read as Park). `names.check` holds `opts.scene` to the catalogue and `opts.set` to every
set the engine takes (sweden and wisconsin are in no scene but still valid). The
Playdate's `core/matchopts` is Black & White: its Surface row is that scene's and
`apply` sets `opts.scene = "bw"`.
- **`grid`, a fourth surface** (`world.surfaces.grid`; docs/notes/physics.md "The
  grid"): no texture (the same throw does the same thing on any ground), a glide (mu
  0.55, drag 0.6: a baton slides 1.9 m after touching down against grass's 1.0), a
  magnetic stop (grip 60 a second below 0.7 m/s) and a mild hold on a standing kubb's
  rocking (`texture.hold` 6, new). Still kubb: in the Gym's 200 matches a configuration
  turns, kubbs a field baton and the 8 m base kubb are within a turn or a few points of
  grass; batons that land short skip on farther and the club computer's uncaught drills
  glide apart. Grass, sand and snow are bit-identical (`tools/physdump.lua`).
  `drill.tune.slide.grid` and `roll.grid` are measured.
- **Ground impacts** (`setImpacts`, docs/SESSION.md "Ground impacts"): while on, each
  recording's `timeline.impacts` lists where, when (the recording's clock), how hard and
  with what each piece met the ground. Never in a snapshot, an action or a hash; off,
  nothing is gathered (the world's `onGround` hook is one test when unset).
- Golden: the fifteen matches move no hash; two more (`m16`, `m17`) play on the grid,
  chosen by the scene `neon`, the computer both sides and a person against the pro
  computer. Kid mode is not in this release; the Tournament's live neighbouring pitches
  are a design (docs/notes/tournament.md).

For clients: sync `v0.14.0` (it shares matches with no 0.13; both phones move
together). The options card is scene first:
- **Web**: build the solo card and the lobby's options from `pitch.optionRows({ scene
  })` in place of `MATCH_OPTIONS` and `src/render/scenes.js`'s `SCENE_ROW`: the Scene row
  first (the engine's names: Park, Beach, Camping, Techno, Minnesota, Tournament, Black &
  White), a Surface row only when the rows carry one (Black & White), no Kubbs row.
  `MATCH_OPTIONS` itself now has a Scene row and `grid`, so a card that walks it shows
  the scene twice. Always send `scene` with `setOptions` and `newMatch`/`newPractice`,
  and draw from `view().scene`, `surface` and `set`: the engine has already decided them.
  `kubbCall("scenes")` gives the catalogue (names, `dark`, `ring`, `mono`, `choices`).
  Draw the new scenes (Beach, Minnesota, Tournament with the USA set, Black & White) and
  the grid floor under Techno; until one is drawn, draw it as Park, as for any id.
  Techno's rings: `setImpacts({ on: true })` once, then ring at each
  `recording.timeline.impacts` entry as playback reaches its `t`, scaled by `speed` or
  `strength`.
- **iPhone**: the same: `SceneLook`'s own Scene row and the Surface and Kubbs rows give
  way to `pitch.optionRows` (`SoloMatch.swift`, `SoloPitch.swift`, `OnlinePitch.swift`),
  `SceneLook.drawn` grows with each scene drawn, `scene` goes with every `setOptions` and
  `new`, and Techno rings from `timeline.impacts` beside the sounds `Recording.swift`
  already takes from `contacts` and `batonLanding`.
- **Playdate**: sync the core; nothing must change. `core/matchopts` gives the same
  Surface row (grass, sand, snow) and now names the scene `bw`; the grid is never
  offered there.
- `grid` needs nothing from a client beyond drawing its scene; the game file's Surface
  line reads `Grid`.

## 0.13.4 (2026-11-21)

- **Throws**: same: no golden hash moved (and no cpu fixture).
- **Shares a match with**: 0.13.0 to 0.13.3.
- **For clients**: Check a match from outside with `names.check` and the strict `restore`
  and `replayLoad` (docs/CLIENTS.md "0.13.4").

**0.13.4** (patch). The engine says which names a match from outside would show. A
forged pitch start could keep generated names in `snap.opts.teams` while `save.game`
held typed ones: `restore` builds the match from `save`, so the rail, the sheet and the
winner card showed the typed text, and a client checking `opts` (the web's `badNames`)
passed it. The session's new `names.check` (session/namecheck.lua; docs/SESSION.md
"Names") takes a snapshot (`{ snap }`, text or object), a replay or kept match
(`{ replay }`) or a pitch's document (`{ document, members? }`) and walks it whole:
every name in it with where it is, its kind, `ok` and `default` (names.valid's check;
a team on a side of one may be a player's name), each player's id against the one its
name makes, the ruling, note and mode lines, every other string held to what the
engine writes in that place, and the two copies of each name compared. `allowed` is
true when nothing is refused and nothing disagrees. It changes nothing. `restore` also
takes `{ snap, names: "check" }` and `replayLoad` `names: "check"` (Lua:
`session.restore(text, control, { names = "check" })`, `replay.new { ..., names =
"check" }`): the same check, refused before anything changes, the error naming the
places and never the text. Without it both behave exactly as before, so a person's own
kept match with typed names still resumes. Hash neutral: no golden hash or cpu fixture
moves; 0.13.4 shares matches with 0.13.0 to 0.13.3. One more file,
`session/namecheck.lua`; `session.matchOptions` is exported for it. A failed `restore`
now leaves the session (and a loaded replay) as it was; before, it ended the replay.

For clients: sync the tag, then at each boundary call the engine instead of reading a
snapshot's fields:
- **A pitch match arriving** (the header's `snap`, on entering it and on every resync):
  adopt it with `kubbCall("restore", JSON.stringify({ snap, names: "check" }))`; an
  error means do not show it ("This match has a name the game did not make"). To decide
  before restoring (the web's `enterMatch`): `names.check({ snap: m.snap }).allowed`.
- **A replay or kept match** (`replayProblem`, a kept list, an embed, a share's start):
  `names.check({ replay: r })` with the whole object (setup or start, snap, players,
  log), and load it with `replayLoad({ ..., names: "check" })`.
- **A lobby**: `names.check({ document, members })` for the host's `teamNames`, the
  match header's players and the members' names; a name that is refused is shown as
  its default ("Team A", "Player n"), as before.
- **A local resume** (the device's own kept match): the plain `restore`, no check.
- `names.valid` stays the check for a single name (the name row, a share's names).
- **Playdate**: nothing; it has no pitch.

## 0.13.3 (2026-11-21)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: 0.13.0 to 0.13.2 and 0.13.4.
- **For clients**: Nothing must change; the `names.*` calls are there to replace typed
  names (docs/CLIENTS.md "0.13.3").

**0.13.3** (patch). Generated names reach the web and the iPhone. The session's new
`names.*` calls (`roll`, `step`, `choices`, `make`, `valid`, `words`, `all`;
docs/SESSION.md "Names") make, step and check player and team names from
`core/namewords`, drawing from a seed the client passes (`plan.rng`), so a seed gives
one name on every client. `names.valid` marks the engine's own names ("Computer",
"Team A", "Player 1") as `default`, apart from `ok`, so a boundary can accept
`ok or default` while a client checking its own stored name is not fooled by them.
`names.words` gives the lists, the shapes, the rules' number and a hash of them all,
which is enough to check a name without Lua; a test does it in JavaScript over every
name and over two thousand near misses. No pitch reducer changes: a pitch still takes
a typed name (docs/NAMES.md section 8, step 2, says where the check goes and how it is
staged). Hash neutral: no golden hash moves, and 0.13.3 shares matches with 0.13.0 to
0.13.2. The session has one more file, `session/names.lua`.

For clients: sync the tag; nothing must change.
- **Web and iPhone**, to replace typed names: `names.roll` on first run, and keep the
  text; the name row from `names.roll` with `keep` for Shuffle and locks, and
  `names.step` or `names.choices` per word; names that arrive from outside checked with
  `names.valid`, accepting `ok` or `default`; every name from `names.all` measured in
  the client's own font to size the row. A side of one player is named after that
  player, so a team name's check accepts a player's name there.
- **The web's pitch server** can check names without Lua from `names.words`, and
  compare its `hash` with a client's.
- **Playdate**: nothing; it calls `core/namegen` directly.

## 0.13.2 (2026-11-21)

- **Throws**: same: no golden hash moved; `tests/fixtures/cpu/choose.txt` as recorded.
- **Shares a match with**: 0.13.0, 0.13.1, 0.13.3 and 0.13.4.
- **For clients**: Sync the tag; the Playdate's selftest expects no `[Throw Levels]` in a
  pass-and-play file (docs/CLIENTS.md "0.13.2").

**0.13.2** (patch). The game file's `[Throw Levels]` names the computer's players only.
Since 0.13.0 a level is the computer's standard and a person's changes nothing in their
throw, so a file that wrote `[Throw Levels "you club, computer club"]` presented the
person's level as if it counted. `match.fileLevels` (new; `match.file` and the session's
`sheet` both use it) lists each player of a side the computer plays, as the header's id
and the level it throws at (its lineup's, else `autothrow.tune.level`), Team A's then
Team B's. The computer's sides are `match.cpuSides`: `match.new`'s `cpu` (the session's
`cpu` option), or the Playdate's "Vs Playdate" mode, Team B. With no computer (pass and
play, online with people only) the file has no `[Throw Levels]`; so does a match from a
caller that gives neither `cpu` nor that mode, since nothing says which side is the
computer. A person against the computer: `[Throw Levels "computer club"]` (before, the
person's entry alone when the computer took the default club). Computer against
computer: every player. Nothing reads the header back into a throw: `core/gamefile`
keeps it in `headers` like any other and its summary does not use it, the history and
the cards take levels from the match, and resume and replay from the save and the log,
so files from 0.13.1 and before (every player listed) read as they did. The gate's
rules-only games now write all three shapes (`tools/games.lua`). Every golden hash and
`tests/fixtures/cpu/choose.txt` are as recorded. Also: docs/SESSION.md's arc default
says what `plan.arcFor` has done since 0.10 (by distance, not by target).

For clients: sync the tag. 0.13.0, 0.13.1 and 0.13.2 share matches (no hash moves).
- **Web**: nothing but the sync; no code or test reads `[Throw Levels]`.
- **iPhone**: nothing but the sync.
- **Playdate**: `source/selftest/match-teams.lua` (around line 83) expects
  `[Throw Levels "k pro, l beginner"]` from a pass-and-play match; on 0.13.2 that file
  has no `[Throw Levels]`, so the selftest checks for its absence instead.
  `selftest/match-vs.lua` (`[^"]*pro"`) still passes. `docs/notes/saved-players.md`
  ("The game file") and the comment over `cpuLevel` in `scenes/match.lua` say the
  header names the computer's players.

## 0.13.1 (2026-11-21)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: 0.13.0 and 0.13.2 to 0.13.4.
- **For clients**: Sync the tag; the web's sheet tests and the Playdate's sheet scene
  follow the new position lines (docs/CLIENTS.md "0.13.1").

**0.13.1** (patch). The game file is Planet Kubb Notation 2, as pk-kubb-score released
it (`v2-2026.11`), in its canonical form: `[Notation "2"]` first, the `Base kubbs`,
`Batons` and `Opening` headers, the turn lines as before (the advantage line a bare
`A`), and positions as lines of their own in the notation's frame (across from the
left sideline, depth from the centre line, two decimals): a pitch line `@a` or `@b`
for the half under attack and a felled line `*a` or `*b` with a word per baton
(`notation.positionLines`, `notation.toPitch`, `notation.fromPitch`,
`notation.point`). The engine's own `(@ ...)` comments and its fork of the reader are
gone: `tests/vendor/pk-kubb-score/` is the released parser, canonical form and scorer
(`make sync-notation`, `SOURCE` names the tag), and the gate also reads every point
back and compares it with what the engine had. A line is written only when it can be
true and whole: no pitch line in a turn with a punishment kubb or with field kubbs
left from earlier turns, and a `-` for a baton whose kubb an earlier baton had moved.
Not yet written: the thrower's own half, the lay line `~` and the stance line `^`.
They need more kept in the score sheet, which is saved and hashed, so they come with a
minor. Nothing a seeded match does changes: every golden hash is as recorded, and a
save or recorded match from 0.13.0 loads unchanged. `core/gamefile` still reads the
older notation, the `(@ ...)` comments included (`tests/fixtures/legacy/`), and skips
position lines (`gamefile.isPosition`). Gone from `core/notation`: `pitchXY`,
`positions`, `batonCount`; new: `batonParts`.

For clients: sync the tag. A 0.13.0 client and a 0.13.1 client share a match (no hash
moves).
- **Web**: `sheet.shown` leaves position lines out, and `sheet.text` (COPY, DOWNLOAD,
  the upload, SHOW POSITIONS) has `@` and `*` lines where it had `(@ ...)` comments.
  Two tests that look for the comments follow: `tests/game/client.test.mjs` (shown
  against the file less its comments) and `tests/net/record.test.mjs` (`/\(@ /`).
- **iPhone**: nothing but the sync; the sheet's decoded fields are the same four. Run
  the sheet's snapshot again.
- **Playdate**: the sheet scene builds its lines from the file's text, so it skips a
  line where `gamefile.isPosition(line)` is true (it would draw blank).

## 0.13.0 (2026-11-21)

- **Throws**: changed: golden hashes moved; every one of the 15 matches.
- **Shares a match with**: 0.13.1 to 0.13.4. Not 0.12.
- **For clients**: Sync the tag; redraw the bars on every plan change, the Playdate plans
  a person's throw on `plan.meter()`, and the vendored directories gain `pitch`
  (docs/CLIENTS.md "History: from 0.9.0 to 0.13.0").

**0.13.0** (minor). A level is the computer's standard only, and every person throws on
one meter (the owner, 2026-11-21: "player level really should only mean for the
computer opponent. It doesn't mean anything for the human player. The human player
should be playing based on their capabilities."; docs/notes/throw.md "The person's
meter"). On 0.12 a person's perfect swing at a lone kubb 8 m away felled it 13%, 38% or
63% of the time by the level picked, because the level's nerves were drawn on the
person's throw and the level set the person's bars. The meter is set to the reference's
rows (docs/reference/PLAY.md): the recorded people throw like club players (about 27%
from 8 m), a newcomer like beginners, a master like pros. The beginner and club
computers move toward their rows; pro throws exactly as in 0.12.0.

What a player sees:
- **One meter for everyone.** The level a player, a thrower or `setLevel` names no
  longer changes their throw.
- **The bars go by distance.** Wide for a short throw, narrow for a long one: 5.6 and 21
  degrees either side at 4 m, 3.8 and 14.2 at 6 m, 2 and 7.5 at 8 m.
- **A degree is a degree.** Past the power bar the backswing counts one for one at every
  range, so the same backswing carries the same distance whatever the target.
- **The release sets the line.** A release past its bar pulls a baton off the line,
  0.15 degrees a degree: a late release (HIGH) pulls left, an early one (LOW) pulls
  right; inside the bar, none. The verdict says so: HIGH with PULLED LEFT, LOW with
  PULLED RIGHT.
- **An honest meter.** A steady swing inside both bars goes where it was aimed (a
  perfect swing fells a lone kubb at 4, 6 and 8 m every time; steady swings anywhere
  inside both bars 99 to 100%) and never comes back PULLED; every miss reads SHORT,
  LONG, LOW, HIGH, SHAKY or PULLED.
- **A person's kubb** keeps a clean hand (pro's) inside both bars and steady, and
  scatters with the shake and with how far past a bar the swing went.
- **The beginner computer** (swing scale 1.6 to 2.2) misses 43% of its field batons and
  clears about half its fields (it missed 33% and cleared 88%, better than beginner
  play); a newcomer wins about 52 games in 100 against it (was 3).
- **The club computer** (`nervesDeg` 0.8 to 0.5) fells 25% of base kubbs from 8 m (was
  19.5%, the bottom of club's 19 to 27); a typical player wins about 49 in 100 against it
  (about 60 at 0.8). Its field game is as before.

How: `plan.meters`, `plan.meter`, `plan.meterLevel`; `plan.solve` takes `q.meter` and
keeps the meter's table for the distance as the solution's `level`;
`plan.releasePull`, `plan.shakeCounts`, `plan.unshake` and `plan.scatterFor`. The
session plans a person's throw on `throw.meterFor(s)`, and `checkThrow` holds a person's
throw to the meter (and refuses any speed, of either sign, from a swing that counts as
no power). `autothrow.tune.swingScale.beginner` 2.2, `plan.levels.club.nervesDeg` 0.5.
The Gym's human thrower plans on the meter and takes a hand scale (`hand=` in a versus
spec); `tools/meterprobe.lua` measures the meter against the reference rows.

Golden corpus: every match moves (the club computer plays all of them): 15 matches,
579 action hashes. `tests/fixtures/cpu/choose.txt` is rewritten: 288 of its 480 setups
(every one thrown at beginner or club); `choose-0.11.txt` still matches with the plays
off and 0.12's beginner and club.

For clients: sync the tag.
- A person's level picker has no effect on their throw and can go (the fields are still
  taken and kept, so nothing breaks if it stays). The computer's level picker stays.
- The bars change with the throw's distance: the aim view's `plan.powerLo..powerHi` and
  `releaseLo..releaseHi` are the bars for the plan as it is, so redraw them whenever the
  plan changes (the circle or the stance moved), not once a throw.
- A release past its bar now comes back PULLED LEFT or RIGHT as well as HIGH or LOW
  (the verdicts' side cell); show it as you show the others.
- `checkThrow` on a person's throw checks it against the meter: a throw that fits lists
  every level and `atLevel` is true.
- Web and iPhone must both be on 0.13 to share a match.
- **Playdate** (the core, with its own call to `plan.solve`): the session does this for
  the web and the iPhone, but the Playdate builds a person's plan itself, so it passes
  `meter = plan.meter()` in place of `level` in that query and no `level` to
  `plan.launch`. Without it a person still throws on a level's bars and nerves, as on
  0.12.

**The pitch rename.** The shared-pitch module is `pitch`, as the clients and the pitch
server already say (the web's docs/PITCH-SERVER.md, "Naming"): the directory `room/` is
`pitch/`, its tables `tw.shared.*`, its calls `kubbCall("pitch.<name>")` (the same 37),
docs/ROOM.md is docs/PITCH.md. `room.<name>` stays as the old spelling of every call and
`tw.room` as the same table as `tw.shared`; an error names the call as it was made. No
call, field, document or result changes, and no hash moves. `make room-vectors`,
`tools/room-vectors.mjs` and `tools/room-scenarios.mjs` are gone, with the half of the
node test that compared the engine live with the web's modules: those modules have
called the engine since 0.3, so the comparison could only compare the engine with
itself. `tests/pitch/vectors/` is the same corpus, byte for byte, and is frozen;
`engine.json`'s `roomFrom` is `pitchFrom`, with the same commit.

For clients (the rename), at the same sync as the rest of 0.13:
- **Web** (`kubb.thingelstad.xyz`): add `"pitch"` to the engine directory lists and keep
  `"room"`, skipping a directory an engine does not have: `DIRS` in
  `tools/lua-bundle.mjs` (its `engineFiles` reads every listed directory of every
  carried engine, and 0.7 to 0.9 have only `room/`) and `ENGINE_DIRS` in
  `tools/vendor.mjs`. The newest engine's bundle modules are `pitch/lobby`,
  `pitch/seats`, `pitch/sync`, `pitch/js`, `pitch/engines` and `pitch/api`; its bundle
  sha256 is engine.json's only when the module names are these.
- **iPhone** (`throwingwood-apple`): add `pitch` to `engine_paths` in
  `scripts/vendor-engine.sh` and keep `room` (it copies what the tag has, so one list
  serves every tag). The loader reads paths from `engine.json`'s `files` and needs no
  change.
- **Both**: the bridges (`roomCall` in the web's `src/net/room-engine.js`,
  `PitchController.roomCall` and the direct `engine.call("room.…")` calls in the app)
  may keep saying `room.` while they also drive carried engines: 0.13 answers it. Move
  the prefix to `pitch.` at leisure, per engine when the bridge knows the engine's
  version (`pitch.` from 0.13 on), or everywhere once 0.7 to 0.9 are no longer
  carried. Carried engines 0.7 to 0.9 keep `room/` and `room.`.
- **Playdate**: nothing; it vendors `core/` only.

## 0.12.0 (2026-11-21)

- **Throws**: changed: golden hashes moved; m13 (a person's raise by hand); two matches
  added.
- **Shares a match with**: No other release. Not 0.11.
- **For clients**: Sync the tag and carry 0.12 beside the engines already carried; the
  Playdate's settle scene and pass and play choose their raising (below).

**0.12.0** (minor). The defender's raising goes by who defends (raise.par, Q7;
Jamie's decision of 2026-11-21), and the pro computer attacks with two new plays, so
that a pro who defends well also attacks well: `inkast.depth` (it lays its kubbs in
columns down the baton's path) and `field.line` (it stands where the kubbs line up).
The club and beginner computer throw exactly as in 0.11.2: club is to be retuned as a
whole in a later release against its new target (a typical online player wins about
four games in ten), so it gets none of the new plays now. A 0.11 match replays
differently on 0.12 from its first raise the new policy decides otherwise or its first
pro computer throw a play changes, and the room refuses a match between 0.11 and 0.12.

What a player sees:
- **The computer raises by its level** (`core/cpu.raising`): pro by the attacker's
  batons (`par`, built in 0.11.2), club `apart` as before (what club players do: spread
  the kubbs), beginner `first`, standing in for a random end until Choose has a random
  stream of its own.
- **A person gets the engine's best advice, `par`** (`cpu.advice`): when the engine
  raises their kubbs (RAISING: AUTOMATIC), and as the end offered first when they raise
  by hand (the session's `need.default`; a `raise` action with no choice takes it).
- **The pro computer lays columns** (`inkast.depth`, `core/cpu` depthSpot): the
  kubbs end to end down the baton's path, 4 cm apart, four to a column and none nearer
  the centre line than 4.35 m, with the row's dead landing and roll; then the next
  column beside the last. A defender raises a lying kubb only along its length, so a
  column stays one lane whichever ends are chosen. Until now it laid a row across, as
  club still does.
- **The pro computer stands where the kubbs line up** (`field.line`, `core/cpu`
  lineChoice, `read.lineLane`): for each standing field kubb, straight behind it and
  the point on the throwing line that puts it and a kubb behind it one behind the other
  (and a step along the line when straight behind is no good), scored by the lane along
  that line times the chance of hitting from there; never through the king, past a kubb
  in front, or within 0.3 m of a field kubb in its own half (II.B.11).
- Both are in `cpu.tune`, switched by level and off entirely (`on = 0`); the Gym reaches
  every number (`--set cpu.tune.line.pro=0`). Neither draws from a random stream (a
  level knows a play or does not), so Choose still has no stream of its own and the
  throw's stream is drawn as before.
- The computer's raise keeps its reason in `cpu.last` (`kind = "raise"`, at pro
  `why.play = "raise.par"`), never on the game, an action or anything hashed; a throw's
  names `field.line` or `inkast.depth` when they chose it. `core/plays` has `raise.par`,
  `field.line` and `inkast.depth`.

How: `match.settle` raises each kubb with the defender's policy,
`match.raisePolicy(m, side)`. It knows the computer's sides from `match.new`'s new
`cpu` (a list or set of sides; `{}` for none) or, without it, from the mode
`Vs Playdate` (Team B), and each computer side's level from the lineup (none:
`autothrow.tune.level`). `match.new`'s `raising = { A, B }` names a side's policy
outright. Neither is saved; the mode is. A match that says none of it raises every kubb
with `game.raisePolicy`, `apart`, exactly as before (the rules are unchanged).

Golden corpus: the twelve computer matches (m01 to m12) play the club computer on both
sides and keep every 0.11.2 hash. m13 (a person against the club computer) moves from
action 52, the person's raise by hand with the end offered first, now `par`. Two
matches are new in 0.12.0: m14 (a person raised automatically against the pro
computer, seed 1027) and m15 (the beginner computer both sides, seed 1015). 15 matches,
599 action hashes.
`tests/fixtures/cpu/choose.txt` is rewritten (`tools/cpufixture.lua`): against 0.11.0's
fixture 1464 lines of 480 setups move, all pro decisions a play now makes (22 of 62 pro
batons and 34 of 54 pro tosses); no beginner, kid or club decision differs from 0.11.0.
0.11.0's fixture is kept as `choose-0.11.txt` and still passes untouched with both
plays off. `make games`: the 500 rules games are 0.11.2's; its five physics matches play the
club computer both sides, which throws and raises as on 0.11.2, and pass the notation
gate with no warnings.

The Kubb Gym, 0.11.2 against 0.12.0 (300 matches a configuration, seed 1;
docs/notes/gym.md, "Raising by level" and "The attacker's plays"). The computer's rows
beside their target; bold moved past 2.58 standard errors:

| computer | 0.11.2 | 0.12.0 | target |
|---|---|---|---|
| pro: field batons that took two | 22.2% | 22.2% | 17 to 23 |
| pro: ... three or more | 4.9% | **6.8%** | 12 to 18 |
| pro: missed | 14.6% | **16.9%** | 12 to 19 |
| pro: turns that cleared the field | 77.0% | 78.5% | 87 to 94 |
| pro: turns from an advantage line | 20.1% | 18.7% | 8 to 15 |
| pro: turns a game | 12.2 | 12.3 | 6 to 10 |
| pro: standing kubbs touching another | 4% | **30%** | 60 to 90 |
| beginner: field batons that took two | 6.3% | **8.5%** | 1 to 5 |
| beginner: ... three or more | 0.5% | **0.8%** | 0 to 1 |

Club's rows are 0.11.2's to the last figure (the same games). The beginner's moved by
its raising (`first`) only; a person's, by `par`: the human thrower's took two 10.4% to
9.6% at beginner and 8.5% to 6.9% at club (target 8 to 13: now under it).

Pro is partly toward real play: three or more up from 4.9% to 6.8% (still about half
the real figure), took two in range, and turns cleared and turns a game back where
0.11.2 had them, which the raising alone had pushed away; cleared turns (78.5% against
87 to 94) and game length (12.3 turns against 6 to 10) are still short of real play.
Side against side the 0.12.0 pro beats 0.11.2's pro (`raise=apart`, the row, both
plays off) 79.0% and 81.3% (seeds 1 and 2). Pro over club 97.0% and 97.2%, club over
beginner 93.5% and 94.1%, pro over beginner 99.8% and 100% (0.11.2: 96.0, 93.7, 99.7).
The human thrower against the computer at the same level: beginner 97.8% and 97.6%,
club 15.7% and 16.8% (0.11.2: 12.3%; the person's `par` raising), pro 0.2% and 0.0%.
Against this attacker `par` and `apart` are level at pro (50.3%, 51.8%; 76.8% against
the old attacker) and `par` beats the same-end policies 55 to 57, so `par` stays. A
beginner raising `first` loses to one raising `apart`, 40.2% (36.8 to 43.5).

What it costs: a `par` decision with eight kubbs still lying takes about 0.12 ms in
desktop Lua (0.11.2's measure), against 0.001 ms for `apart`; it now runs at every pro
raise and every person's automatic raise. A `field.line` decision at ten standing field
kubbs in a tight group makes 23 lane tests (at most 55, and four more for each kubb whose
straight stance is no good) and takes about 0.11 ms in desktop Lua against 0.016 ms
without; a pro `inkast.depth` toss about 0.018 ms against 0.003. None has been timed on a
Playdate.

For clients:
- Sync the tag. Rooms refuse mixed minors, so a client that shares matches carries
  0.12 beside the engines it already carries.
- The attacking plays need nothing from any client: they are inside
  `autothrow.choose`, which every client already calls for the computer's throws. Only
  the pro computer plays differently; a client that offers club or beginner shows the
  same computer as on 0.11.2, apart from a person's raising (`par`) and the beginner's
  own (`first`).
- **Web and iPhone** (the session): nothing to pass. The session hands its `cpu` option
  to the core, so the computer raises by its level, a person's automatic raising is
  `par`, and `need.default` for a raise by hand is `par`. Offer `default` first, as
  before; a `raise` action with no choice now takes it.
- **Playdate** (the core, `match.new` directly): in VS PLAYDATE (`mode = "Vs
  Playdate"`) the core infers that Team B is the computer, so the Playdate raises by
  its level and a person's kubbs raised by `match.setup` (the AUTOMATIC option) go up
  by `par`, with no code of its own; a resumed match keeps it (the mode is saved). Two
  things need its own change: `scenes/settle` picks the end it offers first, and REST
  OF GAME's raises, with `g.raisePolicy` (still `apart`); to give a person the
  advice there it passes `tw.match.raisePolicy(m, side) or g.raisePolicy` instead. And
  PASS + PLAY with AUTOMATIC raising says nothing of sides, so it keeps `apart` unless
  it passes `cpu = {}` to `match.new` (again on resume: `m.cpu = {}`). Passing nothing
  keeps 0.11's raising exactly.

## 0.11.3 (2026-11-21)

- **Throws**: same: no golden hash moved (all 532 golden action hashes match 0.11.2).
- **Shares a match with**: 0.11.0 to 0.11.2.
- **For clients**: Sync the tag; nothing else changes.

**0.11.3** (patch). The defender's raising by side and two attacking plays for the
computer, built switched off (docs/notes/computer-player.md, "How a play gets in"):
- **Raising by side**: `match.settle` raises each kubb with the defender's policy,
  `match.raisePolicy(m, side)`: the computer's by its level (`core/cpu.raising`,
  `cpu.raise`, its reason in `cpu.last` with `kind = "raise"`), a person's by the
  engine's advice (`cpu.advice`), which is also the session's `need.default` for a
  raise by hand (a `raise` action with no choice takes it). The match knows the
  computer's sides from `match.new`'s new `cpu` (a list or set of sides; the session
  passes its own `cpu` option) or, without it, from the mode `Vs Playdate` (Team B);
  `match.new`'s `raising = { A, B }` names a side's policy outright. Neither is saved;
  the mode is. Every level and the advice are `apart`, so every side raises as before.
- **`field.line`** (`core/cpu` lineChoice, `read.lineLane`): stand on the throwing line
  where the kubbs line up behind the front one, scored by the lane along that line
  (weighed as `raise.par` weighs a pair) times the chance of hitting from there; never
  through the king, past a kubb in front, or within 0.3 m of a field kubb in the
  thrower's own half (II.B.11).
- **`inkast.depth`** (`core/cpu` depthSpot): lay the kubbs end to end in columns down
  the baton's path, 4 cm apart, four to a column and none nearer the centre line than
  4.35 m, with the row's dead landing and roll.
- Both plays are in `cpu.tune`, switched by level (`0` at every level) and off entirely
  (`on = 0`); the Gym reaches every number (`--set cpu.tune.line.pro=1`). Neither draws
  from a random stream. `core/plays` has `raise.par`, `field.line` and `inkast.depth`
  with no levels: no level uses them yet. The Gym's plain run, `tools/physmatch.lua`
  and a `versus` team that names no `raise=` raise as the engine raises such a side
  (`apart` here).

No level uses any of it: the computer throws and raises exactly as on 0.11.2. All 532
golden action hashes match 0.11.2, `tests/fixtures/cpu/choose.txt` (0.11.0's) still
passes untouched (`tools/cpufixture.lua` writes it again byte for byte), and
`tools/physdump.lua`'s output is the same byte for byte. The tests switch each play
and the raising on inside the test to prove what it does.

Measured switched on through the Gym, as Jamie decided they are to be enabled (pro
`par`, club `apart`, beginner `first`, a person `par`; `field.line` and `inkast.depth`
at pro; docs/notes/gym.md, "Raising by level" and "The attacker's plays"): the pro
computer with both plays beats the pro without them 79.4% and 79.9% (seeds 1 and 2),
and beats 0.11.2's pro 79.0% and 81.3%; its field batons that took three or more go
from 4.9% to 6.8% (the target is 12 to 18). With the plays, `par` and `apart` are level
at pro, and `par` beats the same-end policies 55 to 57. At club the column wins too
(58.8%, 62.0%) but moves club away from real play, so it is to stay off at club.
Switched on, a `par` decision with eight kubbs still lying takes about 0.12 ms in
desktop Lua (0.001 ms for `apart`), a `field.line` decision at ten standing field kubbs
about 0.11 ms (0.016 ms without) and a pro `inkast.depth` toss about 0.018 ms (0.003).

For clients: sync the tag; nothing else changes. The session passes its `cpu` option to
the core; a client passes nothing new. This is also the first tagged version to carry
the name generator (`core/namegen`, `core/namewords`, docs/NAMES.md), which reached
main after 0.11.2 was tagged and changes nothing a seeded match does.

## 0.11.2 (2026-11-21)

- **Throws**: same: no golden hash moved (all 532 golden action hashes match 0.11.1).
- **Shares a match with**: 0.11.0, 0.11.1 and 0.11.3.
- **For clients**: Sync the tag; nothing else changes.

**0.11.2** (patch). A raising policy that counts the attacker's batons,
`raising.policies.par` (raise.par, raise.across), built switched off: the end that
leaves the fewest kubbs one behind another on a baton's path, seen straight down the
pitch and from both ends of the throwing line, with a plan over the kubbs still lying.
Its numbers are `raising.tune.par*`. A decision with eight kubbs still lying takes about
0.12 ms in desktop Lua (apart 0.001 ms, the `raising.options` every raise already pays
0.017 ms), a few hundred pair tests and a dozen small tables. `Game:context` gives each other kubb its `kind`,
so the policy leaves base kubbs out. Nothing uses `par` yet: `apart` is still every
level's policy and auto raise's, and all 532 golden action hashes match 0.11.1. The
Gym's measure is in docs/notes/gym.md, "Raising by the attacker's batons".

For clients: sync the tag; nothing else changes.

## 0.11.1 (2026-11-21)

- **Throws**: same: no golden hash moved (all 532 golden action hashes match 0.11.0).
- **Shares a match with**: 0.11.0, 0.11.2 and 0.11.3.
- **For clients**: Sync the tag; nothing else changes.

**0.11.1** (patch). The computer player in the parts its design calls for
(docs/notes/computer-player.md), with no change in play: `core/read` (the situation:
the field kubbs near each basket, the lying kubbs near one and the innermost of them,
the clear spot test, a front kubb's lane), `core/plays` (the three plays 0.11.0
carries out: `inkast.corner`, `inkast.roll`, `field.roles`) and `core/cpu`
(`cpu.decide(s, r, level)`: the choices `autothrow.choose` made, in the same order,
returned as an intent and a reason). `autothrow.choose` keeps its signature and its
result, and is now `cpu.decide` then the hand; `autothrow.basket` and `autothrow.spot`
stay as names for `cpu.basket` and `cpu.spot`. Every tune number stays in
`autothrow.tune`. The reason is not on the throw's table, which reaches the session's
actions and recordings: the last decision is `cpu.last`. `make refcheck` also checks
that every id in `core/plays.lua` is a play in `docs/reference/plays/`.
`tests/fixtures/cpu/choose.txt`, written by 0.11.0, holds every field of
`autothrow.choose`'s result and the next number of its stream over 480 seeded setups;
0.11.1 matches it in every field (floats to one part in 10^9, since desktop maths
libraries differ in a last digit). All 532 golden action hashes match 0.11.0, and
`tools/physdump.lua`'s output is the same byte for byte.

For clients: sync the tag; nothing else changes. The core has three more files, all
imported by `core/autothrow`.

## 0.11.0 (2026-11-21)

- **Throws**: changed: golden hashes moved; the golden corpus is new.
- **Shares a match with**: 0.11.1 to 0.11.3. Not 0.10.
- **For clients**: Sync the tag and carry 0.11 beside the engines already carried; pass a
  kubb throw's `launch.scatter` through; `world.launchDrill` takes the scatter.

**0.11.0** (minor). A thrown kubb can land dead and roll, and the three levels throw
their kubbs in differently (Jamie, 2026-11-21: "Spinning is the key to kubbs touching.
By spinning they land and then roll into each other"). Every drilled kubb lands
differently, so the golden corpus is new. A 0.10 match replays differently on 0.11,
and the room refuses a match between 0.10 and 0.11.

What a player sees:
- **The dead landing.** A spun kubb that arrives nose first, on line and not tumbling
  stops where it touches: no bounce, no run-on. One that flies wrong bounces with its
  spin and goes where it goes, as before. A kubb with no taps is never caught.
- **The roll.** A caught kubb lies down and rolls the way it was spun: on grass about
  5 cm for one tap, 16 for two and 33 for three. Sand rolls less, snow a little more.
- **The aim counts both.** The marker is where a clean throw rests, whatever its taps
  (`drill.tune.slide` measured again, `drill.tune.roll` new, `drill.rollFor`). A
  one-tap drill at the default arc was aimed 24 cm short for a run-on it no longer has.
- **The throw level sets the hand.** `plan.levels` has `drillScatter` (beginner 2,
  club 1, pro 0.35): how unsteady the release is, and so how often a kubb is caught.
  A clean pro drill is caught 96 times in 100 and rests 6 cm from its mark; club about
  half the time.
- **The spiral goes the taps' way.** A left spin is now as steady as a right one. The
  launch's spin for no taps is still +3 rad/s; for any left spin it is 6 rad/s more
  to the left than 0.10 gave.
- **The computer's inkast goes by its level** (`autothrow.tune.inkast`). Beginner:
  every kubb at the basket, no spin, a loose hand. Club and pro: one tap toward the
  sideline, each kubb laid flank to flank with the last in a row; they differ in the
  hand.
- A lying kubb that rolls is no longer stopped in a step by the turf
  (`world.tune.kubbSpinHold`), so a struck kubb can roll a little farther.

The Kubb Gym, 0.10.0 against 0.11.0 (300 matches a configuration; real games beside):

| computer | beginner | club | pro | real |
|---|---|---|---|---|
| lying kubbs touching another after an inkast of 3 or more | 15% to 7% | 17% to 40% | 20% to 66% | |
| such inkasts with 3 or more touching in a chain | 5% to 2% | 7% to 22% | 12% to 57% | |
| ... with 5 or more | 0 to 0 | 0.1% to 1.1% | 0.6% to 9.5% | |
| a drill rests from its mark | 0.28 to 0.53 m | 0.28 to 0.21 m | 0.27 to 0.06 m | |
| batons that took two | 9.9% to 6.3% | 12.3% to 13.1% | 15.6% to 22.2% | 16% |
| batons that took three or more | 1.2% to 0.5% | 1.9% to 1.9% | 2.9% to 4.9% | 10% |
| turns that cleared the field | no change | 70.6% to 73.1% | 67.8% to 77.0% | 83.4% |
| kubbs rethrown | 1.9% to 4.6% | 2.1% to 1.5% | 2.0% to 0.3% | 14.1% |
| turns a game | no change | no change | 15.7 to 12.2 | 8.9 |

The human thrower (it now spins as the computer at its level does): batons that took
two 8.2% to 10.4% at beginner, 4.2% to 8.5% at club, 2.1% to 4.1% at pro; kubbs
rethrown 10.3% to 3.7%, 13.1% to 9.3%, 18.7% to 14.2%. No throw failed to settle in
1800 matches.

Known gaps:
- The catch is a rule standing in for turf, not contact physics (docs/notes/physics.md
  "The dead landing").
- Triples are still short of real play (pro 4.9% of batons against 10%), and a pro's
  6 or 7 kubbs touching is rare (5 or more in 1 inkast in 10). The row lies across the
  throw, and the defender raises each kubb away from its neighbours.
- Rethrows are far under real play at every level (the hand's worst throws are not
  bad enough).
- A beginner's unspun kubb rests 16 cm short of its mark on average: the no-spin aim
  was measured with the ordinary hand, not the beginner's.
- Three taps roll 33 cm, more than "one or two rolls".

For clients:
- Sync the tag. Rooms refuse mixed minors, so a client that shares matches carries
  0.11 beside the engines it already carries.
- A kubb throw's `launch` has a new number, `scatter` (the level's `drillScatter`);
  pass it through as the other launch fields are. `checkThrow` refuses a kubb throw
  whose scatter is not its level's.
- `world.launchDrill` takes the scatter as its last argument (nil: 1).
- The spin control's meaning is unchanged (-3 to 3 taps, + rolls right); what is new
  is that the roll is real and aimed for, so a spin control can say so.
- The Playdate vendors the core only; its drills change with it.

## 0.10.0 (2026-11-20)

- **Throws**: changed: golden hashes moved; the golden corpus is new.
- **Shares a match with**: No other release. Not 0.9.
- **For clients**: Sync the tag; the web and the iPhone carry 0.10 beside 0.9; read
  `aim.controls.arc.default` from each view.

**0.10.0** (minor). Four fixed assumptions about a throw are replaced by what the
throw itself is doing (Jamie, 2026-11-20: "arc based on target is just obviously
wrong"), so the golden corpus is new. A 0.9 match replays differently on 0.10, and the
room refuses a match between 0.9 and 0.10.

What a player sees:
- A baton's default arc goes by how far away the target is, never by what it is. Half
  past 5 at 2 m and under, 4 o'clock at 8 m, a line between (`plan.arcFor(kind, d)`,
  `throw.defaultArc`). A 5 m field throw peaks about waist high. Until now a base kubb
  was lobbed at 3 o'clock from any distance, the king at half past 3 and a field kubb
  at 4 o'clock.
- A baton's nerves go by how far the throw is, not by how far back the arm went
  (`plan.nervesBack`). A low throw needs more backswing than a lobbed one to the same
  spot; it is no longer a wilder throw for it.
- A thrown kubb leaves the hand square to the arm: its nose is 90 less the loft below
  the horizontal (`drill.noseFor`), whatever arc was planned. At the default arc that
  is 43 degrees (it was 45); a low drill leaves nose well down and tumbles on more.
- The aim of a thrown kubb counts its spin (`drill.tune.slide` has a table per spin,
  measured again). A spun kubb stops shorter; on grass from 6 m at the default arc it
  runs on 0.72 m with no spin and 0.17 m with one tap, and until now both were aimed
  0.75 m short.
- The computer spins every kubb one tap. Its spin went by its level's name
  (beginner none, club one, pro two).

The Kubb Gym, 0.9.0 against 0.10.0 (300 matches a configuration; real games beside):
- Computer club: field batons missed 41.7% to 24.1% (real 24.7%); turns that cleared
  the field 54.0% to 70.6% (real 83.4%); a baton taking two 4.7% to 12.3% (real
  16.0%); king shots 74.2% to 91.4% (real 83.8%); kubb groups 1.05 m to 0.32 m from
  their centre; kubbs rethrown 19.4% to 2.1% (real 14.1%); turns a game 22.4 to 17.1
  (real 8.9).
- The human thrower at club: field batons missed 49.1% to 40.9%.
- Worse, and open: the computer now drills better than real players (2% rethrown
  against 14%), the pro computer takes a base kubb from an advantage line 80% of the
  time (real 51.7%), and the beginner's batons come down on a kubb's top more often
  (human beginner 13.9% to 19.0% of batons at kubbs).

Not in this release: a thrown kubb's loft still does not go by its distance. At the
low arc a real 8 m kubb is thrown on (as high as the player), the engine's kubb lands
and runs on 1 to 2 m on grass, where real ones stop within 0.3 m. That is the landing
on grass, and it comes first.

For clients:
- Sync the tag. Rooms refuse mixed minors, so the web and the iPhone carry 0.10 next
  to 0.9 for 0.9 matches.
- `view.aim.controls.arc.default` now moves as the stance or the circle moves, until
  the player sets the arc. Nothing else in the view or the calls changes.
- `autothrow.tune.drillSpin` is a number, `plan.tune.arc` holds only `drill`, and
  `drill.body`'s fifth argument is the loft, not a loft difference.

## 0.9.0 (2026-11-20)

- **Throws**: changed: golden hashes moved; the golden corpus is new (13 matches, header
  0.9.0).
- **Shares a match with**: No other release. Not 0.8.
- **For clients**: Sync the tag; the plan's sliders from `view.aim.controls`, the Computer
  and scene options, a throw action's `plan`, and the Playdate's changes (below).

**0.9.0** (minor). Physics and the computer change what a seeded match does, so the
golden corpus is new (13 matches, 523 action hashes, header 0.9.0). A 0.8 match
replays differently on 0.9, and the room refuses a match between 0.8 and 0.9.

What a player sees:
- A kubb held up by the ground alone comes to rest only on a face, never balanced
  on an edge or a corner.
- Batons aim lower, at a kubb's body rather than its top (`aimHeightShare` 0.5 to
  0.3), so fewer bounce off the top.
- The computer steps up to a kubb a step away from the line (`minRange` 2.0 to
  0.25 m) and throws the low, hard point-blank baton.
- The computer's target label names the kubb it is aiming at.
- A kubb's spin is kept for the side's next kubb in the inkast turn, and goes when
  the turn ends, the side changes or a match starts. Arc and tilt go back to the
  plan's own at every throw.
- Tilt, arc and spin take any value in their range, not only the steps.
- The computer's level (beginner, club or pro) and the scene are match options.
- The Playdate's match options have no kubb set row. Sets are a web and iPhone look.
- A save keeps automatic raising for the rest of the match.

For clients:
- Sync the tag. Rooms refuse mixed minors, so the web and the iPhone carry 0.9 next
  to 0.8 for 0.8 matches.
- Web and iPhone: draw the plan's sliders from `view.aim.controls`
  (`{ min, max, value, default, tick, step, unit, scope }`) and call `setArc`,
  `setTilt` or `setSpin` with any value. The step calls are unchanged.
- Web and iPhone: offer Computer (from `MATCH_OPTIONS`) and a scene, and pass
  `computer` and `scene` to `setOptions` (the same call as the other options) and to
  a solo `newMatch`. In a room they are kept in the document's top-level `settings`,
  not in `options`, so a 0.8 client's lobby write keeps them: read every option, with
  defaults filled in, from the new room call `optionsOf { doc }`, not from
  `doc.options` (docs/ROOM.md difference 9). Club and day,
  the defaults, are not written, so a start without them is unchanged. A scene is an
  id of lowercase letters, digits and hyphens, up to 24 characters
  (`room/lobby.isScene`). Draw `view.scene`, and draw an unknown one as day.
- A person's throw action now carries `plan` (`{ release, tilt }` or
  `{ release, spin }`). Send the action as `frame` returns it.
- Playdate: a d-pad tap moves a control one tick (`plan.tune.arcTickDeg`,
  `tiltTickDeg`, `spinTick`); held, it slides a tick a frame, clamped by
  `plan.clampRelease`, `clampTilt` and `clampSpin`.
- Playdate: keep a kubb's spin for the turn as the session does, or decide not to.
- Playdate: show the COMPUTER row from `core/matchopts`. Give each computer
  player `opts.computer` as its level, so the game file and a resume carry it.
- Playdate: drop its SET filter. `matchopts.apply` no longer sets `opts.set`.
- Playdate: pass `autoRaise` (true, or nil for by hand) to `save.write`. It comes
  back from `save.unpack`, so the side file can go.
- A client that throws the computer's batons through `autothrow.launch` now gets
  the plan's hand (`handZ`, `handFwd`, `handTip`), as the session throws them.
- Known gap: `checkThrow` takes a forged `noseDown` on a drill released very early
  or at the sky end (docs/SESSION.md "What a server can prove").

## 0.8.2 (2026-11-20)

- **Throws**: same: no golden hash moved (all 505 reference action hashes match 0.8.1).
- **Shares a match with**: 0.8.0 and 0.8.1.
- **For clients**: Sync the tag; nothing else changes.

**0.8.2** (patch). A short baton's plan skips the carries whose answers it already
has: the aim height's last `speedForCarry` repeated the one made for its answer, and a
bisection whose ends are neighbouring floats (only a 32-bit float gets there) stops;
`flight.carry` works its step's constant products out once, grouped as before. About
10% off `plan.solve` at 1 m on the desktop. Every number `plan.solve`, `flight.handAt`
and `flight.carry` return is the same as in 0.8.1 bit for bit, on doubles and on 32-bit
floats: `tests/lua/planref.lua` keeps 0.8.1's plan and the identity tests compare the
two over 431,516 cases on the desktop and under wasmoon. All 505 reference action
hashes match 0.8.1 (the corpus keeps its 0.8.0 header).

For clients: sync the tag; nothing else changes.

## 0.8.1 (2026-11-20)

- **Throws**: same: no golden hash moved (all 505 reference action hashes match 0.8.0).
- **Shares a match with**: 0.8.0 and 0.8.2.
- **For clients**: Nothing for a client that carries one engine; one that carries several
  uses the new room calls from its newest engine.

**0.8.1** (patch). Several engines in one room (docs/ROOM.md "Engines in one match",
docs/VERSIONING.md "Carrying several engines"). New room calls: `engineFor` (the room's engine:
the newest major.minor that the host and every player carry, or null with who is
missing it), `carried` (what a member's presence says it carries), `announce` (the
presence a client carrying several sends: `engines`, and `engine` as the room's engine
marked `+engines`), `speakAs` (the members as a host passes them to its START on the
room's engine) and `compareEngines`. A client carrying several engines speaks down: it
announces the room's engine and runs the lobby, START and the match on that engine's
own calls, so a client carrying one (every earlier release, the iPhone's TestFlight
build among them) agrees with it unchanged. Nothing else changes: `startCheck`,
`startMatch`, `mayPlay` and every other call decide exactly as in 0.8.0, `constants`
is unchanged, and all 505 reference action hashes match 0.8.0 (the corpus keeps its
0.8.0 header).

For clients: sync the tag. A client that carries one engine need do nothing; one that
carries several uses the new calls from its newest engine (they are not in 0.8.0 or
earlier) and every other call from the engine the room or the match runs on.

## 0.8.0 (2026-11-20)

- **Throws**: same: no golden hash moved, but a person's baton under 2 m throws
  differently, so a minor; a thirteenth match added.
- **Shares a match with**: 0.8.1 and 0.8.2. Not 0.7.
- **For clients**: Sync the tag; the web and the iPhone move to 0.8 together; a test that
  pins the corpus at twelve matches needs thirteen.

**0.8.0** (minor). A person's baton planned under 2 m (`flight.tune.nearM`, the
stance to the circle) is now a low, firm bowl: the hand lower and ahead of the feet,
the baton tipped toward the kubb, the loft flatter, the aim into the kubb's face, an
arrival turn that comes in flat or end over end rather than end down, and a swing past
the power target heaving the baton up over the kubb (docs/notes/throw.md "The hand at
a short throw"). What did not change: every throw planned at 2 m and over, every
computer throw (the computer never stands nearer than 2 m) and every drilled kubb are
bit-identical to 0.7.4, and all 437 reference action hashes match it. It is a minor
version all the same: the action's format is unchanged, and the hand is worked out
from the action's stance and circle, so a 0.7 client applying a 0.8 player's short
baton throws it from the feet and falls out of step from that throw on. What it costs:
the web and the iPhone move to 0.8 together (the room already refuses a match between
0.7 and 0.8, docs/ROOM.md), and a kept 0.7 match with a person's baton under 2 m
replays differently on 0.8 from that throw on. The golden corpus gains a thirteenth
match that throws such batons (docs/DETERMINISM.md "The gate"); its header is 0.8.0.
`checkThrow` (a server's `checkThrows`) holds a short baton's loft to what
`plan.launch` gives it, the share and the heave included.

For clients: sync the tag; no action, snapshot, document or recording format changes,
and no session call or field is added. `flight.handAt(d)` (new in the core) returns
five values: the hand's height, how far ahead of the feet it lets go, the share of the
loft kept, the short throw's share s and the tip; `plan.solve`'s result gains
`handZ`, `handFwd`, `loftShare`, `handTip` and `nearShare` for a baton. The aim arc
(`aim.arc`) already starts at the hand and ends where the throw meets the aim; it is
the planned arc, so it neither tips nor shows a live swing's overpower. A client
whose own test pins the corpus at twelve matches (the iPhone's `GoldenTests`) needs
thirteen.

## 0.7.4 (2026-11-20)

- **Throws**: same: no golden hash moved (all 437 reference action hashes match 0.7.3).
- **Shares a match with**: 0.7.0 to 0.7.3.
- **For clients**: Nothing must change (output only).

**0.7.4** (patch). The short words of a resignation (`need.short`, `last.short`) are `"RESIGNED"`: the ruling begins with the team's name
(`"Riverside resigned: Oak wins"`), so no rule matched and the words were cut to 12
characters (`"RIVERSIDE RE"`). Words no rule knows are now cut at a word.
`setClient` returns `{ client, location }` with `location` always the game file's
Location line (`"Playdate"` when none is given); the web and the iPhone app pass
`location = "throwingwood.com"`. The location reaches the live sheet, the over card's
file and a replay's, and is in no snapshot, document or hash. Output only: no throw,
action, snapshot, document or file format changes, and all 437 reference action
hashes match 0.7.3.

## 0.7.3 (2026-11-19)

- **Throws**: same: no golden hash moved (all 437 reference action hashes match 0.7.2).
- **Shares a match with**: 0.7.0 to 0.7.2 and 0.7.4.
- **For clients**: Nothing must change.

**0.7.3** (patch). A server checking a shared match in one pass (`replayLoad` with
`document`) no longer measures the whole room document on every action. The log
budget's measure, the document's size counted as the room counts it, is now worked out
as the size with an empty log plus each entry's size, kept once measured, plus the
commas between them (`lobby.docSize`), which is the same number exactly: every piece of
the text starts and ends on an ASCII character. The cost of `document` had grown with
the square of the match's length (a 400-action match took several times as long as
the replay without it). No throw and no document changes: the log is dropped at the
same action as before, live play and the room's `commitAction` call measure as they
did, and all 437 reference action hashes match 0.7.2.

## 0.7.2 (2026-11-19)

- **Throws**: same: no golden hash moved (all 437 reference action hashes match 0.7.1).
- **Shares a match with**: 0.7.0, 0.7.1, 0.7.3 and 0.7.4.
- **For clients**: Nothing must change; snapshots, actions and recordings only gain
  fields.

**0.7.2** (patch). What a server needs to check and publish a shared match against
the computer (docs/SESSION.md "What a server can prove"): `replayLoad` options
`checkCpu` (the computer's throws made again from the snapshot; `forged`, `forgedAt`),
`checkThrows` (a person's throws held to bounds worked out from the code;
`outOfBounds`, `outOfBoundsAt`) and `document`, with `replayFinish`,
`replayDocument`, `refusedAt` and standing counts per step; `checkThrow`,
`checkStart` and `renameStart`. Rulings carry codes beside their words. The wide view
also un-turns a recording's landing, rest and first hit. `setClient` takes a
`location` for the game file's Location line (default `"Playdate"`, as before).
Snapshots, actions and recordings keep their shape (fields only added). All 437
reference action hashes match 0.7.1.

## 0.7.1 (2026-11-19)

- **Throws**: same: no golden hash moved (all 437 reference action hashes match 0.7.0).
- **Shares a match with**: 0.7.0 and 0.7.2 to 0.7.4.
- **For clients**: Nothing must change; older game files still read.

**0.7.1** (patch). The game file writes fewer player names: no prefix on a throw by a
one-player team, and the player's initial (or the shortest start that tells two apart)
on a team of more, with `[Team X Players]` and `[Throw Levels]` naming the same ids.
Only the rendered file changes; game state, snapshots and saved history keep the full
ids, and older files still read. All 437 reference action hashes match 0.7.0.

## 0.7.0 (2026-11-18)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: 0.7.1 to 0.7.4. Not 0.6.
- **For clients**: The straight-through practice input and its three exercises are gone.

**0.7.0**. Retires the straight-through practice input and its three exercises. The crank, pointer dial and touch pendulum follow the 0.5.1 throw model.

## 0.6.0 (2026-11-18)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: No other release.
- **For clients**: Nothing must change: existing match actions keep their physics and wire
  format.

**0.6.0**. A straight-through input and three practice exercises. Existing match actions retain their physics and wire format.

## 0.5.1 (2026-11-18)

- **Throws**: same: no golden hash moved (all 437 reference action hashes match 0.5.0).
- **Shares a match with**: 0.5.0.
- **For clients**: Nothing must change.

**0.5.1** (patch). A compact practice checkpoint replays the reported throw,
including accumulated wood and its surface. All 437 reference action hashes match 0.5.0.

## 0.5.0 (2026-11-18)

- **Throws**: changed: golden hashes moved.
- **Shares a match with**: 0.5.1. Not 0.4.
- **For clients**: Sync the tag; match hashes change.

**0.5.0**. Baton rotation follows the thrower’s level. Skilled computer players add
drill spin. Slow contact wakes resting pieces. These changes alter match hashes.

## 0.4.1 (2026-11-18)

- **Throws**: same: no golden hash moved (the 453 reference action hashes).
- **Shares a match with**: 0.4.0.
- **For clients**: Nothing must change; the new fields are optional, for presentation.

**0.4.1** (patch). Optional dial band crossings, contact strengths and baton ground
landings for presentation. The 453 reference action hashes and wire formats are unchanged.

## 0.4.0 (2026-11-17)

- **Throws**: same: no golden hash moved (all 453 reference action hashes).
- **Shares a match with**: 0.4.1. Not 0.3.
- **For clients**: Nothing must change; existing actions and snapshots remain readable.

**0.4.0** (minor, additive input API). A touch pendulum feeds the existing swing at
120 Hz. Human throw actions, recordings and crank traces can carry optional tuning
metadata. Existing actions and snapshots remain readable. As with 0.3.0, the new
engine capability gets a minor version. All 453 reference action hashes are unchanged.

## 0.3.0 (2026-11-17)

- **Throws**: same: no golden hash moved.
- **Shares a match with**: No other release. The first with the room, whose START stamps
  `match.engine` and refuses another major.minor.
- **For clients**: The web's online-play logic is in the engine behind `room.<name>`.

**0.3.0** (minor: a new API, hash-neutral). The room (`room/`, docs/ROOM.md): the web's
online-play logic (`src/net/lobby.js`, `seats.js`, `sync.js`) in Lua behind
`kubbCall("room.<name>")`, proven equal to the JavaScript by recorded vectors; START
stamps `match.engine` and refuses a different engine. `json.decode(text, true)` keeps
nulls and empty objects (the plain decode is unchanged). A snapshot restored while
raising, placing a punishment kubb or after the end now shows the match's pitch, in the
frame a live session shows it in, instead of the practice layout (display only). Every golden hash is
unchanged.

## 0.2.0 (2026-11-17)

- **Throws**: the first golden corpus (12 matches).
- **Shares a match with**: None: the engine had no room yet (0.3.0).
- **For clients**: The first release: the engine extracted from throwingwood-playdate and the
  web's session.

**0.2.0**: the engine extracted from throwingwood-playdate and the web's session.
