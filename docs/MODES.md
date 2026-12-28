# Game modes

A game mode is another game played with the same pitch, throw and physics: its own rules,
scenes, computer and ending. Kubb is the absence of a mode, and nothing about Kubb changes
when a mode is added: no snapshot, hash, document or record of it names one.

Since 4.0.0. The registry and the full list of hooks with their arguments is the header of
[core/modes.lua](../core/modes.lua); `tests/lua/session/testmode.lua` is a small mode that uses
every hook, and `test_modes.lua` beside it plays it through the session, a replay and a rebuild.
`test_mode_shared.lua` plays every listed mode whole between two people on a shared pitch.

## The rules

- A mode is one folder, `modes/<id>/`, one line in `modes/list.lua` and its own tests
  (`tests/lua/session/test_mode_<id>_*.lua`). Removing it is deleting those.
- Nothing outside its folder asks which mode is playing. Shared code asks the definition for
  a hook (`tw.modes.hook(g, name)`); a place that needs to differ gets a hook, not a branch.
- `modes/` is outside `core/`, so a client on the core alone (the Playdate) carries only the
  modes it plays, one folder each, without `modes/list.lua`. A mode's `mode.lua` and what it
  imports must load on the core alone for that. Physics a mode needs goes in
  `core/` as a general feature that is off unless asked for.
- The key is `variant` in code, on the wire and in storage (`mode` already means other
  things). Players see the word "mode" and the definition's `name`.

## Several games in one mode

A mode of several games lists them in `games`, the first the default, each with its own fields and
hooks over the mode's (`play`, `seats`, `togo`, `Game`, `options`, `facts` and the rest). The mode's
name, `rev` and scenes are shared. A match names its game in `game` beside `variant`: in the match's
options, `g.variant.game`, the view (with `gameName`), a pitch's document and `modeFacts`. It is always
written, so a list may change its order; a mode of one game never has it. On a pitch the host picks it
between games (`setOptions { game }`), and the picked game starts with its own options.

## Options a player picks

A definition's `choices` lists them as data: `{ id, name, default, choices = { { value, label, text } } }`
(Baseball Kubb's innings, since 4.0.10). That is all a new option needs outside the mode's own
rules:

- `modes` reports the list as `options`, and a client draws every one the same way.
- What is asked for in `variantOptions` is held to it: `new` answers an error in words for another value
  or an option the mode does not have, and the pitch's `setOptions` changes nothing.
- A default is never written, so a game that picks nothing has the snapshot and hashes it had before
  the option came, and the mode's `rev` need not move.
- A client announces each option as a feature, `variant:<id>:<rev>:<option>`. A game that uses one
  starts only when every player's client has it. `mayPlay` and restore refuse an option or a value
  this engine does not have.

**An option that is new in a mode already played** meets engines that drop it silently. Put a word they
do not know in `g.variant` (not a number), as Baseball's `length = "nine"`: their name check then refuses
the snapshot at once, where they would have played another game.

## A pitch for more than two

(4.1.4) A race may seat more than one a side on a shared pitch: `seats` people a side in the lobby and
`pitch = { lanes, fill?, choices? }`: the most lanes a match has, and the fewest (4.3.0; absent, `lanes`). The
people take the first lanes, and computers those left up to `fill`. `choices` are the pitch's own options, in the form above: its document keeps them and no match does,
so a game at Home is the same with or without them. `modes` reports `pitch` `{ seats, lanes, fill, options }` in the
game's entry. A client announces `variant:<id>:<rev>:<game>:pitch:<lanes>`. The document and the calls are
docs/PITCH.md "A pitch of lanes".

## State

`g.variant = { id, rev, ... }` on the rules' game is the mode's whole state. It is in the
snapshot and so in the hash: numbers, texts, booleans, lists without holes and tables with
text keys. Every fixed text in it, in a `how` and in an `m.text` is listed in the definition's
`words`, so the name check can hold a snapshot from someone else. It never holds a player's name.

`g.variant.wait = "A"` or `"B"` says that side owes an action of the mode before anything is
thrown: `need()` is then `{ kind = "variant", side, cpu, local, variant }`.

### Whose turn it is, from a snapshot

A service that runs no engine reads the side a match waits on from the snapshot's JSON, the first
of these that holds (`test_mode_shared.lua` keeps it equal to `need().side`):

0. The snapshot has `race` (a game played as a race, below): nobody. Everyone throws at once; the
   race is over when `race.phase` is `"over"`, with `race.winner` (a lane, absent in a dead heat)
   and `race.how`.
1. `save.game.phase` is `"over"`: nobody.
2. `togo` is there: the one side a person plays with neither `togo[side]` nor `togo.commits[side]`;
   nobody while both owe. A side in `opts.cpu`, or of computer players only, owes none.
3. `save.game.phase` is `"raise"` or `"punish"`: `save.game.defender`.
4. `save.game.variant.wait`, when it is `"A"` or `"B"`.
5. `save.game.attacker`.

## Races

A game whose `play` is `"race"` has everyone throw at once, each player on a lane of their own:
the definition's `race = { new, restore }` makes it, and each lane is a match of the mode's own
(an inner session). The race answers every call a session does; its snapshot is
`{ v, engine, opts, throws, race, lanes }` with no `save`. Lane actions carry `lane` and `t`
(ms since GO) and commute, so every order of the log gives one hash; a computer lane's pace
is drawn from the seed. A restore holds the race's own table to exact keys, types and words,
its result to its records and its records to its lanes. The design, the actions and the view
are [docs/notes/races.md](notes/races.md). A server can play the whole race, each app its own lane alone
([docs/SESSION.md](SESSION.md#a-race-on-a-server)).

A definition's `throwLevels` lists the throw levels it takes, the first the one everyone else is
held to (absent: all); a race of one level is the same for every player.

## What a client does

- `modes` lists what the engine carries: `{ id, name, rev, preview, play, seats, scenes, options?, games? }`. An entry of
  `games` has `rules` when its rules carry a number of their own (docs/notes/races.md "Kubb 99").
- `new { mode = "match", variant = "<id>", variantOptions?, scene?, ... }` starts one. Kubb's
  stacking and wind are dropped, and a scene of another mode, or of Kubb, is refused.
- `need().variant` is the mode's view, with `id`, `rev` and `name`, on every need of the match.
  A view with places in it names their `frame`, the items'; the wide view and a view from one
  side turn them with the rest (`frame.turned`: `x`, `y`, and `x0`, `y0`, `x1`, `y1`).
- `apply { type = "variant", act = "...", ... }` is a logged action like a throw, taken by the
  side whose throw or choice it is. Refused, `ok` is false with `why` and nothing changed.
- `frame` and `cpuPlay` may answer the computer's own action (`action.type` is `"variant"`), with
  no recording. Send and log it as any other.
- `need()` at the end has `winner` and `how`, `title` and `lines`, and no `file`: Planet Kubb
  Notation is Kubb's, so `sheet` is empty too.
- `modeFacts { setup | start, h0?, log }` plays a finished game again and answers `{ ok, variant,
  rev, scene, winner, how, seats: { A, B } }`, each seat what the mode's `facts` hook says of it,
  for its chips and badges. With `verify: true` and the final `snap` (and `players`, the ids) it
  holds every action to the rules, as `badges.verify` does for Kubb, and names the `step` that
  failed. It needs no session. `badges.facts` refuses a mode's match and this one refuses Kubb's.
  Every mode's seats have `result` (`"won"`, `"lost"` or `"tied"`), `how`, `resigned` and, against
  computer players only, `vsBot`, the strongest's level, so a service pays any mode the same way
  (since 4.0.5 the engine fills them in for a game of turns; a race's hook gives them).
- `modeFacts` with `verify: true` also holds the log to the server's clock for a mode whose result
  is a time (a race, 4.0.3): send `ts`, the pitch's stamp, on each `log` entry and
  `started`, the start's. An action that does not fit is `{ ok: false, step: "stamps" }`; when all
  fit the answer has `stamped: true`, and when a stamp is missing it has no `stamped`. A game
  of turns ignores them.
- With `lateness: true` as well, a late throw is reported and not refused (`late`, `sameWinner`), and
  (4.0.15) `tooClose` says whether the line alone decided a race between people: judged by when
  their last throws reached the pitch it has another winner than by their own times. Nobody wins one:
  `winner` is absent, `how` is `"too-close"`, and every seat is `result: "tied"`, `won: false`,
  `how: "too-close"`. The race itself, its snapshot and what a page shows of it are as they were.
- `modeFacts` and `replayLoad` with `oneDevice: true` (4.0.14): one device played every seat and
  kept the log, a game at Home. Kubb 99's throws are then held to what that device knew
  ([races.md](notes/races.md) "Kubb 99"). Every other game ignores it. Never for a pitch's game.

## Preview revisions

A mode under `preview` changes often, without the engine's minor. **A game has one version.
Anything a game under way could meet raises it: the rules, the numbers, the computer's choices and
its pace.** The last two are easy to forget: the service plays a finished game again and holds every
computer's action to what this engine would do, so a computer that shops better is a new version.

The version is the mode's whole number `rev`, and for a game whose rules change apart from its
mode's, its own number after it (`rules` in its `games` entry): "2", or "1.3" (`version` in the call
`modes`). Raise `rules` where the game has one, else `rev`. A match is pinned to both (`opts.variantRev`,
`g.variant.rev`; `rules` beside them), and a saved or shared game of another version is refused in
words a player can read, never migrated. `modes.versionRefusal` (core/modes.lua) is the one place
that decides it: for a new match, a restore, a race, START and `mayPlay`.

`engine.json`'s `modes` lists each mode in the bundle with its `rev` and `preview`, and the
`version` of each of its `games`.

Its golden hashes are in `tests/golden/modes/<id>.json`, whole computer matches apart from
Kubb's corpus. `node tests/golden/modes.mjs --write <id>` records them, and refuses to move one
until that match's game has a higher version (or the engine a higher major.minor); `tests/node/golden-modes.test.mjs` checks.

## A shared pitch

Any mode may be played on a pitch (4.3.0): `pitch.setGame` changes it between matches. A mode seats one a side by default (`seats` says otherwise: six for Power Kubb and Baseball since 4.3.0; a race's are above). A client announces
the modes it plays, with their revisions and any rules number of a game's own, in `me.features`
(`pitch.memberFeatures`), and START
is refused in words while a player's differs. docs/PITCH.md "A game mode's pitch" has the rules.

`pitch/lobby` loads the modes without a session, so a mode's files import only
`core/` at the top; what they use of the session they reach through `s` or `tw.web` when called.
