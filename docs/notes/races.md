# Races: a lane each, everyone at once

Since 4.0.3 (MODES.md "Races"). Kubb takes turns: one thrower, one pitch, one log. A race
does not: every player throws at once, each on a pitch of their own, and the first to the
goal wins. King Race (Speed Kubb's first game, `modes/speed/mode.lua`) is the first race;
the hall of many pitches (a kubb you knock down stands up on someone else's baseline) is
what the shape is built for. The race layer is `modes/speed/race.lua`; nothing in it knows
King Race, and nothing outside `modes/speed/` knows races but the seams below.

## A lane is an inner session

A **lane** is one player's pitch: a whole `Session` (session/session.lua) of a match whose
rules are the game's lane rules, made with `session.new` and kept, saved and restored as
any match is. The lane's thrower is always its side `A` and throws at `B`'s baseline; its
`B` is nobody's. King Race's lane is Kubb with the turn taken out: the six batons come back
after every baton (`_afterBaton`), so the turn never ends, no kubb is ever thrown back in,
and every throw is from the baseline. A king down with the five down ends the lane (`king`);
a king down early ends it too (`king toppled early`). Aim, swing, the dial, the computer's
throw, a recording and its playback are the lane session's own, unchanged: a client throws
in its lane with exactly the calls it throws a Kubb baton with.

The **race** is a session-shaped object over its lanes: `{ kind = "match", race, lanes }`. It
answers the calls a client and the pitch make of a session (`need`, `view`, `apply`,
`frame`, `snapshot`, `hash`, `setControl`, `cpuPlay`, the aim calls), routes a lane's action
to its lane, and keeps the race's own state: the clock each lane has shown, when each base
kubb fell, finishes, who is out, and the result. Lanes are named `A`, `B`, `C`, ... in seat
order: a 1v1 is lanes `A` and `B`, the sides' players. Any number of lanes, first played
with two.

A client's own lane comes from `setControl`: `lane`, else the seat whose key is `me` (a
host's control from the pitch lists every side, so a client passes its member id with it),
else the first person's lane it may act in. A sliced throw (`frame { slice }`) is recorded
by the race when its `later` runs, and the lane throws nothing more until then.

## Actions

A lane's action is a lane session's action with two fields more:

    { type = "throw", lane = "A", t = 41250, seq = 7, launch = {...}, ... }   a throw
    { type = "variant", act = "mark", lane = "B", t = 98000 }                  "I am at t"
    { type = "variant", act = "leave", lane = "B", t = 51000 }                 out of the race
    { type = "variant", act = "close", t = 105000 }                            the wait is over

- `t` is whole milliseconds since GO, the lane's own clock. `seq` is the lane's own throw
  count (the lane session's `throws`), not the pitch's sequence.
- A lane's actions come in its own order: `t` never goes back, a throw is not before the
  lane's last result is known (below), and nothing is taken past the limit (5 minutes) or
  after the lane is done. Each of these is a fact of the lane alone, so it refuses the same
  whatever the other lanes have done.
- `mark` says the lane got to `t` without finishing. Its client sends one by itself when
  another lane's finish or early king needs it (below), and at the limit; a mark that does
  not move the lane's clock is refused, so nobody can fill the log with them. `leave` puts the
  lane out at `t` (a player who quits); a `resign` names its lane in `side`, never "mine", so
  every client puts the same lane out. `close` is the host's: the race is decided and the
  wait for the lanes that have not answered is over.

## Lanes commute

Lanes touch only through cross events the game declares (below), so two lanes' actions
commute: a lane's action changes its lane and the race's record of that lane, and the race's
result is a function of the lanes' records alone (earliest finish, who is out, kubbs down at
the limit), never of which message came first. Every interleaving of the same lane actions
gives the same state and the same hash (`tests/lua/session/test_mode_speed_race.lua` plays
two lanes' throws in every order).

What follows for a client on the pitch (PROTOCOL.md `act`):

1. It throws in its lane, applies the throw to its race at once (its own result shows with no
   wait), and sends `act` with the pitch's next `seq` and the hash after.
2. Another lane's action was logged first: refused `seq`. The client goes back to the head as
   every client does on any refusal, applies the other action, and applies its own again:
   **the same action, unchanged**, which gives the same lane state (lanes commute), so it is
   never thrown again. Only `h` and `snap` are made again, then it sends again with the new
   `seq`.
3. The engine takes a lane's action even after the race is over by every lane's answer (it
   changes that lane, never the result), so no order of the log refuses what another order
   takes. The pitch takes nothing after the action marked `over`: a client whose action it
   refuses for that drops it; it could not have changed the result.

A race-level `close` does not commute with lane actions and need not: it is the last action
of a race. The engine refuses every action after it, so a replay or a rebuild of a log with
lane actions after the close cannot change the winner the close settled.

## Time

- **GO** is the server's stamp on `start` plus the countdown (3 s, `countdown` in the view).
  Each client reads its offset to the server's clock from the stamps it gets (`pong.ts`, every
  frame's `ts`) and gives the race its clock (`setClock(ms since GO)`, negative in the
  countdown). The clock is never in the snapshot: two clients a few ms apart hold the same
  state.
- **When a result is known**: a throw's result is known when the baton first touched
  something, plus half a second to see what fell (`known = t + contact + 500`, at most the
  throw's whole physics time). The lane's next throw may be released from then on: the
  thrower never waits for the last wobble, nor for anyone else.
- **The finish** of a lane is `t` plus the moment the king was first struck, by the baton or
  by a piece it sent flying (the king's own first touch, not the baton's first hit, which may
  be on debris), in microseconds: `t * 1000 + hit`. A photo finish needs no rule of its own: two kings a few ms apart are
  ordered by that number; the same microsecond is a dead heat (`winner = nil`, `how = "dead
  heat"`).
- **Checked against the stamps.** The pitch stamps each `act` with `ts`. A lane action's `t`
  must not be earlier than its stamp's time since GO less an allowance for the trip (2 s):
  a client cannot backdate a throw past what its connection explains. This needs the
  stamps, which are not in the hash, so it is checked where the stamps are, with the log's
  `ts` beside each action: `race.stampProblem(a, ts, go)` says why an action fails it, for
  the api's check before chips and for a client that wants to show it. A `close` is also held
  the other way: no later than its stamp's time since GO plus the allowance, so the host
  (who is a player too) cannot close at once and cut off a finish still on its way. The computer's `t` is not a clock
  reading at all: it is drawn from the seed (below), so every client checks it exactly.
- **Late throws, reported (4.0.8).** A throw past the allowance was a refusal, and it voided
  the race for both racers. Late is unproven, not forged. With `lateness`, `stampsProblem`
  goes through the whole log and reports each person's lane: its worst lateness, how many
  throws were over 2 s, and its last throw's. It refuses only what is not about lateness (no
  `t`, a close from the future). `Race:sameWinnerLate` moves each finish back by its last
  throw's lateness past the allowance and says whether the same lane still wins. A lane still
  racing when it was decided counts as one that could have finished in the time added,
  unless its clock had already passed the moved finish. The limits (20 s, a seat's own clock,
  a race the late throw alone took) are the check's.
- **Too close to call (4.0.15).** `Race:tooCloseLate` judges a race between people a second time, by when
  each racer's last throw reached the pitch: every person's finish (or out, or splits) moved by the
  whole of its last throw's lateness, no allowance. Another winner, or the same moment, and nobody
  won: `modeFacts` says so with `lateness`. Only lanes that finished are compared, unlike
  `sameWinnerLate`: a lane still racing raced on until the winner's throw reached it, so what it
  threw by then is in the log. The computer's lanes are in none of it: their times are the seed's.
  Measured on slow links a throw arrives 10 to 850 ms after its time, and steadily. With computers standing in for people
  (200 King Race lanes a level) and assumed lines that vary from throw to throw, two home lines leave no
  winner in 0.03% of races (Beginner) to 0.3% (Pro), a home line and a phone in 0.1% to 1.1%. Half of
  those were won by about 0.1 s or less.

## When the race is over

The race is **decided** at time `T` when a lane finishes at `T` or goes out at `T` with one
lane left in it, and at the limit. It is **final** once every other lane that is still racing
has shown it got to `T` (a throw or a `mark` with `t >= T`): only then can no earlier finish
still be on its way. Until final the view's phase is `photo`, with the leader. A lane whose
player has gone sends nothing, so after a wait (5 s of the server's stamps, `closeWait`) the
host sends `close`, and the lanes that had not answered are taken to have not finished sooner.

- 1v1: the first finish wins; an early king loses at once (the other lane wins at that `t`);
  at the limit the most kubbs down wins, ties to whoever reached that count first.
- Any number of lanes: lanes are ranked by finish, then (at the limit) by kubbs down and the
  time each reached it, then out lanes, later out above earlier.

## The computer races at a human pace

On Speed revision 2 the release time is `known + floor(think + swing)` in ms.
The level still draws its aiming time from `rng(seed, 7, lane, throws)` at its
pace (`modes/speed/mode.lua`, PACE). Both games use Standard. The swing
takes exactly the time the computer spent on its hand, including every failed attempt
and 500 ms to start again after each. It is
the computer's own throw at its level (`autothrow.choose`, the lane session's `cpuAction`),
with that `t` on it. A host sends it once its clock reaches `t`; `cpuPlay { now }` plays every
computer lane up to `now` (a test plays a whole race with `now` past the limit). Since its
`t` comes from the seed, a computer throw is checked exactly, like Kubb's.

### Its throws are worked out ahead (4.0.12)

A lane's next throw is known as soon as its last is recorded, so in `frame { slice }` its world is run
then, a slice a frame (`Race:workAhead`; docs/SESSION.md "Throws worked out ahead"), and the frame it is
due only records it.

- The throw due first is worked on first. The budget is `race.AHEAD`: the client's `budgetMs`, more on
  a longer frame, and more still when what is left would not be done in time, from what throws have
  taken so far. Less what the frame spent recording one.
- This client's own throw comes first: nothing is spent in the frame it is released, and in `advance`
  only what the computer's throws need to be in time.
- A frame records one computer's action, and more only when they are `hold` ms late. One due whose world is not done holds up those after
  it, so their order is by `t` as ever; after `hold` ms it is run to its end in that frame.
- A person's release, a mark and the close wait for nothing: every computer's action due before them is
  recorded first, whole if need be, as an unsliced frame does. So the slices never change the log.
- A computer's lane keeps its text for the snapshot until its next action (`Race:_touched`), so a hash
  writes one lane. Anything new that changes a computer's lane must call it.

The snapshot of eight lanes in Kubb 99 is at most 47.6 KB of the pitch's 64 in some 500 games. The
largest lane seen is 5.8 KB and the largest race record 7.7 KB, so eight of the largest lanes at once
would still be 55 KB.

## Snapshots, rebuild and replay

The race's snapshot is one JSON: `{ v, engine, opts, throws, race, lanes = { A = <the lane
session's snapshot table>, ... } }`. `opts` are the race's `newMatch` options, so
`session.startCheck`, `setupOf` and `newFromSetup` work on it unchanged; `throws` is every
lane's throws together (0 at the start). Each lane is restored with `session.restore` and so
held to the shape a lane writes, and each seat's names must be its lane's. The names check
(`session/namecheck`, 4.0.4) takes the race whole: a lane's side B is only its rival, the next
lane's racer, with nothing in the lane saying whether that racer is a computer, so it is judged as
the next lane judges its own side A (a bot's name passes only for a computer) and held to be
exactly those names; the lanes are then restored without checking names again. Two lanes of King
Race are about 10 KB at the end of a race; the pitch takes 64 KB. Rebuild and replay apply the log in order through the race's `apply`, as for Kubb.

## Cross events

A game that lets lanes touch declares `cross(race, lane, action, result)`: after a lane's throw
it returns events `{ to, at, ... }` for other lanes, to happen at their time `at` (later than
the throw: the game sets a delay, so the event is in flight while the message is), and
`deliver(race, lane, event)`, which changes the target lane's match. The target takes its
events in order of `at`, then source lane, before its first action at or after `at`; the race
then sets the lane's throw up again from its state alone, as a restore does.

An event can come late: its target already acted past `at`, because the source lane's message
was logged after the target's. Then the race is made again from its lanes' starts, every lane
action played in order of time then lane, so every event is in place. For that a game with
cross events keeps, in its state, each lane's start and every lane action (in order of time,
whatever order they came in) and the events still to come. Lanes still commute: every order of
the log ends in the state the time order gives. King Race declares none and keeps none of it.
`test_mode_speed_cross.lua` races four lanes where a kubb you knock down stands back up on the
next lane's baseline 1.5 s later, and plays its log in other orders, one with a lane's actions
late, to the same hash.

For the hall of many pitches this is the shape, not yet the size: a whole history in the state
grows with the race. Kubb 99, below, needs none of it.

## Kubb 99 (4.0.8, its rules made again in 4.0.9)

Speed Kubb's second game (`many`; `modes/speed/many.lua`, every number in its `RULES`, the
name in `MANY.name`): two to eight lanes, and the kubbs a lane knocks down land on its rivals.
It began as version A of the many-player design study (2026-12-21). In 4.0.8 a kubb sent stood
a knocked base kubb back up, and a player could not tell a kubb sent from one of their own.
Since 4.0.9 it lands in the lane's field:

- **Landing.** After every baton up to two waiting kubbs land, and one more for each step of
  the pressure, one after another. Each stands in the field, at a spot drawn from the seed
  (`RULES.spot`): an area 1.2 m square, 1 m past the middle line. It only never overlaps or touches
  what is there. Kubbs are not spread out and not lined up on purpose: those that happen to
  line up let one baton take two or three, which is how a lane catches up. (4.0.11; 4.0.9 kept them 0.35 m apart in the whole field.)
- **Field first.** This is Kubb's own rule, by Kubb's own code: a base kubb struck while a
  field kubb stands is stood up again where it was and is worth nothing (II.B.4a, the `early`
  event). When the last field kubb and a base kubb fall to one baton, both count. The king is
  open when the field and the five are down; earlier, he puts the lane out.
- **What a kubb is worth.** One, field or base, times the pressure (x1, x2 from 45 s and one
  more every 30 s). That first cancels the kubbs waiting for the lane, oldest first; the rest
  go to one rival, landing 1.5 s later. A kubb that has landed is not cancelled: it is knocked
  down. Two or more with one baton is a `multi` event, and each kubb counts; there is no bonus
  on top (one more for each kubb after the first, over 30 games a level, changed neither the length nor how often a
  lane recovered).
- **A full field.** The field holds five. One more and the lane cracks, and the crack sweeps
  the field; the kubb that cracked it does not stand. The crack that puts a lane out leaves the
  field as it stood. In the first 20 s a kubb over a full field is lost, and nothing cracks.
- **A clear** (the field, the five, then the king) sends two times the pressure, heals a crack
  and sets the lane's pitch up fresh, as the lane's next round: a new match, with its own seed
  and options. Kubbs still waiting go on waiting.
- Three cracks, or an early king, and the lane is out. The last lane in wins; at the limit the
  fewest cracks, then the fewest standing, field and base, which is also a lane's `place` while
  it is in.
- **The computer** is Kubb's, unchanged: it goes for the field, then the five, then the king. At
  every level it throws at the lane with the most kubbs in line (field.roles), and Pro also
  moves along the baseline to find one (field.line).

The kubbs sent are the lane's own spares, `a6` to `a10` (`MANY.addSpares`, the definition's
`spareKubbs`), used again once knocked down, so a lane never has a kubb it did not start
with. A lane's record keeps which of them stand (`field`: { id, n, at, ... }, `n` the kubb's
number among all that were cancelled or landed). Whose a kubb was is read from every lane's
`hits` by that number when the view or an event wants it, and is never kept: a lane's state
stays a function of its own actions.

**The rules have a number of their own** (`MANY.rules`, 3 since 4.0.11). `rev` is the whole mode's, and
raising it would refuse King Race's games. A race and its lanes keep the number in
`variantOptions.rules`, and `modes` reports it in the game's entry. `race.restore` refuses another
with the code "rules" beside the words (`modes.refuse`), as `modeFacts` does of an old replay's
start; and a 4.0.8 engine refuses a snapshot of these rules, whose options are
not its own. Raise it with any change that a game under way could meet.

The numbers behind `RULES` (2026-12-22; eight lanes, the computer's hand throwing every lane, medians):

| Lanes | Games | Length (10th to 90th) | First lane out | First full field | Fields filled a game |
|---|---|---|---|---|---|
| 8 Beginner (in 300, 3 are "people") | 360 | 267 s (230 to 305) | 149 s | 94 s | 13 |
| 8 Club | 60 | 265 s (233 to 306) | 157 s | 90 s | 16 |
| 8 Pro | 60 | 316 s (265 to 352) | 162 s | 94 s | 17 |
| 3 Beginner "people", 5 Club | 30 | 255 s (214 to 306) | 132 s | 80 s | 14 |
| 3 Club "people", 5 Beginner | 30 | 255 s (219 to 280) | 139 s | 78 s | 14 |

No game reached the 10-minute limit. A "person" is a lane with a person's seat and the target rule,
thrown by the computer's hand. In 300 games of three Beginner people among Beginner computers one
of the three won 33%, against an even 38%; at a level apart, none of 30 against Club and 29 of
30 as Club, so computers fill lanes at the people's level. With 4.0.8's pressure (x2 from 90 s, one
more every minute) and never more than two landing, most games ran to the limit, because the
pressure strengthens the shield as well.

**Doubles and triples** (the same games). The area's size decides how often kubbs line up, never
the physics:

| Lanes | With two or more in the field, a baton takes two or more | A game, all lanes | Three or more taken |
|---|---|---|---|
| 8 Beginner | 12% | 9 | 0.4% of batons at a field |
| 8 Club | 21% | 18 | 0.9% |
| 8 Pro | 23% | 21 | 1.1% |

Over the whole field (4 m by 2.3 m) it was 3%, 6% and 7%, so the area came down to 1.2 m
square. A narrower one still (0.8 m to 1 m across) gave 13% to 15% at Beginner. A lane with three
or more kubbs on it (standing in its field or waiting) got back to one or none before it
cracked 60% of the time at Beginner, 79% at Club and 80% at Pro; over the whole field, 51%, 71% and
76%.

It needs no cross events, though the lanes plainly touch. A throw carries what its sender
knew:

- `to`, the rival, drawn from the seed among the lanes it saw still in;
- `got`, every kubb sent to its lane that it had seen arrive by its time.

What lands on a lane is then a function of that lane's own actions, so lanes commute as in
King Race: every order of the log gives one state, nothing is rewound, and no history is kept.

A sender who saw a lane go out late may still send to it (those kubbs are lost). A lane
whose news came late lands those kubbs on a later baton. Neither breaks agreement, because
the log decides both.

A `got` is held to no more than had been sent to its lane by its time, counting only the
senders' actions before it in the log (`MANY.checkProblem`, through `Race:raceCheck`: a live
peer's trust check, a replay's and `badgefacts` verify). An honest `got` always passes, because
a client counts only kubbs whose sender's action it has, and the log has that action earlier.
A throw that names no rival while another lane is still in is refused the same way.

**`got`'s lower bound, at the end only (4.0.8).** A replay (`Race:raceCheck(a, true)`, so
`modeFacts` with verify too) also holds a throw's `got` to every kubb due `RULES.lag`
(20 s, the late limit for a stamp) before its `t` whose sender's throw is earlier in the log.
A sender cannot claim not to have heard of them. A live peer never asks it, because a slow
line is honest while it plays.

An honest slow line needs two things:
- Its client applies every action the pitch has sent it before it stamps a throw, as the web
  does since its fix for sliced throws.
- Its news is never more than 20 s behind. A client further behind should hold its throws
  until it has caught up.

**One device's own log (4.0.14).** A game at Home is kept by the one device that played every
lane, so nothing was ever news to it. `oneDevice: true` on `modeFacts` or `replayLoad` says so, and
a replay then holds each throw closer:
- its `t` is no more than `RULES.settle` (5 s) before the latest time already in the log. A frame
  applies its throws in order, and a computer's waits at most `race.AHEAD.hold` (1 s) for its
  world, and the computers' that are due go before the person's throw or mark, however many a long pause left; a
  page that held the computers for its person's swing was up to 2.4 s out of order;
- a person's `got` counts every kubb due 5 s before it, in place of 20;
- a computer's `to` is the rival the seed gives. The person's throw is in the log from its release
  and in the race only once its world is worked out, so a person who is out may be counted as in.

Never pass it for a pitch: its log is in the order the pitch had the throws, and a slow line or
a host back from a pause is honestly behind.

Eight lanes fit the pitch's 64 KB snapshot (at most about 47 KB in 540 measured games; 4.0.8's
were 36 KB):
- a lane's score sheet keeps no batons (a race writes no notation);
- a lane's attacks are one flat list;
- the exact pose of a piece that never moved (only where it was set up) is dropped after
  every throw, and the lane is restored from what is left;
- the pose of a kubb lying down is kept to a micrometre.

The race's hooks for it (`record`, `stamp`, `actProblem`, `initRec`, `recFields`, `recProblem`,
`liveKey`, `laneProblem` since 4.0.9, which holds a record to its restored lane, and `facts` since
4.0.11, a finished lane's own facts) are optional. King Race declares none, and its records and hashes are as they
were.

### Ramp, showdown and spill

Three additions, each an option of the game (`variantOptions = { players, ramp = true, showdown = true,
spill = true }`; `MANY.EXTRAS`). A game that asks for none is rules 3 to the byte: nothing of them is in
its options, records, actions or hashes. No client offers them and the engine announces nothing of
them. **They are for a later minor.** An engine that lacks them drops the options and would play today's
rules, so a game with them on must not be shared below the minor that brings them in; if they become
how Kubb 99 is played, raise `MANY.rules` and drop the options.

- **Ramp.** The pressure multiplies what goes out and no longer what is stopped: a kubb knocked down stops
  one kubb coming, whatever the pressure. (Today x5 stops five with one, so good lanes hold each other off
  and a game of them runs on.) The pressure's clock is unchanged.
- **Showdown.** Two lanes left of three or more. It begins a kubb's flight (`delay`) after the last of the
  others went out. On its first baton from then a lane loses everything waiting for it, keeps at most
  one crack, and gets a fresh pitch after the baton is counted (`MANY.round`: a match of its own, no clear).
  The pressure in it is its own: x3, and one more every 10 s. A lane with no crack keeps that lead.
- **Spill.** A lane that cracks out sends the five kubbs of its full field, no pressure, to the rival its last
  throw named. An early king or a lane that leaves sends none.

**Lanes still commute.** The ramp and the spill are functions of the lane's own throw. The showdown is
news from other lanes, so it is told as `got` is: a throw carries `duel`, when the showdown its sender saw
began, and the lane is in it from its first throw that says so (`rec.duel`), every throw after saying the
same. `checkProblem` holds it to the log so far (every lane but the thrower and one other out, the last of
them `delay` before `duel`), and a replay also refuses a throw `lag` (`settle` for a person on one device)
past a showdown in the log that does not say so. Who knocked a lane out is never in a rule: it is read from
every lane's record and can change when a message comes late, so nothing in a lane may depend on it.

**Paces.** The ramp's option may name when the pressure rises instead of `true` (x2 at 45 s, one more every 30 s):
`"quick"` (30 s, 20 s) or `"slow"` (60 s, 45 s), `MANY.PACES`. The showdown's pressure is the same in all.

**Place.** With any addition on, lanes level on cracks are ordered by pitches cleared, then kubbs standing
(`MANY.liveKey`: the place shown and the order at the limit). Today a clear stands five kubbs up again and
drops a lane from first to sixth. In simulated mixed games the new order named the lane that lasts longer 68% of the time, today's 63%.

For a client: `many.showdown` is { from, lanes, on, cracks, pressure, step } (its pressure at `from`, one more every `step` ms) once two are left (`on` from its time), each lane in it
has `showdown` = { from, pressure, pressureNext, landMax } in place of `many`'s, and `next` already says that what waits
will be cleared away. Events: `showdown` { lane, from, cracks }, and an `attack` with `spill = true`.
With or without the options `many.knockouts` lists the lanes out in order: { lane, by, how, at, left }, and with the spill
{ to, n, lands }: whose way its field went, how many kubbs and when they come down.

How the numbers were chosen, the versions tried and what each measured are in the workstream's
`trials/kubb-99-additions`.

## Seams in shared code

The race needs these from `session/` and `pitch/` (engine-modes' lane), each a line or two
that asks the definition and names no mode:

- `session.new`: a mode with `race` (its definition's `race.new(o)`) makes the race, which
  makes its lanes with `session.new` again (a lane's options name their lane, and `race.new`
  returns nil for them, so the second call is a plain match).
- `session.restore`: a snapshot with `race` is restored by the definition's `race.restore`
  (before the shape check, which each lane then passes on its own).
- `trust.sender` and `trust.apply`'s check: a session with `raceSender` / `raceCheck` answers
  for itself (a lane's person sends that lane's actions, the host a computer lane's and the
  close; a computer lane's action must be exactly the one it takes, compared by value since
  4.0.4 as JavaScript writes 22.0 as 22, a person's throw is held to the dial in its lane).
- `trust.rebuild`: the turn guard reads `s.m` only when there is one.
- Still to do: `api.showAt` passing `a.lane`, so a client plays another lane's throw back
  (the race's `showAt(t, lane)` takes it), and `pitch/seats.controlFor` giving a race the lanes
  of this member's seats (a 1v1's lanes are its sides, so `sides` works today).

## The calls a client makes

- `new { mode = "match", variant = "speed", scene = "speedway", teams, cpu, seed, start }`:
  a 1v1 is the two sides' players; `variantOptions = { players = [...] }` names 3 to 8.
- `setClock(ms since GO)` as the clock runs, or `now` on each frame.
- `frame { dt, now, ... }`: the local lane aims and throws as in Kubb; the result has
  `actions`, every action this frame made (its throw, the computer's lanes' throws on the host,
  a `mark`, the host's `close`), already applied here: send each, in order, with its own hash
  from `hashes` (4.0.6), the race's hash just after it.
- `apply(a)` for every action that comes from the pitch; `need()` is the local lane's throw
  (`lane` names it), `wait` while its lane is done or not yet allowed, `over` at the end;
  `need().variant` is the race's view (MODES.md "Speed Kubb", with `lane`, `leader`,
  `decided`, `countdown`, and each lane's `clock`, `known`, `name` and `cpu`).
- `view()` is the local lane's view with `lanes`, every other lane's pieces; `showAt(t, lane)`
  plays a lane's last throw back.
- `cpuPlay { now }` plays the computer's lanes up to `now` (and the close) where this client
  throws for the computer.

## What the pitch server needs

Nothing new. Two lanes throwing at once is two players acting at once, which `seq` already
handles; budgets: a person throws about every 4 s, so two lanes are near 30 actions a
minute and four lanes near 60, under the pitch's 120; a 5 minute race is well under 3000
actions; snapshots are far under 64 KB. A race's match runs over in minutes, so a missing
player is handled by `close`, not the pitch's 10 minute abandonment.
