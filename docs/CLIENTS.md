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
page says what. The move from 0.9.0 to 0.13.0, the guide this page began as, is kept as
history at the end.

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
  - **Playdate** takes the core and `version.lua` with `make vendor-sync TAG=vX.Y.Z`.
    Run `make test` for the vendor check.
  - **Pitchside** stays on its own record-mode tag. When updating it separately,
    set `TAG` in `scripts/vendor-engine.sh` and run that script with `sync` and `check`.
- **Keep each match on its own minor.** Follow the
  [overlap rules](VERSIONING.md#carrying-several-engines). A client that no longer
  carries a required engine tells the player the game was made on an older version.
- **Web, the Apple apps and Android share a match only on the same major.minor.** A pitch whose players
  carry no common engine says who must update (`engineFor`'s `missing`). The Playdate shares
  no match, and Pitchside plays none.

## Taking the newest release (v3.3.1)

Use the [tag](https://github.com/jthingelstad/kubb-engine/tree/v3.3.1)
for source and golden fixtures. From 3.3.0, read [3.3.1](#331): a patch, nothing to change.
From 3.2.0, read [3.3.1](#331), [3.3.0](#330) and [3.2.1](#321), and carry 3.3 beside
3.2 (the web's docs/ENGINES.md "Engines 3.2 and 3.3 together"). From earlier, the
3.2.0 adoption decision below supersedes the overlap instructions in the tagged guide and
older release sections. Clients coming from before 3.1.1 should also read the intervening
API changes.

## 3.3.2

Not yet tagged. A patch: no golden hash moved, so 3.3.2 plays every match as 3.3.1 does.
`core/world.lua` is reorganised into named stages with the same results. New: tune profiles,
`core/profile`.

- **Web, Apple, Android:** nothing to do beyond the sync. `core/profile`, `core/carrycache` and
  `core/raisecache` are new files in the bundle; no full client loads them.
- **Playdate (when it takes the tag):** replace what `source/device/enginetune.lua` writes into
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

## 1.5.0

What a client must do to take `v1.5.0` (CHANGELOG.md "1.5.0"). Sync `v1.5.0` (web `npm run
vendor:sync -- --tag v1.5.0 --keep`, iPhone `TAG=v1.5.0`, Playdate `make vendor-sync
TAG=v1.5.0`, Pitchside `TAG=v1.5.0`).

- **Throws: changed.** 1.5 plays a seeded match differently from 1.4 (field.king at every
  level, the square arrival at club, pro and a person's three meters, Choose's own stream),
  so its golden hashes moved and 1.5 does not share a match with 1.4. For the web's
  ENGINES.md row, 1.5 is a new minor with `throws: "changed"`.
- **Carry 1.5 beside 1.4** while builds on 1.4 are out (docs/VERSIONING.md "Carrying several
  engines"): the web keeps 1.4 for the current App Store and TestFlight builds of the
  iPhone app until they move; a new match plays on 1.5; a kept 1.4 match replays on 1.4.
  A pitch whose players carry no common engine says who must update, as before.
- **`launch.tip`, an added field on a throw action** (and on a baton to go): how far
  (radians) the baton leans forward from upright as the hand lets go, the square arrival's
  release. The engine sets it in the action it makes (the person's from `frame`, the
  computer's from `cpuAction` and `cpuPlay`), and every engine that knows it launches with
  it. A client that passes the engine's action through unchanged, as the web, the iPhone
  and the pitch do, needs nothing. A client that builds or copies a throw action field by
  field must keep `tip`; one that drops it gets the action refused by `checkThrow` (where the
  thrower's switch is on, a throw without its lean is not the plan's), and a remote action
  without it would be thrown upright.
- **The snapshot names its engine** (an added field, `engine`; still version 1). A 1.4
  snapshot is refused by 1.5 with a why that says to restore it on the engine that made it,
  and a 1.5 snapshot by any other 1.5-or-later engine of another major.minor: restore a kept
  match on the engine its save names (the iPhone keeps the version beside each save
  already). Nothing else to change for it: the snapshot is opaque and passed through.
- **A shared match you do not have to trust** (docs/SESSION.md, docs/PITCH.md, both "...
  you do not have to trust"; docs/SECURITY.md): new calls a pitch client must use, below. A
  solo match needs none of them.
- **The Playdate** shares no match; it takes 1.5's core when its own work is scheduled. Its
  throw scene launches batons itself (`scenes/throw.lua`, `flight.launch` and
  `phys.launchBaton` with `handTip` from `flight.handAt`): with 1.5's core it must use the
  launch's `L.tip` in place of `handTip` when there is one, as the session's `throw.fire`
  does, or a square plan's baton leaves upright and arrives as the plan did not mean.
- **Pitchside**: no record call changes; see "Taking the newest release".

### 1.5.0: what the web and the iPhone change on a pitch

Each change is additive: on an engine that does not list it in `engineVersion().features`
(a match played on a carried 1.4 engine), keep the 1.4 behaviour. Feature-detect, never
compare versions.

1. **Apply every incoming action with `applyFrom`.** Where the web's `drain`
   (`src/net/pitch.js`) and the iPhone's match loop call `apply(e.action)` for an action
   another member committed, call
   `applyFrom({ a: e.action, from: e.m, ctx: { host }, check: true })`: `e.m` is the
   relayed `act` frame's sender, `host` the host as of that frame (track the `host` frames
   in `s` order; for a rebuild, keep every member who was host). Keep the hash comparison
   after it. A refusal (`ok: false`, `refused`, `why`) is not a resync: it is "out of step"
   (item 4). The actor's own action, made by `frame` (or `cpuPlay`'s steps), is already
   applied; do not apply it again. Actions this client makes and applies with `apply`
   itself (a raise, a punishment kubb, a resignation) may go through `applyFrom` with its
   own id, which also stops the UI sending what the engine will refuse elsewhere.
   - The match's people are taken from its start: each player's `key` must be the member
     id (`pitch.matchOptions` does this); pass `ctx.players` only for an old start without
     keys.
   - A resignation is only for the sender's own side: the UI should offer "Resign" for the
     member's own team only.
   - `check: true` costs about 2 ms for the computer's throw and under 1 ms for a person's
     honest throw (desktop); a forged throw up to about 40 ms. Apply on arrival, as now;
     a client that must keep a frame under 16 ms on a slow phone may apply between frames.
2. **Rebuild instead of adopting.** Pass `verify: true` to `pitch.decide`, and wherever a
   client now takes a snapshot it did not make (the web's `adoptMatch`, the resync's
   `full: true`, a gap, a hash that differs after an apply), call
   `rebuild({ setup: meta.setup, h0, log, ctx: { host: [every host] }, head: { h, snap },
   use: true })`, with `log` the actions this client holds (`this.acts`, as `{ a, from: m,
   h }`). `verified` true: in step (the rebuilt state is the head's). Not verified: stay on
   the rebuilt state, never `restore` the head. Keep the log for the whole match (the web
   drops `this.acts` when it arrives part way: such a client cannot rebuild until the
   server sends the log on a full resync, the server's change; until then it watches and
   says it cannot check the match). Restores of anything that came from another member use
   `restore({ snap, names: "check", strict: true })`.
3. **The blind throw to go.** When the pitch's throw to go is on and the match's engine
   lists `togoBlind`, the host adds `togoBlind: true` to the match's `newMatch` options
   (beside `togo: true`). Then, on every client:
   - On a baton to go's release `frame` returns `held: { side, round }` and no `action`.
     Call `togoSeal({ salt })` with 16 random bytes as 32 lowercase hex characters (web:
     `crypto.getRandomValues`; iPhone: `SecRandomCopyBytes`), a fresh salt every time. Send
     `action` (the `togoCommit`) as the `act`, and keep `reveal` (the `togoReveal`) with the
     match, in memory and in the saved match state, until it is sent.
   - Show "Waiting for the other side's throw" while `need.blind.committed` lacks a side.
     When `need.reveal` lists a side this client holds, send that `reveal` as the next
     `act` (both sides may reveal at once: a reveal refused as `seq` by the server is sent
     again on the new head, and `"thrown"` from the engine means it is in). The commitment
     `togoSeal` made is already applied here; the reveal is not: apply it here too
     (`applyFrom` with this client's own id) when it is sent.
   - Apply both kinds with `applyFrom` like any action. The recording comes with the last
     reveal, as it came with the last open baton.
   - Pass and play and a solo match keep the open form; nothing changes there.
4. **Show "out of step".** When `applyFrom` refuses another member's action, or `rebuild`
   answers `outOfStep`, the match cannot go on as it is: show a sheet ("This match is out of
   step. An action from <name> was refused: <why>"), stay on the last good state, stop
   sending actions for this match, and offer Leave (and, for the host, a new match). Log
   `refused`, `why` and the action's `seq` in the client's diagnostics. Do not resync into
   the head.
5. **The computer's reasons** (optional): after the computer's throw, `reasons()` gives the
   play, its facts and a sentence (`text`) a client may show ("Why this throw") or hand to
   on-device language as the narrator's facts. `{}` after a person's action.
6. **Snapshots name their engine**: nothing to do but restore a saved match on the engine
   its save names; a refused restore's error says which engine wrote it.

What the clients cannot fix: the engine believes the `from` it is given, so until the pitch
server authenticates members (docs/PITCH.md "A match you do not have to trust", the
server's job), a member able to send as another's id can act as them; and a host may still
stand in for a side whose player is connected until the server refuses that.

## 1.4.2

A patch on 1.4.1: the session and the pitch refuse malformed actions cleanly
(CHANGELOG.md "1.4.2"). No call, field or hash changes for an honest client, and 1.4.2
shares a match with 1.4.1 and 1.4.0. Sync `v1.4.2` in place of `v1.4.1` (web `npm run
vendor:sync -- --tag v1.4.2`, iPhone `TAG=v1.4.2`, Playdate `make vendor-sync TAG=v1.4.2`).
The web's carried 1.4 engine moves to the patch; its ENGINES.md row for 1.4 names 1.4.2.

- **Nothing to change in a client that sends what it sends today.** An action from
  another member that the engine refuses now answers `ok = false` where it could throw or
  leave the session unusable; the web and the iPhone already resync on a refused remote
  action.
- **Still the client's job**: the engine does not know who sent an action. Checking that
  the sender may act (`pitch.mayAct`) and holding a live throw to the dial
  (`checkThrow`) come with 1.5.0's calls.

## 1.4.1

A patch on 1.4.0: the cameras of a view from one side only (CHANGELOG.md "1.4.1"). No call,
field or hash changes, and 1.4.1 shares a match with 1.4.0. Sync `v1.4.1` in place of
`v1.4.0` (web `npm run vendor:sync -- --tag v1.4.1`, iPhone `TAG=v1.4.1`, Playdate `make
vendor-sync TAG=v1.4.1`). The web's carried 1.4 engine moves to the patch; its ENGINES.md
row for 1.4 names 1.4.1.

- **Watching the other side's throw**: draw each frame's `showAt` camera as before. It now
  turns toward the projectile. Under Reduce Motion, hold the camera of the recording's
  first frame (`showAt { t = 0 }`, kind `"end"`) for the whole recording: it is fitted to
  the whole throw.
- **The raise**: nothing to change. `need.camera` (kind `"raise"`) now frames the lying
  group closely. A client that moves the scene up for a raise panel (the iPhone's
  `stillPoints`) keeps doing so; the group stays in the `setView` box.
- **The Playdate**: check what it passes to `camera.fromEnd`, which it calls itself. Since
  game 1.1.0 it shows the Playdate's own throws from the player's end
  (`throw.endCamera`, kind `"end"`, made when the throw starts and again on each new plan)
  and holds one view for a raise (`settle`'s `holdCamera`). Now that the end camera is a
  person's eyes on the player's baseline, `throw.endCamera` keeps the king, the thrower
  and the circle, as the session's `wide.endCamera` does, and no longer the player's own
  baseline, fitted into a box clear of the HUD; and a raise watched from the player's end
  takes kind `"raise"`, not `"end"`. Game 1.1.1 (build 19) made both changes.

## 1.4.0

Written when all three game clients vendored 1.0.0 (2026-11-26), as everything from 1.0 to
1.4 in one place; what 1.1, 1.2 and 1.3 brought is in their own sections below. Sync
`v1.4.0` (web `npm run vendor:sync -- --tag v1.4.0`, iPhone `TAG=v1.4.0`, Playdate `make
vendor-sync TAG=v1.4.0`).

- **Online**: every minor shares matches only on major.minor. A web on 1.4 carries 1.0
  while an iPhone build on 1.0 is live (`docs/ENGINES.md` in the web repository).

Nothing must change: every 1.4 addition is opt in. What follows is what a client does to
use them.

**Web and iPhone (the session)**

- **The throw to go** (docs/SESSION.md "The throw to go"; docs/PITCH.md "The throw to
  go"). The product default is on.
  - Solo and pass and play: pass `togo: true` on every `newMatch`, and offer a Throw to
    go switch (on by default) that passes `false`.
  - On a pitch: the host calls `setOptions { togo: "on" }` when it makes the pitch. The
    options card shows the `MATCH_OPTIONS` row "Throw to go" (from `optionRows`), which
    comes just before Computer.
  - Handle the need `kind: "togo"`:
    - While this session owes a baton (`need.side`), aim and throw it like any baton
      (`view`, `frame`).
    - Show `throwers[side]` (`name`, and `throw` for whose meter is in play) and
      `computer[side]`.
    - While waiting for the other side (`owe` without a side of this session's), show
      "waiting for <team>". Show nothing of the baton already thrown: it is blind.
    - Send a release's `action` (`type: "togo"`, no `seq`) like a throw. Apply other
      members' with `apply`.
    - When the last baton is in, `apply` or `frame` returns the recording
      (`recording.kind: "togo"`). Play it with `showAt` as a throw is played. Then show
      `recording.result.text` (or build words from `result.A`, `result.B`, `how`,
      `first`), e.g. "Team B throws first: 0.42 m against 0.88 m". If `how` is
      `"again"`, the next need is the togo need of round 2 (`need.again` repeats the
      verdict), so say "Tie: throw again" or "Both kings down: throw again".
    - Pass and play: after A throws, the need's `side` is B. Show a handoff card.
  - `seats.actorsFor` already handles `togo`: each side's baton goes to its first
    player's member, then a team-mate, then the host. On a pitch, while the need is a
    `togo` need, call `controlFor { ctx, me, need }` and pass its `togo` list to
    `setControl` (and call it again when `sameControl` says the control changed), so
    the host throws only the baton that is its own.
- **Raise in any order** (docs/SESSION.md "Raising in any order"):
  - Draw every kubb in `need.lying` as one that can be picked. Picking one shows its
    `ends`.
  - Send `{ type: "raise", kubb: <id>, which: <the chosen end's which> }`. If the result
    is `{ ok: false, why: "not lying" }`, a team-mate got there first: redraw from
    `need`.
  - Show the raise through `need.camera`, one camera for the whole raise, and drop the
    client's own raise camera (the web's `raiseCamera` in `src/game/scenes.js`, used by
    `src/game/game.js`; the iPhone's raise camera in `RaiseWatch.swift` and
    `SoloPitch.swift`).
  - `n` of `of` still counts. `need.players` carries the raising side's players with
    their `throw`.
  - Sending `{ type: "raise", choice }` still works (the first kubb).
- **A view from one side** (docs/SESSION.md "A view from one side"):
  `setView { side: <this player's side>, box: <the frame box> }` once, beside or in
  place of `setWide`. Every output then comes in that side's frame, so the pitch never
  turns at a change of ends. The other side's throws, inkast and raises come with the
  end camera (`camera.kind: "end"`). Draw through the camera given, as now; no client
  turns anything.
  - Turned too: `need.setup.settled` and a raise's or punishment kubb's poses.
  - Punishment: send `{ type: "punish", x, y, frame: need.frame }`, and pass the same
    `frame` to `checkPunish`.
  - `setView({})` turns it off. While the wide view is on, the wide view wins.
- **The computer's turn, fast** (docs/SESSION.md "The computer's turn, fast"):
  - `frame { dt, speed }` with 1, 2 or 4 from a speed control shown during the
    computer's turn.
  - A "Skip" control calls `cpuPlay { at, recordings: false }` and draws `need` and
    `view` from its result. It may show the steps' `short` words as a list. Solo only:
    never call it on a pitch.

**Playdate (the core)**

- The core gains `core/togo.lua`, `Game:lyingKubbs`, `Game:raiseOptions`,
  `Game:canRaise`, `Game:raiseKubb`, `need().lying`, `camera.fit`, `camera.fromEnd`
  and `camera.tune["end"]` and `.raise`, `match.togoSetup`, `match.togoThrower` and
  `match.setFirst`, and `[Engine:first]` in the game file (written only when
  `g.firstBy` is set).
- **Raise in any order**: `scenes/settle.lua` may let the d-pad move between
  `need().lying` and raise with `g:raiseKubb(id, which, policy)`, or
  `g:raise(choice, policy, id)`. `g:raise(choice, policy)` with no id is as before.
  `camera.fromEnd(nil, pts, box, "raise")` gives one camera for the whole half, in place
  of `raiseCamera`'s per-kubb close-up, if that reads better on the 400 x 240 screen.
  The framing was checked on a 400 x 240 box, but not on the device.
- **The throw to go** (worth showing; the session's phase is the reference to port):
  1. Build each side's set-up with `match.togoSetup(m, side)`, then throw a person's
     baton with the usual scene. The circle starts at
     `king.y - togo.tune.markerShort` on the ground, and the arc at `togo.arc()`.
  2. Throw the computer's with `togo.cpuThrow(setup, rng, level)`.
  3. Simulate each on its own world.
  4. Measure each with `togo.gap(res, setup.batonId)` and get the verdict from
     `togo.decide`.
  5. Then call `match.setFirst(m, first, togo.text(e, verdict, rounds))`.

  No to-go in Kid matches. The Playdate keeps its own saves, so it decides how a
  mid-phase save looks.
- A view from one side and `cpuPlay` are session calls. The Playdate does not run the
  session and has nothing to change.

## 1.3.0

The honest meter (CHANGELOG.md "1.3.0"): a person's throws have no nerves, the release bar
at 8 m is 5 degrees either side, and inside the bars the release pulls a little. Club is
retuned. Every hash moves; no call a client makes changed. Sync `v1.3.0` (web `npm run
vendor:sync -- --tag v1.3.0`, iPhone `TAG=v1.3.0`, Playdate `make vendor-sync TAG=v1.3.0`).

- **Every client**: nothing must change.
- Worth showing: Easy, Standard and Hard per person (`teams.<side>.players[i].throw`:
  `"easy"`, `"hard"`, absent for standard; `me.throw` on a pitch;
  `pitch.constants().THROW_LEVELS`). A client that does not offer it plays everyone on
  Standard.
- The Playdate: the meter's bars are narrower. Check that the crank's dial still reads on
  the device.
- **Web and iPhone, online play**: a 1.3 match shares a pitch only with a client on 1.3.

## 1.2.0

1.2.0 changes how the computer throws its kubbs in (CHANGELOG.md "1.2.0"): club and pro aim
nearer the centre line, and a kubb that is out for now is not built on. Every hash moves;
no call or format changes. Sync `v1.2.0` (web `npm run vendor:sync -- --tag v1.2.0`,
iPhone `TAG=v1.2.0`, Playdate `make vendor-sync TAG=v1.2.0`).

- **Every client**: nothing must change.
- **Web and iPhone, online play**: a web on 1.2 carries 1.0 (and 1.1 if it carries it)
  while an iPhone build on them is live (`docs/ENGINES.md` in the web repository).

## 1.1.0

1.1.0 adds record mode (docs/RECORD.md), for Kubb: Pitchside. Nothing else changes, and no
hash moves. Sync `v1.1.0` (web `npm run vendor:sync -- --tag v1.1.0`, iPhone `TAG=v1.1.0`,
Playdate `make vendor-sync TAG=v1.1.0`).

- **Every client**: nothing must change. The Playdate's `core/` gains `core/record.lua`,
  which nothing it runs imports. A game file the rules engine writes is unchanged: `Y`
  (`notation.inkastBody`) appears only in record mode's files.
- **Web and iPhone, online play**: matches are shared on major.minor (docs/VERSIONING.md
  "Playing together"), so a web on 1.1 must also carry 1.0 while an iPhone build on 1.0
  is in TestFlight or the App Store (`docs/ENGINES.md` in the web repository), or both
  move at once.
- **Kubb: Pitchside**: the whole of docs/RECORD.md. It loads the engine as the iPhone app
  does (the bundle, `import "session/api"`) and calls only `record.<name>`, with no
  `useTune`.

## 1.0.0

1.0.0 is the released engine, a major by declaration (CHANGELOG.md "1.0.0"): no format
changes, so a client built for 0.18 reads everything 1.0 writes. Sync `v1.0.0` in place of
`v0.18.0` (web `npm run vendor:sync -- --tag v1.0.0`, iPhone `TAG=v1.0.0`, Playdate `make
vendor-sync TAG=v1.0.0`). It shares matches with no 0.18 (the physics differs): web and
iPhone move together. On 2026-11-22 all three game clients were on 1.0.0.

- **A pitch with computer seats** (docs/PITCH.md "Computer seats"): `pitch.engineFor`
  leaves seats out (a seat carries the pitch's engine), so a pitch with a seat finds its
  engine and START runs. Must, when convenient (the workaround still gives the right
  answer, so nothing breaks if it stays a little): drop it. The web's `roomEngineFor` in
  `src/net/lobby.js` passes the document through `withoutSeats` before asking; the
  iPhone's `PitchController.withoutSeats` does the same at its two `engineFor` calls.
  Each has a test that pins 0.18's behaviour and fails on 1.0.0 by design: the web's
  `tests/net/computer-seats.test.mjs` ("a seat carries none (engines 0.17.0 and 0.18.0's
  engineFor count it)") and the iPhone's `ComputerSeatTests.swift` (the raw call finds no
  engine). Delete each workaround with its test, or turn the test to assert the raw call
  finds the engine. The iPhone's AGENTS.md and docs/ONLINE.md name the gap too.
- **The seat, for renderers** (docs/notes/physics.md "The seat"): kubbs stand very slightly
  off plumb on grass, sand and snow (up to 2, 3 and 1.5 degrees; plumb on the grid), and a
  hard touch leaves a kubb standing less often. The items a client draws now lean, and
  that is correct: draw each piece's quaternion as given, as now. Nothing must change.
  Optional polish: a watched or hand raise that ends its animation plumb sees the kubb take
  its seat (up to 3 degrees) at the next throw's first frame. Each `setup.settled` entry
  now carries `seat` (docs/SESSION.md), the orientation it will stand at, in the same frame
  as its poses: end the raise there and nothing steps. A raise by hand can end on that
  kubb's item pose once the pitch's items come back.
- **The Playdate's floor**: `plan.solve` no longer runs a 3000-step carry for a line no
  speed reaches when the circle or the stance moves under a kept drive, and a plan under
  the knee spends no solve on the top speed. In desktop Lua a kept drive raised to a new
  floor costs 0.025 to 0.09 ms at 1.5 to 5 m (worst 0.16), where 0.18 cost 0.47; a
  default plan under the knee 0.005 to 0.008 ms (0.017 to 0.019 on 0.18). On the device,
  at the repo's factor of about 280 times desktop Lua that is 7 to 25 ms (worst about 45)
  for the new-floor case; at about 430 times, which the device's own check implies for a
  0.18 default solve (7.3 ms against 0.017), 11 to 39 ms (worst about 69). The device's
  measured repeat cases on 0.18 (0.14.0 build 16): `plan.solve` 7.25 ms at 1.5 m and 7.29
  at 3 m, solve at the floor 12.23 and 16.15, `arcFloor` 11.54 and 6.69, and the new-floor
  case was estimated at about 150 ms. Whether the throw scene can drop its floor cache on
  these numbers is the Playdate's call; measure the new-floor case on the device first.
- **The rest**: nothing to change. pairRoll from the first step and the propped contacts
  change how throws settle (a few throws in thousands no longer run to the 12 s limit).

## 0.18.0

0.18.0 is a minor: the computer drives at club and pro (it plans every baton but the king
shot on the person's default line), its king shot is calibrated by level, and the drive's
floor is cheap. Sync `v0.18.0` in place of `v0.17.0` (web `npm run vendor:sync -- --tag
v0.18.0`, iPhone `TAG=v0.18.0`, Playdate `make vendor-sync TAG=v0.18.0`); nothing must
change to play, and every client should pass `at` (below) so a match has a real length. It
shares matches with no 0.17: web and iPhone move together. Worth showing: the computer's
reason `field.drive` ("Driven low and hard into the field kubb, the way the line throws
close in.") from `tw.cpu.last`.

- **The Playdate's floor**: `plan.solve` and `plan.arcFloor` no longer bisect for the
  drive's floor (a plan under its floor costs about a default plan's, 0.02 ms in desktop
  Lua where it cost up to 0.7 ms, about 25 times as much) and keep the last floor, and
  `arcFloor` makes no table. The throw scene can drop its own cache of the floor and solve
  as the circle moves, as it does for every other plan.
- **A match's length** (docs/SESSION.md "Actions", `at`): stamp the throws the engine makes
  by passing `at` (`{ year, month, day, hour, min }` on the start's clock) in every
  `frame` call, and put it on the raise, punish and resign actions you make. Every client
  then writes the same End and Duration. Without stamps a finished match has no Duration
  (it was 0 minutes): show no time rather than "under a min" when `winner.minutes` is nil.
  Put the starting host's UTC offset on the start (`utcOffset`, minutes east of UTC) and
  stamp every action as UTC plus that offset, so a joiner in another zone stamps on the
  start's clock.
- **The baton's blow** (docs/notes/physics.md "The baton's blow"): a change to how a
  baton meets a kubb's face, so every throw that meets one moves and every golden hash
  with it. Nothing for a client to change. What a player notices: a baton that hits a kubb
  square on its face knocks it a little harder (about 4% faster, 6% more turn on average);
  the rates a match shows (doubles, triples, base kubbs from 8 m, the king) are the same
  within the Gym's noise. The Playdate's step costs the same.

## 0.17.0

0.17.0 is a minor: computer players in teams (docs/SESSION.md "Computer players",
docs/PITCH.md "Computer seats"). It adds golden coverage, so it shares matches with no
0.16; web and iPhone move together (web `npm run vendor:sync -- --tag v0.17.0`, iPhone
`TAG=v0.17.0`, Playdate `make vendor-sync TAG=v0.17.0`). A match with no computer seat
plays exactly as on 0.16, so nothing breaks if a client does nothing; what follows is what
it takes to offer computer players.

- **Web** (the lobby, `src/net/lobby.js` over `pitch.*`)
  - Must, to offer it: on the host's lobby, per team, "Add computer" with a level picker
    (Beginner, Club, Pro: `constants.SEAT_LEVELS`), calling `pitch.addComputer({ doc,
    side, level, seed })` with a seed of the host's own draw and writing the value as any
    reducer's; each seat row shows its `computers[id].name` and level, with the host's
    level picker (`setComputerLevel`), up and down or drag in the order and across teams
    (`moveComputer` with `index`), and remove (`removeComputer`). A row in `teams` whose
    id `pitch.isSeat` says is a seat is drawn from `computers`, never looked up as a
    member. Six a team counts seats.
  - Must: show `startCheck`'s `text` when it carries `why` (`person`, `size`, `level`), as
    it shows `differ` and `unknown` now. Pass `lineup.players` through to `startMatch`
    unchanged (it keeps `cpu` and `level` on computer players).
  - Must: when the pitch's Computer setting is Kid and any computer plays, show the seats
    as Kid: the match is a Kid match and every computer is the Kid computer.
  - Must: build `ctx.players` from `doc.match.players` as it does now (the computer
    players are marked there); nothing else in who acts changes. On a host change, call
    `setControl` with the new `controlFor` as now: the session resumes a held computer
    throw by itself.
  - Worth showing: "Bold Birch · computer · Pro" from `need.setup.thrower.cpu` and
    `.level`, on the rail and the hand-off (`card.handoff.throwerCpu`, `throwerLevel`,
    `order[i].cpu`, `.level`, `inkasterCpu`), and a computer's name in `candidates` greyed
    (`ok: false`, `why: "computer"`).
  - Solo (optional, the client's call): the same teams work with no pitch, `newMatch`
    with `{ cpu: true, level }` entries and no `cpu` option.
- **iPhone** (`LobbyView` and its pitch calls)
  - The same as the web: the add, level, move and remove controls over the four reducers,
    seat rows drawn from `computers`, `startCheck`'s `text`, Kid shown on seats in a Kid
    pitch, and the thrower's computer and level on the rail and the hand-off. Its
    `ctx.players` and `controlFor` handling need no change.
- **Web and iPhone, the two QA fixes**: read `result.flag` as it comes (a Kid match's early
  king now reads `"KING BACK UP"` or the kubbs alone, so nothing need rebuild it from the
  ruling), and say a rethrow from `need.setup.rethrow` with its own count, "rethrow 1 of 1",
  never adding it to the first round's.
- **Web and iPhone, the engine's raises in full**: each `setup.settled` entry now has
  `others` and `king`, the surroundings in the raiser's view frame as `raiseInfo` gives
  them for a raise by hand (and as `punishInfo` gives them for a punishment kubb), turned
  to the world frame in the wide view. Draw a watched engine raise with the raise-by-hand
  view: the kubb from `lying` to `standing`, `others` and `king` around it, entry by
  entry; nothing need be taken from the next throw's `items` or converted.
- **Pitch server** (`backend/pitch-server`)
  - Must: check the names of computer seats. `core.mjs`'s check of a document's names
    (`teamNames`, `match.players`, and a start's `meta`) gains `doc.computers[id].name`
    as a player name for every record, so a typed name in a seat is refused `bad-name`
    like one in `match.players`. Computer players in `match.players`, `meta.players` and
    `meta.setup.teams[side].players` carry generated names already and pass as they are.
  - Nothing else: the document is the lobby's and the server keeps it as given
    (`computers` is a top-level key, under the 64 KB limit with room to spare), seat ids
    are never member ids (they have a colon), and the computer's throws arrive as the
    host's actions, as a computer side's do. An open pitch's `seats` (the web sends it) is
    the twelve places less the seats; the server's own count of players is of members, as
    now.
- **Playdate**
  - Nothing must change: it vendors only `core/`, and a lineup with no computer entry
    plays as before.
  - A computer teammate on its TEAMS screen is now possible from the core's side: a
    lineup entry `{ name, level, cpu = true }` (core/lineup's entries are passed to
    `match.new` as they are, and `match.lineupOf` keeps `cpu`) makes `match.thrower`
    name it with `cpu = true`, `match.raisePolicy` raise for a team of computers at its
    strongest level, the `thrower` change refuse it, and `[Throw Levels]` name it. What
    the game would need: a way on TEAMS to add a computer player with a level (and a
    generated name, `core/namegen`) beside saved players and guests, not saved to the
    roster; `scenes/match.lua` to throw by core/autothrow whenever `setup.thrower.cpu`
    (it decides today by `s.cpu`, the Playdate's side), to skip the hand-off and pass
    cards for such a thrower, and to raise by hand only for a team with a person
    (`match.hasPerson`); and the save to keep the lineup's `cpu` (it keeps `m.lineup`
    already).

## 0.16.0

0.16.0 is a minor: the drive, a baton thrown flat or down and hard into a group
(docs/notes/throw.md "The drive"), and a thrown kubb's bars narrowed to a baton's on the
standard meter ("The thrown kubb on the person's meter"). The golden matches with a
person's side move (their default throws at the king, base kubbs and kept circles), a
person can make throws a 0.15 engine's `check.throw` refuses (a release under 15), and a
0.15 session plans other defaults, so it shares matches with no 0.15. Web and iPhone move
together. Sync `v0.16.0` (web `npm run vendor:sync -- --tag v0.16.0`, iPhone
`TAG=v0.16.0`, Playdate `make vendor-sync TAG=v0.16.0`).

What every client gets for nothing: a baton's default arc is the lowered line, by
distance for every target (firm and low close in: a release of 6, launch loft -4.6 at
6.5 m/s at 1.5 m; the old line from 8 m), a drive under the knee does not turn end over
end, a plan under the throw's floor is raised to it, and the power band, the planned
speed and `aim.arc` follow. A thrown kubb is planned and launched on narrower bars. The
verdict's words are as before and right for a drive: SHORT and LONG are the power, LOW and
HIGH the stop against the bar, and PULLED the release past it; a drive that lands short is
SHORT. A helicopter is the tilt alone, as before.

Two output-only additions (no snapshot or hash moves):

- **A raise the engine makes is shown from `setup.settled`** (docs/SESSION.md "need"): the
  kubbs the computer or Raising: Automatic stood up, and a punishment kubb it placed, in
  order, each with its end and its lying and standing poses in the raiser's view frame
  (raiseInfo's frame and shape: draw them with the raise-by-hand view's code), turned to
  the world frame in the wide view. Never compare pieces before and after, or convert
  frames. After a restore there is none: the kubbs already stand.
- **The neighbours' sounds**: each neighbour `throw` recording carries `hits` (the first
  contact on each body struck, with a strength) and `landing` (the thrown piece's first
  touch of the ground): a kubb struck and left standing knocks, a topple's sound can go by
  its hit's strength, and a landing need not be read from poses.

- **Web**
  - Must: the ARC slider's range from `aim.controls.arc` every frame it is drawn, not 15 to
    165: `min` is the throw's floor (0 at a kubb a metre away, about 12 at 4 m, 15 from
    about 5 m) and moves as the circle and the stance move. A slider fixed at 15 cannot
    reach the drive, and one fixed at 0 offers throws under the floor (they are planned at
    the floor, so nothing breaks, but the thumb and the throw disagree). `value` is never
    under `min`.
  - Must: the side view draws `aim.arc` as it is, down as well as up: from 0.16 a planned
    flight can leave the hand going down (a launch loft under 0) and meet the kubb's face
    lower than the hand. A view that assumes the arc rises first, or that scales its height
    from the arc's peak over the hand, would draw a drive flat along the ground or clip it
    (not checked against the web's code for this release).
  - Worth showing: a tick or a change of colour on the ARC slider at `arc.knee` (15, half
    past 5), with the part under it named DRIVE; the clock's release band under half past
    5 is where a drive is released.
- **iPhone**
  - Must: the same two: the ARC slider takes `min` from `controls.arc` each frame, and the
    side view draws `aim.arc` with a falling start. Both as the web's (not checked against
    the app's code for this release: look for a range fixed at 15 and a view that assumes
    the arc rises).
  - Worth showing: DRIVE under the knee, as the web.
- **Playdate** (it vendors the core only and plans in its own `scenes/throw.lua`)
  - Must, for the drive: B + down steps the release under 15 (`plan.clampRelease(r,
    projectile)`: pass the projectile, so a thrown kubb still stops at 15), from the
    release as planned and never under the throw's floor: `f = plan.arcFloor(q)` for the
    plan's question, then `max(f, plan.clampRelease(max(release, f) + step * arcStepDeg,
    projectile))`, as `session/throw` `stepArc` does, so a press at the floor and back is
    never a dead step. The default needs nothing: `plan.arcFor("baton", d)` is the lowered
    line. The computer's arc is `plan.sharedArcFor` (the line before) until its drive is
    switched on.
  - Gets for nothing: `plan.solve`'s floor and the drive's turn, the narrower kubb bars on
    the standard meter, and `plan.launch`'s loft (`plan.launchLoft`). The crank feeds the
    same arm degrees to `core/swing`, and the recorded device traces replay as before
    (`test_swing`). Check that the aim arc (`drawArc`, the same parabola from the hand as
    `session/throw`'s `arcLaunch`) draws a falling start.
    The cost per aim frame is unchanged; a plan under the knee costs one bisection (24
    steps of a carry) when the plan changes, and the floor for the slider one more solve.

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

## 0.15.0

0.15.0 is a minor: Kid mode (docs/notes/kid-mode.md). It adds golden coverage (two Kid
matches) and new rules and options, so it shares matches with no 0.14. Web and iPhone move
together. Sync `v0.15.0` in place of `v0.14.0` (web `npm run vendor:sync -- --tag v0.15.0`,
iPhone `TAG=v0.15.0`, Playdate `make vendor-sync TAG=v0.15.0`). One switch: the Kid
computer makes the match a Kid match (the Kid rules for both sides, the Kid meter for a
person); a client shows Kid on its Computer row and draws the Kid line, and the engine does
the rest (docs/SESSION.md "Kid matches", docs/PITCH.md difference 9).

- **Web**
  - Must: Kid on the solo card's Computer level row, first (`OPTION_ROWS` in
    `src/ui/cards.js` holds its own Beginner, Club, Pro; or take the row from
    `pitch.optionRows`), and a kept `computer: "kid"` accepted wherever saved options are
    read. The lobby walks the engine's `MATCH_OPTIONS` and has Kid already.
  - Must: draw the Kid line at `aim.kidY` (and `minimap.kidY`) in the pitch view
    (`src/game/game.js` passes only `aim.advY` as `advantageY` today). The stance starts on
    it and `aim.advText` already reads `KID LINE  2.0 M`.
  - Worth showing: "Kid match" on the hand-off or rail from `need.kid`; the ruling codes
    `kingUp` ("king down early: stood back up"), `helicopterCounts` and `placed`.
- **iPhone**
  - Must: draw the Kid line from `setup.kidY` / `aim.kidY` in `PitchRenderer.swift`,
    `SceneRenderer.swift` and `PitchMap.swift` (their `advantageY` is the advantage line
    only), and word `StandPad`'s caption for the Kid line (it says "up to the advantage
    line" whenever the forward limit is ahead of the line, which in a Kid match is always).
  - Nothing else must: the Computer row is the engine's `MATCH_OPTIONS`, so Kid is there
    first, and `LEVELS` has four. Worth showing: "Kid match" from `need.kid`.
- **Playdate**
  - The COMPUTER row offers KID first (`core/matchopts`: the fourth stored value, stepped
    first, so a kept choice keeps its level), and `apply` sets `opts.rules = "kid"`.
  - Must, for a Kid match: `main.lua` passes `opts.rules` on to `match.new` as `rules`, the
    throw scene plans a person's throw on `plan.meter("kid")` in a Kid match, and draws the
    Kid line from the setup's `kidY`. Until then KID is the Kid computer under the standard
    rules and meter.

## 0.14.0

0.14.0 is a minor: it moves golden coverage (two grid matches) and adds options, so it
shares matches with no 0.13. Web and iPhone move together. Sync `v0.14.0` in place of
`v0.13.4` (web `npm run vendor:sync -- --tag v0.14.0`, iPhone `TAG=v0.14.0`, Playdate
`make vendor-sync TAG=v0.14.0`), and (docs/SESSION.md "Scenes" and "Ground impacts",
docs/PITCH.md `optionRows` and difference 10):

- **Web**
  - Must: the options card is scene first. `src/ui/cards.js` (the solo card) and
    `src/ui/lobby.js` build their rows from `pitch.optionRows({ scene })` instead of
    `MATCH_OPTIONS` plus `SCENE_ROW` (`src/render/scenes.js`): the Scene row first with the
    engine's names, a Surface row only when the rows carry one (Black & White), no Kubbs
    row. When the player changes scene, take the new rows and their `defaults`. The
    engine's `MATCH_OPTIONS` now holds a Scene row and `grid`, so a card that still walks
    it shows two Scene rows; `takesComputer` in `src/main.js` still works.
  - Must: send `scene` with every `setOptions` (the pitch), `newMatch` and `newPractice`
    (`sceneOpt` in `src/main.js`), and draw what the view says (`scene`, `surface`, `set`):
    the engine has decided them. A saved choice of surface or set from before (prefs)
    goes through the scene and may come back changed.
  - Worth showing: the new scenes (Beach on sand, Minnesota on snow with the Minnesota set,
    Tournament with the USA set, Black & White for any pitch) and the grid floor under
    Techno; an undrawn scene is drawn as Park. Techno's rings: `setImpacts({ on: true })`
    once, then a ring at each `recording.timeline.impacts` entry when playback reaches its
    `t` (`src/render/stardust.js` already times `batonLanding` the same way).
- **iPhone**
  - Must: the same card from `pitch.optionRows` in `SoloMatch.swift`, `SoloPitch.swift`
    and `OnlinePitch.swift` (in place of `SceneLook`'s `id: "scene"` row and the engine's
    Surface and Kubbs rows), and `scene` with every `setOptions` and `new`.
  - Worth showing: `SceneLook.drawn` grows as each scene is drawn; Techno's rings from
    `timeline.impacts`, beside what `Recording.swift`, `Stardust.swift` and
    `PitchFeedback.swift` take from `contacts` and `batonLanding`.
- **Playdate**: nothing must change. `core/matchopts`' Surface row is Black & White's
  (grass, sand, snow, as before) and `apply` sets `opts.scene = "bw"`, which nothing reads
  yet. `core/scenes` and the grid arrive with the core; the Playdate offers neither.

## 0.13.4

0.13.4 is 0.13.3 with `names.check` and a strict `restore` and `replayLoad`
(docs/SESSION.md "Names"). No hash moves, so 0.13.0 to 0.13.4 share matches. Sync
`v0.13.4` in place of `v0.13.3` (web `npm run vendor:sync -- --tag v0.13.4`, iPhone
`TAG=v0.13.4`, Playdate `make vendor-sync TAG=v0.13.4`), and replace each field check of a
match from outside with the engine's:

- **Web**:
  - `src/net/pitch.js` `enterMatch(m)`: in place of
    `badNames(this.names, setupOfSnapshot(m.snap)).length`, refuse when
    `!engine.call("names.check", { snap: m.snap }).allowed` (the match's own engine). Then
    adopt the snapshot through the strict door: `src/engine/index.js` gains a
    `restoreChecked(snap)` that sends `JSON.stringify({ snap, names: "check" })` to
    `restore` and throws on its error, and `game.adopt` uses it for every snapshot the
    pitch hands it (entering, `resync`, joining part way). A local resume keeps
    `restore`.
  - `src/replay/player.js` `replayProblem(r)`: in place of
    `badNames(namesOf(e), r.setup)`, `"names"` when
    `!e.call("names.check", { replay: r }).allowed`, with the whole kept replay (its
    `start` or `setup`, `snap`, `players`, `log`). `src/engine/index.js` `replayLoad`
    passes `names: "check"`, so a replay that skips `replayProblem` is refused too.
  - The lobby: `names.check({ document: doc, members })` where it now checks
    `teamNames` and `teamsLine`'s players one by one; show a refused name's default.
  - `badNames` and `setupOfSnapshot` go; `names.valid` stays for the name row and the
    share's single names (`src/net/share.js`).
- **iPhone**: the same three: a pitch's snapshot through `restore` with
  `{ snap, names: "check" }`, a replay or kept match through `names.check({ replay })` and
  `replayLoad` with `names: "check"`, a lobby through `names.check({ document, members })`.
  The device's own kept matches resume with the plain `restore`.
- **Playdate**: nothing but the sync.

## 0.13.3

0.13.3 is 0.13.2 with the session's `names.*` calls (docs/SESSION.md "Names"). No hash
moves and nothing must change; sync `v0.13.3` in place of `v0.13.2` (web `npm run
vendor:sync -- --tag v0.13.3`, iPhone `TAG=v0.13.3`, Playdate `make vendor-sync
TAG=v0.13.3`). It is what the web and the iPhone need to replace typed names with
generated ones (docs/NAMES.md section 8, steps 2 and 3): roll one on first run and keep its
text, build the name row from `roll`, `step` and `choices`, and check every name that
arrives from outside with `valid`, accepting `ok` or `default`.

## 0.13.2

0.13.2 is 0.13.1 with `[Throw Levels]` naming the computer's players only, and none at
all when no computer plays (`match.fileLevels`). No hash moves, so 0.13.0, 0.13.1 and
0.13.2 share matches. Sync `v0.13.2` in place of `v0.13.1` (web `npm run vendor:sync --
--tag v0.13.2`, iPhone `TAG=v0.13.2`, Playdate `make vendor-sync TAG=v0.13.2`), and:

- **Web**: nothing but the sync.
- **iPhone**: nothing but the sync.
- **Playdate**: `source/selftest/match-teams.lua` checks that its pass-and-play file has
  no `[Throw Levels]` (it looked for the people's levels); `docs/notes/saved-players.md`
  says the header names the Playdate's player only.

## 0.13.1

0.13.1 is 0.13.0 with the game file written in Planet Kubb Notation 2. No hash moves, so
it shares matches with 0.13.0. Sync `v0.13.1` in place of `v0.13.0` (web `npm run
vendor:sync -- --tag v0.13.1`, iPhone `TAG=v0.13.1`, Playdate `make vendor-sync
TAG=v0.13.1`), and:

- **Web**: `sheet.text` has `@` and `*` position lines where it had `(@ ...)` comments;
  `sheet.shown` leaves them out as before. Rewrite the two tests that look for the
  comments (`tests/game/client.test.mjs`, `tests/net/record.test.mjs`) and the comments
  that describe them (`src/ui/sheet.js`, `src/engine/index.js`, docs/CLIENT.md).
- **iPhone**: nothing in Swift. Run `SoloTests` and the sheet's snapshot again.
- **Playdate**: `scenes/sheet.lua` skips lines where `gamefile.isPosition(line)` is true.
  The Playdate's own notation gate, its fixtures and its vendored reader move to
  Notation 2 with it (pk-kubb-score `v2-2026.11`), or every game file its self-tests
  write fails the gate.
- **Playdate, on the device**: `raising.policies.par` costs about 33 ms a decision on
  the device (0.06 ms in desktop Lua), and a settle makes every raise in one call, so
  eight kubbs add about 0.2 s to a still frame. The Playdate sets `tw.cpu.raising.pro`
  and its automatic raising of a person's kubbs to `apart` from its own setup code
  (never by editing the vendored core). The pro computer's attacking plays cost one
  89 ms frame and stay on.

## History: from 0.9.0 to 0.13.0

**History.** This is the guide this page began as: what each client changed to move from
engine 0.9.0 to 0.13.0. The web game, the iPhone app and the Playdate game all vendored
engine 0.9.0 when it was begun, and on 2026-11-22 all three were on 1.0.0 (each release
section above was written on top of it). It was built from the "For clients" parts of
CHANGELOG.md's 0.10.0, 0.11.0, 0.11.1 to 0.11.3, 0.12.0 and 0.13.0 entries and checked
against each client's code as it stood on 2026-11-21 (file names below are the client's
own then). Nothing here applies to a client on 0.13.0 or later.

### Every client

- **Sync the tag**, each by its own command, from a kubb-engine checkout beside it:
  web `npm run vendor:sync -- --tag v0.13.0`, iPhone `TAG=v0.13.0` in
  `scripts/vendor-engine.sh`, then `scripts/vendor-engine.sh sync`, Playdate
  `make vendor-sync TAG=v0.13.0` (core only).
- **Carry the newest engine alone.** A client carries an engine only while we have
  decided it is supported, and then that was the newest minor (docs/VERSIONING.md
  "Carrying several engines"; decided 2026-11-21, after this guide was first written to
  keep 0.9 beside 0.13). Drop 0.9, 0.8 and 0.7: web `vendor:sync` with `--drop`, iPhone an
  empty `OLDER`. A match, replay or reel made on a dropped engine is not replayed on
  another; the client says it was made on an older version of the game. (Since 2026-11-22
  the web also carries the engines of the current App Store and TestFlight builds of the
  iPhone app, so a later move reads the web's docs/ENGINES.md before it drops one.)
- **Web, the Apple apps and Android share a match only on the same major.minor.** Both must be on 0.13
  to play each other; a pitch whose players carry no common engine says who must
  update (`engineFor`'s `missing`). A player whose client has no supported engine is told to
  update; ship both clients close together so that is brief.

### Web (`throwingwood-web`)

Must:

- **The pitch rename (0.13).** Add `"pitch"` to `DIRS` in `tools/lua-bundle.mjs` and to
  `ENGINE_DIRS` in `tools/vendor.mjs`, keeping `"room"`, and let `engineFiles` skip a
  directory an engine does not have (it reads every listed directory of every carried
  engine; 0.7 to 0.9 have only `room/`). The bundle's modules are then `pitch/lobby` and
  so on, and its sha256 matches engine.json's.
- **The bridge prefix may stay.** `roomCall` in `src/net/room-engine.js` says
  `room.${name}`; 0.13 answers `room.` as the old spelling, and 0.7 to 0.9 know nothing
  else. Move it to `pitch.` when convenient: per engine (`pitch.` from 0.13) or once
  0.7 to 0.9 are dropped. `tests/net/room-engines.test.mjs` (the asked call names) and
  `tests/game/room-version.test.mjs` (counts calls starting `room.`) follow the prefix.
- **The arc's default moves with the stance (0.10).** `view.aim.controls.arc.default`
  changes as the circle or the stance moves, until the player sets the arc. Read it from
  each view, not once a throw (`src/game/plan-sliders.js` reads `controls.arc`; check
  that nothing caches the default).
- **A kubb throw's `launch.scatter` (0.11).** Pass actions through as `frame` returns
  them; `checkThrow` refuses a kubb throw whose scatter is not its level's. The web
  builds no launch of its own, so nothing to change unless a tool does.
- **A raise by hand offers `need.default` first (0.12).** It is now the engine's advice
  (`par`); a `raise` action with no choice takes it. Nothing to pass.
- **The bars go by distance (0.13).** `plan.powerLo..powerHi` and
  `releaseLo..releaseHi` are the bars for the plan as it is: redraw them whenever the
  plan changes (circle or stance moved), not once a throw (`src/render/dial.js`,
  `src/render/linear.js`, `src/game/coach.js`, `src/game/nudge.js` read them).
- **The release's pull (0.13).** A release past its bar comes back PULLED LEFT or RIGHT
  in the verdict's side cell, beside HIGH or LOW. `src/game/hud.js` already draws a
  PULLED side; check it shows for these.
- **`checkThrow` against the meter (0.13).** A person's throw that fits lists every
  level with `atLevel` true. `backend/reels/check.mjs` calls it; it should accept that.

Worth showing:

- **The person's level picker can go (0.13).** A person's level no longer changes their
  throw (it is still taken and kept, so leaving it breaks nothing). The computer's
  level picker stays. The web's is in `src/ui/settings.js` and the solo card and lobby
  "You" row (`src/game/throw-level.js`).
- **The arc slider's long mark** sits at 3 o'clock (`limits.releaseNormal` in
  `src/game/plan-sliders.js`); since 0.10 the default arc is by distance, so a mark at
  `controls.arc.default` says more.
- **The spin control (0.11)** is unchanged in meaning (-3 to 3 taps, + rolls right), but
  the roll is now real and aimed for: the marker is where a clean throw rests. A spin
  control can say so.

### iPhone (`throwingwood-apple`)

Must:

- **The pitch rename (0.13).** Add `pitch` to `engine_paths` in
  `scripts/vendor-engine.sh` (it copies what each tag has, so keep `room` for the older
  tags). `Engine.init(directory:)` loads what `engine.json`'s `files` names and needs no
  change (its comment lists `room/`).
- **The bridge prefix may stay.** `PitchController.roomCall` says `"room." + name`, and
  `SoloMatch.swift`, `OnlinePitch.swift` and `Share.swift` call `room.constants` and
  `room.cleanName` directly; 0.13 answers them. Move to `pitch.` as for the web.
- **The arc's default (0.10)**, **`launch.scatter` (0.11)** and **`need.default`
  (0.12)**: as for the web.
- **The bars go by distance (0.13).** Redraw them on every plan change
  (`BoardView.swift`, `LinearMeterHUD.swift`, `PracticeHUD.swift` read
  `powerLo`/`releaseLo`).
- **The release's pull (0.13).** A release past its bar comes back PULLED LEFT or RIGHT
  in the recording's `verdicts.side`. `Recording.swift` already reads `side` and shows
  it when it is not STRAIGHT; check the caption has room for it beside HIGH or LOW.

Worth showing:

- **The person's level picker can go (0.13):** "Your level" in `LevelSettings.swift`.
  The computer's level stays.
- **The spin control (0.11):** as for the web.

### Playdate (`throwingwood-playdate`)

The Playdate vendors `core/` and drives `core/match` directly, so the session's changes
reach it only where it makes them itself.

Must:

- **A person throws on the meter (0.13).** The session plans a person's throw with
  `q.meter = plan.meter()`; the Playdate builds its own plan (`scenes/throw.lua`, `q.level
  = throw.levelFor(s)` before `plan.solve`). Set `q.meter = plan.meter()` there for a
  person's throw, and keep `q.level` for the computer's, or a person still throws by
  level as on 0.12 (docs/notes/throw.md "The person's meter").
- **A kubb throw's scatter (0.11).** `world.launchDrill` takes the scatter as its last
  argument (nil: 1); the core's drills change with it.
- **The arc's default (0.10).** `autothrow.tune.drillSpin` is a number, `plan.tune.arc`
  holds only `drill`, and `drill.body`'s fifth argument is the loft. `plan.arcFor` takes
  the distance: `scenes/throw.lua` called it with the target's kind alone, which since
  0.10 silently gives every target the 8 m arc; pass the distance from the stance to
  the aim circle, as `session/throw.lua`'s `defaultArc` does.
- **Raising by side (0.12).** In VS PLAYDATE the core infers the computer is Team B and
  raises by level, with nothing to change. Two things need the Playdate's own change:
  `scenes/settle.lua` offers its first end with `g.raisePolicy` (`apart`); pass
  `tw.match.raisePolicy(m, side) or g.raisePolicy` to give a person the advice. And
  PASS + PLAY (`scenes/match.lua`, `cmatch.new` with no `mode`) keeps `apart` unless it
  passes `cpu = {}` to `match.new` (and sets `m.cpu = {}` on resume).

Worth showing:

- **The bars and the pull (0.13).** The bars narrow with distance; the HUD already has
  the side cell (`render/hud.lua`, PULLED LEFT / STRAIGHT / PULLED RIGHT).
- **The person's LEVEL row** (`scenes/players.lua`) no longer changes a person's throw
  once the meter is used; the computer's row (`core/matchopts`) stays.

## What the engine now offers that no surface shows yet

- **The computer's reasons.** Since 1.5.0 the session's `reasons()` call gives them to a
  client: after the computer's throw, `{ kind, play, facts, text, side, seq }`, the play's
  id in core/plays, the facts it chose by and the play's sentence with its facts in it,
  made again from the throw's set-up and seed, so every client gives the same reasons
  whoever threw; `{}` after a person's action and after a restore (docs/SESSION.md "The
  computer's reasons"). A client may show it ("Why this throw") or hand it to on-device
  language as the narrator's facts; neither the web nor the iPhone does yet. The raise's
  reasons (`cpu.raise`) are not given yet. Inside the core the same reason has been
  `tw.cpu.last` since 0.11.1: the play and situation behind the last throw or raise
  (`kind`, `why.play`, such as `field.line` or `raise.par`), which the Playdate can read
  directly. Never on an action or anything hashed, so a client may show it freely
  (docs/notes/computer-player.md).
- **Choosing the next thrower**: the session's `thrower` action among
  `need.candidates`; the web has no control for it (its docs/MULTIPLAYER.md "Not done
  yet"). Since 0.17 it is between people only.
- **Kid rules without the computer** (0.15): `newMatch`'s `rules: "kid"` gives pass and play
  the Kid rules and meter; no options card offers it yet.

Shown since this list began:

- **Generated names** (`core/namegen`, `core/namewords`, since 0.11.3; the session's
  `names.*` calls since 0.13.3): team and player names from curated word lists, the step
  that replaces every typed name (docs/NAMES.md section 10, decided). The web and the
  iPhone call `names.roll` (a seed of their own, locked words in `keep`), `names.step` and
  `names.choices` for a name row with Shuffle, a picker and a lock per word,
  `names.valid` wherever a name arrives from outside, and `names.all` once to size the row
  for the widest name in their own font; the pitch server checks names from
  `names.words` without Lua (docs/SESSION.md "Names"). The Playdate calls `core/namegen`
  directly. The web and the iPhone have the name row and the pitch server checks names
  (docs/NAMES.md section 8, steps 2 and 3).
