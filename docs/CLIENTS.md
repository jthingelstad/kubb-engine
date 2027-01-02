# Taking an engine release

What a client engineer does to move a client to a release of the engine. Five clients run
it: the web game (`throwingwood-web`, at play.throwingwood.com), the iPhone app
(`throwingwood-apple`, whose Apple TV and Vision Pro apps share its vendored engine), the
Android app (`throwingwood-kotlin`, whose desktop build for Steam shares its vendored
engine), the Playdate game (`throwingwood-playdate`) and Kubb: Pitchside (`pitchside`,
record mode only). File names below are the client's own.

Start with "Taking the newest release". A client more than one release behind reads every
release section between its tag and the newest: they are newest first, and each says only
what that release asks. The release notes ([CHANGELOG.md](../CHANGELOG.md)) say why; this
page says what. Sections for releases no client still takes are left out; the CHANGELOG
and the guide at a release's tag hold them.

"Must" is what breaks, or plays an older engine's game, if left undone. "Worth showing"
is new and optional.

## Every client, every release

- **Sync the tag.** Each client reads a tag's tree through git in the adjacent
  kubb-engine checkout. Verify the result against the tag's manifest.
  - **Web** runs `npm run vendor:sync -- --tag vX.Y.Z`. For a new minor
    choose `--keep` or `--drop` per the release instructions. Omit both for
    a patch. Check the full list with `npm run vendor:check`.
  - **Apple** sets `TAG=vX.Y.Z` and the supported older tags in `OLDER` in
    `scripts/vendor-engine.sh`. Run it with `sync` and then `check`.
  - **Android** sets `TAG` in `scripts/vendor.py` and runs it with `sync`, then
    `check` (the lock, `scripts/vendor.json`, records the tag and every file's hash). Its engine tests compare the
    golden matches on both native build types (docs/PORTING.md there).
  - **Playdate** takes the core, `version.lua`, the native physics headers and the folders of
    the modes it plays (`modes/baseball/`) with `make vendor-sync TAG=vX.Y.Z`.
    Run `make test` for the vendor check.
  - **Pitchside** stays on its own record-mode tag. When updating it separately,
    set `TAG` in `scripts/vendor-engine.sh` and run that script with `sync` and `check`.
- **Keep each match on its own minor.** Follow the
  [overlap rules](VERSIONING.md#carrying-several-engines). A client that no longer
  carries a required engine tells the player the game was made on an older version.
- **Web, the Apple apps and Android share a match only on the same major.minor.** A pitch whose players
  carry no common engine says who must update (`engineFor`'s `missing`). The Playdate shares
  no match, and Pitchside plays none.

## Taking the newest release (v4.4.0)

Read [4.4.0](#440) for the computer's levels. Read [4.3.5](#435) for a fault in the native physics. Read [4.3.4](#434) for Lua performance. Read [4.3.3](#433) for Kubb 99 and playback. Read [4.3.2](#432) for the memory and speed changes. Read [4.3.1](#431) for the native physics patch. Read [4.3.0](#430): teams in Power Kubb, and the throw to go together. Read [4.2.0](#420): Kubb 99's kubbs land by themselves, and a race can run on a server. A client that
plays with 4.1 clients carries both minors.

App 4.0 uses [v4.1.7](https://github.com/jthingelstad/kubb-engine/tree/v4.1.7)
for new games. Read [4.1.7](#417), [4.1.6](#416), [4.1.5](#415), [4.1.4](#414), [4.1.3](#413), [4.1.2](#412), [4.1.1](#411), [4.1.0](#410) and the intervening 4.0 sections. Clients
shipping app 3.3 should follow [the 3.x instructions](#taking-v334-on-the-3x-line).

### Taking v3.3.4 on the 3.x line

Use the [tag](https://github.com/jthingelstad/kubb-engine/tree/v3.3.4)
for source and golden fixtures. From any 3.3, read [3.3.4](#334), [3.3.3](#333), [3.3.2](#332) and [3.3.1](#331):
patches, nothing to change beyond the sync (the Playdate may adopt the `handheld` profile).
From 3.2.0, read [3.3.4](#334), [3.3.3](#333), [3.3.2](#332), [3.3.1](#331), [3.3.0](#330) and [3.2.1](#321), and carry 3.3 beside
3.2 (the web's docs/ENGINES.md "Engines 3.2 and 3.3 together"). From earlier, the
3.2.0 adoption decision below supersedes the overlap instructions in the tagged guide and
older release sections. Clients coming from before 3.1.1 should also read the intervening
API changes.

## 4.4.0

Sync the tag, including the native physics or the web runtime, and carry 4.3 beside it: a match under
way, and a match with a client still on 4.3, plays on 4.3. Calls, snapshots and recordings are unchanged. In Kubb the computer is
less accurate at every level, and Club lines kubbs up, lays them in columns and raises by `raise.par`. The Playdate
takes nothing from this release.

## 4.3.5

Sync the tag, including the native physics or the web runtime. A thrown piece driven deep into close
kubbs lands as the Lua says in C too. A call that puts another game in place (`restore`, `new`,
`restorePractice`, `replayLoad`) and returns an error leaves the session there was, so a client may go
on with it. Calls, snapshots, recordings and match compatibility are unchanged.

## 4.3.4

Sync the tag including the matching runtime. The session caches up to 256
flight solutions per Lua state. The handheld profile keeps its single entry.
Calls, snapshots, recordings and match compatibility are unchanged.

## 4.3.3

Sync the Lua with the matching native sources or WebAssembly runtime. Imported
modules no longer retain their source text in Lua. Calls, snapshots, recordings
and match compatibility are unchanged.

## 4.3.2

Sync the Lua with the matching native sources or WebAssembly module. Clients using Lua
alone keep the Lua checksum. No changes to calls, snapshot bytes or recordings.

## 4.3.1

Sync as usual. A client that uses C must rebuild it with this tag or take the matching
WebAssembly runtime. Playback passes its starting clock reading to the native loop. The
public session calls, recordings and match compatibility are unchanged.

## 4.3.0

- **Baseball and Power Kubb seat six a side** (`modes` says `seats: 6`). A client that assumed one a side needs a lobby with
  teams, a START the host presses, and whose throw it is by name. A pitch whose match would run on 4.1 is still
  one a side, and START says so.
- **A race seats up to twelve on a pitch**, King Race too, which has a `pitch` of its own now. `modes` reports
  `pitch` `{ seats: 6, lanes: 12, fill, options }`: a match has `fill` to `lanes` lanes (8 to 12 in Kubb 99, 2 to
  12 in King Race), so read `match.players` for how many. Lanes are `A` to `L`. King Race's racers are in
  `variantOptions.players` as Kubb 99's are, and its computers come by themselves. The feature is
  `variant:speed:<rev>:<game>:pitch:12`.
- **A pitch plays any mode**: `pitch.setGame { doc, game: { variant, game, scene } }` between matches, the host's.
  `"kubb"` is Kubb. The scene is chosen with the game, no longer with the pitch. A mode's pitch may be open.
- **Bots are numbered to 11** (`names.botRules().max`).
- **The throw to go together**: start a match a server runs with `togoTogether: true` in place of `togoBlind`.
  What the client does is in docs/SESSION.md "The throw to go together". Matches passed between apps
  keep the blind one.

## 4.2.0

A new minor: a match is shared only with 4.2.x. Kubb 99's games are of rules 5, so a kept one of rules 4 plays
only on the engine it was made on.

For a client that offers Kubb 99 (`speed`, game `many`):

- **Must: draw a kubb whenever it lands**, not only after a baton. `frame` answers a new action,
  `{ type: "variant", act: "land", lane, t, got }`, among `actions`, the player's own lane included and also during
  their swing. Send and log it like any other. The player's aim and swing go on.
- **`lanes[L].next`** is now one entry a kubb, in order: `[{ at, from, cracks?, out? }]`, up to eight. `at` is
  when it lands if the lane knocks nothing down. `lands`, `wait` and `air` are gone.
- **`lanes[L].landing`** is the lane's last landing: `{ t, from, id }` for one that stands, else
  `{ t, from, full, cracked, swept }`. `last` keeps `blocked`, and no longer has `landed`, `cracked`, `swept`, `by` or
  `full`.
- **`many.landGap`** (ms from one landing to the next now) replaces `landMax`.

For a pitch server, and an app on one that runs the match: docs/SESSION.md "A race on a server".

A client that builds the C physics for an Intel processor needs its maths library linked for `floor`,
`ceil` and `sqrt` too (docs/NATIVE.md).

## 4.1.8

Nothing to change beyond the sync, and the engine then runs as 4.1.7 did. To run the physics in C, a client
that compiles its own Lua also takes `native/phys*.c` and `.h` (`engine.json` "native" has their hashes),
builds `native/phys.c` with the flags in docs/NATIVE.md, and calls `kubb_physics_open(L)` before the engine
is loaded. Check `tw.world.native` is true afterwards.

A web client takes `native/web/kubb.wasm` and `runtime.mjs` in place of wasmoon (docs/NATIVE.md "On the web"), for
every engine it carries: only this one gets its physics in C, and the older ones play on it as they did.

## 4.1.7

Nothing to change beyond the sync. `pitch.matchOptions` adds `drillTurns: true` when a team has two or more
people: pass the options to `newMatch` whole, as ever, and teammates take turns throwing the kubbs in.

## 4.1.6

Nothing to change beyond the sync. 4.1.5's fix did not reach a client on a pitch; this one does. The view
follows `setView`'s side, given before or after `restore` and `setControl`.

## 4.1.5

Nothing to change beyond the sync. A session restored after this client's baton for first, while the other
side's is awaited, shows the pitch from its own end. It needs its control (`restore`'s second argument, or
`setControl`), as every client gives it.

## 4.1.4

For a client that offers Kubb 99 (`speed`, game `many`) on a shared pitch. Nothing else changes.

- **Must: announce `pitch.memberFeatures`** whole, as ever. It has two more: `variant:speed:2:many:pitch`,
  which START of a shared Kubb 99 needs of every player but the host, and `variant:speed:2:level`.
- **Must: read a match's players by lane.** `lineup`, `startCheck`, `startMatch` and `doc.match.players` have
  the keys `A` to `H` for this game, one player in each, always all eight. King Race and the rest keep `A`
  and `B`. A `winner` may be any lane.
- **The lobby.** `setPitch { variant: "speed" }`, then `setOptions { game: "many" }`. `joinTeam` still names a
  side and takes four on each: put a person on the side with fewer, A when level. Nobody needs to be shown
  sides: `lineup` gives the eight places in order. `addComputer` does nothing here, as computers come by themselves.
- **The computers' level** is `setOptions { variantOptions: { level } }`: `beginner` (the default, never in the
  document), `club` or `pro`. `modes` lists it in the game's `pitch.options`, not in its `options`, since a game
  at Home does not have it.
- **START.** Pass `doc` to `startCheck` and show its `text`. Pass `matchOptions` whole to `new`, and as the
  match's `setup`. The racers are its `variantOptions.players`, in lane order.
- **Playing.** Pass `setControl` what `controlFor` gives with `me`, the member's id. `controlFor` lists a member's own
  lane, the host's too. `playingSide` gives the lane (`sideOf` is the lobby's side). Nobody
  throws for a person who is away. The host throws for the computers, and the next host does when that one goes.
- **Someone who has gone** (the pitch server says when: 30 seconds) is put out by the host's client:
  `{ type: "variant", act: "leave", lane, t }`, with `t` = `max(0, need().variant.lanes[lane].clock)`. `applyFrom`
  takes it from the host as from the person; `out` is then `"left"`. Use that `t`, not the time now, which is
  refused when every other lane is out. Without it a person who is away holds the race to its limit.

The document in the lobby, three people and Club computers:

```json
{ "v": 1, "variant": "speed", "game": "many", "variantOptions": { "level": "club" },
  "teams": { "A": ["m1", "m3"], "B": ["m2"] }, "started": false, "n": 0, "match": null, "open": false,
  "options": { "surface": "grass", "opening": "2-4-6", "raising": "hand", "wind": "off", "set": "classic" } }
```

Its `lineup` (lanes E, F and G are as D and H):

```json
{ "cpu": null, "players": {
  "A": [{ "id": "m1", "name": "Alex" }], "B": [{ "id": "m2", "name": "Sam" }], "C": [{ "id": "m3", "name": "Kim" }],
  "D": [{ "id": "cpu:1", "name": "Club Bot", "level": "club", "cpu": true }],
  "H": [{ "id": "cpu:5", "name": "Club Bot 5", "level": "club", "cpu": true }] } }
```

`doc.match.players` after START is the same `players`.

## 4.1.3

For a client that offers Baseball Kubb.

- **Must: let a person place a kubb left standing.** `need()` is `{ kind: "variant", side }` with
  `need().variant.phase` `"place"`, at the start of the half after the one it was left in.
  `variant.place` is `{ side, kubb, left, from, at, free }`: the kubb, how many are still to place
  (this one with them), where it stands, the place offered, and the stretches of the baseline it may
  stand in (`{ x0, y0, x1, y1 }`). Places are in the frame `variant.frame` names. Send
  `{ type: "variant", act: "place", kubb, x, frame }`; one that is not legal is refused with `why`.
- `joined` is now an event of each placing, with its `side`, and no longer follows `half`.
- **Worth showing:** `variant.first`, `[{ id, x, y }]`: field kubbs on or by the baseline, which must
  be hit before the base kubbs and are no run.

## 4.1.2

- Sync play and replay together: Kubb 99's rules number is now 4 (`variant:speed:1:many:rules:4`).
  START of a shared Kubb 99 game is refused until every device has it, and a game kept or sent from
  rules 3 is refused with `code: "rules"`, as [4.0.9](#409) says. Kubb and the other modes are as in 4.1.1.
- A lane's `place` counts the kubbs due to it (`waiting`) as landed, live and at the end, so a lane
  with few `cracks` can stand behind one with more. Order lanes by `place`, never by `cracks`.

## 4.1.1

- Sync. `setControl` now drops the dial `showAim` left when it gives this client the side
  that is throwing, so `dial.timing` is there for the timed hand at once.

## 4.1.0

- Web, Apple and Kotlin should add 4.1 alongside 3.3 and 3.2. Keep the web
  preview's 4.0 games on their original engine and game revisions. Verify
  the checker, pitch, saved games and replay before enabling new starts.
- Negotiate the newest common minor for a new Kubb match. Keep the chosen
  minor for the whole game. Show both app and engine versions when they differ.
- Use the [timed hand](SESSION.md#timed-hand) for new 4.1 games. The engine
  supplies the computer's timing, including resets after missed presses.
  A race still uses Standard. Keep the revisions from [4.0.18](#4018).
- Playdate's core and Pitchside's record mode need no update.

## 4.0.18

For the web modes, take the same tag for play and replay. Baseball is now
revision 3, Power 2 and Speed 2 (King Race 2 and Kubb 99 2.3). Advertise
the engine's revisions. Show the existing changed-game notice for old saves.
The field lesson sets its own starting ARC. Ordinary practice and Kubb play
as before. No action fields or timing input changes.

## 4.0.17

No client change. The shared hand is available for computer trials only.
All modes keep their pace and play as on 4.0.16.

## 4.0.16

The provisional 4.x line adds an optional [timed hand](SESSION.md#timed-hand).
Read the two rates and both marks from the same dial and send one hand on release.
Existing clients can keep sending touch samples. A practice can start with
one near field kubb. No changes to match setup, the pitch or replay.

## 4.0.15

For races nothing changes in play: the race and its snapshot are as before. A service that asks
`modeFacts` for a race with `lateness` and the stamps gets `tooClose`. When it is true nobody won: no
`winner`, and every seat `result: "tied"`, `won: false`, `how: "too-close"`. Show that in place of the
winner the snapshot names. An earlier 4.0 engine never says it.

A client may offer a way on when a sealed baton to go is lost: `togoRetract` (throw again) until the
other side has committed, then `togoForfeit` (the other side wins the throw), each once every member
announces it ([SESSION.md](SESSION.md#a-lost-baton-to-go)).

In a game mode a client may end a match at once with `now: true` on the resign, once every member
announces `resignNow`. A match that ends in the throw to go is at turn 1 with nothing thrown.

For a client that offers game modes:

- **Announce `pitch.memberFeatures`** as ever. It now has `variant:speed:1:many:rules:3`, and START of
  Kubb 99 needs it of every player, so a member still on 4.0.14 is told to update. No need to compare
  engine versions for Kubb 99 yourself any more.
- **`matchOptions` adds `variantRules`** for a game with a rules number of its own. Pass the options on
  to `new`, and as the match's `setup`, as they are. `mayPlay` reads it, and refuses a Kubb 99 match whose
  setup names none (one a 4.0.14 host started).
- **`modes`**: each mode and each of its `games` has `version`, a text such as "2" or "1.3". To ask
  whether a kept game is of the version played here, compare that.
- `new` of another version's game answers `code: "rules"` beside `error`, whichever number differs. So
  does a restored race.

For a client that offers Kubb 99, in place of working it out from two views:

- **`lanes[L].next`**, for a lane still in: what its next baton brings if it knocks nothing down. A list
  in order of time, `[{ at, lands, cracks, out?, wait, air }]`. Use the last entry whose `at` is not past
  your race clock (or, with a baton in the air, its release), else the first. The list stays right between
  two views, until another action changes the race.
  - `lands`: the kubbs that come down, any that crack the field among them. `cracks`: how many cracks
    that is (0: none). `out: true`: they put the lane out.
  - `wait`: due, but for a later baton. `air`: still flying. A kubb the lane knocks down blocks those due.
- **`lanes[L].last`** adds what became of the kubbs sent to it, after its last baton (not when that
  baton felled the king early):
  - `blocked`: cancelled by what it knocked down. `landed`: came down. `cracked`: how many cracks.
    `swept`: the field kubbs those took away.
  - Only when it cracked: `by`, the lane that sent the kubb that did it first, and `full`, the field at
    that moment, `[{ id, from, x, y, new? }]`, oldest first (`new: true`: landed with this baton).
- Like the rest of `last`, these are not in a snapshot: a client that has just joined has none until the
  lane's next baton.

## 4.0.14

Nothing for a client. A service that plays a finished game again passes `oneDevice: true` to
`modeFacts` and `replayLoad` for a game one device played and kept (Home), never for a pitch's.
An earlier 4.0 engine ignores it.

## 4.0.13

[3.3.4](#334) merged forward, a patch: nothing to do beyond the sync, in Kubb and in every mode.

## 4.0.12

A patch, and nothing to do beyond the sync for a client without Speed Kubb. No rules, throw, hash or
action changed: it plays with 4.0.11, Kubb 99 too.

For a client that offers Speed Kubb (King Race and Kubb 99) and throws for the computer:

- **Pass `slice` to every `frame` of a race**, also while your person's throw plays, after they are
  done, and in the countdown, not only where they may release. `frame { slice }` works the computers'
  throws out ahead, a slice a frame; a `frame` without it works each out whole when it is due, as
  before. A frame of yours that cannot release needs no more than the argument: the answer has
  `inFlight` only for your own person's throw.
- `advance`, while your person's throw is in flight, does the same behind it. Nothing to pass.
- **Expect one computer's action a frame, seldom more**, and one that comes a little after its `t` (up to
  1 s on a device that cannot keep up; its `t` is still when it was due). Your person's own release,
  a mark and the close still come after every computer's action due before them, so one frame can have
  several then. Send `actions` with their `hashes` in order, as always.
- **Do not keep the computer's throws back while your person swings or their throw flies** (`setControl`
  with `cpu = false`), as a client may have done to hide the stop: nothing is worked out while it is off,
  and they all come at once when it is let go.
- Budget: `budgetMs` is what a frame at 60 a second spends. On a longer frame it spends up to a quarter of
  the time between frames, and up to ten times `budgetMs` (sixteen when one is late) when throws
  are due sooner than they would be done.
- `cpuPlay` (the rest of a race with only computers in it) still works its throws out whole: call it
  with `slice`, and `advance` a frame at a time.

## 4.0.11

[3.3.3](#333) merged forward, a patch: nothing to do beyond the sync. A test or a hint of a
mode's that expects the middle kubb first needs a look, as Kubb's does.

For a client that offers Kubb 99:

- **Every member of a shared pitch needs 4.0.11.** Kubbs land elsewhere than in 4.0.9, so the
  game's rules number is 3 (`rules` in `modes`); a game kept from an earlier engine is refused with
  `code: "rules"`, as [4.0.9](#409) says.
- **A new event, `multi`** { lane, t, n, field, base }: one baton took n kubbs, two or more (a double, a
  triple); `field` and `base` say how many of each. It comes after `field` and `early`, for every lane.
- A lane's `last` adds `took`, every kubb its last baton took.
- `modeFacts` of a finished game: each seat adds four, for badges (King Race's seats do not have them).
  - `cracksTaken`: every crack the lane took, healed or not.
  - `ko`: the rivals it put out, as the view's `lanes[L].ko`.
  - `mostDown`: the most kubbs one baton knocked down, field and base together, as the `multi` event
    counts them. Base kubbs stood up again do not count, nor does a baton that felled the king early.
  - `clears`: the pitches it cleared.
- Kubbs in the field stand close together, as near as 0.11 m from middle to middle.

## 4.0.10

Never released on its own: it ships in [4.0.11](#4011).

For a client that offers Baseball Kubb. A client that does not let players choose the innings changes
nothing: a game that names none has six, as before.

- **Draw the options from `modes`.** A mode's entry may have `options`: [{ id, name, default,
  choices [{ value, label, text }] }]. Show a row of buttons with `name` and each `label` ("9"); use
  `text` ("9 innings") where the choice is said alone. Loop over the list: a mode may gain more. For a
  mode of several games, each entry of `games` has its own `options`.
- **At Home**, send what was picked in `new`'s `variantOptions`, for example `{ innings = 9 }`. A number
  that is not offered, or an option the mode does not have, is an error in words.
- **On a pitch**, the host sends `setOptions { variantOptions = { innings = 9 } }` between games. It
  answers nothing, and changes nothing, for what is already so or cannot be. Read the choice from
  `optionsOf(doc).variantOptions`. A default is not in it: an option that is absent has its default.
  It stays for the next game on the pitch.
- **Announce `pitch.memberFeatures`** as ever. It now has `variant:baseball:2:innings`. Without it START of a
  longer game is refused (`why: "variant"`, a `text` to show, the players in `differ`); a game of six
  still starts. An earlier engine given a longer game refuses its snapshot in the names check.
- The view's `innings`, `last`, `unlimited` and `line` follow the number. Count nothing yourself.
- `modeFacts`: each seat adds `length`, 6 to 9 (`innings` is still the inning the game ended in).

## 4.0.9

Never released on its own: it ships in [4.0.11](#4011).

For a client that offers Kubb 99 (King Race and Kubb need nothing). Its rules changed: a kubb
sent to a lane now lands in that lane's field, and the field goes down before the five.

- **Every member of a shared pitch needs 4.0.11**, the first release with these rules (4.0.9 and
  4.0.10 were never released on their own). 4.0.8 plays other rules under the same
  `game = "many"`. Check the members' announced engine version, as for 4.0.8.
- **A game kept from 4.0.8 is refused** on restore: the call answers `{ error, code: "rules" }`.
  Test `code`, never the words; `error` ends in words for the player ("this game was started on another
  version of Kubb 99, which is still changing: start a new one"). Drop the game.
  `modeFacts` of one, given its `start`, answers `{ ok: false, why, code: "rules" }`.
- `modes` gives the game's rules number in its entry of `games`: `rules` (3 in 4.0.11; 4.0.8's game had
  none, and a game without a number of its own has none).
- The race's `variantOptions` has a new field, `rules`, which the engine writes. Send the
  options on as they are; leave `rules` out of a new game's.
- **Draw `a6` to `a10`**: a lane's pitch may hold ten kubbs of `b` and `a` in play, five base
  kubbs and up to five in the field. They are Kubb's own field kubbs in the scene and `need`.
- `many` adds `fieldMax`; its `landMax` now rises with the pressure.
- Each lane adds `field` [{ id, from, at, x, y }] (standing, oldest first; `from` is the lane that
  sent it), `waiting` [{ from, n, at }] (landing next, oldest first), `standing` (field and base)
  and `last` { field, early }. `place` is now given while a lane is in too: fewest cracks, then
  fewest standing, level lanes sharing one.
- Events: `field` (field kubbs a throw knocked down), `early` (base kubbs struck too early and
  stood up again), `crack` { by, at, cracks, swept }, and `cracked` now has `by`. `land` is
  { at, n, stood, cracked, kubbs [{ id, from, ... }] }, no longer standing base kubbs up.

## 4.0.8

For a client that offers Speed Kubb's second game (working title Kubb 99; King Race needs
nothing):

- Every member of the pitch needs 4.0.8 or later: an earlier 4.0 engine refuses the game. The
  mode's announced revision does not say so (it names the mode, not its games), so check the
  members' announced engine version.
- Start it as a race with `game = "many"` and `variantOptions.players`, 2 to 8 lanes. Fill the
  empty lanes with computers at the people's level.
- Show the name from the view's `many.name` (`need().variant.many`), never a literal: it is a
  working title.
- Everything else is King Race's: the same calls and marks, and the same close.
- A throw carries two more fields, `to` and `got`, which the race fills in `frame` and in
  `cpuPlay`. Send the action as `frame` returns it.
- The view adds, at the top, `many`: { name, pressure, pressureNext, graceUntil, cracksOut,
  landMax, delay, attacks [{ from, to, n, at }] }.
- Each lane adds cracks, incoming, inFlight, clears, round, sent, ko, by (the lane whose kubb
  put it out), outAt (ms since GO) and place (a lane out: behind every lane still in and
  every lane out after it, lanes out together sharing one; the winner 1 once it is over).
- New events: `attack`, `cancel`, `land` { n, stood, cracked }, `clear` and `cracked`.
- `out` may be "cracked".
- After a clear, the lane's pitch is a fresh match (its `round`): draw it from the view as usual.

When every person is out (either race game), the race view has `computersOnly = true`.
A client that throws for the computer (at Home, or the host) may then play the rest at once,
instead of waiting on the clock:

- Call `setClock(now)` and `cpuPlay { now = now }` with `now` going up in slices, for
  example 10 s of race per animation frame, until `need().kind` is "over". Send each step's
  action as usual. One call with `now = limit + closeWait` works too.
- Every computer action is the one it would have been live, in the same order, so the result
  is the same. Only the close's `t` is the clock it went at, as a live host's is.

Bot names go to 7 (`names.botName { level, n }` with n up to 7; `names.botRules().max` is
7). Name the seventh computer of a race of eight `botName { level, n = 7 }`, never a name of
your own: the names check refuses anything else.

For the check (`modeFacts` of a race with `verify` and `started`):

- Each seat has `cpu = true` when the computer plays that lane (absent on a person's).

- `lateness = true` reports late throws and refuses none for lateness: `late[lane]` = {
  `most`, `over`, `last` } in ms (a person's lanes only), and `sameWinner`.
- `stamped` is true only when every stamp is there and none is over 2 s.
- Without `lateness`, a throw over 2 s is refused (`step = "stamps"`), as before.
- In Kubb 99 a replay also holds each `got` to the kubbs due 20 s before the throw (a forged or
  out-of-bounds replay otherwise).

## 4.0.7

Nothing to change. `showAim` with an aim it cannot draw now answers `{}` and changes nothing, where it used to answer an error and leave
the session unable to draw a frame until a whole aim came. A client that caught that error
needs no change. A recording's `landing` may be absent (a launch whose landing cannot be predicted);
draw no landing then. A throw's `how` must be the one set up (every client's own throws already are).

For a client that shows Baseball Kubb (rev 2; a match of rev 1 is refused in words, as any other
rev's):

- The view says how long the game is: `innings` (6) and `last` (true in the last inning). Count
  nothing yourself; `line[side].innings` has `innings` entries.
- `how` is "innings" (decided on runs after the last inning, or home ahead after its top) where
  rev 1 said "nine", and "kings" is new: tied on runs, more kings wins. "walkoff", "throwoff" and
  "resigned" are as before.
- An early king is the event `early { side, to }` (`side` threw it, `to` gets the run and the
  king), then `half` with `why` "early"; the pitch is set up fresh. A strike's `why` is never
  "early" now. The run is in `to`'s cell for that inning: in the top it is home's cell, which then
  starts at 1 (and stays 1 when home does not bat).
- `king` has `rebound: true` for a king on the rebound (after the bases' `run`).
- `returned` also comes with a `field` hit and no strike: the baton struck a base before the last
  field kubb, so the base is stood up again. Its `why` says which: "order" for that, "field"
  when a base went down while a field kubb still stood (as in rev 1).
- `box[side].early` counts the early kings a side threw; `box[side].kings` counts the kings it was
  given too. The ruling codes add `kingEarly` and `kingRebound`.
- `modeFacts` adds `onKings` and `earlyKings` for a seat.

## 4.0.6

For a client that plays a race:

- `frame` returns `hashes` beside `actions`: `hashes[i]` is the race's hash just after
  `actions[i]` (what `hash` would say then). Send each action with its own hash, not the hash
  after the frame. A sliced throw's entry is `false`; its hash is the `hash` of the `advance` or
  `finish` that completes it.
- `setControl { me }` with a `me` that owns no seat (a watcher, a host who is not racing) gives no
  lane: `need().kind` is "wait" and `frame` makes no throw. Give `sides = {}` or leave it; either works.
  A `me` finds its lane by the seats' `key`, so a race whose seats have no keys must leave `me`
  out: with a `me` it used to throw for the first person's lane and now throws for nobody.

## 4.0.5

Nothing to change. `modeFacts` gives `result`, `how`, `resigned` and `vsBot` on every seat of every
mode.

## 4.0.4

For a client that renames a race of three or more players (one made with `variantOptions.players`):
`renameStart { start, names }` takes names by lane, `{ C = "<name>" }`. Nothing changes for a 1v1
race, which renames by side as a match does.

Take 4.0.4 rather than 4.0.3 for races: under 4.0.3 a computer lane's throw that has been through
JavaScript is refused (applyFrom, rebuild, modeFacts with verify), and a race against a bot named
as the lobby names one is refused by the names check (restore with `names = "check"`, replay,
modeFacts). Nothing else changes for a client.

## 4.0.3

For a client that offers a game whose `play` is `"race"` (in `modes`, or a mode's `games`). The
session `new` returns is a race; it answers the same calls, plus:

- `setControl { lanes = { "A" }, cpu, me }`: the lanes this client acts in (a 1v1's `sides` work,
  so `pitch.controlFor`'s answer does) and `me`, the member id, so a host that may act for every
  side throws in its own lane. `need().lane` is the client's lane.
- `frame { dt, now, arm, ... }`: `now` is ms since GO (GO is the start's server stamp plus
  `need().variant.countdown`). It returns the client's lane's dial, camera and aim, and `actions`:
  every action it made and applied (its own throw, a mark, the computer's throws where it is the
  host, the host's close). Send each one. `frame { slice }` works; the race records the throw
  when `later` runs.
- `apply` takes any lane's action in any order; its answer carries `lane`, so a client plays back
  only its own lane's recording. `showAt { t, lane }` draws another lane's last throw.
- `need().variant`: `phase` (`ready`, `countdown`, `race`, `photo`, `over`), `countdown`, `limit`,
  `kubbs`, `known` (ms after first contact a result is known), `decided`, `leader`, `winner`, `how`
  (`king`, `out`, `last`, `time` or `dead heat`, with no winner), `order`, `events`, and `lanes[L]`
  with `down`, `left`, `kingOpen`, `batons`, `splits`, `time`, `out`, `clock`, `known`, `cpu`,
  `name`, `last { t, down }` and, for a computer lane, `nextAt`.
- A mode's `throwLevels`: a person's own throw level is held to the first the mode takes.
- `modeFacts` of a race: each seat has `result` (`won`, `lost`, `tied` in a dead heat), `resigned`
  and `vsBot` with the race's own facts. With `verify`, give each log entry its pitch stamp `ts` and
  the start frame's stamp as `started`: an action out of keeping with its stamp is `{ ok = false,
  step = "stamps" }`, and `stamped = true` says every action had its stamp and passed.

A snapshot with `race` waits on nobody (docs/MODES.md "Whose turn it is, from a snapshot").

## 4.0.2

For a client that offers game modes. Where `need().variant` has a `frame`, its places are in that
frame, the items'; a mode's action sends the same `frame` with its `x` and `y`. A recording's
`result.blast` and `result.shieldHit` say where and when to draw them, in the recording's frame
(docs/SESSION.md). Draw a baton with `long` that many times a baton's length. Nothing to do for a
match without a mode.

## 4.0.1

For a client that offers game modes. A mode in `modes` may list `games`; name one in `game` beside
`variant` when making a match (absent, its first), and on a pitch let the host pick it with
`pitch.setOptions { game }`. The view and `modeFacts` carry it. Nothing to do for a mode without
`games`.

## 4.0.0

For a client that offers game modes; every other client stays on 3.x
([VERSIONING.md](VERSIONING.md#two-lines)).

- **Beside 3.x, never instead of it.** Make Kubb matches on the newest 3.x and announce no 4.0
  for a Kubb pitch, so games with every other client go on working.
- **The loader.** Module names in the bundle may now have three parts (`modes/<id>/<file>`).
- **The calls** are in [MODES.md](MODES.md#what-a-client-does). Feature-detect with `modes` in
  `engineVersion`'s `features`.
- **A shared pitch.** Announce `pitch.memberFeatures` in `me.features` (`pitch.announce` does it
  for a client of several engines); without it START is refused on a mode's pitch
  ([PITCH.md](PITCH.md#a-game-modes-pitch)).

## 3.3.4

A patch: no golden hash moved, so 3.3.4 shares a match with every 3.3. A kubb thrown beside a
baseline kubb can no longer be left where it cannot be raised, which stopped the match.

- **Web, Apple, Android:** nothing to do beyond the sync. On a pitch where only one side has
  3.3.4, such a throw (and a resignation from a match already stuck) gives the two different
  hashes, so the match is out of step where both would have been stuck. Every other throw is
  the same on both.
- **Playdate:** nothing changes; the core's defaults do not move a kubb clear of a put-back
  (`raising.tune.clearPlacements` is 0).

## 3.3.3

A patch: no golden hash moved, so 3.3.3 shares a match with every 3.3. A person's circle starts
a turn's baseline kubbs at one end and works across, where it started on the middle one
([SESSION.md](SESSION.md), "The baseline from one end").

- **Web, Apple, Android:** nothing to do beyond the sync: `aim.marker` is where it always was,
  and the circle, the stance and the camera follow it. The first target of a turn is 2 m to a
  side, so a screenshot, a hint or a test written for the middle kubb needs a look. A client
  must not pick the first target itself. In a match between 3.3.2 and 3.3.3, a client that
  watches may show its own offer until the thrower's first `aimState` arrives, as before.
- **Playdate:** nothing in `core/` changed. Its throw scene has its own copy of the offer,
  which needs the same order (`session/throw.lua` `lineTarget`, `session/session.lua`
  `lineOrder`).

## 3.3.2

A patch: no golden hash moved, so 3.3.2 plays every match as 3.3.1 does.
`core/world.lua` is reorganised into named stages with the same results. New: tune profiles,
`core/profile`.

- **Web, Apple, Android:** nothing to do beyond the sync. `core/profile`, `core/carrycache` and
  `core/raisecache` are new files in the bundle; no full client loads them.
- **Playdate:** replace what `source/device/enginetune.lua` writes into
  the engine with one call after its imports, `import "core/profile"` then
  `tw.profile.use("handheld")`. That covers `cpu.raising.pro`, `cpu.tune.king.step`,
  `names.max`, the carry cache and the raise cache. Then delete `device/carrycache.lua`,
  `device/raisecache.lua` and their tests (the engine's `tests/lua/test_profile.lua` holds
  them now), and the `enginefield` checks for fields only those touched. Its own
  `autoRaising` (`apart` for a person's kubbs raised by RAISING: AUTOMATIC) is the game's, not
  the engine's, and stays. The profile's values are the ones the Playdate sets today, so play
  is unchanged.

## 3.3.1

A patch: no golden hash moved, so 3.3.1 plays every match as 3.3.0 does and a client carries
it where it carried 3.3.0, beside 3.2 (patch versions may differ in one match;
docs/VERSIONING.md "Playing together").

- **Every full client: `tune/drillaim.lua` is gone from the bundle** (now
  `tools/drillaim.lua`, a tool's table). No engine module loaded it, so nothing calls for it;
  the sync removes the file and the check reads the new manifest. A client that lists the
  engine's files by hand drops it.
- **Optional, every full client: diff your wrappers against `engine.json`'s `calls`.** Each is
  `{ name, namespace?, since }`, `name` the method as passed to `kubbCall`. A wrapper the list
  lacks is a call the engine does not answer; a call the list has and the client lacks is one
  it may not need. Within a major the list only grows and a call's `since` never changes.
- **Playdate:** the core's comments only; nothing to do.

## 3.3.0

Kubb Stacking (Jamie, 2026-12-20), a match option, off by default, and a drill's circle
as where the kubb lands (Jamie, 2026-12-20). Batons play as on 3.2; drills change. A new
minor: a 3.3 match is played only by clients carrying 3.3, and a pitch with a player who
carries only 3.2 plays a 3.2 game (`pitch.engineFor`), without Kubb Stacking.

- **Must, carry 3.3 beside 3.2** (web `--keep`, Apple `OLDER=(v3.2.0)`, Kotlin
  `OLDER = ["v3.2.0"]`): the store builds in players' hands carry 3.2 alone.
- **Must, every client that offers the match options (web, Apple, Kotlin):** a Kubb
  Stacking switch, Off by default, with Jamie's words as its description: "When thrown
  kubbs touch in the opposing half, stand them together as a stack where they landed,
  making them easier to knock down." Solo: pass `stacking: true` to `newMatch` when on
  (absent or false: off; the snapshot keeps it only when on). A pitch: the host's
  `setOptions { stacking: "on" | "off" }` writes the document's top-level `stacking`
  (`"on"`, or the key left out), not `settings`: a 3.2 engine writes `settings` back with
  only the keys it knows and keeps every top-level key it does not know, so the host's
  choice survives a 3.2 game. `optionsOf` reads it (`"off"` when absent); `matchOptions`
  passes it to the match. The options card (`optionRows`, `MATCH_OPTIONS`, `GAME_OPTIONS`)
  has the row `stacking`, "Kubb Stacking", after Throw to go.
- **Must, a pitch that plays 3.2:** the 3.2 card has no Kubb Stacking row. Show it as not on
  this pitch, and while the document holds it on say the game plays without it (the web's
  `newerRows`, `contract/words.json` `lobby.newerValue`, `newerNote`, `newerOff`).
- **Should, drawing:** a stacked kubb is in the pieces (`items`, `pitchItems`) at its
  height, `z` above the one under it, with `stacked: true`; draw the z given. A raise entry
  in `settled.list` (and a raise by hand's result) carries `stacked: [ids]`, the kubbs that
  stood on it; a client that animates raises may drop them onto it.
- **Pitch server:** nothing to change or deploy. The document's keys travel as they are,
  and only the host writes a game option (`gameChanged`).
- **Playdate:** the core's `matchopts` has a STACKING row (OFF, ON) and `apply` sets
  `opts.stacking`. Taking it is the Playdate's call; a Playdate plays no shared match.
- **Must, drawing a drill's aim (web, Apple, Kotlin):** with `aim.landing` true the marker is
  where the kubb first touches the ground. Draw it as a landing spot, not a target: the web's
  `drawLanding` (a warm yellow disc, `#ffc93c`, with a centre dot and no cross), and the
  throw's path as round dots that stop at its rim. Without `aim.landing` (a 3.2 match, a 3.2
  replay) the drill marker is still the rest it aims at: keep the target ring there. Show
  nothing of where the kubb will rest.
- **Should, the drill's circle:** a client that clamps the circle itself (the Playdate) takes
  `drill.clampMarker(x, y, kubb)`, which lets a drill's circle come to 1.0 m (`drill.nearFor`).
## 3.2.2

A patch: no golden hash moved, so 3.2.2 shares a match with every 3.2. A kubb thrown beside a
baseline kubb can no longer be left where it cannot be raised, which stopped the match.

- **Web, Apple, Android:** nothing to do beyond the sync. On a pitch where only one side has
  3.2.2, such a throw (and a resignation from a match already stuck) gives the two different
  hashes, so the match is out of step where both would have been stuck. Every other throw is
  the same on both.
- **Playdate:** nothing changes; the core's defaults do not move a kubb clear of a put-back
  (`raising.tune.clearPlacements` is 0).

## 3.2.1

- **Web, Apple and Android: the bots emote** (docs/SESSION.md "Banter"). After each
  applied action in a match against bots call `banter {}`; when the person sends an emote
  call `banter { emote, side, now }`. Play a returned `emote.id` at the bot's place
  (`emote.side`; the far bubble for the side across from the person) with `emote.name`,
  after `emote.delay` ms, through the same places and sounds as a person's emote. Drop it
  when a person's throw is in flight by then, when a card covers the pitch, or when the id
  is not in the catalog. Show it whenever emotes are on, signed in or not (a guest sees
  emotes). Count nothing and send nothing anywhere: a bot owns no chips and earns nothing.
  On a shared pitch every client may call it for the pitch's bots: the draws agree.
- **Playdate** shows no emotes: nothing to do.

## 3.2.0

**Web and Apple will carry only 3.2** for play, resume, verification and
replay. Coordinate the cutoff with availability of the Apple update. This
is the integration plan. Tagging the engine leaves deployed clients unchanged.

### Vendor and verify

1. **Web from v3.1.1.** Run `npm run vendor:sync -- --tag v3.2.0 --drop`.
   This replaces 3.1 alone. For each remaining minor in `vendor/engine.json`
   (`3.0`, `2.1`, `1.13`), run `node tools/vendor.mjs retire <minor>` if live,
   then `node tools/vendor.mjs drop <minor>`. This release skips the usual
   28-day replay overlap. Verify `older` is empty and run `npm run vendor:check`.
   Update the fixtures and tests. Set the supported versions in
   `src/site/versions.mjs` (`onlinePlay`) for the coordinated rollout.
2. **Apple.** Set `TAG=v3.2.0` and `OLDER=()` in `scripts/vendor-engine.sh`.
   In `ThrowingWoodKit/Package.swift` keep `.copy("Engine")` and remove
   `.copy("Engines")`. Run `scripts/vendor-engine.sh sync` and
   `scripts/vendor-engine.sh check`. Verify `supportedOlder` is empty and
   run `scripts/vendor-engine.sh check-artifact <app>` on a clean build.
3. **Production bundle.** Match the 95 Lua files and bundle SHA-256 in
   [the tag manifest](https://github.com/jthingelstad/kubb-engine/blob/v3.2.0/engine.json).
   The offline `--field` preview adds a practice layout and has a different hash.
4. **Verification service.** Follow the web repo's `docs/CHECKS.md` for
   the site and pitches stacks. The match checker must carry the same
   engine as the clients. Verify `REEL_ENGINES=3.2` on both functions.

### Check the player experience

- Start, resume and replay a 3.2 match across web and Apple. Check it on the server. Test
  both clients with an older save, replay and pitch. Keep results and history.
  Explain when a game needs an older engine. Never replay or migrate it on
  3.2. Players without a common engine need an update.
- Send the stance and target the engine returns. The 3.2 validator checks
  the new automatic stance. No new action fields are required. A tap may snap with
  `setTarget`. Preserve a drag's last unsnapped point through lift.
  In the web, iPhone and iPad aiming lens, project `aim.marker.blocker` onto
  the ground when present. Keep the warning clear of the reticle.
- Send `timed: true` on the first `down` of a generated constant-speed sweep.
  Measured strokes omit it. ARC sets elevation. Show EARLY, ON TIME and
  LATE for a person's release. Check [the controls](SESSION.md#the-controls)
  and the return to exactly zero SPIN. Preserve fractions and read
  `spin.launchRad` for the current rate. The engine chooses Pro's grass play.
- After `useTune`, check `pieceGeometry`. Read `wood.geometry` for dimensions
  and outlines and `wood.piece` for the [mesh and paint](PIECES.md).

**Playdate** takes only the core and version when updated. **Pitchside**
keeps its independent record-mode tag.

## 3.1.1

- **Web and Apple.** The Easy meter is Standard's: same bars, same gains (Jamie,
  2026-12-14: Easy is a slower throw, Hard smaller targets). Make Easy easier in the
  client: swing its timed release slower (the web: `timedTune`'s Easy `sweep` and
  `descent`). Hard is unchanged. A patch: sync without `--keep`.
- **Playdate.** Its Easy throws on Standard's bars after the next core sync; give its
  Easy swing a slower tempo in the same sync, or it plays as Standard.
- **Pitchside** records real throws and has no meter: no change.

## 3.1.0

- **Web and Apple** use the existing aim, power and release marks. Leave ARC
  on its default when aiming at a new group. A player can pull harder on
  that line or set a higher arc for touch. Move the golden corpus with the
  tag. Keep older pitches, saves and replays on their original minor.
- **Web** sync with `--keep` and include 3.1 in server verification.
- **Playdate** gets the same plan with the next core sync. The crank can
  still set the power and the player can adjust ARC as before.
- **Pitchside** has no change to recording.

## 3.0.5

- **Web renderer.** Feature `verifiedFacts` allows the renderer to call
  `badges.verify` once for the verdict and seat facts (docs/BADGES.md). Keep
  checking the advertised computer side and level in the host. Keep the existing
  two calls on older engines. No wire changes or Apple client changes required.

## 3.0.4

- **Web and Apple.** When `engineVersion.features` includes `"snapshotWithHash"`,
  use `snapshotWithHash()` for a save and its hash together. The result has `snap`
  (canonical text), `hash` and `bytes`. Keep the separate calls for older engines.
  This feature is local to the host and needs no pitch announcement.
- **Views.** Read automatic raises in the selected view directly from `need` or
  `setControl`. A client that needs the thrower's original coordinates uses `frameView`.
- **Badges.** A resignation no longer adds to Played for either seat when counting
  match facts. Existing stores and previously granted awards are untouched by the upgrade.
- **All clients.** Decoding allows 64 nested containers, one million values and
  16 MiB per text. Existing smaller limits still apply. No core change for Playdate.

## 3.0.3

Bot names (Jamie, 2026-12-10; docs/NAMES.md section 15). Play is unchanged: every hash
holds. A computer player is "Beginner Bot", "Club Bot" or "Pro Bot", numbered from the
second of a level on a side ("Club Bot 2"); no client rolls a name for a computer seat
any more.

**3.0.0 to 3.0.2 refuse a bot name** in a match's snapshot, replay or header, though they
share 3.0's matches, and the engine string ("3.0+engines") cannot tell them from 3.0.3. So
a member says it takes bot names: `me.features` holds `"botNames"`, and `lineup` gives a
bot name only when every member on the pitch announces it, watchers too (a watcher
restores the match). With any member that does not (a 3.0.0 to 3.0.2 build, such as
TestFlight 696, or a web not yet synced), each seat with no kept name gets a generated
player name rolled from its own seat number: the same on every client and every call,
never one another seat holds, and one every engine takes. No client is refused a match.
When the last such member leaves, the same seats read "Club Bot" at the next START, with
no write to the document.

- **Must, the pitch server:** its START and lobby check (`badNames`) takes a bot name where
  it belongs to a computer, and nowhere else: a `players` entry (the document's
  `match.players` and a start's `meta.players`) with `cpu: true` or a seat id (`cpu:<n>`);
  in a start's `meta.setup.teams`, a player with `cpu: true`,
  every player and the team name of a side in `meta.setup.cpu`, and the team name of a
  side of one such player; and `computers[id].name`. A member's name, `teamNames` and a
  person's entry still refuse one. Port the names from `names.botRules {}` (`names`, or
  `word`, `levels` and `max`). Take them on a 3.0 start only (`meta.engine` 3.0 or later);
  a 1.13 or 2.1 start never carries one. **Deploy this before, or with, the first 3.0.3
  client**: a host on 3.0.3 in a pitch where everyone announces `"botNames"` starts with
  bot names, and a server without this change refuses that START (`bad-name`).
- **Must, web and the Apple apps (every member):** announce `"botNames"` in `me.features`
  on join and on every `me`, with `engine` naming the whole version. `pitch.announce
  { carries, engine }` returns both for one engine carried as for several: `{ engine:
  "3.0.3+engines", engines, features: ["botNames"] }` while the pitch is on 3.0 (another
  pitch engine keeps its plain "2.1+engines"), so a client that writes `announce`'s fields
  into `me` sends it with no more code. A client that writes its own `{ engine }` for one
  engine writes the whole version ("3.0.3", `engineVersion().version`) and adds `features:
  ["botNames"]` itself. Why the whole version: the pitch server merges `me` field by field,
  so a 3.0.2 build rejoining under the same member id leaves a 3.0.3 `features` behind, but
  it always rewrites `engine` ("3.0+engines", "3.0" or "3.0.2"); `features` is believed
  only while `engine` names 3.0.3 or later. Every engine reads "3.0.3+engines" as 3.0 and
  the mark. The pitch server relays both as they are (`mergeMe` keeps any `me` key within
  `meBytes`; nothing there parses `me.engine`).
- **Must, web and the Apple apps (the host):**
  - Add a seat with `pitch.addComputer { doc, side, level }`: no `seed`, no `name`. Drop the
    host's own name picking for seats (the web's `freshSeatName`). The seat has no name in
    the document; show the lineup's name for it.
  - Call `pitch.lineup { doc, members, engine }` with every member on the pitch (players
    and watchers, each with its `me`) and the pitch's engine (`engineFor`'s `engine`, as
    `matchOptions` gets it). On 3.0, when every member announces `"botNames"`, it names
    each seat with no kept name by its level, in throwing order; otherwise it gives the
    seat's generated name (above). On a 1.13 or 2.1 pitch it names such a seat "Computer",
    which those engines take. A seat that kept a generated name (added before 3.0.3) keeps
    it. Pass the pitch's own members, not `speakAs`'s (which writes each `engine` as a
    major.minor). `botNames: true` or `false` decides instead of the members; leave it out.
  - Wherever the lobby shows a seat's name before START, show the lineup's (the document
    has none to show): re-levelling, moving or removing a seat renames the seats by the
    same rule, with no write of a name.
  - Show the name as it is: no "· bot ·" mark beside a name that already says Bot (keep
    the mark beside a generated seat name, which does not). The level is in the name.
- **Worth doing, web and the Apple apps:** the solo card's computer side can be named the
  same: pass `teams.<side>.name` from `names.botName { level }` (the match's `computer`
  level) to `new`, and `names.check` takes it there. Left alone it is "Computer", as before.
- **Checks:** nothing to change. `names.check`, the strict `restore` and `replayLoad` take a
  bot name where it belongs to a computer and mark it `bot`; `names.valid` says `bot` too
  (with `ok` false: a bot name is never a person's). Feature `"botNames"` in
  `engineVersion().features` says an engine has all of this.
- **Playdate, Pitchside:** nothing. (`core/botnames` is in the core, for a Playdate that
  wants to name its computer the same.)

## 3.0.2

Tags (docs/NAMES.md section 14). Play is unchanged: every hash holds. A tag is "#" and 8
characters of `23456789ABCDEFGHJKMNPQRSTVWXYZ` (#K7QM3RXT), never changes and is unique
across players, pitches and games. Guests, bots and Quick Pitches have none. A pitch's tag
is not its code.

- **Must, the api:** make every tag and keep it unique across the one pool (the engine
  never makes one). Draw from `names.tagRules {}`' `alphabet` and `length`, store and sign
  the one form, "#" and capitals, and check any tag it is sent with `names.tag { text }`
  (or a port of `tagRules`), using its `tag`. Put a signed-in player's tag in their signed
  card and a lasting pitch's in its pitch record; a game's when the game is kept.
- **Must, the pitch server:** on a 3.0 pitch, write the record's tag with the other
  fields: `pitch.setPitch { doc, pitch = { scene, open, name, tag } }`, or write it as
  `pitchTag` where `constants().PITCH_FIELDS` says. It is written once: `setPitch` ignores
  a second tag and drops a bad one. Write no tag on a 1.13 or 2.1 pitch (their apps have
  nowhere to show it; their reducers would keep it untouched). Relay each member's card
  with its tag as today; the document carries no player's tag.
- **Must, web and the Apple apps:**
  - Read the pitch's tag with `pitch.pitchOf { doc }`'s `tag` (null on a Quick Pitch) and
    a player's from their card; show both in the one form, beside the name, never in its
    place. Never put a tag in `me` for the lineup: `lineup` ignores it.
  - Check a tag a player types (a lookup by tag) with `names.tag { text }` and send its
    `tag`; it takes the tag with or without the "#" and in any case.
  - A JavaScript or Swift check outside the engine ports `names.tagRules {}`.
  - Send no tag in `setPitch` from a client: the pitch server writes it from the record.
- **Playdate, Pitchside:** nothing.

## 3.0.1

Typed names (docs/NAMES.md section 13). Play is unchanged: every hash holds. A 3.0.0 engine
refuses a typed name, so no client ships 3.0.0: take 3.0.1 in its place.

- **Who checks what.** Only the api judges a typed name's words (its fixed rules, then
  Claude Haiku). It vouches for a player's name in the signed card and for a pitch's name
  in the pitch record. The pitch server writes only those into a document. The engine and
  every client check the shape alone, with the same rules: `names.typed`, or a port of
  `names.typedRules` (its `rules` number changes with any change to them).
- **Must, the api:** before anything else, run the text through `names.typed { kind,
  text }` (kind `player` or `pitch`) and keep its `text`, the clean form, never what was
  sent; refuse when `ok` is false (`why` is a code of `typedRules().why`: say it in your
  own words). Then the word list and Haiku. Check each of Haiku's suggestions with
  `names.typed` too. A name `generated` is true for is one the engine makes: it needs no
  Haiku. A pitch name is checked once, when the pitch is made. Store and sign the clean
  form; the card and the pitch record carry it unchanged.
- **Must, the pitch server:** write a player's typed name only from their signed card and a
  pitch's only from its record, on 3.0 pitches only. A member's `me.name` that is not the
  card's is dropped to "Player n" as today. Hold names to `cleanName`'s 24 units on 3.0
  (`constants().NAME_MAX`), 16 on 1.13 and 2.1 (their own engines). On a pitch that plays
  1.13 or 2.1 nothing typed reaches the document: use `names.fallback` (below), or keep
  generated names as today.
- **Must, web and the Apple apps:**
  - Normalise to NFC before checking (JavaScript `normalize("NFC")`, Swift
    `precomposedStringWithCanonicalMapping`): a decomposed accent is a character the
    rules refuse.
  - Check as the player types with `names.typed` and show `why` in your own words; send
    `text` (the clean form) to the api.
  - Lay out for 24 characters: a typed name is longer than any generated one (`names.words`'
    `max`) and may hold accents, `'`, `-`, `.` and `&`.
  - On a pitch that plays 1.13 or 2.1, a signed-in player sends
    `names.fallback { kind: "player", text }`'s `text` as their member name, and a maker's
    pitch name is `names.fallback { kind: "pitch", text, scene }`'s, so a 2.0 or 2.1 app
    never receives a typed name. Both are the same on every client.
  - Guests, team names and bots keep generated names: `names.check` refuses a typed name for
    a team of several or a bot's seat.
  - `names.check`'s report marks each name it took as typed (`typed: true`), and
    `pitch.checkName` says `typed`; show a typed name as it is, never as words to spin.
- **Playdate, Pitchside:** nothing.

## 3.0.0

The engine of app 3.0, the same number. Play is unchanged: the hashes moved with the
version alone. A match on 3.0 is shared only with 3.0.x.

- **Must, web and the Apple apps:** the pitch's scene, who can join and its name are set
  when the pitch is made and never change. Write them with `pitch.setPitch { doc, pitch =
  { scene, open, name } }` on the document's first write (the pitch server writes them
  from the api's record when it opens the pitch); read them with `pitch.pitchOf { doc }`
  (`{ scene, open, name, house }`). Send no `scene` to `setOptions` (3.0 ignores it) and no
  `setAccess`. Show the scene, who can join and the PIN read only in the lobby; the game
  options (`constants().GAME_OPTIONS` and the bot seats) stay the host's.
- **Must, the pitch server:** to write a pitch's fields from its record, use `setPitch` on
  a 3.0 document, or write `settings.scene`, `open` and `pitchName` where
  `constants().PITCH_FIELDS` says, which is where 1.13 and 2.1 read them too. Keep taking
  a 2.0 host's `setAccess` on 1.13. The PIN is never in the document.
- **Keep:** `optionRows` is unchanged; its Scene row is the lobby's read-only plate.
- **Playdate, Pitchside:** nothing (no pitches).

## 2.1.2

The engine of app 2.1.2, the same number (Jamie, 2026-12-09: "Lets use 2.1.2 to get the
game and engine in sync"), so a client's label is one number, "2.1.2". Play is unchanged:
every golden hash holds, and 2.1.2 shares every match with 2.1.0 and 2.1.1.

- **Must, the api:** `badges.count` reads a player's records in the order they were
  played, oldest first, for Win streak. Sort them before the call (the accounts table
  keeps them by pitch, not by time).
- **Must, web and the Apple apps:** the badge list has `winStreak` ("Win streak", "Win
  matches in a row.", levels 3, 5 and 10) where `bestOfFive` was. Anything that names
  `bestOfFive` (art, a lookup) drops it; read the list from `badges.list` as before.
  `badges.facts` still gives `seriesOf` and `seriesWon` for a 2.0 best of; no badge reads
  them now.
- **Playdate, Pitchside:** nothing (no badges).

## 2.1.1

Kid mode leaves the engine (Jamie, 2026-12-09: "remove kid mode from throwing wood
entirely"). Every golden hash but the two Kid matches' holds, and those two are retired
(docs/VERSIONING.md), so 2.1.1 shares every match with 2.1.0.

- **Must, web and the Apple apps:** take Kid mode off home: `new { mode = "kid" }` is
  refused ("Kid mode was removed"), and so is `newMatch` with `rules`. Drop the code that
  reads `need.kid`, `setup.kidY`, `aim.kidY`, `minimap.kidY` and `wood.field`'s `kidY`
  (none is sent), the Kid line's drawing and the `kingUp`, `helicopterCounts` and `placed`
  ruling words (no ruling carries them). A Kid match a 2.1.0 build kept on the device
  (`opts.rules: "kid"`) is refused by `restore`: show the client's plain "made on an
  older version" sentence and drop it. `badges.facts` no longer gives `kid`.
- **Must not, 1.13 beside it:** the 1.13 engine a client keeps for the App Store's 2.0
  apps is unchanged and still has the Kid level. A 2.0 host's pitch set to Kid plays on
  1.13 as before; a 2.1 client that hosts a pitch falling back to 1.13 hides Kid from that
  engine's Computer row. The pitch server must keep taking what 2.0 sends: never refuse a
  Kid pitch on 1.13.
- **Kept on purpose through 2.1.x:** `wood.palette`'s `cone` (the Kid line's cones, now
  unused), so a look a 2.1.1 site serves and a 2.1.0 app reads agree. It goes at the next
  minor.
- **Playdate:** Kid leaves `core/matchopts` (the COMPUTER row is Beginner, Club, Pro; a
  kept choice of Kid reads back as Club) and `core/rules` when it next syncs. **Pitchside:**
  nothing (record mode never had Kid rules).

## 2.1.0

Play is unchanged (the hashes moved with the version alone); a match on 2.1 is shared only with 2.1.x, so every client keeps 1.13 beside
it for the 2.0 apps in people's hands.

- **Kid mode, every client but the Playdate:** Kid is no longer a level. The Computer row
  (`optionRows`, `constants().LEVELS`) is Beginner, Club, Pro. Offer Kid mode as its own
  home-menu entry that calls `new { mode = "kid", seed, start, teams?, scene? }` (the Kid
  computer on Team B). Remove the lobby's Kid match switch: a 2.1 pitch refuses
  `computer:"kid"` and reads an older document's Kid as Club. When `need.kid` is true, show
  no sign-in prompt, badges, share link, reel or embed, and send no record: a Kid match
  never leaves the device. Pitches on 1.13 are unchanged.
- **Names:** the builder may show reels (`names.parts`, `names.spin`); a new word must not
  reach a 1.13 pitch, so a client on a 1.13 pitch sends `names.fallback`'s name. Serve the
  same `/names-words.json` format as before: themes come from `names.themes`.
- **Pitch names, badges:** new doors, used when those screens are built
  (docs/BADGES.md, docs/PITCH.md).
- **Playdate:** nothing (its `core/matchopts` still steps Kid). **Pitchside:** nothing.

## 1.13.13

Nothing must change: no hash moved, and no call changed. `wood.palette` and the look carry
more of each scene's colours (the web's skies, cones, Camping's and Techno's piece tones and
the scenery; docs/SESSION.md "Wood"), and `look.apply` refuses a look whose field lines
would not read on their pitch.

- **Web (first):** draw those colours from the served look rather than keeping its own
  copies: the values are the web's, so nothing on screen changes.
- **iPhone, Apple TV, Vision Pro:** nothing. A palette's new keys are there to read when a
  renderer draws as much. A look served by a 1.13.13 site has keys 1.13.12 does not, so an
  app on 1.13.12 refuses it whole and draws its bundled look (docs/SESSION.md "Look") until
  it takes 1.13.13.
- **Playdate:** nothing. **Pitchside:** nothing.

## 1.13.12

Nothing must change: no hash moved, and no call changed. New: the `look.*` calls (feature
`"servedLook"`; docs/SESSION.md "Look"), so the scenes' colours and the pieces' paint can be
served by the web and laid over what a client bundles.

- **Web (worth taking, first):** serve the look of the engine the site runs as a static
  JSON file, cached briefly, written at build time with `kubbCall("look.make", { over })`
  (`over` the web's own recolouring, `{}` for none), never by hand, so its hash is the
  engine's. A recolour is then a change to `over` and a deploy. Draw the web's own
  engine-made colours (its painted sets and scene grounds) from the same look.
- **iPhone, Apple TV, Vision Pro (worth taking):** fetch the served look over HTTPS as the
  name words are fetched, and give its text to the engine the pieces and colours are read
  from, `kubbCall("look.apply", { look: <text> })`, before the first `wood.palette`,
  `wood.sets` or `wood.piece`. A failed fetch or `ok: false` changes nothing (the bundled
  look stays); show nothing. Feature-detect `"servedLook"`. `look.check` says whether a
  text would be taken without taking it. The session engines that play a match need no
  look: nothing they play reads it.
- **Playdate:** nothing. It draws in one bit and reads none of the paint.
- **Pitchside:** nothing.

## 1.13.11

Nothing must change: no hash moved, and no call changed. New: `names.extend` (feature
`"servedNames"`; docs/SESSION.md "Names", docs/NAMES.md "Words from the host"), so a client
accepts names made from words a newer patch added.

- **Web (worth taking, first):** serve the `names.words` of the engine the site runs as a
  static JSON file beside the site (the same object the pitch server's `names-words.json`
  copies, with its `hash`), cached briefly. Write it from the vendored engine at build time
  (`kubbCall("names.words")`), never by hand, so its hash is the engine's. The web's own
  engine needs no `names.extend`: it runs the newest words. Keep the pitch server's
  `names-words.json` on the newest release's words (it already takes a release's words
  before or with the clients that offer them).
- **iPhone, Apple TV, Vision Pro (worth taking):** at launch, and when the app comes back
  to the front if the file is old, fetch the web's served words over HTTPS and call
  `names.extend({ words: <the file's text> })` on each engine state before a lobby, a
  resync or a replay is checked. A failed fetch or `ok: false` changes nothing (the bundled
  words stay); show nothing. Feature-detect `"servedNames"`. A new Lua state needs the words
  again. Keep generating names with `names.roll` and the pickers as now: they offer the
  bundled words only.
- **Playdate:** nothing. Its names never leave the device and it checks no name from
  another client.
- **Pitchside:** nothing.

## 1.13.10

Replay and rebuild now start matches through the same code. Clients use their existing calls.

## 1.13.9

Internal maintenance. API calls, snapshots and names keep their existing formats and hashes.

## 1.13.8

Sync the tag. 1.13.8 is a patch (every hash holds): brighter lines on Beach and Tournament,
a shallower crown, the stake's model, the pitch's lines (`wood.field`) and the sets' names.
A client on 1.13.7 reads "1.13.8" below; one on 1.13.6 reads "1.13.7" too (the scenes'
colours), one on 1.13.5 "1.13.6" (the king's crown carved in its model), and one on 1.13.4
"1.13.5" (the pieces as 3D models), and one on 1.13.3 "1.13.4" (a Court neighbour plays
inside its boards); what 1.13.3 and 1.13.2 add is below, and a client still on 1.13.0 reads
"1.13.1" too, and one on 1.12 or older "1.13.0". The Playdate need not sync for it (it draws
no model and paints in one ink). Pitchside: nothing.

- **Must, for a client that paints a scene from its own table:** Beach's lines are now rope
  brown (`0x7a5a2e`, was white) and Tournament's grass and stripes 8% deeper (`pitch`
  `0x579637`, `stripe` `0x62a240`), so every line reads at 3:1 or better (Jamie, 2026-12-05).
  A client reading `wood.palette` gets them with the sync; one with its own copy changes it.
- **The king's crown is a third shallower**: notches `wood.crownCut` 0.073 of its height
  (were 0.11; Jamie, 2026-12-05: "a bit too pointy"). A client building the king from
  `wood.piece` gets it with the sync; one drawing its own crown (the web's flat renderer, the
  iPhone's) takes the same depth.
- **Worth taking:** `kubbCall("wood.piece", { kind = "stake", look })` is the stake's model
  (core/pitch's 3/4 inch radius, as tall as it stands, eased rims), painted in the scene's
  stake tones; `kubbCall("wood.field", { advantageY, kidY })` the pitch's painted lines as
  segments with their width, and the six stakes (the web's `lineSegments`), so a client types
  no pitch size; `wood.sets` adds `order` (every set, classic first) and `names` (the names a
  client shows). A client that typed any of these reads them instead (docs/SESSION.md "Wood").

## 1.13.7

- **Nothing must change.** A client that keeps its own table of a scene's colours (its
  ground, sky, lines, bare wood's and the stakes' tones, the ink) reads them from
  `kubbCall("wood.palette", { scene })` instead, so every client paints a scene alike
  (docs/SESSION.md "Wood"). The values are the web's; a client that drew a scene differently
  now draws it as the web does.

## 1.13.6

- **Nothing must change.** A client that builds the king from `wood.piece` gets its crown
  carved: points at its corners, the middle of each side and the centre, notches 0.11 of
  its height deep, painted in the crown's colour from the notches' bottom up. The top part
  now has many small facets (each with its own normal) where it had one octagon; a client
  that assumed a flat top (one normal for part 1) reads each triangle's normals instead.

## 1.13.5

- **Nothing must change.** Nothing in play moved.
- **A client that draws the pieces in 3D** (the Vision Pro now; any later one) builds each
  from `kubbCall("wood.piece", { kind, set, look, team })` (docs/SESSION.md "Wood") instead
  of its own shapes: one mesh per piece and its paint as pictures filled from the rects,
  never a second solid laid over it. The mesh is in the engine's local frame (z the long
  axis); turn it as the client turns a body's orientation.
- **A client that draws flat** may read the sets' bands from `wood.sets` instead of its own
  palette (NASA's lower bands are the web's).

## 1.13.4

- **Nothing must change.** The Tournament's neighbours are as in 1.13.3.
- **The Court's neighbours** (web first, then iPhone, iPad and Apple TV; the owner,
  2026-12-04): a court either side of the player's, live, as the Tournament's are.
  `neighbours.open({ seed, scene: "court", layout: "row", count: 2 })` gives pitches at x
  -8 and +8 (the default spacing: each court's boards 0.95 m from the next one's). Each
  plays on its own court's boards; the boards are never items, so draw them from the
  scene's obstacles (`ground().pitch.obstacles` gives the player's) at each pitch's
  offset. Everything else is "0.15.1 on top": the same events, playback and sounds.

## 1.13.3

- **Nothing must change** on the web or the Apple apps. `session/watch.lua` is now a few
  lines that name `core/watch.lua` (`tw.watch`) as `tw.web.watch`; the cameras are the same
  numbers, and the director's shot lists pick the same way on a 64-bit Lua.
- **Playdate: HOW TO THROW is the timed throw's** (`core/howto`). The steps are `wind`
  (the arm wound `howto.tune.windDeg`, 30 degrees, or more), `throw`, `power`, `press` (the
  release ON, or `tries` throws), `circle`, `walk`, `plan`, `done`. The observation drops
  `arm` and `docked` and takes `back`, the degrees the arm is wound now (0 when it hangs);
  `pressA` and `tapB` should leave out a press the throw itself took (a D-pad, A or B press
  that starts or releases a swing).
- **Playdate: the watch cameras** (`core/watch`, `tw.watch`; docs/SESSION.md "A view from
  one side" says what each is): `watch.track(sample, dur)` once a recording, from the
  projectile's place in the viewer's frame, then `watch.camera(c, mode, rec, track, t, box,
  pick)` each frame in place of the end camera, `rec` with its landing and timeline in the
  viewer's frame. On a 32-bit integer Lua the director may pick another shot list than a
  64-bit one for the same throw; nothing is shared from a Playdate, so nothing depends on it.

## 1.13.2

- **Nothing must change.** Without `watch`, `setView` and every camera are as in 1.13.1.
- **The TV camera.** Pass `watch: "tv"` to `setView` with the side and box: the other
  side's recordings then come with a camera of kind `"watch"` (its `shot` says the angle:
  `near`, `side` or `target`) in place of the end camera, cutting at most once a throw, a
  moment before the strike. `"near"`, `"side"` or `"target"` hold one angle. Draw it as any
  camera. The throw to go, a throw still in flight (sliced) and the other side's aim and
  raise keep the end camera.
- **Reduce Motion**: call `setView` without `watch` while it is on (the held end camera of
  1.4.1 stays the calm view; a client that holds a recording's first camera holds only
  kind `"end"`).
- **Web** (the owner, 2026-12-04, "TV is great!"): `tv` by default, the player's
  `?cam=` choice otherwise; its own `src/game/watch-cam.js` goes. **iPhone, iPad and Apple
  TV** ("iPhone and TV for sure should get it"): `tv`. **Vision Pro**: no `watch` ("I think
  in there your view is just where you are"). **Playdate**: nothing. **Pitchside**:
  nothing.

## 1.13.1

- **Nothing must change to play.** No call changed its answer for the arguments a 1.13.0
  client passes; the document gains two keys only for a pitch that uses them.
- **The lobby's Games row.** Call `optionRows({ scene, pitch: true })` for the lobby's card
  (never the solo cards): its last row is `games`, `"1"` One game, `"3"`, `"5"`, `"7"` Best
  of. The host's choice goes through `setOptions({ games })` as every row's does;
  `optionsOf` reads it back.
- **The winner card.** Call `seriesOf({ doc, win })` with the match's winner
  (`need.winner`): null on a pitch of one game at a time, else `{ of, need, played, wins,
  winner, game, first }`. Show the standing (the web: "GAME 2 OF 3", "Mighty Maple leads
  1–0", "Mighty Maple wins the series 2–1") and NEXT GAME while `winner` is null, PLAY AGAIN
  once it is not (a new series).
- **PLAY AGAIN and NEXT GAME are every player's**, not only the host's: write
  `backToLobby({ doc, n, win, again: true })`. A LOBBY button (back to change teams) writes
  it without `again`. Always pass `win`, so a series counts the game.
- **The host starts on `again`.** A host's client that sees `lobbyOf(doc).again` between
  matches starts the next match as its START does. Nothing else changes in START:
  `matchOptions` sets `first` itself.
- **The lobby** may show the standing between games (`seriesOf({ doc })`: `game`, `wins`).
- **Web, iPhone and its TV, iPad and Vision Pro**: sync, then the above (the web first).
  **Playdate**: nothing. **Pitchside**: nothing.

## 1.13.0

- **Nothing must change to play.** No call, argument or option changed; `snapshotVersion`
  is still 1; `ground` answers as in 1.12. A snapshot, replay or pitch from 1.12 is refused
  by its engine tag, as any older minor's is.
- **What players see.** A person's first kubb of a turn is aimed 0.495 m to one side of the
  middle (to the side of field kubbs already standing, else the right) instead of on the
  middle behind the king; a baton's circle starts on the nearest field kubb whose line can
  miss the king, and the stance offered (`aim.thrower`, `set` false) may stand off the
  target's axis along the line to keep the king out of it. A client that draws the circle,
  the stance and the arc from `aim` shows this with no change.
- **Two optional fields** (additive; a client that ignores them behaves as before):
  - `aim.kingInLine` (true or absent): the line from the stance to the circle, as aimed now,
    passes within the king's reach (0.245 m) on its way to a field kubb, for a person's baton
    in a match. Show "the king is in the way" (or the client's own words) beside the aim
    while it is true. It changes with every aim call, as the rest of `aim` does: after the
    person walks the stance or moves the circle onto such a line, or when no clear line
    could be offered.
  - `need.setup.kingInLine` (true or absent): the aim the engine offered for this baton
    could not keep the king out of the line (every field kubb's line meets the king). A
    client may say so once when the throw comes up; `aim.kingInLine` already covers it.
- **The stance check.** The live check (`check.throw`, `applyFrom`'s `check`) takes a stance
  not set either straight behind the target, as before, or where `throw.autoStance` puts it.
  A client sends the stance the engine offered, as it always has (`stance.set` false); no
  client builds a stance of its own. 1.12 shares no match with 1.13, so no 1.12 check meets
  one.
- **Web, iPhone and Vision Pro (and the Apple TV app)**: sync the tag and show the warning from
  `aim.kingInLine`. **Playdate**: sync (no core change; its own aim is the core's). **Pitchside**:
  nothing (record mode).

## 1.12.0

- **Nothing must change.** No session or pitch call, argument, result, option row or
  feature changed; `ground` answers exactly as in 1.11; `snapshotVersion` is still 1. A
  snapshot, replay or pitch from 1.11 is refused by its engine tag, as any older minor's is.
- **What players see.** The web's and the iPhone's inkasts are aimed by re-measured tables
  (`tune/drillaim.lua` is `signed`; `drill.slideFor` and `drill.rollFor` read it): a spun
  drill now rests on its mark on average, and on Mars within about 10 cm instead of 50. A
  client that draws the planned arc gets the new aim from `aim` as before. The computer's
  baton to go throws with the computer's current hand: a beginner computer's is no longer a
  helicopter a third of the time, and it now stops about 1.4 m short of the king.
- **A kept replay.** `replayLoad` now refuses a replay that names another engine's match
  (it was 1.11.1 on `main`, never tagged). A client that loads a kept replay should still
  check its `engine` first and say it was made on an older version, as the web does.

## 1.11.0

Every pitch is flat (the plane z = 0). Real Pitch is each surface's own contact (sand stops
wood, foam damps it, packed snow lets it slide, grass grips) and, on Park, Camping, the
Tournament, Snow, Black & White and Mars, smooth patches of harder and softer ground that
vary it; there is no fall, no relief and no Camping roots.

- **Nothing must change.** `ground({ step })` answers exactly as in 1.10, with the same
  fields and grid, so a 1.10 client keeps working unchanged:

  ```
  { on = true, pitch = { seed, scene, surface, flat = true, obstacles,
    x0 = -3.5, y0 = -3.5, step, nx, ny, top = 0, bottom = 0,
    h = { 0, ... }, slopeX = { 0, ... }, slopeY = { 0, ... },   -- nx * ny zeros each
    hard = { ... }, thick = { ... } } }                           -- -100 .. 100, as before
  ```

  `flat` is `true` on every scene, `top` and `bottom` are 0, and every entry of `h`,
  `slopeX` and `slopeY` is 0 (still one per sample, so index arithmetic is unchanged).
  `hard` and `thick` vary where the scene has patches and are 0 on Beach, Court and Techno.
  `obstacles` (Mars's rocks, the Court's boards) is as before; a rock's `z` is now its half
  height `hz` (it stands on z = 0). `{ on = false }` still means the tune keeps the plane
  (the Playdate).
- **What a client may delete.** Its height mesh and anything that reads `h`, `slopeX`,
  `slopeY`, `top` or `bottom` (the ground is the plane z = 0 everywhere: draw it flat), and
  the slope term in its ground tone. Keep drawing `hard` and `thick` as the material's
  patches, and the obstacles. 1.11 keeps the fields as zeros so a 1.10 client works
  unchanged; dropping them would be announced here first.
- **Pieces stand plumb.** On the pitch a kubb or the king set down stands plumb with its base
  at z = 0 (no lean from the ground under it), so the items' and recordings' `z` sit on the
  flat ground. A settled raise's `seat` is plumb and `restZ` is the piece's half height.
- The Tournament's neighbouring pitches play on the plane as before.

## 1.10.0

- **Must, web and iPhone: the pitch is fixed for the match.** Fetch `ground()` when
  installing a match, practice, restore or replay, and draw it until the next of those.
  `groundRevision` is no longer in any view and `groundDelta` is gone with its feature
  (feature-detect it, as 1.9.1 asked: on 1.10 fall back to `ground`). `pitch.detail` is
  never present: there are no footprint grids and no worn rectangles. The snapshot has no
  `wear`.
- **Must, web and iPhone: the Court is Foam.** The Court's surface id is `foam`, name
  "Foam"; `acrylic` is gone. Draw a mat. The game file's Surface line reads `Foam`.
- **Must, every client with a scene card: Black & White is grass alone.** No scene leaves a
  surface choice (`choices` is empty everywhere), so no Surface row shows. `core/matchopts` keeps a
  Surface row with one value, Grass, which the Playdate does not show.
- **The Tournament** is flat (`flat = true`, every height 0); its patches remain to draw.
- **Beach** has no sand patches to draw (its `hard` and `thick` are 0 everywhere) and its
  wind can come from any direction.
- `snapshotTransfer` and `snapshotExpand` stay as in 1.9.0.

## 1.9.1

Clients that draw live terrain can use the optional `groundDelta` at the default
spacing. Keep its token with the reconstructed pitch and discard them together
when installing a pitch, restoring a save or seeking a replay. Clients using
`ground` can continue to fetch the complete description.

## 1.9.0

Beach impacts move sand into craters and rims. A match's snapshot carries the
amount excavated at each changed sample in its existing `wear` field. On Beach
the 10 cm detail rectangles include the new rim as well as the crater. The
existing 2 cm footprint grids sample the fully deformed surface and take
precedence where they overlap the new rectangles. Keep the field from release
through that throw's playback. Rebuild it from the next committed view.
Use `snapshotTransfer` for a large live pitch head and `snapshotExpand` before
automatically keeping that head locally. Feature-detect the calls on the
negotiated engine. The existing hash and the canonical save still match the
bytes from `snapshot()`.

A kubb near a long edge can keep rocking a little longer before it settles.
Use the recording's final pose and the duration the engine returns. A finished core
playback and its world result carry a completion reason. The value "rest" means
every body slept. The value "deadline" means the simulation stopped with a body
still awake. Diagnostics can record that distinction without changing playback.

## 1.8.1

1.8.1 shares matches, recordings and the 33-match golden corpus with 1.8.0.
For an automatic raise or punishment placement, use the settled entry’s
`seat` and optional `restZ` to draw its final body pose. `restZ` is the
absolute height of the piece’s centre in metres. On older engines keep the
previous height calculation. The Playdate core is byte-identical in both tags.

### Taking 1.8 from an older minor

Web and iPhone should sync 1.8.0, keep supporting matches on 1.7, and draw the
surface the wood actually hits. Fetch the pitch when a match opens, keep that
surface throughout flight playback, and refresh it for the next aim when the
committed view changes its ground revision. Keep slicing throws as in 1.7.
Read the scene choices from the negotiated engine, including its reason when a
saved lobby choice has been retired. The Playdate uses the tagged core with
its own tune. Pitchside's record API is unchanged. See [1.8.0](#180) for the
client checklist.

### Upgrading from an earlier release

For a client coming from before 1.7, also read the three 1.7.0 sections below.
The previous instructions for taking 1.5.0 from 1.4 follow.

1.5.0 changes how a seeded match plays (its golden hashes moved), so it shares no match
with 1.4. Its pitch calls let a client stop trusting the other members of a pitch
([docs/SECURITY.md](SECURITY.md)). The detail of each step is in "1.5.0" below.

**Web** (`throwingwood-web`)

1. Read docs/ENGINES.md: 1.5 replaces 1.4 as the newest, and 1.4 is kept while an iPhone
   build row names it (as 1.0 is kept while the App Store row does).
2. `npm run vendor:sync -- --tag v1.5.0 --keep` (1.4 moves to `vendor/engines/1.4/`), then
   `npm run vendor:check`.
3. Add the 1.5 row to docs/ENGINES.md: a new minor with `throws: "changed"`.
4. Make the pitch changes, each feature-detected so a match on the carried 1.4 engine
   keeps 1.4's behaviour: every incoming action through `applyFrom` with the sender and
   `check: true`; `pitch.decide` with `verify: true` and `rebuild` in place of adopting a
   snapshot; the blind throw to go (`togoBlind`, `togoSeal`); the "out of step" sheet
   ("1.5.0: what the web and the iPhone change on a pitch", items 1 to 4).
5. Pass every throw action through as the engine makes it, so `launch.tip` survives.
6. Restore a kept match on the engine its save names.
7. Optional: show the computer's `reasons()`.

**iPhone** (`throwingwood-apple`)

1. In `scripts/vendor-engine.sh` set `TAG=v1.5.0` and name the kept older minors in
   `OLDER` (`v1.4.2` while builds on 1.4 are out, beside any older one docs/ENGINES.md
   keeps); when `OLDER` names one, `Package.swift` copies `Engines` and `GoldenTests`'
   `pinnedCorpora` holds its corpus.
2. `scripts/vendor-engine.sh sync`, then `scripts/vendor-engine.sh check` and the app's
   three test runs (macOS Debug, release and the simulator; its AGENTS.md).
3. Steps 4 to 7 of the web, in the app's match loop and lobby (`PitchController`): the
   salt from `SecRandomCopyBytes`, the reveal kept with the saved match state.

**Playdate** (`throwingwood-playdate`)

It shares no match, so it takes 1.5's core when its own work is scheduled.

1. `make vendor-sync TAG=v1.5.0`, then `make test`.
2. Must: the throw scene (`scenes/throw.lua`, `flight.launch` and `phys.launchBaton` with
   `handTip` from `flight.handAt`) uses the launch's `L.tip` in place of `handTip` when
   there is one, as the session's `throw.fire` does, or a square plan's baton leaves
   upright and arrives as the plan did not mean.
3. From an older tag than 1.4.2, read 1.4.2 and 1.4.1 below too (1.4.1: what it passes to
   `camera.fromEnd`).

**Pitchside** (`pitchside`)

Record mode only: no `record.<name>` call has changed since 1.1.0 (`core/record.lua` and
`session/record.lua` are the same at v1.1.0 and v1.5.0).

1. In `scripts/vendor-engine.sh` set `TAG=v1.5.0`; `scripts/vendor-engine.sh sync`.
2. `scripts/record-fixtures.sh` remakes the record fixtures from that tag: since 1.4.2 every
   game-file header value goes through `notation.cleanName`, so a quote, a backslash, a
   square bracket or a line break in a value is left out of the file.
3. `swift test --package-path PitchsideKit` and `scripts/vendor-engine.sh check`.

## 1.8.0

Pass the current lobby document as `doc` to `pitch.startCheck` and show its reason
when an older shared lobby selects a retired scene.
The Snow scene uses `snow`. Its equipment keeps the set id `minnesota`. Keep old
matches on their recorded engine. On this engine, opening a retired Minnesota match
returns an error and preserves the current session. Pass a human inkast's
`launch.scatter = 0` through with the other release values.

The release notes describe the changes to throws and match compatibility. [1.8.0 changelog](../CHANGELOG.md)

- **Throws: changed.** On the web and the iPhone every match is played on a pitch of its
  own (core/ground; docs/SESSION.md "The pitch"), and a drilled kubb lands by its contact
  with the ground, no longer caught by rule. Its golden hashes moved; 1.8 shares no match
  with 1.7. For the web's ENGINES.md row, 1.8 is a new minor with `throws: "changed"`.
- **Carry 1.8 beside 1.7** while builds on 1.7 are out, as with every new minor.
- **Web and iPhone, must: draw the pitch.** The pieces now stand on the ground's own height,
  up to a few centimetres above or below z = 0. When `engineVersion().features` has
  `"ground"`, fetch `ground()` when installing a match, practice or replay and draw the ground
  from its grid at those heights, or pieces float and sink. Its `hard` and `thick` are for drawing the patches (worn, bare, lush); showing them
  is worth doing, since the patches change how pieces land and a player learns the pitch by
  seeing it. Techno and Court have flat floors. Draw Court boards and Mars rocks from
  `ground().pitch.obstacles`, including for flat pitches. Those positions are in the
  fixed pitch frame. Use `ground().pitch.detail` to refine the mesh over worn grass and Beach
  footprints (docs/SESSION.md "The pitch"). Use the ordered scene groups for the selection grid. Mars uses the NASA set, vacuum flight and gravity of 3.71 m/s².
- **Refresh worn grass after playback.** Compare the optional `groundRevision` in the
  committed view you already read before presenting the next aim. A changed value
  (missing means pristine) calls for a fresh pitch object and meshes. Keep drawing the
  preceding surface through the throw. Discard the cache after session replacement,
  practice reset or a surface change, and when seeking backward in replay, even for
  the same seed and revision. Old engines and static scenes retain one grid per pitch.
- **The Playdate** vendors the core alone and its defaults keep the plane and the catch
  (`world.tune.ground = 0`, `deadLanding = 1`) and the square arrival (no meter has `arm`):
  human inkasts now use the measured release on every meter. Carry the core release
  intact and pass its zero scatter through when launching a human inkast.
- **The arm's release** (docs/notes/throw.md "The arm's release"). On the web and the iPhone (the pointer and touch tunes, through
  `tune/faithfulplan.lua`) a person's baton on the Easy, Standard and Hard meters leaves the
  hand as a baton leaves a hinged hand, the arm and the wrist: its lean is the arm's angle at
  the swing's stop and its end-over-end turn the arm's rate for its launch speed, plus the
  wrist's rate the plan chose so the planned swing arrives level. The Kid meter, every computer and the
  Playdate (no tune: the core's defaults) are unchanged.
- **One action field is added:** `swing.cant` (degrees), on a person's touch throw: the swing
  plane's tilt the stroke measured at the release (the finger's sideways motion against its
  motion along the stroke over the flick's last ticks), which now cants the baton. The engine
  makes it; a client passes the action through as the engine made it (as for `launch.tip`) and
  needs no input change, since `touchFrame` already takes the finger's x and y. The dial and the
  crank measure no sideways path and carry none. No call changes. The action already carries `launch.tip` and
  `launch.tumble`; `checkThrow` now pins them to the arm and the plan's wrist (`plan.armTip` of
  `swing.stop`, `plan.armRate` of `launch.speed` plus the solved plan's `wristRate`; the plan
  is solved again from the action's own fields, so nothing new is carried). A 1.7 client would refuse a 1.8 person's baton, which is
  why both sides of a pitch must be on 1.8, as with every new minor.
- **New in the recording, optional to show:** `result.arrival { att, turn }`, how the baton
  met the first piece it touched (degrees in its turning plane, 90 level and end on; `turn`
  `"SQUARE"`, `"SHORT"` or `"PAST"`), read from the flight (docs/SESSION.md). A client may
  tell the player how the baton arrived with it.
- **Pitchside**: no record call changes.

## 1.7.0

What a client must do to take `v1.7.0` (CHANGELOG.md "1.7.0"). 1.7.0 is three parts: the computer's rare-helicopter hand (below), the session's throw
computed in slices ("1.7.0: sliced throws") and the faithful pieces for the web and the
iPhone ("1.7.0: the faithful pieces"), which make the sliced throws a must for those two
clients. The number 1.6 is not used.

- **Throws: changed.** The computer's hand tilts its baton apart from its swing's shake at
  every level (docs/notes/computer-player.md "Rare helicopters"), so the computer's throws
  differ, its golden hashes moved and 1.7 does not share a match with 1.5. For the web's
  ENGINES.md row, 1.7 is a new minor with `throws: "changed"`.
- **Carry 1.7 beside 1.5** while builds on 1.5 are out (docs/VERSIONING.md "Carrying several
  engines"), as with every new minor: a new match plays on 1.7; a kept 1.5 match replays on
  1.5.
- **Nothing else to change for the hand.** No call, field or action shape changed. The
  computer's throw on a pitch is re-made by `applyFrom`'s check (`check.cpuAction`), which
  re-makes it with the receiving engine's hand: a 1.5 client would refuse a 1.7 computer
  throw, which is why both clients must be on 1.7 for a 1.7 match, as always. A person's
  throw, every meter and `check.throw`'s bounds are unchanged.
- **The Playdate** shares no match; it takes 1.7's core when its own work is scheduled.
  Its computer throws through `autothrow.choose`, so it gets the rare helicopters with the
  core and needs no change of its own for this part.
- **Pitchside**: no record call changes.

## 1.7.0: the faithful pieces

1.7.0 gives the web and the iPhone a set with estimated masses. See
[the equipment reference](PIECES.md) for the recommended ranges. The
legacy profile uses Kubbs of 460 g, batons of 320 g with a flat end
and a rounded rim, a king of 1.52 kg, the kubbs' and the king's long edges bevelled, a
standing kubb's base held by the turf, and the pieces that touch stepped together in
substeps as fast as the island needs. With them come the air's drag read from those masses
and the computer's hand retuned on them (tune/faithfulplan.lua; docs/notes/computer-player.md
"The hand on the real pieces").

- **How a client gets them: nothing to call.** `tune/pointer.lua`'s apply puts in
  tune/faithful.lua's set and then tune/faithfulplan.lua's values, and `tune/touch.lua` takes
  pointer's apply, so `useTune("pointer")` (the web) and `useTune("touch")` (the iPhone) give
  the same pieces, hash for hash. It happens once, at `useTune`, before the session makes any
  world: call `useTune` first, as now (`new` and `restore` refuse to run before it).
- **Web and iPhone: use sliced throws ("1.7.0: sliced throws" below). Required, not
  optional, with 1.7.0.** A throw with the faithful pieces costs two to five times the old
  pieces' where pieces touch: computed whole at the release, the page or the app stalls for
  the whole throw (on a phone's browser, estimated, about a third of a second one throw in
  ten and up to a second for a hit into a pile; docs/notes/physics.md "The cost where it
  runs"). Sliced at 4 ms a frame the computation stays ahead of the picture (CHANGELOG.md
  "1.7.0", the cost figures). Every place a throw is computed takes `slice`: the person's
  and the computer's release, `applyFrom`, `rebuild`, `replayFinish`, `cpuPlay`.
- **The neighbours' pitches** (`neighbours.*`) run in the same tune and already advance by
  budget; nothing to change.
- **Playdate** (`throwingwood-playdate`): unchanged, and kept so. It vendors `core/` and
  `version.lua` only, applies no tune, and so keeps the core's defaults: the 1.4 pieces, the
  core's drag and the core's hand, which its step budget can carry. The core's defaults did
  not move in 1.7.0 for this part (no file under `core/` changed; `tests/lua/test_coredefaults.lua`
  pins every switch off and the core's hand, and the core's matches play as before, bit for
  bit: docs/notes/physics.md "1.7.0: switched on"). A Playdate match is never shared, so the
  two models never meet in one match.
- **Pitchside**: unaffected (record mode computes no throw).

## 1.7.0: sliced throws

1.7.0 can compute a throw a few milliseconds a frame instead of whole at the release
(docs/SESSION.md "Sliced throws"). It is opt in, per call: a client that changes nothing
computes every throw whole, as before, with the same results. It is what lets the faithful
pieces (tune/faithful.lua, up to about a second for a struck pile in a phone's browser if
computed whole) run without the page or the app stopping at the release. Feature-detect it
by `slices` in `engineVersion().features`.

**Web** (`throwingwood-web`)

1. Give the session's Lua state the host's clock: `__kubbClock = () => performance.now()`
   as a global, before the first call (src/engine/index.js; the neighbours' worker has its
   own already).
2. The person's and the computer's release (`aimFrame` in src/game/game.js): call
   `frame({ ..., slice: { budgetMs: 4 } })`. A release then comes back with `action` and
   `inFlight` and no `recording`: start the playback at once from a pending recording
   (the play phase with `t = 0` and no knocks, bursts or duration yet), and do not `emit`
   the action yet: `emit` runs `track`, whose `snapshot` and `hash` are refused in flight.
3. Each frame of the play phase while it is in flight: `advance({ budgetMs: 4 })` first,
   then `showAt(p.t)` and draw its `items` and `camera` as now. Advance `p.t` by
   `dt * speed` but never past the answer's `computed` (it says `held` when the picture
   would pass it; then hold, or slow the picture as core/playback's `pace` does).
   `pending` means nothing to draw yet: keep the last picture.
4. When `advance` answers complete (`flight.done`), it is the release's own answer
   (`recording`, `need`, `aim`, `camera`, `dial`): fill the play's `rec`, knocks and
   bursts in from it (a knock or burst whose time has already been shown starts now),
   then `emit(action)` (track, snapshot, hash, `onAction`), as the release did before.
5. `applyRemote`: `applyFrom({ a, from, ctx, check: true, slice: { budgetMs: 4 } })`; while
   it is in flight queue further actions as during a playback (they would be refused), and
   play it as in 3 and 4 once the answer is complete. The same for `cpuPlay` (SKIP), the
   rebuild of a pitch's match (`rebuild` with `slice`, behind the out-of-step sheet's
   spinner) and the replay's loader (`replayFinish` with `slice`).
6. `Game.background`, the hidden tab, `pagehide` and leaving a match: call `finish()`
   before anything that needs the match (a hidden tab's `hiddenStep` plays unsliced: it has
   no frames to give). `new`, `restore` and `replayLoad` drop a job in flight.
7. A view from one side: the other side's throw in flight has an end camera fitted to its
   launch and planned landing, replaced by the finished throw's when it is complete; under
   Reduce Motion keep the first frame's camera for the whole throw, as now.

**iPhone** (`throwingwood-apple`)

1. Set `__kubbClock` on the session's Lua state too (Engine.swift sets `hostClock` only for
   the neighbours' role).
2. PitchSession's release (`frame`, and the computer's through the same path): pass
   `"slice":{"budgetMs":4}`. With `inFlight` and no `recording`, begin the playback from a
   pending recording and hold `committed(action)` (it reads the hash) until it is complete.
3. `play(_:)` while in flight: `advance {"budgetMs":4}` before `showAt`; draw `shown.items`
   (not `p.pieces(at:)`, which reads the recording's poses: there are none yet), clamp `t`
   to `computed` (`held`), and keep the last picture on `pending`.
4. On the complete answer: take the recording (poses, knocks, bursts, duration) from it,
   `committed(action)`, then play on from the recording as now.
5. PitchController's `applyFrom` and `rebuild`, HomeMatch's and PitchSession's `cpuPlay`:
   the same, with `slice`; queue other actions while one is in flight.
6. The scene going to the background (`scenePhase` leaving `.active`) or the match closing:
   `finish` first, then save as now.

**Playdate** (`throwingwood-playdate`): unaffected. It runs the core with its own loop and already
steps the world a frame at a time (scenes/throw.lua, `playback.advance` on the device's
clock); nothing in `core/` changed for this.

**Pitchside**: unaffected (record mode computes no throw).

## 0.15.1

0.15.1 is 0.15.0 with the Tournament's neighbouring pitches (docs/SESSION.md
"Neighbours", docs/notes/tournament.md). No hash moves, so it shares matches with 0.15.0.
Sync `v0.15.1` in place of `v0.15.0` (web `npm run vendor:sync -- --tag v0.15.1`, iPhone
`TAG=v0.15.1`, Playdate `make vendor-sync TAG=v0.15.1`); nothing must change. Two Kid fixes
come with it, and a client that worked round them may stop: the wide view now turns `kidY`
for Team B (draw the far side's Kid line from it), and a counted helicopter's
`result.flag` is what it knocked down, so the flag need not be rebuilt from the ruling
codes. The neighbours are worth showing in the Tournament scene (and any scene that wants
a field around it), and this is the whole of what it takes. The numbers below are measured
(docs/notes/tournament.md "What it costs").

- **Web** (a worker running a second engine)
  - Start a Web Worker that loads wasmoon and the same bundle the page loads, through the
    same import shim as `src/engine/index.js` (no `useTune`, no `setClient`: the
    neighbours need neither), and sets `lua.global.set("__kubbClock", () =>
    performance.now())`. On entering a Tournament match it calls `neighbours.open({ seed:
    <the match's seed>, scene: "tournament", count: 8 })` (the grid, in every layout: see
    "What the clients found" below) and posts the pitches back; on leaving, `neighbours.close({})`.
  - Once a frame the page posts `{ now }`, the match clock in seconds (stopped while the
    game is paused); the worker answers with `neighbours.advance({ now, budgetMs: 2 })`'s
    `events`. The worker's slices never stall the page; 2 ms keeps its work, and a phone's
    battery, to about 0.5% of a core for eight pitches (the mean call is 0.08 ms).
  - Lay pitch `i` out with its origin at `offset` in the player's pitch's world frame,
    parallel to it; while the view is in Team B's frame, turn the whole field 180 degrees
    about (0, 4) as the session's items are turned. Draw its `items` and the six `stakes`
    from `open` with `src/render/world.js`'s pieces, at a far pitch's detail (no shadows,
    the `set` colours).
  - Play a `throw`'s recording yourself: the web plays its own throws through `showAt`,
    which belongs to the other engine, so copy `playRecording(items, recording, t)` from
    `tests/node/neighbours.test.mjs` (the same as the iPhone's `Playback.pieces(at:)`) and
    call it each frame with `t = now - event.at`, at real speed, no slow motion or cameras.
    At `t >= recording.duration` keep its last poses as the pitch's `items`.
  - Between throws draw the pitch at rest and what the last beat says: a thrower standing
    at `from` (the next one after `aim`), the teams crossing on `walk`, kubbs stood up on
    `raise` (replace `items`), a cheer on `over` (`winner`), teams setting out on `setup`
    (new `items` and `teams`). A pitch coming into view, or after a pause, takes
    `neighbours.view({ id })`.
- **iPhone** (a second `lua_State`)
  - Make a second `Engine` (`Engine(appVersion:)` opens its own `luaL_newstate`) and give
    its state a C function `__kubbClock` returning monotonic milliseconds
    (`clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e6`), registered before the boot chunk;
    no `useTune`. `neighbours.open` as for the web on entering a Tournament match, and
    `neighbours.close` on leaving.
  - Once a frame, from the render loop (or a serial queue of the neighbours' own; never
    the player's engine's), `neighbours.advance({ now, budgetMs: 2 })` with the match
    clock. Native Lua is as fast as the desktop's: the mean call is 0.06 ms.
  - Lay out and turn the field from `offset` as for the web, drawn by
    `PitchRenderer`/`SceneRenderer` at far detail with the USA set.
  - Play a recording with `Playback.pieces(at:)` in `Recording.swift`: decode the
    neighbour's recording into a small `Decodable` with `frameDt`, `duration`,
    `poseScale` and `bodies` (the same `Body` fields) and let `Playback` take the pitch's
    current `items` in place of `recording.items` (a body not among them, the thrown
    piece, is added at its first pose). At the end keep the last poses as `items`.
  - Between throws as for the web, from each event's `phase`.
- **Playdate**: nothing. It vendors only `core/`, whose two new hooks (`m.run` in
  core/match, `raising.probe` in core/raising) are nil unless a host sets them, so the
  game plays exactly as on 0.15.0. Neighbours are not for the device.

**What the clients found** (web 0.16.0 and the iPhone, 2026-11-22), for the next client:

- **Use the grid, never the row, with the thrower's camera.** That camera frames the
  player's own pitch, so a row either side lies outside the picture and a phone on its
  side shows no tournament at all. With the grid the pitch straight ahead plays on behind
  the far baseline in every layout. `layout: "row"` stays for a host with a camera of its
  own.
- **No people on the two pitches in line with the player's** (straight ahead and behind).
  At real scale a person a few metres past the far kubbs stands taller than anything the
  player aims at. Their kubbs and batons still play; the pitches beside keep their people.
- **Never send an earlier `now`.** The engine refuses a clock that goes back, and a host
  that treats a refusal as failure would end its neighbours; clamp to the last value sent.
- **The view does not say which frame it is in.** A client turning the field for Team B
  tracks the last throw's side, and reads it once from the base kubbs for a restored match.
- The measured drawing cost was 0.05 to 0.2 ms a frame on the web and about 1 ms on a
  phone, so neither thinned the field beyond skipping pitches wholly off screen.

## What the engine now offers that no surface shows yet

- **The computer's reasons.** The session's `reasons()` call gives them to a client: after
  the computer's throw, `{ kind, play, facts, text, side, seq }`, the play's id in core/plays, the facts it chose by and the play's sentence with its facts in it,
  made again from the throw's set-up and seed, so every client gives the same reasons
  whoever threw; `{}` after a person's action and after a restore (docs/SESSION.md "The
  computer's reasons"). A client may show it ("Why this throw") or hand it to on-device
  language as the narrator's facts; neither the web nor the iPhone does yet. The raise's
  reasons (`cpu.raise`) are not given yet. Inside the core the same reason is
  `tw.cpu.last`: the play and situation behind the last throw or raise
  (`kind`, `why.play`, such as `field.line` or `raise.par`), which the Playdate can read
  directly. Never on an action or anything hashed, so a client may show it freely
  (docs/notes/computer-player.md).
- **Choosing the next thrower**: the session's `thrower` action among
  `need.candidates`; the web has no control for it (its docs/MULTIPLAYER.md "Not done
  yet"). It is between people only.
- **Kid rules without the computer**: `newMatch`'s `rules: "kid"` gives pass and play
  the Kid rules and meter; no options card offers it yet.

Shown already:

- **Generated names** (`core/namegen`, `core/namewords`; the session's `names.*` calls):
  team and player names from curated word lists, the step that replaces every typed name (docs/NAMES.md section 10, decided). The web and the
  iPhone call `names.roll` (a seed of their own, locked words in `keep`), `names.step` and
  `names.choices` for a name row with Shuffle, a picker and a lock per word,
  `names.valid` wherever a name arrives from outside, and `names.all` once to size the row
  for the widest name in their own font; the pitch server checks names from
  `names.words` without Lua (docs/SESSION.md "Names"). The Playdate calls `core/namegen`
  directly. The web and the iPhone have the name row and the pitch server checks names
  (docs/NAMES.md section 8, steps 2 and 3).
