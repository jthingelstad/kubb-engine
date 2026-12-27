# The pitch

`pitch/` is the logic of a shared pitch: the lobby document and the reducers that write
it, who acts in a shared match, and which engine a match runs on when clients carry
several. It is pure: no clock, no randomness, no network. The host passes its seed and
start time in. The pitch server (the web repository's `docs/PITCH-SERVER.md`, its wire in
`backend/pitch-server/PROTOCOL.md`) carries the document and the match's log; it runs no
engine and knows none of these rules.

The Lua is the source of truth. It is the web game's `src/net/lobby.js`, `seats.js` and
`sync.js` in Lua (the commit in `engine.json`'s `pitchFrom`), with the same function
names. Those files are thin wrappers over these calls, so there is no second
implementation to keep in step: a change to who acts or to the document is made here, and
the web and the iPhone app take it with the tag.

Engines before 0.13 call this `room/`, its calls `room.<name>` and its tables `tw.room.*`.
That spelling still works (below, "The old spelling").

## Files

| Path                | What                                                                                          |
| ------------------- | --------------------------------------------------------------------------------------------- |
| `pitch/lobby.lua`   | `tw.shared.lobby`: the document's reducers, and the engine check for START.                    |
| `pitch/seats.lua`   | `tw.shared.seats`: who may act for what the match needs now.                                   |
| `pitch/engines.lua` | `tw.shared.engines`: the pitch's engine when clients carry several.                            |
| `pitch/sync.lua`    | `tw.shared.sync`: how a client keeps in step through the shared document (not used live).        |
| `pitch/js.lua`      | `tw.shared.js`: the JavaScript rules these follow (truthiness, `===`, `JSON.stringify`, sizes). |
| `pitch/api.lua`     | `tw.shared.api`: the calls behind `kubbCall("pitch.<name>")`.                                  |

`session/api.lua` imports `pitch/api`, so loading the session as usual (docs/SESSION.md
"Loading") loads the pitch too. The pitch's calls need no `useTune`, `new` or match: a
client may make them before or without one.

## Calling

```
kubbCall("pitch.<name>", argsJson) -> resultJson
```

- The argument is one JSON object of named fields (the tables below). An absent field is
  JavaScript's `undefined`; `null` is `null`. They are not the same to every call.
- The result is always `{"value": ...}`. `value` is `null` where the call has nothing to
  give: for a reducer that means "change nothing, write nothing". Wrapping it means a
  document that happens to hold a key `error` is never mistaken for a failure.
- A failure (an unknown call, an argument that is not an object, a Lua error) is
  `{"error": "..."}`, as for every engine call. It names the call as it was made
  (`unknown call pitch.nope`, `room.lobbyOf: the argument is not an object`).
- Arguments are read with `json.decode(text, true)`: an empty object stays `{}`, an
  empty array stays `[]`, `null` stays `null`. Results are written by the engine's
  deterministic encoder: keys sorted, integers without a point, floats with one (`3.0`)
  or an exponent. The same inputs give the same bytes on every client.
- Strings are UTF-8. Member ids are strings.

Swift, for instance:

```swift
let out = kubbCall("pitch.joinTeam", #"{"doc":\#(docText),"id":"\#(me)","side":"A"}"#)
// {"value":{...the new document...}} or {"value":null}: nothing to write
```

### The old spelling

`room.<name>` reaches the same call as `pitch.<name>`, with the same bytes back.
The tables are `tw.shared.*`, not `tw.pitch.*`: `tw.pitch` is the playing field's geometry (`core/pitch`), and the two must not share a table. `tw.room` is the same table as `tw.shared`. A client that carries older engines (0.7 to
0.9 know only `room.`) can keep one bridge that says `room.` for all of them, and move to
`pitch.` when it stops carrying them. New code says `pitch.`.

## The document

The pitch server holds one lobby document per pitch, written with compare-and-set (its
`set` and `start`). It is `null` until someone writes it; every reducer reads `null`, `{}`
or junk as a fresh lobby.

```
{
  v: 1,
  teams:    { A: [memberId | seatId, ...], B: [...] },   in throwing order, 0 to 6 each,
                                                people and computer seats together
  computers?: { seatId: { level, name? } },   since 0.17, only while a seat exists
  options:  { surface, opening, raising, wind, set },
  settings: { computer?, scene?, togo? },   since 0.9 (togo 1.4), only when one is set (difference 9);
                                                since 3.0 scene is the pitch's (setPitch)
  stacking?: "on",            since 3.3.0, Kubb Stacking (lobby.STACKING): top level, so a 3.2
                                                engine's write keeps it; absent: off
  variant?: "...",            since 4.0.0, a game mode's pitch: the mode's id, written once
                                                (setPitch); absent: Kubb ("A game mode's pitch")
  variantOptions?: { ... },   since 4.0.0, the mode's own options (setOptions)
  game?:    "...",            since 4.0.0, which of the mode's games, for a mode of several;
                                                absent: its first (setOptions)
  series?:  { of, games: [{ n, win }] },   since 1.13.1, only for best of 3, 5 or 7
  again?:   true,             since 1.13.1, between matches: PLAY AGAIN, the host starts
  open:     false | true,     true lists the pitch under Open games; since 3.0 the pitch's
  pitchName?: "...",          since 2.1, the pitch's name (pitch.checkName takes it)
  pitchTag?: "#K7QM3RXT",    since 3.0.2, a lasting pitch's tag (setPitch, once)
  house?:   { level, ... },   since 2.1, a house pitch (the pitch server's)
  started:  false | true,
  n:        0,                matches started on this pitch
  match:    null | {          the header only, as the pitch server carries it
    n,                        the match number (doc.n when it started)
    players: { A: [{ id, name, cpu?, level? }], B: [...] },  who plays, frozen at START;
                                               a computer player has cpu: true and its level
    cpu:     "A" | "B" | null,                 the side the computer plays whole
    host,                     who started it
    engine,                   the engine's major.minor that started it ("0.13")
  }
  ...                         any other top-level key: kept as it is (a newer client's)
}
```

The match itself is not in the document. The pitch server keeps its number, the actions
committed, the hash after the last, its log of actions, the newest snapshot and the
host's `meta` (what a replay needs besides the log), and sends them beside the document.

- `options` keys and values: `MATCH_OPTIONS` below. Unknown ones are dropped; missing
  ones take `OPTION_DEFAULTS`. The engine's own options (`computer`, `scene`) are not in
  `options` but in `settings` (difference 9). Read every option, defaults filled in,
  with `optionsOf`.
- A scene decides (difference 10): in a document whose `settings` names a
  scene, the surface and the set are held to the scene's (core/scenes) by `setOptions`,
  `optionsOf` and `matchOptions`. A document that names none keeps its surface and set as
  written.
- The scene, `open` and `pitchName` are the pitch's (difference 14, "The pitch
  and the game" below): written by `setPitch` when the pitch is made or opened, read by
  `pitchOf`, never by `setOptions`. They stay where engine 1.13 reads them.
- A lasting pitch's tag is the top-level `pitchTag` ("The pitch and the game" below), a
  key engines before 3.0.2 do not know and keep untouched.
- The reducers keep `match` as they find it, so a header reads, writes and survives
  `lobbyOf`, `joinTeam` and the rest unchanged; `backToLobby` drops it.

### Best of and play again

A pitch plays one game at a time as often as its players like, or a series:
best of 3, 5 or 7 (Jamie, 2026-12-04: "any pitch that is created for online multiplayer
should allow a group of players to hit play again as many times as they want… it should
ALSO be possible to create a pitch with a required number of games"). Each game is its own
match, with its own `n`, log, replay and reel; the series is the document's.

- **The length** is the host's, between matches: `setOptions(doc, { games })` with the
  Games row's value, `"1"`, `"3"`, `"5"` or `"7"` (`optionRows(scene, true)` gives the row;
  `optionsOf` reads it, `"1"` when there is no series). A new length starts the series
  afresh; `"1"` takes `series` away.
- **A game's result** is recorded by `backToLobby(doc, n, win)`: `win` is the side the
  client's own engine says won match `n` (`need.winner` at the end). It is counted once, and
  never after the series is decided. A REMATCH without `win` (a 1.13.0 client's) counts
  nothing, and the series waits on that game.
- **The standing**, `seriesOf(doc, win?)`: wins, the winner once a side has `need` =
  (of + 1) / 2, the game in play (or just won, with `win`), and between matches the next
  game and who opens it. A winner card passes the match's own winner as `win` so the
  standing includes the game just won before anyone has written it.
- **Who opens**: the opening alternates (Jamie, 2026-12-04): Team A opens the odd games,
  Team B the even ones (`matchOptions`' `first`); the throw to go, when on, decides over
  `first` in every game.
- **A new series** begins at the START after a decided one, the same length. A change of
  team (`joinTeam`, a seat added, moved to the other side or removed, `pruneTeams`)
  clears the games played: a series is between two lineups. Options, access and a seat's
  level leave it.
- **PLAY AGAIN** is any player's once a match is over: `backToLobby(doc, n, win, true)`
  writes `again: true` (the pitch server takes a player's lobby write once the match is
  over). The host's client, seeing `again` between matches, starts the next match with the
  same teams and options; `startMatch` takes `again` away. A document never holds `again`
  while a match runs.
- A document with neither key reads, cleans and writes as a pitch of one game at a time,
  so every vector holds; a 1.13.0 client keeps both keys as it finds them (unknown top-level keys).

### Computer seats

A team may hold computer players beside its people (docs/SESSION.md "Computer
players"). A seat sits in the team's list in its place in the throwing order, by a seat id
no member can have: `"cpu:"` and a number from 1 (the pitch server's member ids are 8 to
40 of letters, digits, `_` and `-`). Its record is in `computers`:

```
teams:     { A: ["jamie001", "cpu:1"], B: ["tyler001", "cpu:2"] },
computers: { "cpu:1": { level: "pro", name: "Brisk Birch" },
             "cpu:2": { level: "pro", name: "Jolly Juniper" } }
```

- `level` is `beginner`, `club` or `pro`. Kid is never a seat's, and the engine has no
  Kid match (difference 13), so a seat always throws at its own level. The document, `lineup`, `matchOptions`' setup, the match
  header's `players` and a replay's document keep the level the host gave the seat.
- `name` is a generated player name, absent when none is kept. A seat is named by its
  level (Jamie, 2026-12-10; docs/NAMES.md section 15): `addComputer` keeps no
  name unless it is given a generated one, and `lineup` names a seat with none "Beginner
  Bot", "Club Bot" or "Pro Bot", numbered from the second of a level on a side, in
  throwing order ("Club Bot", "Club Bot 2"). So re-levelling, moving or removing a seat
  renames the seats by the same rule, and every client shows the same names. A kept
  generated name (a seat from before 3.0.3, when `addComputer` rolled one from the host's
  seed) stays with the seat. Bot names go only to a pitch where every member, watchers
  too, announces `"botNames"` in `me.features` (`announce` adds it, and writes `engine` as
  the whole version: `features` counts only while `engine` names 3.0.3 or later), since 3.0.0 to 3.0.2
  refuse a bot name in a match and share its engine string; with any member that does not,
  `lineup` gives a seat with none a generated player name rolled from its seat number
  (the same on every client, never one another seat holds). Given `engine` (the pitch's
  engine) before 3.0, `lineup` names a seat with none `"Computer"`, as every engine
  before 3.0.3 did.
- `lobbyOf` keeps a seat id only with a good record, once, on one team; a record no team
  holds goes, and a name that is not generated goes (a bot name too: the lineup gives it). So a document never half-holds a
  seat. A document with no seat has no `computers` and reads, cleans and writes exactly
  as a document without seats (every vector).
- Six a team, people and computers together: `joinTeam` and `addComputer` refuse a full
  side. A team of computers only is allowed; START needs at least one person in the match.
- The empty side: a side nobody sits on, no person and no seat, is played by the computer
  at the Computer setting's level (`lineup`'s `cpu`). That is the one rule for the
  setting: it is the level of the computer on an empty side; every seat carries its own
  level.
- `pruneTeams` keeps seats; `joinTeam` refuses a seat id; `openListing`'s `seats` is the
  twelve places less the seats.
- A seat carries whatever engine the pitch runs on: the host's client throws for it.
  `engineFor` leaves seats out of the players it asks, and `startCheck` asks no engine of a lineup entry with `cpu` or a
  seat id.

### The full match

`startMatch` builds more than the header. Its value's `match` is the whole match the
retired rooms server stored in the document:

```
match: {
  n, players, cpu, host, engine,   the header
  seq:   0,                        actions committed
  snap,                            the engine's snapshot, text exactly as it gave it
  hash,                            the engine's hash of that snapshot
  setup, h0, log: [],              only when the host passed `setup`: the newMatch
                                   options, the hash at the start, the log
  over:  true,                     set by commitAction on the action that ends it
}
```

A live client writes only the header to the pitch (the web keeps `n, players, cpu, host,
engine` and drops the rest) and sends `snap`, `hash` and `meta` beside it in the
server's `start`. The web builds `meta` from the full match: `{ v: 1, setup, engine,
version, players, cpu }`.

The full match is also what a replay's document is. The session's `replayLoad({ ...,
document: true })`, `replayFinish()` and `replayDocument()` (docs/SESSION.md "The score
sheet and replays") run `joinTeam`, `setOptions`, `startMatch` and `commitAction` over a
finished match and give the document a pitch would have written with its full match,
byte for byte as `json.encode` gives it, so `replayOf(document.match)` is that match's
replay. The web's highlight reels check a share this way (its `backend/reels/check.mjs`).

- `snap` is opaque text. Never parse it and write it back: that turns `3.0` into `3` and
  changes the hash. The calls carry it as a JSON string and never look inside.
- `setup`, `h0` and `log` are absent when `setup` was not passed. `over` is absent until
  the match ends. Absent, `null` and empty are different here and each survives every
  call.
- A full match with a log stays under `LOG_BUDGET` (248 KB, counting every character
  above U+007E as 6, the retired rooms server's rule): the commit that would pass it
  drops the log. `replayDocument` keeps each log entry's size from commit to commit
  (`lobby.docSize`) instead of encoding the whole document on every action: the same
  number, so the log goes at the same action.

### Values used by the calls

- **lineup** `{ players: { A: [{ id, name, level, cpu?, throw? }], B: [...] }, cpu: "A" | "B" | null }`:
  a computer seat is in its place as `{ id: seatId, name, level, cpu: true }`; a person's
  `throw` is there when it is `easy` or `hard`. By lane, `A` to `L`, in "A pitch of lanes"
- **members** the pitch's members in joined order: `[{ id, connected, me }]`, where `me`
  is what the member told the pitch about themselves: `{ name, level, engine, throw? }`. `engine`
  is the member's engine version (`engineVersion`); `throw` their throw level. Other member fields (the server's
  `role`, `joined`, `since`) are ignored.
- **ctx** (who acts) `{ players, cpu, host, connected: [memberId, ...] }`: the match's
  players (`doc.match.players`, computer players marked `cpu: true`) and the side the
  computer plays whole, the pitch's host now, and the ids connected now.
- **need** what the engine's session says it needs (`view.need`): `{ kind: "throw" |
"raise" | "punish" | "variant" | "over", side, cpu, practice, setup: { thrower: { key } } }`.
  `variant` (since 4.0.0) is a side's own action in a game mode: that side's members act, as
  for a throw.

## The calls

Each is `pitch.<name>`; the fields are the argument object's. "nothing" is `value: null`.

### The lobby and START

| Call           | Fields                                                         | Value                                                                                                                                                                                                                           |
| -------------- | -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `lobbyOf`      | `doc`                                                          | The document as it stands, cleaned (teams to strings, options to known values, `n` to an integer, `match` to an object or null), or a fresh lobby. Unknown top-level keys are kept.                                             |
| `sideOf`       | `doc, id`                                                      | `"A"`, `"B"` or null (watching). In a match of lanes `playingSide` gives the lane.                                                                                                                                                                                                |
| `joinTeam`     | `doc, id, side`                                                | Put `id` on `side` (`"A"`, `"B"`), or take them off both (`side: null`: sit out). Nothing while a match runs, for another side, when already there, or when the side holds six.                                                 |
| `setOptions`   | `doc, options`                                                 | The host's game options merged in (unknown values ignored); `computer` and `togo` go to `settings`. With a scene named in the document the surface and the set are held to the scene's (difference 10). Since 3.0 a `scene` here is ignored: the scene is the pitch's (`setPitch`). Nothing while a match runs or when nothing changes. |
| `setAccess`    | `doc, open`                                                    | Open (listed) or invite only. Nothing when unchanged. Since 3.0 no client sends it (who can join is the pitch's, `setPitch`); it stays for a 2.0 host's switch, which the pitch server takes on 1.13. |
| `setPitch`     | `doc, pitch`                                                   | Since 3.0: the pitch's fields written, `pitch` `{ scene?, open?, name?, tag? }` (below, "The pitch and the game"; `tag` since 3.0.2). Each taken only when valid; a tag only while the document holds none; nothing when nothing would change. |
| `pitchOf`      | `doc`                                                          | Since 3.0: `{ scene, open, name, tag, house }` as the document holds them: `scene` as written (none: `"day"`), `name` the `pitchName` when `checkName` takes it (else null), `tag` (since 3.0.2) the `pitchTag` in its one form when it is a tag (else null), `house` a house pitch's level or null. |
| `setGame`      | `doc, game`                                                    | Since 4.3.0: what is played next, `game` `{ variant?, game?, scene? }` (below, "A game mode's pitch"). Nothing while a match runs, for one this engine does not have, or when nothing would change. |
| `openListing`  | `doc, members, over`                                           | What the host lists for an open pitch: `{ players, seats, state: "waiting" \| "playing" \| "over" }`, or null while invite only. The pitch server counts players itself; the web sends `seats` and `state`.                     |
| `pruneTeams`   | `doc, present`                                                 | Forget members no longer on the pitch (`present`: their ids). Between matches only; nothing when nobody went.                                                                                                                   |
| `lineup`       | `doc, members, engine?, botNames?`                             | Who plays: the teams with each member's cleaned name (`Player n` when none) and level, each computer seat in its place (`cpu: true`), the computer on an empty side; a person's `throw` when their `me.throw` is `easy` or `hard`. Null when nobody is on a team. Since 3.0.3 a seat with no kept name is named by its level ("Club Bot", "Club Bot 2") when every member announces `"botNames"` in `me.features` (or `botNames` is true), else a generated name rolled from its seat number; `"Computer"` when `engine` (the pitch's engine, from `engineFor`) is before 3.0. |
| `addComputer`  | `doc, side, level, seed?, name?`                               | The host's: a computer seat on `side` at `level` (`beginner`, `club`, `pro`), last in the throwing order; its id the lowest `cpu:<n>` free. It keeps `name` only when it is a generated player name and otherwise none (the lineup names the seat by its level); `seed` is ignored (engines before 3.0.3 rolled a name from it). Nothing while a match runs, for a full side, or a bad side or level. |
| `setComputerLevel` | `doc, id, level`                                           | A seat's level. Nothing for an unknown seat, a bad level, while a match runs, or when unchanged.                                                                                                                 |
| `moveComputer` | `doc, id, side, index`                                         | A seat to `side` at place `index` in its throwing order (0 first; absent, null or past the end: last); the same side reorders. Nothing for a full side, while a match runs, or when it would not move.             |
| `removeComputer` | `doc, id`                                                    | A seat taken off its team and out of `computers` (which goes when the last does). Nothing for an unknown seat or while a match runs.                                                                              |
| `isSeat`       | `id`                                                           | Is `id` a computer seat's id?                                                                                                                                                                                      |
| `cleanName`    | `name`                                                         | Whitespace collapsed, trimmed, at most `NAME_MAX` UTF-16 units (24, a typed name's longest; 16 in engines before 3.0.1). `""` for a non-string or a string that is not UTF-8; control, bidirectional and zero-width characters left out (Differences 6).                                                                                                                                                  |
| `cleanOptions` | `options`                                                      | Known keys with known values; the rest the defaults.                                                                                                                                                                            |
| `optionsOf`    | `doc`                                                          | Every match option the pitch holds, defaults filled in: `options`' five and `computer` and `scene` from `settings`. The one place a client reads them all. With a scene named, its surface and set as the scene allows (a kept id this engine does not list reads as `day`). |
| `optionLabel`  | `key, value`                                                   | The label shown for an option's value, or the value as text.                                                                                                                                                                    |
| `optionRows`   | `scene, pitch?`                                                | The options card for a scene, `{ scene, rows, defaults: { surface, set } }`. `rows` in `MATCH_OPTIONS`' form, the Scene row first, then a Surface row only where the scene allows more than one surface (none today) and with only those, Opening, Raising, Wind, a Kubbs row only where it allows more than one set (none today), Computer. `scene` as the engine reads it (an unknown id is `day`); `defaults` its surface and set, for a card that changes scene. Since 1.13.1, `pitch: true` adds the Games row last (`"1"` One game, `"3"`, `"5"`, `"7"` Best of), a shared pitch's own: the solo cards never pass it. |
| `matchOptions` | `doc, lineup, seed, start`                                     | The engine's `newMatch` options for the lineup: each player's `key` is their member id (a seat's its seat id, with `cpu: true` and its level), `cpu: []` when no side is empty; a person's `throw` (`easy` or `hard`) when the lineup has one. The host passes its own `seed` and `start` (`{ year, month, day, hour, min }`). With a scene named, its surface and set as the scene allows. Since 1.13.1, in a series, `first` alternates: Team B opens the even games. |
| `startCheck`   | `players, members, host, lenient, doc?`                              | May START go ahead? `{ ok, engine, differ: [ids], unknown: [ids] }` (below). A computer player has no engine to check. Also refused for the lineup itself, with `why` and `text` (a sentence to show) present only then: `"size"` (a team of more than six), `"level"` (a computer player not Beginner, Club or Pro), `"person"` (no person plays). |
| `startMatch`   | `doc, snap, hash, players, cpu, host, setup, members, lenient` | START: the document with `started`, `n + 1` and the full match (above), stamped with `engine`. Nothing when a match runs or `startCheck` refuses. A live client writes the header only.                                        |
| `backToLobby`  | `doc, n, win?, again?`                                         | REMATCH: the same teams, the match dropped. Nothing unless a match runs (and is match `n`, when `n` is given). Since 1.13.1, `win` (`"A"` or `"B"`, the winner the client's own engine saw) is counted in a series once, and `again: true` asks the host's client to start the next match at once (PLAY AGAIN; "Best of and play again"). |
| `seriesOf`     | `doc, win?`                                                    | Since 1.13.1: a series' standing, or null on a pitch of one game at a time: `{ of, need, played, wins: { A, B }, winner: "A" \| "B" \| null, game, first }`. `win` counts the result of the match the document holds as if recorded (the winner card). |
| `mayPlay`      | `engine, match, lenient`                                       | May a member whose engine is `engine` play `match` (a header will do)? `{ ok, why: null \| "unknown" \| "differs", engine, match }`.                                                                                            |
| `engineFor`    | `doc, members, host, me, carries`                              | The engine the next match runs on (below): `{ engine, missing: [ids], unknown: [ids] }`, `engine` null when none is carried by all. `me` (a member id) and `carries` (what `me` carries) are optional.            |
| `carried`      | `me`                                                           | The major.minors a member's presence (`me`) says it carries, newest first.                                                                                                                                         |
| `announce`     | `carries, engine`                                              | The presence fields a client carrying several engines sends while the pitch's engine is `engine`: `{ engine: "<engine>+engines", engines: [...], features: [...] }`. `features` (`"botNames"` since 3.0.3, `"togoRetract"`, `"togoForfeit"` and `"resignNow"` since 4.0.15, and the modes'), what this engine takes beyond its engines, and on this engine's own major.minor `engine` names its whole version (`"3.0.3+engines"`), so a stale `features` left by an older client's rejoin is not believed (`features` counts only while `engine` names 3.0.3 or later).                                                               |
| `memberFeatures` |                                                              | Since 4.0.0: what this engine's client announces in `me.features`: `"botNames"`, `"togoRetract"`, `"togoForfeit"` and `"resignNow"` (4.0.15), and `"variant:<id>:<rev>"` for each game mode it carries, with its options, rules numbers and (4.1.4) pitches of lanes. `announce` sends the same list.                                          |
| `speakAs`      | `members, engine`                                              | The members with `me.engine` set to `engine` for each that carries it, for a host passing them to `engine`'s own `startMatch`.                                                                                     |
| `compareEngines` | `a, b`                                                       | -1, 0 or 1 as major.minor `a` is older than, equal to or newer than `b`; null when either is not a version.                                                                                                       |
| `constants`    |                                                                | `DOC_VERSION, TEAM_MAX, SEATS, SIDES, NAME_MAX, LEVELS, OPTION_DEFAULTS, MATCH_OPTIONS, LOG_BUDGET, REPLAY_VERSION`, sync's `CLIENT` and `WITH_BYTES` (4096), `ENGINE` (this engine's major.minor) and `SEAT_LEVELS` (a seat's levels) and `THROW_LEVELS` (a person's throw levels, `easy`, `standard`, `hard`) and `SERIES` (`[3, 5, 7]`, since 1.13.1) and, since 3.0, `PITCH_FIELDS` (`[{ key, at }]`: `scene` at `settings.scene`, `open` at `open`, `name` at `pitchName`, `tag` at `pitchTag` (since 3.0.2), `pin` at null, not in the document) and `GAME_OPTIONS` (`opening, raising, togo, stacking, computer, wind, surface, set`; `stacking` since 3.3.0).                       |

The scene id `minnesota` is retired. A stored lobby keeps its scene,
surface and set on reads and unrelated writes. Its `optionRows` returns the Scene row
and an `unavailable` message so the host can choose a replacement. Pass `doc` to
`startCheck` to receive `ok = false`, `why = "scene"` and that message as `text`.
`matchOptions` reports the error to callers that skip this check. `startMatch`
refuses a retired scene in the lobby or the supplied setup. The equipment id
`minnesota` remains valid in the Snow scene. Other unknown scene ids keep their usual
forward-compatible fallback.

### Who acts

| Call          | Fields          | Value                                                                                                                                                                                                                                                                                                                   |
| ------------- | --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `actorsFor`   | `need, ctx`     | The members who may act now. A throw is its owner's (`need.setup.thrower.key`); if they are not connected, the first connected team-mate in throwing order takes it; failing that, the host. A raise or punishment kubb: any connected defender, else the host. The computer's (a side it plays, or a computer player: `need.cpu`): the host. Practice and the end: nobody. A computer player is never a team-mate here. |
| `mayAct`      | `need, ctx, me` | May `me` act? Never for the computer's throw (the host's engine throws it by itself).                                                                                                                                                                                                                                   |
| `shownActor`  | `need, ctx`     | Who to show as acting: the first who may, `"cpu"`, or null.                                                                                                                                                                                                                                                             |
| `controlFor`  | `ctx, me, need?`| This client's `setControl` argument: `{ sides, cpu }`, its own team's side, every human side for the host, and the computer for the host. With a `togo` need, also `togo`: the sides whose baton to go `me` throws (`togoActor`).                                                                                                                                                                               |
| `sameControl` | `a, b`          | Are two controls the same (so `setControl` need not be called again)?                                                                                                                                                                                                                                                   |
| `playingSide` | `ctx, me`       | The side `me` plays for (since 4.1.4 their lane, `"A"` to `"H"`, in a race of lanes), or null (watching).                                                                                                                                                                                                                                                                            |
| `teamIds`     | `ctx, side`     | The side's member ids in throwing order: its people (a computer player is not a member).                                                                                                                                                                                                                           |

**Who computes a computer player's turn.** Exactly one client: the host's, the one
`controlFor` gives `cpu: true`, as for a computer side. Every other client holds at the
release and applies the action when it arrives. A person may never act for a computer
partner (`mayAct` is false for every `need.cpu`), nor the computer for a person (a
person's throw goes to that person, then a connected team-mate who is a person, then the
host by hand). A person who leaves mid-match does not become a computer: their throws go
as above, as they always have. When the host changes, the new host's `controlFor` has
`cpu: true`; its session, held at a computer's release, throws on its next frame
(docs/SESSION.md "Computer players").

Two clients acting at once are settled by the pitch server: it takes an action only as
the next sequence, and the other is refused.

### The throw to go

The throw to go (docs/SESSION.md "The throw to go") is a pitch setting. It is kept in
`settings.togo` as `"on"` or `"off"`, like `computer` and `scene` (difference 9).

- **The default**: `OPTION_DEFAULTS.togo` is `"off"`, so a pitch that never set it plays
  without it. The product's default is on, and that default belongs to the clients:
  when a client makes a pitch, it calls `setOptions { togo: "on" }` (and for a solo
  match passes `togo: true` to `newMatch`). Leaving the engine's default off keeps every
  older document, header and hash as it was.
- **The row**: `MATCH_OPTIONS` has `{ "togo", "Throw to go", { { "on", "On" }, { "off",
  "Off" } } }` just before Computer, which stays the last row. `optionsOf` and
  `optionRows` carry it; `matchOptions` turns `"on"` into the match's `togo`. A pitch
  with no person plays no throw to go, whatever the setting.
- **Who acts** (`actorsFor` on a `togo` need): for each side still owed, its thrower's
  owner (`need.throwers[side].key`). If they are not connected, the first connected
  team-mate; failing that, the host. Both sides may throw at once. While the need is a
  `togo` need, pass it to `controlFor` (`{ ctx, me, need }`): the control then carries
  `togo`, the sides whose baton this member throws, and `setControl` with it sets up only
  those. Without it a host, who may stand in for both sides, would set up A's baton even
  while A's own player is connected. Each client sends
  its baton when it is thrown, and every member applies both (`apply`), in either order.
  A baton for a side already in is refused as `"thrown"`, which leaves the match
  unchanged, so a retry is harmless. Nobody acts for the computer's baton: every engine
  makes the same one from the seed once the people's batons are in (`need.computer`).
  The host needs no extra step for it.
- **Raising**: `actorsFor` on a raise is any connected defender, else the host. A raise
  names its kubb (`{ type: "raise", kubb, which }`), two
  team-mates raising different kubbs at once both land. A stale raise of a kubb already
  raised is refused (`"not lying"`) and changes nothing.

### Replays and reels

| Call           | Fields                                  | Value                                                                                                                                                              |
| -------------- | --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `commitAction` | `doc, n, seq, snap, hash, action, over` | Action `seq` of match `n` committed to a full match with the snapshot after it. Nothing unless it follows the match's last action. `replayDocument` runs it.       |
| `replayOf`     | `match`                                 | A full match's replay `{ v, n, setup, h0, log, snap, hash, players, cpu, engine }` once it is over with its log whole, or null. A header alone gives null.          |
| `isReplay`     | `replay`                                | Is this (a kept replay, from the api or an embed) a replay the engine can play?                                                                                    |

### Pitch names (2.1.0)

A pitch's name, from a generator of its own themed to its scene (core/pitchnames,
docs/NAMES.md "Pitch names"; Jamie, 2026-12-08). Engine feature `"pitchNames"`. These read
no document and change none: where a pitch's name is kept is the pitch server's and the
api's.

| Call         | Fields                          | Value                                                                                                                                                                                                                                         |
| ------------ | ------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`       | `scene, seed, parts?, lock?`    | `{ name, scene, parts: { first, second } }`: a name for `scene` (a scene id) drawn from `seed` through the engine's stream (`plan.rng`), the same on every client. `parts` is the name the maker sees now; `lock` holds slots (0 the first word, 1 the second), and every open word changes where another fits. Null for a scene with no lists or a seed that is not a whole number. |
| `checkName`  | `name`                          | `{ ok, scene, house, typed }`: whether `name` is a pitch's name: one scene's two words (any scene: a pitch keeps its name when its scene changes; `scene` is the first whose words make it) or a house pitch's (`house` its level). Since 3.0.1 a name in the shape a maker may type (`names.typed`, docs/NAMES.md section 13) is `ok` too, with `typed` true and `scene` null. |
| `houseNames` | (none)                          | `{ beginner, club, pro }`: the house pitches' fixed names.                                                                                                                                                                                    |

### The pitch and the game (3.0)

Throwing Wood 3.0's nouns are players, pitches and games (Jamie, 2026-12-10). A pitch's
scene, its mode (Invite only, Open, or Open, nearby) and an optional PIN are set when it is
made and never change. A game's options (progressive open, auto kubb raise, throw to go,
bots, and wind) are the host's, set before each START. Engine feature `pitchFixed`.

| Field   | In the document  | Written by                                                                 |
| ------- | ---------------- | -------------------------------------------------------------------------- |
| `scene` | `settings.scene` | `setPitch`: one the engine lists and has not retired                        |
| `open`  | `open`           | `setPitch`: true for Open and Open, nearby; false for Invite only           |
| `name`  | `pitchName`      | `setPitch`: a name `checkName` takes (a typed one too)                      |
| `tag`   | `pitchTag`       | `setPitch` (since 3.0.2): a tag `names.tag` takes, once                     |
| `pin`   | (not there)      | the pitch server, which keeps its salted hash                               |

- **Where they stay.** The places are engine 1.13's, so the App Store's 2.0 apps see the
  same pitch, and every engine's `lobbyOf` keeps them through its writes, as it keeps any
  unknown top-level key.
- **Who writes them.** The pitch server, from the api's pitch record, when the pitch
  opens; the maker's client may write them on the document's first write. A client
  sends no scene to `setOptions` and no `setAccess`; the lobby shows the three as read
  only. `setPitch` works at any time, because what it writes is not read by a running
  match.
- **The tag** (docs/NAMES.md section 14). A lasting pitch's tag, "#" and 8
  characters (#K7QM3RXT), never changes and no two pitches share it, unlike its name. The
  api makes it with the pitch record; the pitch server writes it with `setPitch` when the
  pitch opens. `setPitch` keeps it in its one form ("#" and capitals) and writes it only
  while the document holds no tag: a bad tag is dropped, and a second tag is ignored.
  `setOptions` and the other reducers never write it; they keep it, as engines 1.13, 2.1,
  3.0.0 and 3.0.1 do, since it is a top-level key they do not know
  (tests/lua/pitch/test_pitch_tags.lua runs 1.13.10's own reducers over it). A Quick
  Pitch has none: `pitchOf`'s `tag` is null. A pitch's tag is not its
  code. A player's tag is in their signed card, which the pitch server relays with the
  member; `lineup` copies a member's name, level and throw alone, so a tag in `me` never
  reaches the document, a match or its hashes.
- **What the engine does not carry.** Open against Open, nearby, the place, the owner, and
  whether the pitch is lasting (made by a signed-in owner) or a Quick Pitch (no owner,
  Invite only, never listed) are the api's pitch record. No reducer decides by them.
- **The game's options** are `GAME_OPTIONS`, set by `setOptions`, and the bot seats
  (`addComputer` and the rest). Surface, set and wind follow the scene (difference 10).
- **The cards.** `optionRows(scene, pitch)` serves both: its Scene row is the solo card's
  picker and the pitch lobby's read-only plate.

### A game mode's pitch

Since 4.0.0 (docs/MODES.md). The top-level `variant` is the mode being played there now, absent for Kubb:
`setPitch { variant }` writes the first, before anything is played there, and only a mode this
engine carries. An engine that does not know the key keeps it, as any top-level key.

- **Any mode on any pitch** (4.3.0; before, a pitch was one mode's for life, and invite only). `setGame { variant?,
  game?, scene? }` is the host's, between matches: the mode's id or `"kubb"`, one of its games, one of its scenes.
  Everyone keeps their seat, and the pitch its name, its tag and who may join. The mode's options start as it
  has them, a series ends, and a race's lobby drops the bots, as it fills its own lanes. Kubb's own options are
  kept while another mode is played. An older client on the pitch must be told before the mode is one it lacks:
  that is the pitch server's to do.

- **What it holds.** The mode's own number of players a side (`seats`), its own scenes
  (`setPitch` takes no other, and a pitch that names none plays the mode's first), and no
  series, stacking, wind, throw to go option or bots' `computer` option.
- **Options.** `setOptions { variantOptions }` takes the mode's own, whole, checked by the
  mode, and `game` one of its games, for a mode of several (its options then start again).
  An option the mode lists in `modes` (`options`, 4.0.10) is absent from the document at its
  default. Every other option there is ignored. `optionRows(scene)` for a mode's scene has only
  the rows with a choice in them.
- **Who may start.** Every player must announce `variant:<id>:<rev>` at the revision the
  host's engine plays, besides its major.minor, and `variant:<id>:<rev>:<option>` for each of the
  mode's `options` the host moved off its default (4.0.10). For a game with a rules number of its own
  also `variant:<id>:<rev>:<game>:rules:<n>` (4.0.15). `startCheck` refuses with `why: "variant"`, a
  `text` to show and the players in `differ`; so does `mayPlay`, for a match whose setup
  names a mode, version or option this engine does not have.
- **The match.** `matchOptions` names `variant`, `variantRev`, `game` and `variantOptions`, and
  (4.0.15) `variantRules`, the game's own rules number when it has one. `new` holds it to this
  engine's and does not keep it.
  `startMatch` gives nothing when the setup's mode is not the pitch's. `badges.facts` refuses
  a mode's match, so none counts toward Kubb's badges or records.

### A pitch of lanes

Since 4.1.4. Kubb 99 (`speed`, game `many`) is a race for more than two, so its definition has a `pitch`
(docs/MODES.md): since 4.3.0 `{ lanes: 12, fill: 8, choices }`, with `seats: 6`. King Race has one too,
with `fill: 2`. A match has as many lanes as people, and never fewer than `fill`.

- **In the lobby** the document is any pitch's: `teams` `{ A, B }`, at most six on each. No computer has a
  seat there (`addComputer` does nothing, and `lobbyOf` drops one). The computers' level is
  `variantOptions.level`, absent for Beginner. It stays in the document and is in no match.
- **`lineup`** gives `players` by lane, `A` to `L`, one player in each and `cpu` null. People in the order
  A1, B1, A2, B2, ... take the first lanes with no gap. Computers take what is left up to `fill`: ids `"cpu:1"` on, named by
  their level (`names.botName`). A seventh on a side, or a member listed twice, is given no second place.
- **`startCheck`** (with `doc`) and `startMatch` take exactly that: any other key, an empty lane, a gap, fewer than `fill`, two in one,
  one id twice, or a computer without a seat's id is `"size"`. Every player but the host must announce
  `variant:<id>:<rev>:<game>:pitch:12`, and `variant:<id>:<rev>:level` when the document has a level.
- **`matchOptions`** lists the racers in `variantOptions.players`, in lane order, each with its `key`.
- **`match.players`** is by lane, and so is every answer about who acts: `playingSide` gives a lane, and
  `controlFor` lists a member's own lane alone, the host's too. Nobody stands in for a
  person who is away: `actorsFor` is empty for their throw. The host still acts for the computers.
- **Someone away** keeps their lane and has it when they come back. Kubbs sent to them go on landing (4.2.0):
  on a server's race the server lands them. On one the phones keep, only their own app does, so they wait
  until it is back and count against them at the time limit.
- **Someone gone for good** is put out by the host: `{ type: "variant", act: "leave", lane, t }` for a person's
  lane is taken from the host too in this game, and nothing else of theirs is. The engine does not judge
  whether they are away; the pitch server does. `t` is `max(0, clock)`, the lane's `clock` in
  `need().variant.lanes`, when it last acted. A `t` after every other lane was out is
  refused, since the last lane in is the winner.

### Calls live play no longer makes

These belonged to the retired rooms server, where every action rewrote the shared
document. They stay, because what clients call only grows (docs/VERSIONING.md "Carrying
several engines"), and their behaviour is unchanged:

| Call        | Fields                                  | Value                                                                                                                                                                                                                                         |
| ----------- | --------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `decide`    | `local, doc, with, mine, verify?`       | What to do with a document version that arrived: `{ kind: "lobby" }`, `{ kind: "start", match }`, `{ kind: "same", match }`, `{ kind: "old" }`, `{ kind: "apply", match, action }`, `{ kind: "adopt", match, why: "own" \| "gap" \| "no-action" }`. With `verify: true` it answers `{ kind: "rebuild", match, why: "gap" \| "no-action" }` where it would say adopt for another member's snapshot ("own" stays adopt) ("A match you do not have to trust"). |
| `rider`     | `n, seq, action, bytes, client, engine` | The `with` for a commit, or null when it would not fit `bytes` (default 4096) less 64, counted as `asciiSize`. `client` defaults to `"web"`; `engine`, when given, rides as `e`.                                                             |
| `asciiSize` | `value`                                 | The characters of `JSON.stringify(value)`, each above U+007E counted as 6.                                                                                                                                                                    |
| `nextHost`  | `members, host`                         | When the host has gone, the earliest-joined connected member; null while the host is here. The pitch server picks the host itself.                                                                                                            |

## Live play through the calls

1. The lobby: members `joinTeam`, the host `setOptions` (a 2.0 host also `setAccess`;
   the pitch's fields come from `setPitch`, "The pitch and the game"); each reducer's
   value, when not null, is what the client writes (the server's `set`, compare-and-set).
   `openListing` gives the host what to list while the pitch is open.
2. START, on the host, on the pitch's engine (`engineFor`): `lineup(doc, members)`,
   `startCheck`, `matchOptions(doc, lineup, seed, start)`, then the engine's `new` with
   those options, its `snapshot` and `hash`, then `startMatch(doc, { snap, hash, players,
   cpu, host, setup, members })`. The document with the header goes in the server's
   `start`, the snapshot, hash and `meta` beside it.
3. Every client: `mayPlay(myEngine, doc.match)` before taking part; `controlFor(ctx, me)`
   gives `setControl`; `mayAct(view.need, ctx, me)` says whether this client takes the
   input now, `shownActor` who to show.
4. Actions go through the server (`act`), never through these calls. A client that
   receives one applies it and compares the hash; a gap or a hash that differs asks for
   the whole pitch and restores its snapshot. A client applies each one with
   the session's `applyFrom` (the sender's id and the host, the live check) and, offered a
   snapshot it did not make, rebuilds the match from its log and takes the snapshot only
   when its hash is the rebuilt one ("A match you do not have to trust", below).
5. The end: the server builds the kept replay from `meta` and its log. `backToLobby(doc,
   n)` for a rematch.

## A match you do not have to trust

The session's calls that let members of a pitch stop trusting each other are in
docs/SESSION.md "A shared match you do not have to trust": `applyFrom` (an action checked
for its sender and, live, held to the dial), `rebuild` (the match made again from its log
instead of adopting a snapshot), the snapshot that names its engine and holds its shape,
and the blind throw to go (`togoCommit`, `togoReveal`). What they need from the pitch:

| Call | Fields | Value |
| --- | --- | --- |
| `features` | | `{ applyFrom, rebuild, togoBlind, reasons, snapshotEngine, decideVerify, engine }`, what this engine offers a shared match (each true) and its major.minor. |
| `decide` | `local, doc, with, mine, verify` | With `verify: true`, `"rebuild"` in place of `"adopt"` for another member's snapshot (above). |

- **Who sent it.** Each `act` frame the pitch server relays carries `m`, the sender's member
  id, and every member sees the `act`, `host`, `member` and `left` frames in one order
  (`s`). A client passes `m` as `applyFrom`'s `from` and the host it last heard as
  `ctx.host`. The rule of who may send what is `actorsFor`'s for every set of connected
  members at once (docs/SESSION.md, the table there), so presence, which clients may see a
  moment apart, never decides it, and a rebuild from the log (which keeps no presence)
  decides the same. A computer seat is never a sender: its throws are the host's.
- **Verify or rebuild, never adopt.** `decide` with `verify` says `"rebuild"` where it said
  `"adopt"`. The pitch server's `resync` answer `{ full: true, h0, meta, snap }` is a head to
  verify, not a state to take: rebuild from `meta.setup` (and `h0`) and the log, with `head`
  the offered `{ h, snap }`, and take it only when `verified`. A rebuild needs the log: a
  client that holds it (it saw every action from START) rebuilds alone; one that joined
  part way needs the server's log (below).
- **The blind throw to go is negotiated by the match's engine.** Every player of a match runs
  `match.engine`'s major.minor (`mayPlay`), so a host whose match engine's `features` has
  `togoBlind` passes `togoBlind: true` with `togo` in the match's `newMatch` options
  (`matchOptions`' setup, plus that one field), and every member's engine plays commit and
  reveal because the option is in the start. A host starting on an older engine (a client
  that carries several and speaks down) does not, and the match plays the open form.
  `pitch.announce` and `engineFor` need nothing new: the engine they choose decides.
  Who may commit or reveal is who may throw that side's baton (`togoActor`'s side), and
  `controlFor`'s `togo` works the same: a side that has committed no longer owes a baton
  (`need.owe`), so a client's next baton to aim is the next side it throws for.

What remains the pitch server's job (its next change; the web repository's
`backend/pitch-server/PROTOCOL.md`):

1. **Authenticate members.** The engine believes the `m` it is handed. The server must make
   a member id unforgeable (a secret per member, given at `join` and checked on every
   frame) and stamp `m` from the connection, never from the message.
2. **Send the log on a full resync.** `full: true` carries `h0`, `meta` and the head's
   `snap` but no actions: add `acts: [{ m, a, h }]` (the server keeps them, `acts` in
   storage) so a client that joined part way can rebuild.
3. **Refuse a host's act for a side whose member is connected.** Only the server knows
   presence: the engine lets a host stand in for either side.
4. Optionally, run the engine's checks itself on each `act` (the session is pure Lua: a
   Worker can load the bundle), so a refused action is never relayed or stored.

## Engines in one match

A match belongs to the engine major.minor it was started on, for its whole life: its
play, its replay, its embed, its highlight reel, a share's check and its score sheet.
Two clients share it only when both carry that engine (docs/VERSIONING.md "Playing
together"). A client may carry one engine or several (docs/VERSIONING.md "Carrying
several engines").

What every engine since 0.3 does:

- START writes `match.engine`, the starting engine's major.minor (`lobby.ENGINE`).
- `startMatch` refuses while any player's engine (their `me.engine` in `members`, read
  as major.minor) differs from the starting engine's (`startCheck`'s `differ`). The host
  is not checked: it runs that engine. Watchers are not checked: only the lineup's
  players are (`lineup`: the teams' members still on the pitch, away or not).
- A player who names no engine (a web client from before 0.3) counts as `unknown`. By
  default START is refused for them too; the host may pass `lenient: true` to let them
  play. `lenient` never lets a different engine in.
- A client joining a running match calls `mayPlay(myEngineVersion, match)`. A match
  with no `engine` (started by an older client) is `unknown`: refused unless `lenient`.

### The pitch's engine

When clients carry several engines, the next match runs on the **pitch's engine**: the
newest major.minor that the host and every player in the lineup carry
(`engineFor(doc, members, host)`). It is a function of the pitch's presence and its
teams and nothing else, so every client works out the same one from the same pitch.
Watchers do not count, so a watcher on an older engine never pulls a match down; they
count once they take a seat. Computer seats do not count either: a seat is
played by the host's client and so carries the pitch's engine; it is never `missing` or
`unknown`. When no engine is carried by all, `engine` is null and
`missing` names the players to tell (those without the engine most of them share).

What a member carries is read from its presence (`carried`):

- A client carrying several sends `engines`, every major.minor it carries, and writes its
  `engine` as the pitch's engine followed by `+engines` (`"0.7+engines"`; `announce`).
  Older engines read `engine` through `majorMinor`, which stops at the minor, so they
  see `"0.7"`.
- `engines` is believed only while `engine` carries the mark and is among them. The pitch
  server merges `me` field by field, so an older client rejoining under the same member
  id overwrites `engine` and leaves a stale `engines` behind; the missing mark says so.
- Otherwise a member carries its lone `engine` (`"0.7.4"` and `"0.7"` both read as
  `0.7`), or nothing.

`engineFor` reads each member's `engines`, never a new client's own `engine`, so a
client changing its announcement cannot change the answer: there is no loop to swing.

### Speaking down

A client that carries several engines keeps every client that carries one in agreement
without any change to them:

1. It works out the pitch's engine counting itself (`engineFor` with `me`, and
   `carries` while its own presence has not come back), and announces it (`announce`
   then the server's `me` message) whenever the answer changes: when a member joins,
   leaves or takes or gives up a seat, and when the host changes. Before it knows the
   pitch it announces its newest.
2. It runs the lobby, START and the match on that engine's own pitch and session calls
   (`room.*` on an engine before 0.13), so the rules it applies are exactly an older
   client's. As host it starts on that engine, passing `speakAs(members, engine)` as
   `members` so a player whose new announcement is still on its way is not refused for
   it. Its `match.engine` is then that engine's.
3. An older host reads the new client's `engine` as the pitch's and its START passes.
   An older player's lobby check of the host (`mayPlay` against the host's `engine`)
   passes. An older client's `mayPlay` on the match passes.
4. In a running match a client plays or watches only on `match.engine`, through that
   engine's `mayPlay`; a client that does not carry it is refused.

An announcement takes one round trip. While it is on its way an older host may refuse
START once and an older player may see its version card for a moment. Nothing is
written in that time.

Running the lobby on the pitch's engine keeps clients agreeing where engines' reducers
differ; the document must still only grow
(docs/VERSIONING.md "Carrying several engines"), because a watcher on another engine
writes its own seat.

## Differences from the JavaScript

The vectors were recorded from the web's JavaScript before it became a wrapper. These
are where the Lua decides otherwise, each deliberate and tested
(`tests/lua/pitch/test_pitch.lua`, "the engine's own"):

1. **`lobbyOf` keeps unknown top-level keys.** The JavaScript rebuilt the document from
   the keys it knew and dropped the rest; here any other top-level key goes through
   every reducer as it was, so a newer client's fields survive an older client's write.
2. **`startMatch` writes `match.engine`** and refuses on an engine mismatch
   (`members`, `lenient`; above). The JavaScript took neither argument.
3. **`replayOf` carries `engine`** when the match has one, so a replay knows which
   engine reproduces it.
4. **`startCheck` and `mayPlay`** are new, and so are `engineFor`, `carried`,
   `announce`, `speakAs` and `compareEngines`.
5. **`rider` takes `client` and `engine`** instead of the JavaScript's `size` function
   (always `asciiSize` here). With neither given it is the JavaScript's rider exactly.
6. **`cleanName` never leaves half a character.** Where the JavaScript's 16-unit cut
   splits a character beyond U+FFFF (an emoji), the whole character goes; the
   JavaScript left a lone surrogate.
   A string that is not UTF-8 (or holds a surrogate or a code point past U+10FFFF) is
   `""`, and the control characters (C0 and C1 but white
   space), the bidirectional embeddings, overrides and isolates, the zero-width space, the
   word joiner and the direction marks are left out; the zero-width joiner and non-joiner
   stay. No vector's name holds one. A typed name is otherwise kept as the JavaScript
   kept it: the vectors' lineups carry typed names ("Hanna"), so holding a member's name
   to the generated names would change them; markup is text, for a client to escape.
7. **`ctx.connected` is a list**, not a `Set`.
8. **Results are wrapped** in `{"value": ...}`, and `undefined` comes back as `null`.
9. **The engine's own options** live in a top-level `settings` object, not in
   `options`: `{ computer?, scene?, togo? }`, each present only when a host set a valid
   value, and `settings` only when one is. An older engine's `lobbyOf` (0.8.2 and before)
   rebuilds `options` from the five keys it knows but keeps a top-level key it does not
   know, so a 0.8 client's `joinTeam` or `setAccess` in a shared lobby leaves them as the
   host set them (`tests/lua/pitch/test_settings.lua` proves it with 0.8.2's own
   reducers, `tests/fixtures/room-0.8.2/`). Inside `options` they would be dropped. A
   document without `settings` reads and writes exactly as before.
   - `computer`, the computer's level (`beginner`, `club` or `pro`; `kid` from 0.15 to
     1.13, difference 13; Jamie, 2026-11-20: "yes this should be a real per game
     setting"). It is in `MATCH_OPTIONS` (label "Computer": Beginner, Club, Pro, so
     `optionRows` gives the same) and `OPTION_DEFAULTS` (`club`); `LEVELS` lists the
     three.
     A person's own level stays theirs (`me.level`); the option is the computer's only.
     There is no rules setting in the document.
   - `scene`, the scene the match is played in (`OPTION_DEFAULTS` `day`). The engine
     lists the scenes (core/scenes, the Scene row of `MATCH_OPTIONS`, first) and takes
     only those; a document keeps any well formed id (lowercase letters, digits and
     hyphens, 1 to 24 characters, `isScene`: a newer engine's), which reads as `day`. `set` stays a fixed list, as the JavaScript had it (vector 017
     refuses `"mars"`).
   - The host sets them with `setOptions`, in the same `options` object as the rest.
     `optionsOf` reads all seven with defaults filled in. `matchOptions` passes each on
     only when the pitch has it, so a pitch that never set one starts the match it always
     did. `cleanOptions` is the JavaScript's: it knows only the five.
10. **A scene decides** (Jamie, 2026-11-21: "a Scene should have an allowed
    set of surfaces and pitch types"). In a document whose `settings` names a scene,
    `setOptions` holds the merged surface and set to the scene's (the one given if the
    scene allows it, else the scene's default: choosing Beach brings sand, a surface
    Beach does not allow changes nothing), and `optionsOf` and `matchOptions` read them
    through the scene again, so a write that left them (a 0.13 client's `lobbyOf` cleans
    `grid` to `grass`) is read right. A document that names no scene, every one the
    JavaScript wrote and so every vector, keeps its surface and set as written: the rule
    applies to options a client sets with a scene, never to a document or a match from
    before. `MATCH_OPTIONS` has the Scene row and `grid` on the Surface row; the set row
    keeps all five (sweden and wisconsin are in no scene but still load). The card is
    `optionRows(scene)`.

11. **Computer seats** (Jamie, 2026-11-22: "In online play we should be able to
    add computer players to the match, with a specified level"). The top-level
    `computers` and seat ids in `teams` ("Computer seats", above), the reducers
    `addComputer`, `setComputerLevel`, `moveComputer` and `removeComputer`, seats in
    `lineup` and `matchOptions`, `cpu` and `level` kept on `match.players`, computer
    players skipped by `teamIds` and `startCheck`'s engine check, and `startCheck`'s (and
    so `startMatch`'s) lineup refusals. No vector has a seat id or `computers`, so every
    vector decides as before; `startMatch` refuses a START with no person in it, which
    no vector makes.

12. **A person's throw level** (docs/SESSION.md "A person's throw level").
    Each member says the meter they throw on in their own presence, `me.throw`: `easy`,
    `standard` or `hard`, beside `me.level` and `me.engine`. `lineup` and `matchOptions`
    carry it on a person's entry as `throw` only when it is `easy` or `hard`, so a pitch
    whose members never say it starts the match it always did; any other value is
    dropped. It is not in the document: the match's start (the setup and first snapshot)
    keeps it, which is what a replay plays. No vector has `me.throw`, so every vector
    decides as before.

13. **No Kid pitch** (Jamie, 2026-12-08; and no Kid mode in the engine at all, Jamie,
    2026-12-09: docs/notes/kid-mode.md). `LEVELS` and the Computer row of
    `MATCH_OPTIONS` (so `optionRows` and `constants`) are Beginner, Club and Pro;
    `setOptions` refuses `computer: "kid"` as it refuses any value it does not take (the
    rest of the call is taken). A document an engine from 0.15 to 1.13 set to Kid is
    still a valid document: `lobbyOf` keeps `settings.computer: "kid"` as written, so this
    engine's writes (a join, another setting) leave the document as that engine left it,
    but `optionsOf` reads it as `club` and `matchOptions` starts at club (it passes no
    `computer`, as for a pitch that never set one). START is not refused: the card shows
    Club, and the match is Club. A host who picks a level replaces it. A person's
    `me.level` of `kid` goes into `matchOptions` as `club`. The choice was between reading
    it as club and refusing START with a reason; a refusal would leave the host facing a
    setting the card cannot show, so the old value reads as the default, as an unknown
    value always has. Behind the lobby the session has no Kid match to make: a setup that
    names the Kid computer plays at club, as the lobby reads it, and `rules` is refused.
    A pitch on 1.13 runs 1.13's reducers and is unchanged:
    a 2.0 host there may still set Kid. No vector names Kid (none sets
    `computer`), so every vector decides as before.

14. **The pitch and the game** (Jamie, 2026-12-10). `setOptions` takes no `scene`; the document's scene is kept as it stands. `setPitch` writes the pitch's
    scene, `open` and `pitchName`, and `pitchOf` reads them ("The pitch and the game").
    The JavaScript had neither; no vector names a scene, so every vector decides as before.
    `setPitch` writes a tag to `pitchTag` too and `pitchOf` reads it; no vector
    has one.

15. **A member's name keeps 24 UTF-16 units** (typed names, docs/NAMES.md
    section 13). The JavaScript cut at 16. Every vector step that cleans a name longer
    than 16 (the long-name and emoji scenarios, and the lineups and starts made from
    them) would change, so both runners replay the corpus with `NAME_MAX` set to the
    JavaScript's 16; outside the corpus it is 24.

Beyond these the calls decide exactly as the JavaScript did on the same JSON, odd input
included: `===` (so `"3"` is not `3`), JavaScript truthiness (`0`, `""` and `null` are
false; `[]` and `{}` are true), `Number.isInteger`, and sizes counted on
`JSON.stringify`'s text.

## The vectors

`tests/pitch/vectors/` is a frozen corpus: every call and its value as the web's
JavaScript gave them at the commit `engine.json`'s `pitchFrom` names, recorded before
those modules became wrappers. Scripted scenarios (odd documents, a full pitch of sixteen
with six a side, options, names, sizes and riders, every path of `decide`, a log past the
budget) and a seeded pitch's life each for 30 seeds (joins, leaves, team changes,
options, START, commits with riders, compare-and-set losers, gaps and missed versions,
the host going and a new one, rematches, a disconnected member's throw taken by a
team-mate). Values over 400 bytes are kept as an FNV-1a hash and length of their
sorted-key text.

They cannot be made again: the web's modules now call the engine, so recording through
them would compare the engine with itself. Never edit them. A deliberate change to a
call's behaviour is a new difference above, with the vector steps it changes said in
the pull request.

- `make test-pitch` runs every vector under desktop Lua and `make test-wasm`
  (`tests/node/pitch.test.mjs`) under wasmoon, comparing each value after taking out
  `engine` (differences 2 and 3) and checking it is this engine's. The wasmoon run also
  checks that `room.<name>` gives the same bytes as `pitch.<name>`.
- `tests/lua/session/test_logsize.lua` checks every `commitAction` step's size measure
  against them.
- `tests/lua/pitch/test_computers.lua`: the computer seats' reducers, lobbyOf
  never half-holding a seat, the lineup and the session for both of the owner's examples,
  START's refusals, names, and who acts for a mixed team, through a host change.
