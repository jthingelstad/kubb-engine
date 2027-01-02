# The session

`session/` is the engine's platform-neutral session: a practice pitch or a match behind
a few coarse calls, every argument and result JSON text. A client draws, listens and
talks to the network; every rule, plan, swing, flight, ruling and camera is Lua. It comes from
the web game's `lua/web/` (throwingwood-web) at the commit in `engine.json`
(`sessionFrom`), and this file keeps the web's words: where it says a browser, read any
client, and its examples use the web's
`Engine` wrapper (`newMatch(opts)` is `kubbCall("new", { mode = "match", ... })`, and so
on). Code comments that cite `docs/CLIENT.md` mean the web repository's.

The JSON reader accepts up to 64 nested containers, 1,000,000 values (including the
root, repeated members and nulls) and 16 MiB per decoded text. These limits apply to
both plain and pitch JSON, including separately decoded snapshot strings and expanded
sheets. Documents still have their own tighter checks. A decode failure during restore
leaves the current session and any active job intact.

The Playdate's `source/scenes/match.lua`, `throw.lua` and `settle.lua` (in
`throwingwood-playdate`) are what `session/session.lua` and `session/throw.lua` follow, line for
line where they can; "Differences from the Playdate" says where they differ.

Everything returned is in **the thrower's view frame** (`core/frame`): the thrower
stands at y = 0 on their own baseline, looking up the pitch toward +y (the far baseline
at y = 8), x to the right, z up, metres. A client never flips the pitch. In a match the
frame is the throwing side's (the defending side's for raising and punishment).

## Files

| Path                  | What                                                                                                               |
| --------------------- | ------------------------------------------------------------------------------------------------------------------ |
| `session/api.lua`     | The one door: the global `kubbCall(method, argJson) -> resultJson`, protected (`{"error": "..."}` on a Lua error). |
| `session/session.lua` | `tw.web.session`: practice and match sessions, actions, snapshot, restore, hash, the tune and the client label.    |
| `session/throw.lua`   | `tw.web.throw`: one throw: aim, dial, computer, launch, the playback camera.                        |
| `session/projection.lua` | Host camera settings and view transforms for API results, including held views. |
| `session/togo.lua` | Opening throws, blind commitments, reveals, resolution and handoff to turn one. |
| `session/recording.lua` | Public recording construction, pose conversion and ordered impact bursts. |
| `session/replay.lua`  | `tw.web.replay`: a finished match played again from its options and its log, read only.                            |
| `session/check.lua`   | `tw.web.check`: a shared match's throws checked: the computer's made again, a person's held to the dial.           |
| `session/wide.lua`    | `tw.web.wide`: the wide view, one camera for the whole pitch.                                                      |
| `session/trust.lua`   | `tw.web.trust`: a shared match you do not have to trust: who may send an action, the checked apply, the rebuild from the log. |
| `session/shape.lua`   | `tw.web.shape`: the shape a snapshot is held to before a restore uses it, and its engine. |
| `session/sha256.lua`  | `tw.web.sha256`: SHA-256 in pure Lua, the blind throw to go's commitments. |
| `session/names.lua`   | `tw.web.names`: generated names, `kubbCall("names.<name>")` (below, "Names"; docs/NAMES.md).                       |
| `session/namecheck.lua` | `tw.web.namecheck`: the names in a match from outside, `names.check` and the strict doors (below, "Names"). |
| `session/touch.lua`   | `tw.web.touch`: a finger on the pendulum, projected onto the crank (below, "Touch pendulum").                      |
| `session/neighbours.lua` | `tw.web.neighbours`: the Tournament's neighbouring pitches, `kubbCall("neighbours.<name>")` (below, "Neighbours"). |
| `session/look.lua`    | `tw.web.look`: how the game looks as a document a host serves, `kubbCall("look.<name>")` (below, "Look"). |
| `session/record.lua`  | `tw.web.record`: record mode, a real game scored throw by throw, `kubbCall("record.<name>")` (docs/RECORD.md). |
| `session/badges.lua`  | `tw.web.badges`: badges, the first-Monday season rule, counting and the king's adornment, `kubbCall("badges.<name>")` (below, "Badges"; docs/BADGES.md). |
| `session/badgefacts.lua` | `tw.web.badgefacts`: a finished match's facts for badges, each seat's, from its log played again (`badges.facts`). |
| `session/banter.lua` | `tw.web.banter`: the bots' emotes, what a computer player sends when it plays a person, `banter` and `banterIds` (below, "Banter"; since 3.2.1). |
| `session/slice.lua`   | `tw.web.slice`: long computations in budgeted slices, a job in a coroutine that yields between physics steps (below, "Sliced throws"). |
| `session/json.lua`    | `tw.web.json`: deterministic JSON (sorted keys, shortest round-trip floats, integers kept apart from floats).      |
| `pitch/`              | The pitch's calls, `kubbCall("pitch.<name>")` (`room.` is an old spelling of the same calls): a shared pitch's document, who acts (docs/PITCH.md). |
| `tune/pointer.lua`    | `tw.tune.pointer`: a pointer's values for the core's tune tables, and the session's dial and throw tables.         |
| `tune/touch.lua`      | `tw.tune.touch`: the pointer's tables, and the touch pendulum's projection constants.                              |
| `version.lua`         | `tw.engine`: the engine's name and version (docs/VERSIONING.md).                                                   |

The tables keep the web's `tw.web.*` names, so the web adopts this with path changes
only. Modules are imported as `session/<name>`, `tune/<name>` and `version`.

## Loading

A client loads the engine from one artifact. `make bundle` writes
`build/kubb-engine-sources.json`, the module map `{ "core/world": "<source>",
"session/api": "<source>", "tune/pointer": "<source>", "version": "<source>", ... }`
(keys sorted, no whitespace, so the same sources give the same bytes), and its sha256
beside it (`kubb-engine-sources.json.sha256`; `bundle.sha256` in `engine.json` is the
same). Put an `import` shim over it that runs a module once, then
`import "session/api"`:

```lua
local imported = {}
function import(name)
  name = name:gsub("%.lua$", "")
  if imported[name] then return nil end
  imported[name] = true
  local s = __kubbSource(name) -- the host's lookup in the module map
  if not s then error("import: no module " .. name, 2) end
  return assert(load(s, "@" .. name))()
end
import "session/api"
```

`tests/node/wasm.mjs` does this under wasmoon, as the web's `src/engine/index.js` does.
Each Lua state holds one session.

## Starting

Before the first `new` or `restore`, a host makes these calls:

- `engineVersion()` returns `{ version }`: `version.lua`'s, to check against the
  release the host vendored and to compare with a peer's (docs/VERSIONING.md), with
  `{ name: "kubb-engine", match: "3.2", snapshotVersion: 1, features: [...] }`: the
  major.minor its matches are pinned to (what a snapshot names), and what it offers a
  shared match (`"applyFrom"`, `"rebuild"`, `"togoBlind"`, `"reasons"`,
  `"snapshotEngine"`; "A shared match you do not have to trust", below). Feature-detect by
  `features`, never by comparing versions.
- `useTune({ name })` returns `{ tune }`. Required: `new` and `restore` refuse to run
  before it. It loads `tune/<name>.lua` and puts its values into the core's tables;
  choose `"pointer"` or `"touch"` once per Lua state. Repeating the same
  name is fine. A different name is refused.
- `setClient({ label })` returns `{ client }`: the client label written into every game
  file the session makes (`[Scored by "Throwing Wood <label>"]`), like `"web 0.4.2"`.
  1 to 40 letters, digits, spaces, dots, hyphens or pluses, no space at either end.
  Default `"kubb-engine <version>"`. It can be called again; a file takes the label set
  when it is written. It also takes `location`, the game file's
  `[Location "..."]` line (`"throwingwood.com"` for the web and the iPhone app, same
  rules as the label: a domain name passes); absent, the line is `"Playdate"`.
  Each call sets both, so a call without `location` puts `"Playdate"` back. It returns
  `{ client, location }`, the label and the Location line every file then carries
  (`location` is `"Playdate"` when none was given).
  The location reaches every file the session writes: the live `sheet()`, the over
  need's `file`, and a replay's sheet and over file (each written with the location set
  at the time, on the host that writes it).

The label and the location are not in the snapshot, the pitch document (`replayDocument`)
or any recording, so neither ever changes a hash, and two hosts with different
locations play one match in step. The 3.2 `pointer` and `touch` tunes use
the same physics and computer calibration (`touch` reuses `pointer.apply`).
The golden hashes are recorded with `pointer`.

## The API

Every method below is `kubbCall(name, JSON.stringify(args))` behind a wrapper. The whole list, with the release each arrived in, is `engine.json`'s `calls` (since 3.3.1; `node tools/calls.mjs list`; docs/VERSIONING.md). Results
are plain objects. The pitch's calls (`pitch.<name>`; `room.<name>`, the old spelling, reaches the same calls) are in docs/PITCH.md, record mode's (`record.<name>`) in docs/RECORD.md. Angles are degrees unless named otherwise; times are seconds.

### Sessions

| Call                         | Returns           | Notes                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| ---------------------------- | ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `newPractice(opts)`          | view              | `{ scene, surface: "grass" \| "sand" \| "snow" \| "grid", level, set, drill, throw }`. The practice pitch (scenes/drills.lua's free throw); `drill: true` throws kubbs at the circle. A `scene` named decides the surface and the set as for a match (below), and `setSurface` then takes only a surface the scene allows.                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `newMatch(opts)`             | view              | `{ seed, teams, cpu, first, opening, raising, wind, surface, set, computer, rules, scene, start, maxTurns, modeName, togo, stacking }`. `stacking: true` (or `"on"`, since 3.3.0): Kubb Stacking (docs/notes/rules-engine.md "Kubb Stacking"); kept in the start only when on. `togo: true`: the throw to go decides who throws first ("The throw to go", below); with it, `togoBlind: true` makes it blind, commit then reveal ("The blind throw to go", below). `rules` is refused: the engine has no Kid mode ("Kid matches", below). `teams: { A: { name, players: [{ name, level, key }] }, B: ... }`, 1 to 6 players a side (strings work as names); a player may be a computer player, `{ cpu: true, level, name?, key? }` ("Computer players", below). `cpu`: `"A"`, `"B"`, `"both"` or a list: every player of that side is the computer, at the match's `computer` level. `first: "A" \| "B"`. `opening: "2-4-6" \| "six"`. `raising: "hand" \| "auto"`. `wind: "off"` or a core/wind level (`"light"`, `"strong"`, ...). `start: { year, month, day, hour, min }`: the match clock's start (the game file's date; pass the host's local time). `maxTurns`: the side to throw at that turn resigns (tests, quick games). `computer`: the computer's level, `"beginner"`, `"club"` or `"pro"`, given to every player on a computer side whose entry names no level of its own; absent, unknown (`"kid"` among them) or `"club"` (the default) the option is not kept, so the start is the same as without it, and the computer throws at club. A person's level is their entry's own. `scene`: the look to draw the pitch in, an id of lowercase letters, digits and hyphens, 1 to 24 characters (`pitch/lobby.isScene`); the engine keeps it in the start like `set` and never reads it otherwise. Absent, invalid or `"day"` (the default) it is not kept. The view's `scene` is the one to draw (`"day"` when none); a client draws a scene it does not know as `"day"`. Practice (`new` with `mode: "practice"`) takes `scene` too. **A scene decides** ("Scenes", below): with `scene` named, `new` takes the surface given only if the scene allows it (else the scene's default) and the set likewise, and an id the catalogue does not have is Park (`"day"`, not kept). With no `scene`, the options stand as given. Restore, replay, checkStart and renameStart make a match from its options as they were recorded, whatever its scene. |
| `restore(snapshotText)`      | view              | A match from a snapshot. It also takes `{ snap, names: "check" }`, which refuses a snapshot whose names the engine does not allow ("Names", below). Every restore first holds the snapshot to its shape and engine, and `{ snap, strict: true }` also refuses a top-level field the engine never writes ("The snapshot names its engine", below). Restored while raising, placing a punishment kubb or after the end, the view shows the match's pitch as it stands (pieces and debris, a king that ended the match lying down) in the last throw's frame, as live, until the next throw is set up. The restored session acts for every side and the computer until `setControl` says otherwise.                                                                                                                                                                                                                                   |
| `snapshot()`                 | text              | The whole match as JSON text. Opaque: store and send it as it is, byte for byte. Matches only. It names its engine (`engine: { name, match }`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `hash()`                     | `{ hash, bytes }` | FNV-1a 32 of the snapshot text (8 hex digits) and its length. Equal hashes mean equal matches.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `snapshotWithHash()` | `{ snap, hash, bytes }` | Feature `"snapshotWithHash"`. The exact canonical text and its hash and byte length in one call. |
| `scenes()`                   | catalogue         | No session needed: `{ default, scenes: [{ id, name, group, surfaces, surface, sets, set, dark, ring, mono, still?, choices }], surfaces: [{ id, name }], sets: [{ id, name }] }` ("Scenes", below).                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `setImpacts({ on })`         | `{ on }`          | While on, each recording's timeline carries `impacts` ("Ground impacts", below). Belongs to the Lua state, like the wide view; off by default, and off nothing is gathered.                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `setControl({ sides, cpu, togo? })` | need       | Which sides this browser plays (`sides: ["A"]`, `[]` for a spectator) and whether it throws for the computer (`cpu`, default true). One browser on a pitch has `cpu: true`. `togo`: the sides whose baton to go this browser throws (a pitch's `controlFor` with a togo need); absent, every side in `sides`, A then B.                                                                                                                                                                                                                                                                                                                                                                                                                                |

### Reading

| Call          | Returns                                                                                                                                                                  |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `view()`      | `{ need, items, minimap, aim, camera, dial, surface, set, scene }`: everything the screen needs when nothing plays back (`scene`: the one to draw, `"day"` when none). |
| `frameView()` | The same view, in the thrower's view frame even while the wide view is on: what a report records (the web's `src/net/report.js`), so its replay compares like with like. |
| `need()`      | What happens next (below).                                                                                                                                               |
| `aim()`       | `{ aim, camera }`.                                                                                                                                                       |
| `reportThrow()` | Last throw’s result, sequence and final piece poses in its thrower frame, including its projectile. Empty before a throw or after a restore. |
| `recording()` | The last throw's recording (below), or `{}`.                                                                                                                             |

**need** is one of:

- `{ kind: "throw", side, setup, cpu, local, candidates?, wind, ... }`. `setup` is the
  throw (`kind`, `projectile` "baton" or "kubb", `n` of `of`, `label`, `kingShot`,
  `rethrow`, `lineY`, `forwardY`, `advY`, `targets`, `thrower { id, name, level, key, cpu?, throw? }`;
  for a kubb, `n` of `of` is its place in its round: the kubbs thrown in
  first ("kubb 2 of 2"), or with `rethrow` true the kubbs rethrown ("rethrow 1 of 1": two
  in and one out, the out one again); the label and the aim's
  `rail` (`n`, `of`, `rethrow`) say the same. A kubb out twice is not thrown a third time;
  `key` is the lineup's key for that player, on a shared pitch the pitch member it
  belongs to).
  `setup.kingInLine`: true when the aim the engine offers a person's baton could
  not keep the king out of the line to a field kubb, absent otherwise ("The king out of the
  line", below).
  `setup.settled`: what the engine raised and placed itself just before this
  throw (the computer's raises, a match with Raising: Automatic, a punishment kubb it
  placed), on the first throw need after it and nil otherwise: `{ raised, punished, list
  }`, `list` in the order done, each `{ kind: "raise", id, side, which, lying, standing,
  displaced, crowded }` or `{ kind: "punish", id, side, pose }`. `side` is the side that
  raised (the defender; word it from that), `which` the end as a raise action names it,
  and every pose `{ x, y, standing, angle }` in that side's view frame: the frame and
  shape a person's raise by hand is given in (`raiseInfo`), so one path draws both. In
  the wide view (including standalone `need` and `setControl` replies) every pose is turned to the world frame (Team A's) whoever raised, and
  each entry says `frame: "world"`. A session restored from a snapshot after the raise
  hands out none (the kubbs already stand raised in its items); nothing of it is in a
  snapshot, an action or a hash. A raise the engine makes is shown from `setup.settled`:
  never compare pieces before and after, or convert frames. Each entry also has
  `seat` `{ qw, qx, qy, qz }`, the orientation the kubb stands at in the next throw's world
  (its seat in the turf, up to 3 degrees off plumb; absent when it stands plumb, as on the
  grid), in the same frame as its poses: end a watched raise there and the kubb does not
  step when the throw begins. On a seeded pitch it supplies the actual
  prepared piece's orientation, including a level one (plumb, as every pitch is flat), and an absolute centre
  height in metres, `restZ`. The same height applies from either end. Use it
  directly for the endpoint and for that piece in later raises' surroundings.
  Each entry also
  carries its surroundings as they stood while it was done, what a raise or punishment
  kubb by hand is shown with: `others` `[{ id, pose }]` (every other piece on the pitch,
  as `raiseInfo`'s `others`; for a punishment kubb only those near its half, as
  `punishInfo`'s) and `king` (its pose), in the same raiser's view frame (the world frame,
  turned, in the wide view). They are per entry: a kubb raised earlier stands among the
  next one's `others`. If a neighbour moves when its prop is removed, `standing` (or a
  punishment kubb's `pose`) and `seat` show the settled endpoint. The `lying` pose,
  chosen end and surroundings still describe the original decision. So a client draws the engine's raise with the code and the picture
  it draws a raise by hand with, and the next thrower's `items` (in the other team's
  frame) are not needed for it.
  `cpu`: the computer throws (a side the computer plays, or a computer player
  in a team; `thrower.cpu` is then true too, and `thrower.level` its level). `local`: this
  browser acts for it. `candidates`: the team's players when the team has more than one
  person (for the `thrower` action; a computer player is listed with `cpu: true`, `ok:
  false`, `why: "computer"`). Practice:
  `{ kind: "throw", practice: true, drill, surface, level, set }`.
- `{ kind: "raise", side, kubb, pose, mode, choices, ends, default, others, king, n, of,
team, local }`: a kubb to raise by hand. `choices[i] = { which, pose, displaced,
crowded }`; `ends[i] = { which, pose, inBounds, obstructedBy, ok, why }` (`why`: "THAT
  END IS OUT" or "THAT END IS BLOCKED"); `default` is the index the engine would pick for
  this person: its best advice, `par`, so a client offers it
  first.
- `{ kind: "togo", round, owe, side, setup, ... }`: a baton to go ("The
  throw to go", below).
- `{ kind: "punish", side, kubb, cursor {x, y}, bounds {xMin, xMax, yMin, yMax}, keepOut
[{ kind, id, x, y, r }], others, n, of, team, local }`: a punishment kubb to place.
- `{ kind: "over", winner, how, file { text, name }, text, short }`: the match is over;
  `file` is the game file (match.file, `version` the client label, see "Starting").
  `short` is `text` as a few capital words (`session.short`): `"KING DOWN"`,
  `"KING TOO EARLY: GAME OVER"`, and `"RESIGNED"` for a resignation, whose `text`
  begins with the team's name (`"Riverside resigned: Oak wins"`). Words no rule knows are cut
  at a word, never inside one. Output only: not in the snapshot or any hash.

Every match need also carries `card` (informational: `{ kind: "settle" | "handoff" |
"pass", ... }`, the Playdate's cards; nothing waits on them), `turn`, `throws`, `teams`,
`standing`, `last { text, short }` (the last ruling) and `resignPending`.

**items** are the pieces as the renderer draws them: `{ id, kind, team, x, y, z, qw, qx,
qy, qz, toppled, long? }`, kinds `kubb`, `king`, `baton`, `stake` (`long`, 4.0.2: a game mode's
baton, that many times a baton's length; absent otherwise). **camera** is core/camera's
table: position `px py pz`, unit `f*` forward, `r*` right and `u*` up, `lx ly lz` the
point looked at, focal length `f` with principal point `cx cy` for the Playdate's 400 x
240 screen (scale `f` by the canvas width over 400). **aim** is `{ marker { x, y, r, on,
set, kind, shown, blocker? }, thrower { x, y, swivel, set }, plan { release, arcSet, tilt, spin,
flatBaton?, level, speed, loft, swivel, dist, back, powerLo, powerHi, releaseLo, releaseHi }, arc
[{x, y, z}]?, controls, projectile, drill, landing?, lineY, forwardY, advY, advText, halfWidth, backMax,
rail { name, kind, n, of, r1, r2 }, flag, restText, verdicts?, wind?, mix, watching, kingInLine? }`
(`landing`, 3.3.0: true on a drill, whose `marker` is where the kubb first touches the
ground, drawn as a landing spot; absent from a 3.2 engine, whose drill marker is the rest it
aims at.) (`kingInLine`: true while the line as aimed now passes within the king's reach on its
way to a field kubb, a person's baton in a match; absent otherwise; "The king out of the line").
For a baton, `aim.plan.flatBaton` describes the planned grip at nominal
speed. When true, the baton stays horizontal without turning and TILT has
no rotation plane to lean. Read the flag directly. A low ARC alone is
insufficient. Drills omit it. See [the controls](#the-controls).

**dial** is hud.clock's state: `{ phase, arm, crank, back, powerLo, powerHi, releaseLo,
releaseHi, deadDeg, overDeg, timedStopMax?, lastBack, lastStop, prompt }`. **minimap** is `{ pieces,
aim { x0, y0, x1, y1 }, advY, lineY, wind }`.

### Each frame

| Call           | Returns                                                                                                                   |
| -------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `frame(input)` | `{ dial, camera, aim, event?, action?, recording?, need? }`. `input = { dt, arm, plan, move: {dx, dy}, walk: {dx, dy} }`. |
| `showAt(t)`    | `{ t, done, speed, camera, items, projectileIds, burst, dial }`: the last throw at `t` seconds after the release.                        |

**The wide view** (the web's docs/CLIENT.md "The wide view"): `setWide(box)` with a box `{ left,
top, right, bottom }` in frame px fits one fixed camera to it and returns `{ camera, kind,
farPx }` (`kind` "side" or "end"; `farPx` the smallest base kubb's height in frame px).
From then on every call's `camera` is that camera, and what a call gives in Team B's view
frame (items, aim, minimap, a recording's bursts; also its `landing`,
`result.landX`/`landY`, `restX`/`restY`, `blast` and `shieldHit`, a mode's `need.variant`, and `timeline.firstContact` and `firstHit`)
comes un-turned into the world frame, with `wide` set to the kind. `setWide(null)` turns it off. The setting outlasts `new` and
`restore`.

`arm` is the pointer on the dial as **forward degrees from 6 o'clock** in (-180, 180]:
0 at the bottom, negative up the left side (the backswing: 7 o'clock is -30, 9 is -90,
12 is -180), positive up the right (the throw: 5 is +30, 3 is +90). Leave it out (or
null) while the pointer is not on the dial. `plan`: the plan view is held (the dial
does nothing, the camera eases to the overhead view). `move` and `walk`: the circle's
and the stance's keys, -1..1 per axis. `event` is `"letdown"` or `"release"`. On a
release that this browser acts for, `action` is the throw to send to the pitch,
`recording` is its recording, and `need` is what comes next (the throw has already been
applied here).

On a human input frame, optional `dial.crossings` lists `{band, edge}` in travel
order. The bands are `power` (backswing) and `release` (forward), the edges
`enter` and `exit`. Endpoints are inside. Fast samples can cross both edges in
one frame. Only measured arm motion while winding or swinging counts. A reset,
lift without motion, stationary frame, remote aim or computer animation emits
no crossing. Read once from the frame response, including a release frame.

### ARC and timed release (3.2)

For a baton or drill, set ARC while aiming. The plan accounts for distance
and the ARC floor. `aim.plan.loft` gives the launch angle in degrees.
The POWER tap sets the backswing and changes speed. The release tap steers.
An early stop pulls right and a late stop pulls left.
The timing error never changes the launch elevation or the planned baton lean.
The three recording words for `verdicts.release` are EARLY, ON TIME and LATE.
Older recordings and computer throws retain their own words.

On a generated constant-speed sweep, set `timed: true` on the first
`phase: "down"` sample. This keeps the partial tick at lift from introducing
false shake. Measured swipes omit this flag and retain their shake and cant.
The action still records the actual stop and the planned ARC separately.
Replay and check each action under its own engine minor.

Use `dial.deadDeg` as the minimum backswing for the POWER tap. The
3.2 dial also supplies `timedStopMax`, the last representable tick below the crank's automatic sky release. When emitting
samples for an accepted timed tap, limit the forward stop to that tick.
Apply this only after rejecting a late tap. Preserve measured strokes,
recorded actions and the previous behavior when the field is absent.

### Touch pendulum

Send `frame({ dt, touch: [sample, ...] })` for a local human throw. Samples belong
to one contact, in order. Start with `{ phase: "down", x, y, t }`, send positions
while moving, and end with `{ phase: "up", x, y, t }` or `{ phase: "cancel" }`.
Use monotonic seconds and divide both coordinates by the same short edge of the
play area, with y increasing down. Keep that coordinate system for the contact.
Forward coalesced samples with their original timestamps. Frames without new
samples leave a held contact alone. The engine returns the usual dial, events,
action and recording. A cancelled or stale contact (over 30 seconds between
samples) lets down.

`core/hand.lua` (through `session/touch.lua`) linearly interpolates at 120 Hz starting at touchdown, then
projects onto the crank. A short edge is 600 degrees. Horizontal displacement
from the origin discounts vertical travel by half its magnitude, down to zero.
Angles round to 1/1024 degree. Winding back 30 degrees engages the core swing.
A 300 degree/s return starts a flick, 1200 degree/s delivers full power. The
existing swing measures speed and steadiness. A normal release waits for lift
and uses the farthest forward angle. A slow return lets down at six and crossing
180 degrees forward releases a sky ball even with the finger down.

Both `useTune("pointer")` and `useTune("touch")` share the pointer host's physics,
CPU calibration and dial. Either accepts both kinds of frame input. The touch
projection constants live in `tune/touch.lua`. A human action and its recording
carry an optional `input` field for tuning: `pointer` (the dial) or `touch`
(the pendulum). The core's on-device trace writer tags its lines `crank`.
Scripted throws and older records have no measured input. The tag is outside
the snapshot, scoring, seats and player-facing views.

### Aiming

All return `{ aim, camera }`, and do nothing unless this browser may aim now.

| Call                           | What                                                                                                                 |
| ------------------------------ | -------------------------------------------------------------------------------------------------------------------- |
| `setTarget(x, y, snap)`        | The circle at (x, y); `snap` puts it on the nearest piece within `snapRadius`.                                       |
| `nudgeTarget(dx, dy)`          | The circle moved by (dx, dy) metres.                                                                                 |
| `setStance(x, y)`              | The thrower stands there (behind the line, inside the pitch). `setStance()` lets the stance follow the target again. |
| `stepArc(step)`, `setArc(deg)` | The release angle (the plan's arc): a step of `arcStepDeg`, or any value, clamped (never rounded). |
| `stepSide(step)`               | A step: a baton's tilt by `tiltStepDeg`, a kubb's spin by one tap.                                  |
| `setTilt(deg)`, `setSpin(spin)` | A baton's tilt (degrees) or a kubb's spin (taps, fractions too), any value, clamped to the range; each does nothing for the other projectile. |
| `freshPlan()`                  | Back to the plan's own release and arc.                                                                              |
| `setLevel(level)`              | The thrower's level (practice: the default level). Kept and stored; it changes nothing in a person's throw (below). |

Practice also has `setDrill(on)`, `reset()` and `setSurface(name)`, which return a view.

**Computer level.** `beginner`, `club` and `pro` control the computer's
decisions and execution errors. All three use the Standard meter. Legacy
`level` fields and `setLevel` do not set a person's meter. When the aim
circle or stance moves, redraw the bars from `aim.plan.powerLo..powerHi`
and `releaseLo..releaseHi`.

**A person's throw level** (docs/notes/throw.md "The honest meter (1.3.0)").
A person's player entry in `newMatch`'s teams takes `throw`: `"easy"`, `"standard"` or
`"hard"`, the meter that person throws on (`plan.meters`); absent is `"standard"`. The
levels differ only in their bars and in how much an error inside a bar counts (easy's
meter is standard's, and a client swings Easy slower; hard's bars are narrower),
never in randomness: a person's throw has no nerves, so
the same swing gives the same throw. `"standard"` is not kept, so a match without the field
(or with `"standard"`) has the same start, snapshot and hashes; `"easy"` and
`"hard"` are kept on the entry in the start (`opts.teams.<side>.players[i].throw`) and in
the match's lineup, so a restore and a replay throw on the same meter. Any other value is
refused: `newMatch` fails with an error that says so. A computer entry carries none.
`need.setup.thrower.throw` is the thrower's level when not standard, and the aim view's
bars are that meter's, switching when the `thrower` action hands the throw to a person on
another level. `newPractice` takes `throw` too (an unknown value is standard) and its throw
checkpoint keeps it.
On a shared pitch each member says their own level as `me.throw` (docs/PITCH.md).

**Computer players.** Jamie (2026-11-22): "In online play we should be able to
add computer players to the match, with a specified level. I may have three friends and we
want to play a team of three computers (two at club and one at pro). Or we want to play 2
v 2 where Tyler and I each have a pro computer partner." A team may hold people,
computers or both, up to six together, each computer at its own level:

```
teams: {
  A: { name: "Birch Batons", players: [{ name: "Mighty Maple", key: "m1" },
                                       { cpu: true, level: "pro" }] },
  B: { players: [{ cpu: true, level: "club" }, { cpu: true, level: "club" },
                 { cpu: true, level: "pro", name: "Proud Plum", key: "cpu:3" }] },
}
```

- **The entry.** `cpu: true` (exactly `true`) makes the player a computer. `level`:
  `"beginner"`, `"club"` or `"pro"`; absent, the match's `computer` level (club when
  none). `"kid"`, or any other value, is refused: `newMatch` fails with an error that says
  so. `name`: a
  generated name, a bot name ("Club Bot": the pitch's lineup names a seat so;
  docs/NAMES.md section 15), or absent; an absent name is made by core/namegen from the
  match's seed and the seat (Team A's players 1 to 6, Team B's 7 to 12; `mix(seed, 4,
  seat)`), never one another player of the match has, so every client makes the same
  (kept so for the golden matches' hashes; a client names its computers instead). `key`: as for a
  person (on a pitch, the seat id). A team of one computer player and no team name is
  named for the player. Only computer entries carry `cpu`, so a match without one has the
  same start, snapshot and hashes; the match's `cpu` option still makes every player of
  a side the computer.
- **Who throws.** The team's throwing order (core/order: blocks of batons dealt round the
  team, one inkaster a turn) decides every throw, so a computer partner takes its share of
  the batons. The kubbs: in a team with a computer player the inkaster goes round the team
  turn by turn (`rotateInk`), so the partner takes its share of them too. A team of people
  takes turns too in a match started with `drillTurns: true` (4.1.7; `matchOptions` sets it
  for a team of two or more people); without it, it keeps the turn's first baton thrower; with one, two, three or six players and
  six batons the deal opens every turn with the same player, who so throws every turn's
  kubbs, and a team of people can hand them on with the `thrower` action, which a
  computer cannot take. A person's throw waits for that person; a computer player's is
  chosen by core/autothrow at that player's own level and run through `frame` as a
  computer side's is (`need.cpu`, its think and arm on the dial, the action from
  the client with `control.cpu`). `checkThrow`, a replay's `checkCpu` and `cpuAction`
  treat it as the computer's throw.
- **What the rules give the team.** A team with a person on it decides by its people: it
  raises the kubbs thrown into its half and places a punishment kubb by hand (or by the
  match's Raising option, `auto`: the engine's advice, par), and on a shared pitch any of
  its connected people may (docs/PITCH.md "Who acts"). A team of computers decides itself,
  at its strongest player's level (pro above club above beginner: `match.strongestLevel`,
  raising by `cpu.raising` of that level; punishment kubbs placed by the engine, as for a
  computer side). The `thrower` action is between people only: it refuses
  (`why: "computer"`) while a computer's throw is set up or when it names a computer, so a
  person never takes a computer partner's throw or hands one to it, and a swap between two
  people leaves the computer's batons where the order put them.
- **What a client shows.** `need.setup.thrower` has `cpu: true` and `level` for a computer
  thrower ("Bold Birch · computer · Pro"); the hand-off card (`card.handoff`) has
  `throwerCpu` and `throwerLevel` for a computer opening the turn, `order[i].cpu` and
  `.level`, and `inkasterCpu`. The hand-off card shows whenever the team on turn has a
  person, whoever throws first; the pass card only before a person's throw.
- **The game file.** `[Throw Levels]` names every computer player with its level, in team
  order, Team A's first; people are not listed, except a person on `easy` or
  `hard`, as `<id> easy`; `[Mode]` is `"Vs Computer"` when any
  computer plays, `"Computer vs Computer"` when both teams are computers only, `"Pass and
  Play"` otherwise.
- **One device.** The same lineup plays with no pitch: a person with a computer partner
  against two computers is `newMatch` with those teams and no `cpu`; `setControl` is not
  needed (one client acts for every side and the computer).
- **A host change mid-throw.** A client that held at a computer's release (`control.cpu`
  false) and is given `cpu: true` by `setControl` releases on its next frame, the very
  throw the old host would have made.

**Kid matches** (docs/notes/kid-mode.md). Jamie, 2026-12-09: "remove kid mode from
throwing wood entirely". The engine has one set of rules: `new` with `mode: "kid"` and `newMatch` with `rules` are refused with an
error that says Kid mode was removed; `computer: "kid"` is a level this engine does not
know and throws at club, as any other unknown level (so a setup an older engine wrote
plays); the needs carry no `kid`, the setup, aim and minimap no `kidY`; and a match a 2.1.0
client kept as a Kid match (`opts.rules` or `save.game.rules` `"kid"`) is refused by
`restore`, never played as another. A pitch document an engine from 0.15 to 1.13 set to
Kid still reads and starts as club (docs/PITCH.md "Differences", 13).

#### Timed hand

4.0.16 adds `dial.timing` to a local human plan. Freeze that plan at THROW.
Use event times in seconds. At POWER the raw `back` is `descent * (power - start)`.
At RELEASE the raw `stop` is `sweep * (release - power) - back`. Rates are degrees
per second. Draw `powerLo..powerHi` on the backstroke and `releaseLo..releaseHi`
on the forward stroke. Use the explicit centers `back` and `stop` for a guided
demonstration because bands can be clipped.

Send a single frame with `hand = { back, stop }` instead of touch samples. A
backswing below `dial.deadDeg` or at least 175 degrees, or a stop outside 1..180,
lets down. Cancel locally if no press comes. The session converts the two angles
once into a timed stroke. Easy, Standard and Hard get 2, 1.5 and 1 times the
Standard windows at the same range. Widening stops at 14 degrees for power and
28 for release, preserving wider native windows. Hard maps its Standard window
onto the recorded meter, preserving degrees past the edge. Action checks and
replay see only the measured stroke.

Practice accepts `lesson = "field"` in `new` for a single kubb at (1, 4.25).
From 4.0.18 each new field lesson starts at ARC 40°. Reset stands the kubb
back up. Any pauses in the lesson belong to the host.

In Kubb (since 4.1) and the four preview games (since 4.0.18), a computer
uses the same `core/hand` to time
and measure its throw. The level sets the spread of two independent timing
errors, in milliseconds. Beginner plays Easy (100 POWER, 90 RELEASE),
Club Standard (50, 32), Pro Hard (24, 17). Both races require Standard for
all three. A failed attempt spends time and keeps the same aim. Raw times
are local to the computer. The recorded action carries the measured stroke
as before. A human throw gets no random error.

#### The controls

`aim.controls` describes each slider. Read `min`, `max`, `default`, `value`,
`tick` (fine movement), `step` (one press), `unit` and `scope` on each view.
ARC also supplies `set` and `knee`. A baton has TILT and a Kubb has SPIN.

| Control | Range | Default | Tick | Step | Effect |
| --- | --- | --- | --- | --- | --- |
| `arc` | current `min` to 165 clock degrees | `plan.arcFor` for a baton, 135 for a drill | 5 | 15 | Sets the planned elevation |
| `tilt` | −20 to 20 degrees | 0 | 1 | 5 | Tips the baton's rotation plane |
| `spin` | −3 to 3 marks | 0 | 0.25 | 1 | Sets the drill's signed rotation about its long axis |

**ARC.** The slider uses clock degrees. `arc.value` matches `aim.plan.release`.
Read `aim.plan.loft` for the launch elevation. The baton default depends on
distance. The hand stays low through 2 m and a short blast leaves level
without rotation through 1.1 m. Moving the stance or target recomputes
`arc.min` with `plan.arcFloor` and the timed backswing limit. Do not infer
the floor from a fixed distance table. `setArc` clamps to the current range.
If moving the target raises the floor above a kept setting, the plan shows
the floor until the kept value becomes possible again. `stepArc` steps from
the displayed value. Redraw the trajectory and power band from the new plan.

**SPIN.** Keep fractional values through release. Read `spin.launchRad` for
the signed launch rate in rad/s. Positive spin is clockwise from behind.
`baseRad` is zero, `firstRad` is 25 and `radPerTap` is 22 for each additional
mark. Interpolate continuously from zero through ±25, ±47 and ±69. For
example, +0.5 gives +12.5 rad/s and −1.5 gives −36 rad/s. Zero adds no
spiral. Contact can start a piece turning after release. The
drill marker is where the kubb first touches the ground (3.3.0; Jamie, 2026-12-20: "The
user should only know where the Kubb is going to impact the ground"): a person's drill is
aimed straight at it, and where it runs on and rolls after is the throw's to show. A drill's
circle may be as near as `drill.tune.landNear` (1.0 m) and is offered where a clean drill
rests at home. A 3.2 engine's marker is the [estimated rest](PIECES.md#measuring-the-drill-marker)
for a clean throw. Spin, the landing and contact with other pieces affect the result.
Replay uses the recorded launch numbers directly.

**Turn and throw settings** (Jamie, 2026-11-20). The arc and a baton's tilt are throw
settings: every throw starts from the plan's own arc and no tilt. A kubb's spin is a turn
setting, "Keep between throws": the spin a person threw a kubb with is where the same
side's next kubb in the same inkast turn starts (rethrows included), as the circle is
kept; a side's batons, the other side's turn and a new match start from none. It is taken
from the action's `plan.spin` and kept in the snapshot's aim memory (`keptSpin`, absent
when none), so every client and a restore start the next kubb from the same value, and
`aim.plan.spin` shows it. `freshPlan` puts this throw's spin back to none. In practice
with KUBBS on the spin stays from throw to throw until `reset()` or `setDrill`.

**The king out of the line** (the iPhone QA of 2026-12-02 found a first-time player
who only swung with the aim offered lose on the second baton of the match, "KING TOO EARLY":
the kubb thrown in went onto the middle just behind the king and the next baton's target was
that kubb, straight through the king). A baton thrown at a field kubb is never lined up
through the king when another line exists, and kubbs are thrown in to one side of the king's
line, as players do. Only the aim offered to a person in a match is guarded (the session's
`ts.kingGuard`): the computer chooses its own aim, the throw to go aims at the king,
practice is not guarded, and a circle or stance a person sets is never moved.

- **The king's reach** (`throw.kingReach()`, 0.245 m): the king's half width (0.045), a
  baton's half length (0.15: a tilted or turning baton sweeps that far either side of its
  line) and `throw.tune.kingMargin` (0.05). A line "meets the king" when the segment from the
  stance to the circle passes nearer the king's centre than that, in plan view. Only a field
  kubb's line is held to it: a base kubb's high arc passes over the king.
- **The kubbs thrown in.** A person's circle starts `kingReach + inkastSpread` (0.495 m) to
  one side of the middle, `markerStartY` (5.5 m) out: a baton from straight behind
  a kubb resting there misses the king's reach even when the kubb rests `inkastSpread` (0.25
  m, the 90th percentile of how far across its circle a person's kubb comes to rest at the
  middle of the power band) across from the circle. The side: that of the field kubbs already
  standing in that half, so the group grows; else the side farther from the scene's obstacles
  (Mars's rocks); else the right. The circle is kept for the side's kubbs of the turn, so
  they group.
- **The baton's target.** A new throw's circle starts on the nearest target whose line can
  keep the king out of it: from the stance as walked when it is set, else from some spot on
  the line. Only when no field kubb can is it the nearest, and then
  `need.setup.kingInLine` is true.
- **The baseline from one end** (3.3.3). A person's baton at the baseline's kubbs in a match
  is offered them from one end across, as players take them, not the nearest first (the middle
  one, from the middle of the line).
  - The first baton of a turn at the baseline, whether it opens the turn or follows the last
    field kubb, starts on the leftmost or the rightmost standing kubb. Which is one flip a
    turn, `mix(seed, 22, turn)`, so every client watching offers the same, and it holds for the
    turn, whoever on the team throws.
  - After a hit, the next standing kubb the same way. After a miss, the same kubb (and a circle
    moved by hand stays where it was put, as ever). When another kubb than the one aimed at
    fell, the circle stays too.
  - A player may put the circle on any kubb. The order goes on from there the same way, and
    past the last kubb it comes back for the nearest one left.
  - A circle moved by hand within `throw.tune.besideMax` (0.5 m) across of a kubb still
    standing is on that kubb; after a hit any other moves on.
  - The stance is as it was: straight behind the circle until walked, then where it was walked
    to. A base kubb's line is not held to the king's reach (above).
  - A lane of Kubb 99 keeps no batons on its sheet (4.0.11): there the last throw's circle says
    the baseline was thrown at, and no standing kubb at that circle says one fell.
  - Practice, drills, the computer's throws and the throw to go have no order.
  - It is an offer only (`ts.lineOrder`, from the seed and the score sheet): nothing of it is
    in the snapshot or the hash, which hold the target of a throw made, from its action. So a
    client on an earlier 3.3 plays the same match with its own offer.
    `throw.tune.endFirst` false gives the earlier offer, for measuring.
- **Fallen wood on a retry** (3.2.0). On the next human baton of the same
  turn, `aim.marker.blocker` may give `{ id, x, y, z }` in the current view.
  The previous legal miss hit this already fallen kubb first. The marker
  uses the new resting position and follows changes of aim, stance and arc.
  The check compares the projected width with the line from hand to marker,
  and the drawn height there with the box top plus half a baton. It is a
  conservative reminder. It cannot predict the player's swing or the next
  contact. It changes no action, stance, validator or score. Restoring a
  snapshot clears this transient cue. Replaying the action derives it anew.
- **The stance not set** (`throw.autoStance`): straight behind the circle (`plan.stance`),
  unless that lines the king up with a field kubb the circle is on; then the nearest
  spot along the line that keeps the king out of the line (scanned a centimetre at a time,
  toward the target's side of the king first). Since 3.2.0, on an advantage line
  short of midfield, check this spot for overlap of the ordinary untilted release
  with an upright field kubb on the throwing side. Also check the ground line to
  the marker against either centre stake, allowing one baton radius plus 5 mm
  clearance from the post. If obstructed, try a single 50 cm step toward centre.
  Use it only if it clears those obstacles and the king. The [development
  hand](PIECES.md#play-the-development-build) also checks the descending
  tail and tries a 50 cm step outwards if needed. When both steps leave
  the king in the way, it can take a clear step that increases an already
  unsafe king gap. The warning stays on. A player's chosen arc,
  tilt and actual swing can still produce contact. It is still a stance not set
  (`aim.thrower.set` false; the action's `stance.set` false): it follows the circle, and
  the team's next baton does not keep it. The live check (`check.throw`) takes a stance not
  set at either spot.
- **The warning.** `aim.kingInLine` is true while the line as aimed now meets the king on
  its way to a field kubb: after a stance walked or a circle moved onto such a line, or when
  no line could be offered clear of it. A client shows "the king is in the way" while it is
  true. Absent otherwise.

`lua5.4 tools/kingtrap.lua [--seeds 20] [--off]` plays the scripted new player
(docs/notes/throw.md "The king out of the line (1.13.0)"); `--off` (`throw.tune.kingAware`
false) measures the aim offered without the guard.

### The score sheet and replays

`sheet()` is `{ text, name, shown, done }` for a match (`{}` in practice): `text` the game
file in Planet Kubb Notation 2 as it stands (its position lines included), `shown` the
lines a screen shows: every line of `text` but the position lines under the turns (those
that start `@`, `~`, `^` or `*` and a half, `core/gamefile.isPosition`), in order.

A finished match played again (`session/replay.lua`): `replayLoad({ setup, h0, log })`
(`setup` the match's options, or `start` its first snapshot; `log` `[{ a, h }]`, each
action and the hash after it; at most `replay.MAX_ACTIONS`, 10,000, the most
any host keeps, or it is refused before anything is set out, and a replay that reaches
turn `replay.MAX_TURNS` + 1, 2,001, stops there as at its end, `differs` and `refusedAt`
set) sets it out again; `replayStep()`, `replayBack()` (the start
of the previous turn), `replayRewind()`, `replayInfo()` and `replayEnd()`. Every result
carries `replay: { i, total, turn, thrown, throws, differs, done, over, refusedAt, ... }`.
While a replay is loaded every action from outside is refused; `new` or `restore` ends it.
A replay that names the engine its match was played on (`engine`, the major.minor
`pitch.replayOf` writes) is refused before anything is set out when that is not this
engine's (as a snapshot of another engine's match is: docs/VERSIONING.md
"Playing together"); one that names none is played.

The replay also offers:

- `replayStep()` also returns `standing: { before, after }`, the kubbs standing either
  side of the action: `{ king, A: { field, base }, B: { field, base } }` (`king` true
  while it stands). One action's `after` is the next one's `before`.
- `replayFinish()` plays every action left without recordings and returns the info.
  `refusedAt` is the 0-based index of the first action the match refused (then
  `differs` is true), `over` that the match has ended.
- `replayLoad` takes three options for a server (below, "What a server can prove"):
  `checkCpu: true` makes each of the computer's throws again and sets `forged`,
  `forgedAt` (0-based) and `forgedWhy` at the first that is not the same, or the first
  action on the computer's turn that is not its throw; `checkThrows: true` holds each
  person's throw to `checkThrow` and sets `outOfBounds`, `outOfBoundsAt` and
  `outOfBoundsWhy`; `document: true` (or `{ ids: { A: [...], B: [...] }, host }`) builds
  the pitch document with its full match (docs/PITCH.md "The full match"). `cpuChecked` and `throwsChecked` count what
  was checked.
- `replayDocument()` returns `{ document, h0, hashes }` once the replay is finished:
  the pitch document with its full match (docs/PITCH.md "The full match") with the teams joined, the options
  set, START with the first snapshot and every action committed with the snapshot and
  hash after it, `over` on the last; `hashes[i]` is the hash after action i. It refuses
  a replay not played to its end, one with a refused action, and a match of the
  computer against itself. Member ids are each player's `key`, else the side and number
  (`"A1"`); `match.engine` is this engine's major.minor.
- `checkThrow(action)` returns `{ ok, why, computer, levels, level, atLevel }`: could
  `action` be the next throw of the match as it stands now (`levels` the player levels
  that fit it: a person's throw is on one meter, so one that fits lists every
  level and `atLevel` is true).
- `checkStart({ start })` returns `{ ok, why }`: is `start` a match's first snapshot,
  exactly what `newMatch` makes from the options inside it?
- `renameStart({ start, names: { A: "Ann" }, log? })` returns `{ start, ids, log? }`: the same first
  snapshot with that side's names changed and nothing else. A string names the team
  and, on a one-player side, its player; `{ name, players: ["..", ..] }` names a team of
  more (one name each). Player keys stay. The names are in the snapshot, so every hash
  from `h0` on differs; the throws, rulings (save their words) and pieces do not.
  Players' ids come from their names, and a `thrower` action names a player by id (a
  solo side can carry one too, naming its only player), so the old log stops at the
  first one. `ids` maps each old id to its new one; pass the log and `log` comes back
  with every thrower action's id mapped (the hashes dropped): replay the renamed start
  with that log.

#### What a server can prove

A shared match against the computer arrives as its first snapshot (or setup) and its
log. A server (a highlight reel) can replay it in the engine and check this much:

- **The computer's throws are its own.** The computer's choice uses only the setup, the
  seed and the throw count (`autothrow.choose` on `rng(mix(seed, 1, throws))`), so
  `checkCpu` makes each one again from the snapshot before it and compares every field
  exactly (the host's `at` aside). A changed speed, aim or verdict, or a person's throw
  put in its turn, is `forged` at that action.
- **Every action is legal in order.** A refused action (out of step, a wrong side, a
  bad spot) stops the replay: `refusedAt`. The result (rulings, the winner, the game
  file) is what the engine makes of the log, never what the sender says.
- **A person's launch fits a possible swing.** The action preserves the
  backswing and stop, with cant on eligible touch strokes. It omits the
  full input trace. `checkThrow` in `session/check.lua` checks the stance,
  target and swing bounds, solves the declared plan again on that person's
  meter and tests whether a swing could produce the launch and verdicts.
  A planless action searches possible releases.
  - In 3.2 the loft must match the plan. Timing sets the release verdict
    and lateral pull. The checker accounts for measured cant and shake
    when testing tilt, steadiness and swivel. A human release has no
    random error draw.
  - The speed and power verdict must admit the same flick. For the arm
    release, check the planned tip and `plan.launchRate(sol, L.speed)`.
    That function applies the wrist rate, forward limit and `armShare`.
    A locked grip can give zero turn even on an overpowered throw.
  - A person's drill has `scatter = 0`. Its nose, spin and wobble must
    agree with `drill.body`, including the mapping at neutral SPIN.

What it cannot prove:

- **That a person threw it.** Any throw inside the bounds passes, whoever (or whatever)
  made it. A program can choose good throws inside them.
- **That the speed was likely.** A legal combination of aim, power and
  release may be unusual. The checker tests whether the inputs are possible.

- **The match before the start.** `checkStart` proves the start is a fresh match made
  from its own options, but the options (names, seed, levels) are whatever the sender
  chose.
- **A match against a person.** Neither side's throws can be made again.

A drilled kubb's nose goes by the loft the kubb leaves at (`drill.noseFor`), which the check holds, so a forged nose is refused at
every release (`a drill released very early or at the sky end takes no forged noseDown`,
`tests/lua/session/test_check.lua`).

### Names

Generated player and team names (docs/NAMES.md):
`kubbCall("names.<name>", argsJson)`, dispatched like `pitch.<name>`. Like the pitch's
calls they need no `useTune`, `new` or match. Results are plain objects; an argument that
is wrong (a kind that is not `"player"` or `"team"`, a shape the kind does not have, a
slot out of range, a seed that is not a whole number) is `{"error": "names.<call>: ..."}`
as for every session call. A name that cannot be made is not an error: its `text` is
`null`.

**parts** is `{ shape, words: [word, ...] }`: the shape's id (`"adj"` for a player;
`"adj"`, `"the"` or `"wood"` for a team: `names.words().shapes`) and one word per slot, in
order. **slot** is 0-based, an index into `words`. A name is always kept and sent as its
text; parts are for a picker.

| Call            | Arguments                    | Returns                                                                                                                                                                                                                                                       |
| --------------- | ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `names.roll`    | `{ kind, seed, keep? }`      | `{ text, parts }`: a name drawn from `seed` (any whole number; the client's own random draw) through the engine's seeded stream (`plan.rng`), so the same seed gives the same name on every client. `keep`: the locked slots, `{ shape, words: [word \| null, ...] }`; a lock keeps the shape, and `{ shape }` alone picks the shape and draws every word. A kept word not in its slot's list (taken out for safety, or a typo) is drawn again. `text` and `parts` null when the kept words make no name. |
| `names.step`    | `{ kind, parts, slot, dir? }` | `{ text, parts, moved }`: the next word in `slot` (`dir` 1, the default, or -1) that makes a name with the other words, round the list: a picker's arrows, the crank. `moved` false, the parts as they came, when no other word fits. `parts` needs every word. |
| `names.choices` | `{ kind, parts, slot }`      | `{ words }`: every word `slot` can take with the other words as they are, in `step`'s order: what a wheel or a list offers. The other slots need their words.                                                                                                  |
| `names.make`    | `{ kind, parts }`            | `{ text, why }`: the text, or `text` null and `why`: `"word"` (missing, or not in its slot's list), `"long"`, `"never"` or `"repeat"` (a word that begins with the one before it).                                                                             |
| `names.valid`   | `{ kind, text }`             | `{ ok, parts, default, bot }`: `ok` and `parts` when `text` is a generated name of `kind` (exact: one space, the words' capitals); `default` when it is one of the engine's own names for no name (`defaults` below). A boundary takes `ok` or `default`; a client asking whether its own kept name still stands reads `ok`. `bot`: `text` is a bot name ("Club Bot", `names.botRules`), which a boundary takes only where the name belongs to a computer; `ok` stays false for it. |
| `names.words`   | `{}`                         | `{ version, rules, max, lists, shapes, never, defaults, hash }`: everything a check outside Lua needs to give `valid`'s answer (below).                                                                                                                       |
| `names.all`     | `{ kind }`                   | `{ names }`: every name of the kind, sorted (about 160 KB for teams): to measure the widest name in a client's own font, once or at build time.                                                                                                                |
| `names.extend`  | `{ words }`                  | `{ ok, why, served, version, hash, added }`: feature `"servedNames"`. `words` is a newer release's `names.words`, its JSON text or the object, as the web serves it; checked strictly (below), then `valid`, `make` and `check` (and the strict `restore` and `replayLoad`) also take names made from its added words. Generation does not change. `ok` false and `why` when the words fail: nothing changes. `{ words: null }` or `{}` goes back to the bundled words. `version` and `hash` are of the words the checks now use, `served` whether they are a host's, `added` the counts `{ adjectives, woods, teams, never }`. |
| `names.parts`   | `{ kind, text \| parts }`    | `{ text, parts, reels }`: feature `"nameReels"`. A name as the builder's reels: the shape's literal first (`"The"`, its `list` and `slot` null: it is not spun by itself), then a reel per slot, `{ word, list, slot, themes, classic }`: `themes` the ids of the themes the word is in, `classic` whether it is a classic word (below, "Themes"). All null when it is not a name. |
| `names.spin`    | `{ kind, seed, parts?, lock?, theme?, surprise? }` | `{ text, parts, reels, spun }`: a turn of the reels, from the whole lists (classic and themed words), drawn from `seed` as `roll` is. `parts` is the name the reels show now: its shape is kept and each slot not in `lock` (0-based slots) gets another word where one fits. Spin all: `lock` empty. Spin one: lock the others. `theme`: a theme's id; the open slots draw that theme's words where it has one that fits. `surprise`: a whole new name of any shape, nothing held (also what no `parts` gives). `spun`: the slots whose word changed. A held word that is not a word of its list is drawn again. Every result passes `valid` and `max`. All null and `spun` empty when the held words leave no name. A theme the engine does not have, or a lock without `parts`, is an error. |
| `names.themes`  | `{}`                         | `{ version, themes }`. `themes` is `[{ id, name, lists: { adjectives, woods, teams } }]`, in order, each list present (empty where the theme has none). |
| `names.bot`     | `{ pitch, match, seat }`     | `{ name, parts, king }`: a house pitch's bot: a player name from the whole lists and a king, one of the nine scenes' ids, from the pitch's code (a string), the match's number (0 or more) and the seat (1 to 99, or its id `"cpu:n"`), with no seed, so every client and the replay agree. No two seats of a match share a name, no bot has the name of a bot in the match before or after, and a seat's king changes every match. |
| `names.fallback` | `{ kind, text, scene? }`    | `{ text, changed, typed }`: the name in classic words alone: each themed word is put in place by a classic word of its list, the same on every client. For a pitch shared with an engine that has only the classic words (1.13.10, the App Store's 2.0) (docs/NAMES.md "Older clients"). `changed` false and the same text for a classic name; `text` null when `text` is not a name of `kind`. A typed player name (`names.typed`) gives a classic player name from the text's FNV-1a, and kind `pitch` gives a typed pitch name a made pitch name of `scene` (any scene's when none), a made or house pitch name as it is; `typed` true for those (docs/NAMES.md section 13). |
| `names.typed`    | `{ kind, text }`            | `{ ok, text, why, generated }`. `kind` is `player` or `pitch`. `text` the clean form (white space made one space and trimmed, curly apostrophes and dashes plain; null when not UTF-8 text), `ok` and `why` (a code of `names.typedRules`' `why`, null when ok) its check, `generated` whether it is a name the engine makes of the kind. The shape alone: the api judges the words (docs/NAMES.md section 13). |
| `names.typedRules` | `{}`                      | The rules `names.typed` holds a name to, as data, for a port outside Lua: `{ rules, kinds, min, max, maxDigits, letters, digits, punctuation, fold, botWords, staffWords, gameRuns, linkRuns, why, house, never, defaults }` (ranges as `[low, high]` code points, `fold` as `[from, to]`). |
| `names.tag`      | `{ text }`                  | `{ ok, tag }`: a player's, pitch's or game's tag checked: "#" and 8 characters of `names.tagRules`' alphabet, given with or without the "#" and in any case; `tag` its one form ("#" and capitals), null when `text` is not a tag. The api makes tags and keeps them unique; the engine never makes one (docs/NAMES.md section 14). |
| `names.tagRules` | `{}`                        | `{ prefix, alphabet, length }`: `"#"`, `"23456789ABCDEFGHJKMNPQRSTVWXYZ"` and 8, for a check or a maker outside Lua. |
| `names.botName`  | `{ level, n? }`             | `{ name }`: feature `"botNames"`. A computer player's name: "Beginner Bot", "Club Bot" or "Pro Bot", and from the second of a level on a side numbered (`n` 2 to 6: "Club Bot 2"); `n` 1, the default, has no number. An error for another level or `n`. The pitch's `lineup` names its seats so itself; a client calls this for a computer it names (the solo card's side) (docs/NAMES.md section 15). |
| `names.botRules` | `{}`                        | `{ word, levels: [{ level, word }], max, names }`: `"Bot"`, the three levels and their words, 6, and every bot name, for a check outside Lua (the pitch server's START check). |

`names.step` and `names.choices` take `whole: true` to step through and offer the themes'
words too, after the classic words; without it they offer the classic words. `names.roll`
draws the classic words alone, as every seeded name in a match does (a computer player's,
the Tournament's neighbours'), so the themes move no golden hash.

`names.words`:

- `lists`: `{ adjectives, woods, teams }`, each word once, letters only, capitalised: the
  whole lists, classic and themed words (the themes themselves are `names.themes`, so
  the served format stays the one `names.extend` takes).
- `shapes`: `{ player: [...], team: [...] }`, each `{ id, prefix, slots }`: `prefix` a
  literal first word (`"The"`) or null, `slots` the list each slot draws from.
- `max`: `{ player, team }`, the longest name in characters (16).
- `never`: whole names that are never names, though each word is fine.
- `defaults`: `"Computer"`, `"Team A"`, `"Team B"`, `"Player 1"` to `"Player 6"`: what the
  engine and the pitch write when there is no name (a computer side, a side with no name,
  a member with none). Not generated, never typed.
- `version`: `namewords.version`, up with any change to a list. `rules`: up with any
  change to how a name is checked beyond its words.
- `hash`: FNV-1a 32 (8 hex digits) of the canonical JSON of every other field (keys
  sorted at every level, no spaces: the engine's encoder, or `JSON.stringify` with sorted
  keys). Two ends that hold the same `hash` check names the same way.

A name is valid for a kind when it is a string of at most `max[kind]` characters, its
words split on single spaces (no empty word), it is not in `never`, no word begins with
the word before it (ignoring case), and it matches one of the kind's shapes: the
`prefix` when there is one, then one word from each slot's list. `tests/node/names.test.mjs`
holds that check in JavaScript, made from `names.words` alone, and proves it agrees with
`names.valid` on every name and on thousands of near misses.

A team's name on a side of one player is that player's name (the pitch's `matchOptions`
and `renameStart` do this), so a boundary checking a team takes a player name there too.

Worked examples (each line is `kubbCall(name, args)` and its result):

```
names.roll    {"kind":"player","seed":42}
           -> {"parts":{"shape":"adj","words":["Midsummer","Myrtle"]},"text":"Midsummer Myrtle"}
names.roll    {"kind":"team","seed":7,"keep":{"shape":"adj","words":[null,"Lumberjacks"]}}
           -> {"parts":{"shape":"adj","words":["Epic","Lumberjacks"]},"text":"Epic Lumberjacks"}
names.step    {"kind":"player","parts":{"shape":"adj","words":["Mighty","Maple"]},"slot":1}
           -> {"moved":true,"parts":{"shape":"adj","words":["Mighty","Myrtle"]},"text":"Mighty Myrtle"}
names.choices {"kind":"player","parts":{"shape":"adj","words":["Magnificent","Maple"]},"slot":1}
           -> {"words":["Ash","Elm","Fir","Oak","Pear","Pine","Plum","Teak"]}
names.make    {"kind":"player","parts":{"shape":"adj","words":["Salty","Walnut"]}}
           -> {"text":null,"why":"never"}
names.valid   {"kind":"team","text":"Birch Batons"}
           -> {"default":false,"ok":true,"parts":{"shape":"wood","words":["Birch","Batons"]}}
names.valid   {"kind":"player","text":"Computer"}
           -> {"default":true,"ok":false,"parts":null}
```

What a client does with them:

- **First run**: `names.roll` with a seed of its own, keep the `text`.
- **On opening**: `names.valid` on the kept text; when `ok` is false (a word taken out for
  safety), `names.roll` with the still-good words in `keep` (a kept word no longer in its
  list is drawn again), or with none.
- **The name row**: Shuffle is `names.roll` with a new seed and the locked words in
  `keep`; each word's arrows are `names.step`; a wheel or list offers `names.choices`.
  Changing a team's shape is `names.roll` with `keep: { shape }` (and any word that has a
  slot of the same list in the new shape). Show `text`; store `text`.
- **Layout**: measure every name from `names.all` in the client's own font once (a test or
  a build step) and size the row for the widest. The longest in characters is not the
  widest in a proportional font, so the engine gives the whole list, not one name.
- **Boundaries**: `names.valid` (or the JavaScript check from `names.words` where no Lua
  runs) for a single name that arrives from outside; `names.check` (below) for a whole
  match, replay or pitch document: docs/NAMES.md section 6.
- **Words from the host**: at start, fetch the web's served words (the
  newest release's `names.words`) and pass them to `names.extend`, once per Lua state and
  again when they change; then a match from a client on a newer patch, with words this
  build lacks, passes the checks above. A fetch that fails, or words that fail, leave the
  bundled words: carry on. Show nothing to the player either way.

`names.extend`'s checks (docs/NAMES.md "Words from the host"): exactly `names.words`'
fields; the same `rules`, `max`, `shapes` and `defaults` as this engine's; `version` a whole
number no lower than this engine's; every bundled word in its own list and every bundled
`never` name kept; each list's words strings, each once; an added word one capitalised word
of ASCII letters, no longer than the longest name, in one list only; a `never` name
capitalised words of letters with single spaces, no longer than the longest name (one that
holds no added word is dropped, so a host cannot take away a bundled name); at most 1,000
added words and 1,000 added `never` names; text at most 256 KB; and `hash` the FNV-1a of the
canonical JSON of the other fields, as `names.words`' is. Only the checks widen: `roll`,
`step`, `choices` and `all` draw from the bundled lists alone, and `names.words` still
returns the bundled words.

#### A match from outside: `names.check` and the strict doors

A snapshot holds each name twice (`opts.teams` and `save.game.teams`),
makes ids from them and writes them into rulings and the score sheet; `restore` builds
the match from `save`. A client should not have to know which of those reach the screen,
so it asks the engine:

| Call | Arguments | Returns |
| ---- | --------- | ------- |
| `names.check` | exactly one of `{ snap }` (a snapshot, its text or the decoded object), `{ replay }` (a replay or kept match: `setup` or `start`, and `snap`, `players`, `log` when it has them) or `{ document, members? }` (a pitch's document, docs/PITCH.md, and the pitch's members `[{ id, me }]`) | `{ what, allowed, names, ids, lines, refused, mismatches }` |

- `what`: `"snapshot"`, `"replay"` or `"document"`.
- `names`: every name, `{ text, from, kind, as?, ok, default }`. `from` is where it is, a
  path with JSON indices from 0 (`save.game.teams.A.players[0].name`; a replay's are
  under `setup.`, `start.`, `snap.`, `players.`; a document's under `teamNames.`,
  `match.`, `members[i].me.name`). `kind` is `"team"` or `"player"`; `ok` and `default`
  are `names.valid`'s. A team on a side of one player passes as that player's name too,
  and then `as` is `"player"`. A replay's setup is read as `newMatch` reads it, so a
  name it leaves out is reported as the default the match would show.
- `ids`: each player's id in `save.game.teams`, `{ text, from, name, ok }`: `ok` when it
  is the id the engine makes from the names (`notation.assignIds`). The score sheet
  writes ids.
- `lines`: the sentences a snapshot carries, `{ text, from, kind, ok }`: the ruling line
  (`save.text`: the engine's words, a team name only where the engine puts one), how it
  ended (`save.game.how`), the sheet's notes and the mode.
- `refused`: everything that does not pass, `{ text, from, kind, why }`: a name that is
  neither generated nor a default, an id not made from its name, a line not in the
  engine's words, and any other string that is not what the engine writes in that place
  (a side, a phase, a kubb id, a player id, a baton token, a level, a kubb set...),
  including a string where the engine writes none (a number turned to text, a field it
  never has, a map key). Every string in a snapshot is looked at, at every depth, so
  nothing a restored match shows (the rail, the teams, the thrower, the cards, the
  score sheet and its file name, the winner card, the ruling line) comes from a field
  the check skipped. A document's own fields other than `teamNames` and `match` are
  the client's and are not read.
- `mismatches`: `{ from, other, text, otherText }` where two copies disagree (a name in
  `save.game.teams` and `opts.teams`, the number of players, `save.mode` and the mode
  the options make). An honest snapshot never has one: it is a sign of forgery.
- `allowed`: nothing refused and nothing mismatched.
- `place` (and a mismatch's `otherPlace`), on every refusal and mismatch: a forged
  snapshot chooses its own keys, so `from` can carry submitted text. `place` is the same
  path with each component the engine does not itself name replaced by `?`. Show
  `place`, never `from` or `text`; the strict doors' errors use it too.

Something that is not a snapshot (or a replay, or a document) is not an error: `allowed`
is false and `refused` says why. Two of `snap`, `replay` and `document`, or none, is an
error. `names.check` makes, restores and changes nothing (no session is needed), and
never alters what it is given. Its `text` fields are what was sent: a client must not
show them.

The strict doors refuse a match before anything changes, with an error that names the
places (`restore: names not allowed: save.game.teams.A.name, ...`) and never the text:

- `restore` takes the snapshot text, as always, or `{ snap, names: "check" }`
  (`snap` the text or object; a snapshot has `v`, the wrapper does not). With
  `names: "check"` a snapshot `names.check` does not allow is refused; without it (the
  text alone, or a wrapper with no `names`) it restores without the names check. Lua:
  `session.restore(text, control, { names = "check" })`. A `restore` that
  fails leaves the session and a loaded replay as they were.
- `replayLoad({ ..., names: "check" })`: the same for a replay (its setup or start, and
  its `snap`, `players` and `log` when given). Lua: `replay.new { ..., names = "check" }`.

Use the strict doors for anything someone else sent (a pitch's snapshot on entering and
on every resync, a kept replay, a share's start) and the plain ones for the device's own
kept match, which may hold typed names from before generated names and is shown only to
its owner. Neither changes a hash.

A player's name may be one a person typed (docs/NAMES.md section 13): a name in
the shape `names.typed` allows passes wherever a player's name is checked, and the report
marks it `"typed": true`. A team of several and a bot's seat stay generated. The example's
`!` is a character no typed name holds.

```
names.check {"snap": "<an honest snapshot>"}
  -> {"allowed":true,"what":"snapshot","refused":[],"mismatches":[],
      "names":[{"from":"opts.teams.A.name","kind":"team","text":"Wobbly Towers","ok":true,"default":false},
               ...,
               {"from":"save.game.teams.B.name","kind":"team","as":"player","text":"Jolly Juniper","ok":true,"default":false}],
      "ids":[{"from":"save.game.teams.A.players[0].id","name":"Mighty Maple","text":"mighty_maple","ok":true}, ...],
      "lines":[{"from":"save.mode","kind":"mode","text":"Computer vs Computer","ok":true},
               {"from":"save.text","kind":"ruling","text":"field kubb down","ok":true}]}
names.check {"snap": "<the same, save.game.teams.A forged>"}
  -> {"allowed":false,
      "refused":[{"from":"save.game.teams.A.name","kind":"team","text":"Anything Typed!","why":"not a generated name"},
                 {"from":"save.game.teams.A.players[0].name","kind":"player","text":"Typed Too!","why":"not a generated name"},
                 {"from":"save.game.teams.A.players[0].id","kind":"id","text":"mighty_maple","why":"not the id the engine makes from the name"}],
      "mismatches":[{"from":"save.game.teams.A.name","other":"opts.teams.A.name","text":"Anything Typed!","otherText":"Wobbly Towers"},
                    {"from":"save.game.teams.A.players[0].name","other":"opts.teams.A.players[0].name","text":"Typed Too!","otherText":"Mighty Maple"}], ...}
restore {"snap": "<that snapshot>", "names": "check"}
  -> {"error":"restore: names not allowed: save.game.teams.A.name, save.game.teams.A.players[0].name, ..."}
```

### Neighbours

Computer-against-computer matches on the pitches around the player's, as
live scenery for the Tournament scene (docs/notes/tournament.md),
`kubbCall("neighbours.<name>", argsJson)`, dispatched like `names.<name>`. They need no
`useTune`, `new` or match, and they never touch the session: run them in a Lua state of
their own (a worker running a second engine on the web, a second `lua_State` on the
iPhone), loaded from the same bundle. One set of neighbours per Lua state. A wrong argument
is `{"error": "neighbours.<call>: ..."}` as for every call.

Each pitch plays whole matches as `tools/physmatch.lua` does: core/match, the computer on
both sides (core/autothrow at each team's level), every throw simulated to rest. The work
runs in slices, so `advance` keeps to the budget it is given. What a pitch shows, and when,
comes from the seed and the clock passed to `advance`, never from the slicing: two hosts
that open the same seed and advance on the same clock get the same events, byte for byte
(on the reference platform; docs/DETERMINISM.md).

**The pitch frame.** Everything a neighbour gives is in its own pitch's frame, Team A's
(core/frame's world frame): Team A's baseline at y = 0, Team B's at y = 8, x across,
metres. `offset` places that frame's origin in the player's pitch's world frame; neighbours
stand parallel to the player's pitch, facing the same way. The session's own items are in
the thrower's view frame, so while the player's pitch is drawn in Team B's frame turn the
whole neighbour field with it: a point `(ox + x, oy + y)` is drawn at
`(-(ox + x), 8 - (oy + y))` and an orientation is half turned about z
(`frame.quat("B", ...)`); one parent node turned 180 degrees about the player's pitch
centre (0, 4) does it for everything.

| Call | Arguments | Returns |
| --- | --- | --- |
| `neighbours.open` | `{ seed, count, scene, surface, set, level \| levels, layout, spacing, thin, now }`, all optional | `{ pitches: [pitch], seed, count, scene, surface, set, frameDt, poseScale, stakes: [{ x, y }], stakeHeight, now }` |
| `neighbours.advance` | `{ now, budgetMs }` or `{ now, steps }` | `{ now, events: [event], used: { ms } \| { steps }, late }` |
| `neighbours.view` | `{ id }`, or `{}` for every pitch | a pitch as it stands now (below), or `{ now, pitches: [...] }` |
| `neighbours.close` | `{}` | `{}` |

`open`:

- `seed`: a whole number (default 1). Every draw (teams, levels, sizes, who throws first,
  the computer's throws, the pace) comes from it, each pitch and match its own stream
  (the session's seed mix, "Determinism" below). The match's own seed is a good
  one when two phones in a shared Tournament match should show the same tournament.
- `count`: 1 to 24 pitches (default 8). `layout`: `"grid"` (default: the ring of 8 round
  the player's pitch in a 3 x 3 grid, then the ring of 16 in a 5 x 5; beside first, then
  ahead and behind, then the corners) or `"row"` (a row either side: -1, +1, -2, +2, ...
  pitches across; not for the thrower's camera, which does not see it). `spacing`: `{ x, y }` between pitch
  origins, default `{ x: 8, y: 12 }` (5 m pitches 3 m apart; 8 m pitches 4 m apart);
  at least 5.5 and 8.5.
- `scene`, `surface`, `set`: as for `new`: the scene (default `"tournament"`)
  decides, holding the surface and the set to those it allows (Tournament: grass and
  `usa`). Any scene works. A pitch's surface is the scene's, and so are its fixtures (the Court's boards stand on each neighbour, never an item); the set is for drawing only.
- `level`: `"beginner"`, `"club"` or `"pro"` for every team; or `levels`: weights to draw
  each team's level from, default `{ beginner: 3, club: 5, pro: 2 }`. Kid is refused.
- `thin`: 1, 2 or 3 (default 2): a recording's poses every `thin / 50` s (`frameDt`).
- `now`: the host's clock at opening, seconds (default 0). Each pitch's first throw comes
  1 to 20 s after it, so the pitches do not start together.

A **pitch** (from `open`, `view`): `{ id, offset: { x, y }, teams, phase, at, items }`,
and while a throw plays `recording`, `side`, `kind`, `from` as in its event. `id` is 1 to
`count`. `teams`: `{ A: { name, level, players }, B: ... }`, `name` a generated team name
(core/namegen, the engine's content policy), `players` 3 to 6. `items`: the pitch at rest,
`[{ id, kind, team, x, y, z, qw, qx, qy, qz, toppled }]` as the session's items, rounded to
the millimetre, without the stakes (`open` gives the six once: the same on every pitch,
`stakeHeight` tall). `phase` and `at`: the last beat shown (below), or `"rest"` once a
throw's recording has played out.

`advance { now, budgetMs | steps }` runs the neighbours forward, once a frame:

- `now`: the host's clock, seconds, never going back. It paces everything: pass the match
  clock that stops when the game pauses, and the neighbours pause with it. A jump of more
  than 30 s between two calls (the app was asleep) moves every pitch's schedule on by the
  jump, so they pick up where they were instead of racing through what they missed.
- `budgetMs`: the most the call may spend, by the host's clock: the host defines a global
  function `__kubbClock()` in the Lua state, returning milliseconds (`performance.now` on
  the web, a monotonic clock on the iPhone), as it defines `__kubbSource`. Without it
  `budgetMs` is refused. The work is cut before every physics step, every decision of the
  computer's (its choice, each raise, each spot of a crowded raise's search), every body
  of a recording and its encoding; a unit starts only if 1.5 times its recent cost is left,
  and the time the answer takes to encode is held back from the budget. The first unit of
  a call always runs, so any budget makes progress.
- `steps`: a count of work in physics steps instead (a choice counts 6, a set-up 5, a
  raise 6, a recording's body 3): never passed, but not a time (a step costs 0.003 to
  0.5 ms). For tests and hosts that count work.
- `used`: what the call spent (`ms` by the host's clock, or `steps`). `late`: how many
  pitches have a throw due that is not yet computed (0 unless the budget is far too small;
  a late throw comes when it is ready, with the time it was due).

An **event** is a beat on one pitch, in time order, each `{ id, phase, at }` (`at`: when
it happens on the host's clock, at or before `now`) with:

| phase | when | carries |
| --- | --- | --- |
| `throw` | a throw leaves the hand at `at` | `side` (`"A"` \| `"B"`), `kind` (`"baton"` \| `"kubb"`), `from: { x, y }` (where the thrower stands), `recording`, `down` (pieces toppled), `king` (true when it felled the king) |
| `aim` | the next thrower steps up (2 s after the last throw came to rest) | `items` only when the pitch changed between throws (a throw put back, a piece settled) |
| `walk` | the turn is over: batons and felled kubbs picked up, the teams change ends | `items`: the pitch for the next turn |
| `raise` | the kubbs thrown in are raised (and a punishment kubb placed) | `items` |
| `over` | the king is down (1 s after the throw came to rest) | `winner`, `how` |
| `setup` | the next match sets out, 40 to 60 s later | `items` (a fresh pitch), `teams` (new teams) |

A neighbour's **recording** is the session's recording cut to what a far pitch needs:

```
{ frameDt, frames, duration, poseScale,
  projectile { id, kind },
  bodies [{ id, kind, team, start, frames, poses, toppleT }],
  hits [{ t, id, strength }], landing { t, strength } }
```

The sounds: `hits` is the first contact on each body something strikes (the
thrown piece or another moving piece; a stake too), in time order, `t` seconds from the
release, `strength` 0 to 1 on the session's own contact scale (an impulse of 2 N s is 1),
so a kubb struck and left standing knocks and a hard hit sounds harder than a graze;
`landing` is the thrown piece's first touch of the ground. Either is left out when there
is none. They are listeners on the same steps, so they change no throw; the recordings
carry them, so the events' pinned hash in `tests/node/neighbours.test.mjs` covers them.
They add 58 bytes a throw on average (190 throws of seed 9,
six pitches: 0.4 hits a throw, most throws being drills into open ground and batons that
touch nothing).

`bodies` holds only the bodies that moved; `poses` 7 integers a frame (`x y z qw qx qy qz`
times `poseScale`, 1000), pose j at time `(start + j) * frameDt`, as in the session's
recording. A body's track ends at its last pose that differs from the one before; after
it the body stays there, before `start` it is where the pitch's items have it, and the
thrown piece (not among the items) starts at frame 0. `frames` is the last frame anything
moves and `duration = frames * frameDt`. `toppleT`: when a piece toppled (seconds from
the release). There are no items, cameras, bursts, slow motion or ruling: the pitch's
items are the last beat's, or the previous recording played to its end. Measured (club
mostly, `thin` 2): 1.7 KB of JSON a throw on average, 4.6 KB at most; `thin` 1 3.1 KB,
`thin` 3 1.2 KB. An `items` list is about 1.3 KB.

What a client keeps for each pitch: its `items`; on an event with `items`, replace them;
on a `throw`, play the recording from `items` (the moved bodies interpolated between their
two poses around `t = now - at`, the quaternion's sign matched, as the iPhone's
`Playback.pieces(at:)` and `playRecording` in `tests/node/neighbours.test.mjs` do) and at
its end keep its last poses as the new `items`. That model equals `view`'s `items` after
every call (the tests prove it). Draw between throws what the phase says: a thrower at
`from` before the next throw, the teams walking on `walk`, kubbs being stood up on `raise`,
a cheer on `over`, teams setting out on `setup`.

### Actions (a match among browsers)

| Call                | Returns                                                 |
| ------------------- | ------------------------------------------------------- |
| `apply(action)`     | `{ ok, recording?, need, why?, label? }`                |
| `checkPunish(x, y, frame?)` | `{ ok, why, label }` without placing. |
| `aimState()`        | This browser's aim, to send while aiming.               |
| `showAim(state)`    | Someone else's aim shown here: `{ aim, camera, dial }`. |

The actions:

- `{ type: "throw", seq, how, launch, stance, target, scripted, swing?, verdicts?, plan?, at? }`:
  what `frame` returned. `seq` is the number of throws before it; a throw out of step is
  an error, never applied. `target.on` is the id of the piece the circle is on, or null.
  For the computer's baton it is the piece `autothrow.choose` aimed at (`a.on`: the
  front kubb of the lane it aims across).
  A person's throw carries `plan`: `{ release, tilt }`
  for a baton, `{ release, spin }` for a kubb, the plan as the thrower set it (degrees,
  degrees, taps). Every client applies `launch`, never `plan`; the kubb's `spin` is what
  the side's next kubb starts from (below), and `checkThrow` holds the throw to it. The
  computer's throws and older actions have none.
  `launch.tip` (on for the club and pro computers and a person's Easy, Standard and Hard meters, off for beginner: `plan.squareFor`; docs/notes/throw.md "The square
  arrival"): with the square arrival on, a baton's launch carries how far (radians) it
  leans forward from upright as the hand lets go, and every client launches it so; a
  launch without it (a beginner computer's)
  leans as the short throw's hand does. The engine sets it in the action it
  makes; a client passes the action through unchanged. It is an added field: an engine
  that does not know it would launch upright, and clients share a match only on the same
  major.minor.
  `swing` is `{ back, stop, cant? }`: the backswing and the stop (degrees), and on
  a person's touch throw with the arm's release `cant`, the swing plane's tilt the stroke
  measured at the release (degrees, + right; the baton's `launch.tilt` carries it beside the
  shake's). Every client applies `launch`, never `swing`; `checkThrow` holds the throw to it.
- `{ type: "raise", kubb, which? }`: any kubb of `need.lying` on its end
  ("Raising in any order", below).
- `{ type: "togo", side, round, ... }`: a baton to go ("The throw to go").
- `{ type: "togoCommit", side, round, commit }` and `{ type: "togoReveal", side, round,
  salt, baton }`: the blind throw to go's commitment and reveal ("The blind
  throw to go").
- `{ type: "togoRetract", side, round }` and `{ type: "togoForfeit", side, round }` (4.0.15): the
  side's commitment taken back, or its throw to go given up ("A lost baton to go").
- `{ type: "raise", choice }`: the index into `need.choices` (leave it out for
  `need.default`, the engine's advice). Raised automatically (the match option
  `raising: "auto"`), a person's kubbs go up by the same advice and the computer's by its
  level (pro `par`, club `apart`, beginner `first`). The session tells the core which sides the computer plays from the match's
  `cpu` option; a client passes nothing new.
- `{ type: "punish", x, y }`: the spot in the defender's view frame. Refused spots come
  back `{ ok: false, why, label }` (label e.g. "TOO NEAR THE KING") and change nothing.
- `{ type: "resign", side, at?, now? }`: waits for that side's own turn (the rules allow it
  only then), as on the Playdate. It ends the match at once, for either side, when a kubb
  waiting to be raised has no end that can stand in bounds: that turn would never come. No
  throw leaves a kubb so; a match saved before the release that fixed it may hold one.
  `side` is `"A"`, `"B"` or absent (the side throwing);
  anything else is refused, `{ ok: false, why: "no such side" }`.
  `now: true` (4.0.15) in a game mode's match ends it at once in every phase, the other side
  winning: during the throw to go, a raise or a penalty kubb, or the other side's turn. Kubb
  ignores `now`. Send it only when every member announces `"resignNow"` in `me.features`: an
  engine without it lets the resignation wait, and its match goes out of step.
- `{ type: "thrower", id }`: who throws next for the side to throw (`need.candidates`).

`at` (optional) is the finish time stamp the game file uses: `{ year, month, day, hour,
min }`, whole numbers, on the start's clock. The match's finish is the last stamp an
applied action carried (a throw, a raise, a punishment kubb, a resignation); with none the
finished file has no End or Duration line and the winner card no `minutes`.

Stamping. A person's and the computer's throw actions are made inside the engine,
so a host stamps them by passing `at` to the call that makes them: `frame({ ..., at })` puts
it on the action that frame makes (and `Session:cpuAction(at)`, the check's own, likewise);
a raise, punish or resign action is the client's, so it carries `at` itself. Every client
applying the action takes the stamp from it, never from its own clock, so all of them
write the same End and Duration, and a snapshot carries the finish. The clock is the
start's: `opts.start` is the starting host's local wall time, and its `utcOffset` (optional:
minutes east of UTC, whole, -900 to 900, the starting host's) says which clock
that is. Any member stamps the time on that clock: its own UTC time plus the start's
`utcOffset`. The field is kept on the start through the snapshot, a restore, a replay
and a pitch's match header; given, it is in the snapshot, so a new match that gives it has
other hashes than one that does not (a match without it, every golden match among them,
keeps its hashes); a value that is not whole minutes in range is dropped. A stamp that is
not five whole numbers is dropped, a stamp before the start is no finish (never negative
minutes), and nothing is ever stamped for a host that passes none. Every action's stamp is
held to that, so a junk one cannot stop the match being finished, and each field must be
one a clock shows:
year 1 to 9999, month 1 to 12, day 1 to 31, hour 0 to 23, min 0 to 59.

A throw's numbers. Before a throw or a baton to go changes anything, every launch,
stance, target, swing and verdict number in it must be a finite number inside bounds far
wider than any throw (launch and swing within 10,000, a stance or target within 1,000 m,
a verdict within 1,000), and `target.on` a string when given. A throw outside them comes
back `{ ok: false, why }` from `apply`, the session exactly as it was (`applyThrow` called
directly raises an error, also before changing anything). It is a crash guard, not a check
of what the dial allows (that is session/check). A baton to go also keeps, of each part of
the action, only the fields the engine reads and of the type it writes them (`input` only
`"pointer"` or `"touch"`), so a field a client added cannot make a strict restore refuse
the match.
`check.same` and `checkThrow` leave `at` aside.

A game mode adds one more action, `{ type: "variant", act, ... }`, and one more need kind,
`"variant"`; the call `modes` lists the modes the engine carries (docs/MODES.md).

### The throw to go

Who throws first, thrown for before turn 1 (core/togo; docs/notes/rules-engine.md "The
throw to go"). Each team throws one baton from the middle of its own baseline at the king.
The baton that comes to rest nearest the king and leaves it standing wins: that team
throws first. Touching the king is fine. A team that knocks the king over loses, and the
other team throws first. If both knock it over, or the two are equal to the millimetre,
both teams throw again (round 2, 3, ...). It is not a turn: no baton of the match is
spent, nothing goes on the score sheet's turns, and turn 1 starts after it as always.

- **Turning it on**: `newMatch({ ..., togo: true })` (or `"on"`). If it is absent or
  false, `first` decides. With it on, `first` is ignored.
  It is never on in a match with no person in it (`cpu: "both"`), nor when neither team's first player is a person (the
  first player throws the baton to go, so there would be nobody to throw it). It is kept in the start, so a match that has it gets
  other hashes. A shared pitch carries it as the setting `togo: "on" | "off"`
  (docs/PITCH.md "The throw to go"). **The product default is on**, but the engine's
  default is off, so a match that does not name it, and every golden hash, stays the same. A client that
  wants it on by default passes `togo: true` on every `newMatch` it makes (for a pitch:
  `setOptions { togo: "on" }`), and offers the Throw to go row to turn it off.
- **The need**:
  `{ kind: "togo", round, owe, side, setup, thrown { A, B }, throwers { A, B },
  computer { A, B }, cpu: false, local, again? }`.
  - `owe` lists the sides still to throw this round.
  - `side` is the side this session throws for now: the first owed side it controls, or
    nil.
  - `setup` is that side's throw, as a throw's setup in its own view frame (`togo: true`,
    `kind: "togo"`, `projectile: "baton"`, `n` 1 of 1, `lineY` 0, `targets` empty,
    `batonId` `"togoA"` or `"togoB"`, `thrower`).
  - `throwers[side]` is `{ id, name, level, key, cpu?, throw? }`: the team's first
    player, who throws its baton. `throw` is that person's meter (`"easy"`, `"hard"`,
    absent for standard), so a client can show whose `throw` level is in play.
  - `computer[side]` is true where the engine throws that side's baton. `cpu` is always
    false: nobody acts for the computer here. The engine makes the computer's baton
    itself once the people's are in.
  - `again` is the last round's verdict (below) when this round is a rethrow.
- **Throwing**: aim and throw as for any baton (`view`, `aim`, `frame`). The circle starts
  on the ground 1.4 m short of the king (`togo.tune.markerShort`), and the arc starts on
  the lob `togo.arc()`. The person may move both (`setTarget`, `setArc` and the other aiming
  calls work as on a throw). There is no wind. A release returns
  `action` `{ type: "togo", side, round, how, launch, stance, target, swing?, verdicts?,
  plan?, at? }` with no `seq`. `apply` keeps only those fields. Send it to the pitch like a throw; every member applies it
  with `apply`.
- **Blind and simultaneous**: no baton is thrown until both are in. Each one is thrown on
  its own world (the pitch as the match sets it up, nothing else on it), so their order
  does not matter. In pass and play, the need moves to B once A has thrown, and nothing is
  shown in between.
- **The recording**: when the last baton comes in, `apply` (or `frame`) returns one
  recording (`recording.kind: "togo"`). `showAt` plays both batons together in one frame,
  the viewer's (`setView`'s side, else the side this session alone plays, else A), through
  a camera at that end with the king and both batons in it. `recording.result` is
  `{ togo: true, A, B, first, how, why?, round, text }`:
  - `A` and `B` are each `{ gap, mm, toppled, cpu?, verdicts, restX, restY }`. `gap` is
    in metres from the baton's nearest part to the king's side, and is 0 when touching.
    `restX`/`restY` are in the recording's frame.
  - `how` is `"closer"`, `"king"` or `"again"`; `why` is `"tie"` or `"both king"`.
  - `text` is the line the game file keeps, e.g. `"throw to go: Team A 0.42 m, Team B
    king down"`.
- **Then**: the side that won is the match's first side. The game file writes its usual
  `[First]` and, beside it, `[Engine:first "<text>"]`, which says how first was decided.
  Turn 1's throw need follows. After a rethrow, the need is the togo need again with
  `round` one higher.
- **Refusals** come back `{ ok: false, why, need }` and change nothing:
  - `"no throw to go"` (not in the phase)
  - `"not this round"`
  - `"no such side"`
  - `"thrown"` (that side's baton is in)
  - `"the computer's"`
  - `"no launch"`
- **Snapshot, restore, replay, check**: a snapshot taken mid-phase keeps the round and the
  batons already in (`togo`), and `restore` resumes there. The batons are part of the
  match: `replay`, `checkThrow` (`type: "togo"`: the same meter and swing checks as a
  baton) and `checkStart` all handle them.
- **The computer**: its baton goes to `togo.target(level)` on the level's swing, mistakes
  and nerves (`togo.tune.short`: club 1.25 m short, beginner 1.8, pro 1.4). Seeded on seed
  purpose 5. It is never more likely to knock the king over than a person of its
  standing (tests/lua/session/test_togo.lua).

### Raising in any order

The raise need (`raiseInfo`, above) also carries:

- `lying`: every field kubb of the half still lying, in id order (the first is `kubb`).
  Each entry is `{ id, pose, mode, choices, ends, default }`, as the top-level fields
  give for the first.
- `camera`: one camera for the whole raise (`camera.tune.raise`; kind `"raise"`), fitted to
  the `setView` box when there is one. It stands over the lying group from the raiser's
  side and keeps every lying kubb and its ends, with at least `half` m of ground round
  them. A client needs no raise camera of its own.
- `frame`: the raiser's side, the frame every pose is in.
- `players`: the raising side's players as a `thrower` (`id, name, level, key, cpu?,
  throw?`).

`n` and `of` keep counting the kubbs raised (n of of). The list is made again after each
raise, since raising one kubb can block or free another's end.

The action `{ type: "raise", kubb, which?, at? }` raises any kubb in `lying` on its end
`which`, as its `choices[i].which` names it. If `which` is absent, that kubb goes on its
default end. A raise naming a kubb that is not lying (a teammate raised it first), or an
end that cannot stand, comes back `{ ok: false, why, label }` with the match unchanged.
`why` is one of `"not raising"`, `"not lying"`, `"no end"` or `"that end"`. On a pitch,
any member of the defending team may raise any of the kubbs (docs/PITCH.md, `actorsFor`).
`{ type: "raise", choice }` with no `kubb` raises the first kubb, by index.

### A view from one side

`setView({ side: "A" | "B", box?, watch? })` returns `{ side, box, watch? }`. `setView({})` turns it off
and returns `{}`. It is modelled on the wide view and is view only: nothing in a snapshot,
an action or a hash changes (tests/lua/session/test_view.lua plays a match with and
without it and compares every action and the snapshot). Like the wide view, it belongs to
the Lua state and outlasts `new` and `restore`. If both are on, the wide view wins.

While it is on:

- Every output is in `side`'s view frame, whoever throws. That covers `view`, `aim`,
  `frame`, `showAt`, `apply`, `recording`, `need`, `cpuPlay` and the needs inside them.
  - Turned: items, aim, minimap, a recording's bursts and spots, a setup's lines
    (`lineY`, `forwardY`, `advY`), `setup.settled`, and a raise's or a punishment
    kubb's poses, cursor, bounds and keep-out circles.
  - Each output carries `view: side`, and each need `frame: side`.
- When the other side throws, inkasts or raises, `camera` is a camera at the viewer's end
  (`camera.tune["end"]`, kind `"end"`): the eyes of a person standing just behind the
  middle of the viewer's baseline (1.2 m back, 1.6 m up), turned toward the points it
  keeps and fitted to `box` (frame px, default `camera.tune["end"].box`). The fit keeps
  in view:
  - for an aim: the king, the thrower and the circle
  - for a recording: where the projectile was thrown from, its flight, where it landed
    and came to rest
  - for a raise: every lying kubb, its ends and the king

  and, always, two ground points a metre out in front of the eyes (`keep`), so the view
  runs from the viewer's own half to the far end. The viewer's own baseline is not kept
  (it is under the eyes), and a spot behind it (a baton gone past) is kept as one on it
  (`nearY`).
- A recording of the other side's is watched: `showAt` at t gives the camera
  fitted to the whole throw turned part of the way toward the projectile
  (`camera.endFollow`: `follow`, eased in over `ease` s from the release), with the same
  eyes, lens and principal point. At t = 0 it is the fitted camera itself, so a client
  that keeps one camera for the whole recording (Reduce Motion) holds that one.
  Framing is checked at 4, 6 and 8 m targets on 400 x 240, 1440 x 900, 844 x 390,
  390 x 844 and 768 x 1024 windows (tests/lua/session/test_view.lua): every point kept
  stays inside the box, the eyes are a person's on the baseline, the far end is above
  the near, and the projectile stays in the box while it is over the pitch. The side's
  own throws keep the thrower's camera.
- With `watch` (`"tv"`, `"near"`, `"side"` or `"target"`; core/watch.lua, which the Playdate carries too) a
  recording of the other side's comes with a watch camera (kind `"watch"`, `shot` the angle
  shown) in place of the end camera, a function of the shown time: `near` stands 0.4 m
  behind the viewer's baseline and 0.9 m to the side away from the strike, 1.55 m up, a 40
  degree lens across the box following the projectile; `side` stands 4.2 m out on the
  sideline nearer the strike, 1.15 m up, level with the projectile 1.3 m behind it (toward
  the thrower) and still from the strike on, 52 degrees; `target` stands 2.6 m beyond the
  strike on the line from the launch and 0.9 m aside, 0.55 m up, looking at the thrower at
  the release and following the projectile in, 50 degrees. Each looks at the projectile
  averaged over its last 0.18 s and, from the strike (the first hit, else the first contact
  or landing), eases over 0.45 s onto the strike drawn at most a metre toward the rest
  spot. `tv` gives each throw a shot list picked from its launch (a hit: side; near then
  target; side then target; target; side then near; near; a miss: side or near; a kubb
  thrown in: near, side, or near then side) and cuts once, 0.22 s before a strike at least
  0.45 s after the release. The throw to go, a sliced throw in flight and every other need
  keep the end camera. Leave `watch` out under Reduce Motion.
- A punishment kubb's need says `frame` (the viewer's) and `actionFrame` (the placing
  side's). Send `{ type: "punish", x, y, frame }` with x and y in `frame`, or leave out
  `frame` and send them in the placing side's frame. `checkPunish(x, y, frame)`
  takes the same.
- A raise action names a kubb and an end, not a place, so a raise needs no frame.

### The computer thinks first

Switched off in every release so far (`cpu.tune.rehearse.on`). A level that tries throws first
(docs/notes/computer-player.md "Trying a throw first") works its throw out over several calls to
`session.frame`: each goes on for `tune.throw.cpuTry.budgetMs` of the host's clock, or
`cpuTry.steps` tries where the host gives none, then returns an ordinary frame with no aim shown.
A client does nothing for it. The decision comes from the set-up and the seed alone, so
`cpuPlay`, `check.cpuAction` and a watched match make the same throw, and nothing of it is in the
snapshot.

### The computer's turn, fast

- **Watching it faster**: `frame({ dt, speed })`, where `speed` is 1, 2 or 4 (any number
  from 1 to 8 is taken). The computer's think and swing run that many times faster. Its
  throw is chosen before it is shown, so the speed never changes what it throws:
  x1, x2 and x4 give the same action in fewer frames. A person's frames ignore it. The
  playback's own speed is `showAt`'s.
- **Skipping it**: `cpuPlay({ at?, recordings?, most? })` returns `{ steps, need, view }`. It
  plays every computer throw (and the raises the engine makes between them) with no
  frames, until a person is needed or the match is over.
  - `most` (4.2.0) is the most steps it plays: a server plays the computers' throws one at a time.
  - Each step is `{ a, h, seq, side, text, short, ruling, seconds, recording? }`: the action, the
    hash after it, its ruling, how long the throw lasts and, with `recordings: true`, its recording in its
    thrower's frame (in the viewer's with `setView`; in the world's, Team A's, with
    `setWide`, and `view` then comes at the wide camera, as `view()` gives it).
  - The actions are exactly the ones a watched turn makes. A watched turn and `cpuPlay`
    end on the same hash (tests/lua/session/test_cpuplay.lua).
  - Solo only: on a pitch, the computer's actions are made by the one member that throws
    for it and are sent one by one.
  - `at` stamps every action it makes.
  - It does nothing while the throw to go is undecided: the computer's baton to go is
    made with the person's.

## A shared match you do not have to trust

On a shared pitch every member applies every action (docs/PITCH.md). `apply` alone takes
any action from anyone and holds no live throw to the dial, and a client that falls out of
step may take the head snapshot the last actor uploaded. A security review proved, each
with a probe, that a player could then throw the other team's baton at the king and win, resign for the
other team, throw anything inside crash bounds, make every computer throw as host, replace
the whole match with a made-up finished one (a forged "Team A won" snapshot passed the
strict name check and wrote a game file with `[Win "Team A"]`; an impossible board restored
too), and see the other side's baton to go before choosing its own. The calls below give a
client what it needs to refuse each of those. They only add: a client that does not call
them plays as `apply` alone allows.

| Call | Returns |
| --- | --- |
| `applyFrom({ a, from, ctx, check? })` | `apply`'s `{ ok, recording?, need, why?, label? }`, plus `refused` on a refusal |
| `rebuild({ start \| setup, h0?, log, ctx, check?, head?, use? })` | `{ ok, applied, total, hash, snap, over, outOfStep, refusedAt?, why?, refused?, differsAt?, h0ok, verified? }` |
| `togoSeal({ salt })` | `{ ok, action, reveal, need }` (or `{ ok: false, why, need }`) |
| `reasons()` | `{ kind, play, facts, text, side, seq }`, or `{}` |
| `restore({ snap, names?, strict? })` | the view, or an error saying why |

### The checked apply: `applyFrom`

`applyFrom({ a, from, ctx, check })` applies action `a` as `apply` does, after it has
checked who sent it and, with `check: true`, the throw itself. A refusal is an ordinary
`{ ok: false, refused, why, need }` and changes nothing: the snapshot and hash are what
they were.

- `from` is the member id the pitch says sent it (the pitch server's `m` on an `act`
  frame). For the actor's own action it is its own id.
- `ctx` is `{ host, players? }`. `host` is the pitch's host as the client last heard it
  (the `host` frames), a member id, or a list of every member who has been host during the
  match. `players` (`doc.match.players`, `[{ id, cpu? }]` a side) is read only for a side
  whose players in the match's start carry no `key`: the engine takes each person's member
  id from the match itself, the `key` that `pitch.matchOptions` gave every player, which is
  in the start and so in `h0`.
- `refused` is `"sender"` (who sent it), `"dial"` (a person's throw or baton to go the dial
  could not make), `"computer"` (not the computer's own throw: `why` names the first field
  that differs) or `"engine"` (the engine's own refusal, as `apply` gives it: out of step,
  not this round, a bad spot).

Who may send what. The rule is `pitch.actorsFor`'s for every set of connected members at
once: it never reads presence, which two clients can see differently for a moment, so
every client and every rebuild from the log decides the same.

| Action | May be sent by |
| --- | --- |
| a person's `throw`, `thrower` | a person of the throwing side (`need.side`), or a host |
| `raise`, `punish` | a person of the defending side (`need.side`), or a host |
| `togo`, `togoCommit`, `togoReveal` | a person of that action's `side`, or a host |
| `togoRetract`, `togoForfeit` | a person of that action's `side`; never a host for a side it is not on |
| `resign` | a person of the side resigning (`side`, or the side throwing when absent); never a host for a side it is not on |
| the computer's `throw` (`need.cpu`) | a host; or, with `check`, anyone, when it is exactly the engine's own throw |

- A member who plays neither side and is not a host (an observer, a stranger) sends
  nothing: `"not a player of this match"`.
- An action for a need that is not the match's now is refused: `"no throw now"`,
  `"no raise now"`, `"no throw to go now"`.
- The other refusals: `"a throw for the other side"`, `"a raise for the other side"`,
  `"a punishment kubb for the other side"`, `"a baton to go for the other side"`,
  `"a resignation for a side the sender is not on"`, `"the computer's throw is the
  host's"`, `"the computer's throw has no thrower to change"`.
- **The computer's actions are the host's.** A client proves "this came from the host" by
  passing the host it heard in `ctx.host`: the pitch server stamps `m` on every relayed
  action and sends `host` frames in the same order (`s`), so every client has the same host
  at each action. With `check: true` the computer's throw is also made again from the
  snapshot and compared exactly, so it is taken from any player when it is the very throw
  the engine makes (a host change while it was on its way changes nothing), and refused
  from the host when it is not.
- **A host stands in** for players who have gone (that is what `actorsFor` does), so a host
  may act for either person's side. The engine cannot know whether that side's own player
  was there: the pitch server, which knows presence, must refuse a host's action for a side
  whose own member is connected.

### The live check

`check: true` holds a person's throw and baton to go to what the dial could give
(`checkThrow`, "What a server can prove", above) and makes the computer's throw again and
compares it field for field, before anything is applied. A reveal's baton is checked once
its commitment holds.

- **Honest play passes.** Every throw and baton to go of the golden corpus is held to it as
  the corpus is played (`tests/golden/drive.lua`, in `make golden-check`: 876 computer
  throws, 110 dial throws and 5 batons to go natively, none refused; m13 to m17's scripted
  stand-ins for a person, built from the plan and not swung, are not the dial's and are
  passed over), and so is every throw of the Gym's recorded hand at x2, x1 and x0.5
  (`tests/lua/session/test_honest.lua`, 274 throws; `lua5.4 tools/trustcheck.lua` plays
  both and times them). The same throws bent a little (speed x1.08, loft x1.05, the line
  1.7 degrees off) are refused.
- **Its cost per action**, desktop Lua (`tools/trustcheck.lua`, an Apple M-series laptop;
  WebAssembly and a phone are slower by a factor to measure there):

  | Action | mean | 95th percentile | most |
  | --- | --- | --- | --- |
  | the computer's throw (made again from a restored snapshot) | 2.1 ms | 3.7 ms | 5.6 ms |
  | a person's honest throw | 0.4 ms | 0.7 ms | 1.7 ms |
  | a baton to go | 0.5 ms | 0.6 ms | 0.6 ms |
  | a forged person's throw (no plan fits, so every release and tilt is tried) | 17 ms | 29 ms | 36 ms |

  Every action is checked once, on arrival, and an honest throw is cheap. A forged throw
  costs the most because the search for a plan that fits it runs to its end; a client that
  must keep a frame under 16 ms may check on a worker or between frames.
- **What it cannot do**: tell a cheat who throws well inside the dial from a good player.
  The bounds are the largest the engine can give ("What a server can prove": "What it
  cannot prove").

### Saving a match and checking its hash

When `engineVersion.features` includes `"snapshotWithHash"`, callers that need both
values can capture them with one serialization. Save `snap` verbatim, including number
spellings. The engine hashes those same bytes. A throw in flight must finish before
the call can succeed. Use `hash()` alone for a comparison that needs no save.

Run `node tools/snapshotbench.mjs` on an idle machine to compare separate calls with
the paired call under wasmoon at 10 and 120 actions of the same seeded game. It
alternates order, warms up for 20 pairs, checks every reply and reports median and
95th percentile time for 120 pairs. Timing is informational.

### Snapshot transfers

The engine advertises `snapshotTransfer` in `engineVersion.features`. A live
pitch client can call `snapshotTransfer { snap? }` for the head it is about to
send. Pass the canonical snapshot text as `snap`, or omit it to read the
current committed match. The result is `{ snap }`. Ordinary snapshots keep
their bytes. Starting at 60 KiB, the engine tries a reversible representation
of the score sheet and uses it if the whole transfer fits in 64 KiB. Transfer
text remains JSON and leaves the ordinary options and game fields available.
A compact transfer has a string starting `k1:` at `save.game.sheet`.

Use `snapshotExpand { snap }` to get canonical `{ snap }` for a local save or
a byte comparison. Restore, rebuild head verification and name checks decode
a compact sheet before applying their regular checks. The decoder bounds the
expanded sheet at 256 KiB. `snapshot()` and the match hash always use canonical
text. Older engines continue to exchange their canonical snapshots.

### Rebuilding a match: `rebuild`

A client that is out of step (a gap, a refused action, a hash that differs) does not take
the head snapshot as it comes: `rebuild` makes the match again, from its start and its
log, under the same checks:

```
rebuild({
  start: "<the match's first snapshot>" | setup: { newMatch options },   // meta.setup
  h0: "<hash at the start>",               // the pitch's h0
  log: [{ a, from, h? }, ...],             // the actions in order; `m` is read as `from`
  ctx: { host: "<id>" | ["<id>", ...] },   // every member who was host during the match
  check: true,                             // the default; false checks the sender only
  head: { h, snap? },                      // optional: the head a client is offered
  use: true,                               // optional: the rebuilt match becomes the session
})
-> { ok, applied, total, hash, snap, over, outOfStep, refusedAt, why, refused,
     differsAt, h0ok, verified }
```

- The start must be a match's first snapshot, exactly what `newMatch` makes from the
  options inside it (`checkStart`; a forged finished match handed as the start is an
  error, never a verified head), and is restored strictly (its shape, its engine, no field
  the engine never writes),
  or the match is made new from `setup`; with `h0` its hash must be `h0` (`h0ok`), or
  nothing is applied.
- Each action goes through `applyFrom` with its `from`, in order, and the rebuild **stops
  at the first refused one**: the match is out of step there (`outOfStep`, `refusedAt` its
  0-based index, `why` and `refused` its refusal), and `snap` and `hash` are the state after
  the last good action (`applied` of them). An entry whose `h` is not the hash the engine
  made is taken (the action itself is good: the sender's engine disagreed, or its `h` was
  a lie) and marks `differsAt`, its index, and `outOfStep`.
- `verified` (with `head`): the rebuilt hash is `head.h`, and the rebuilt snapshot is
  `head.snap` when given. A forged head (a "Team A won" snapshot after one baton) is never
  verified.
- `use: true` makes the rebuilt match this Lua state's session, as `restore` would (a
  loaded replay ends; `setControl` again after it), out of step or not.
- Bounded as a replay is: a log of at most 10,000 actions (else an error before anything
  is made), and it stops at turn 2,001 (`refusedAt` the next action).
- `ok` is true when nothing was refused, every `h` agreed and the start was `h0`.

What a client does with it ("Out of step"):

1. Offered a head snapshot it did not make (a resync's `full: true` answer, a gap):
   rebuild from `h0` (and `meta.setup`, or the start) and the log, with `head` the offered
   `{ h, snap }`. `verified`: take it (or keep the rebuilt state: it is the same). Not
   verified: keep the rebuilt state (`use: true`) and do not take the head.
2. `outOfStep`: the match's own log holds an action the engine refuses. Nothing after it
   can be trusted. The match is out of step: the client shows it ("This match is out of
   step: an action from <member> was refused"), stays on the rebuilt state (the last good
   action), stops sending actions for it, and offers to leave or to start again. It never
   adopts the head.

### The snapshot names its engine

The snapshot keeps version 1 (`session.snapshotVersion`, `engineVersion().snapshotVersion`):
its format is the one every engine reads, with one added field, `engine: { name:
"kubb-engine", match: "1.5" }`: the engine and the
major.minor its match is pinned to. Not the patch: a patch is hash-neutral, so 1.5.0 and
1.5.1 must write the same bytes for the same match. Keep the full version
(`engineVersion().version`) beside a save if you need it (the iPhone app does).

Every `restore` (and `checkStart`, a replay's `start`, a rebuild's) first holds what it is
given to the engine's shape (`session/shape.lua`), before any of it is used or the rules'
tables are put back on it, and refuses with a `why`:

- no `engine` (every snapshot from 0.1 to 1.4): `"a snapshot from engine 1.4 or older (it
  names no engine); this engine is 1.5.0: restore it on the engine that made it"`; a
  version other than 1 is refused too;
- another engine's name; another major.minor: `"a snapshot of an engine 1.4 match; this
  engine (1.5.0) plays 1.5 matches: restore it on 1.4"`;
- a number that is not finite, nesting past 24 or more than 200,000 values;
- a phase the rules do not know; attacker and defender not one side each; a turn past
  2,000, batons past 6, throws past 10,000, settle counts past 10, a round past 1,000;
- not exactly the kubbs a game has (five a side, `a1`.. and `b1`..; a game with `rules`, 2.1.0's Kid game, is refused),
  a kubb of no known kind, half or place, a base kubb out of its own half or out of play (a
  base kubb is on the pitch, or in hand once knocked down); queues naming kubbs the game
  does not have, or one twice;
- a winner when the game is not over, or none when it is; a side that is not A or B; a
  finish that is not a stamp; teams not of 1 to 6 named players.
- `strict: true` also refuses a top-level field the engine never writes. A client
  restoring a match that came from someone else passes `{ snap, names: "check", strict:
  true }`.

The shape check cannot know that the match was played: a well-formed "over, Team A won"
snapshot is well formed. Only a rebuild from the log can tell, which is why a client
verifies a head it is offered instead of adopting it.

### The throw to go together

Since 4.3.0, for a match a server runs and for one played on one device: `newMatch { togo = true, togoTogether =
true }`. Both sides see 3, 2, 1, and both swings start at the same moment. Nothing is sealed, because no side is
told of the other's baton before both are in. It takes the place of `togoBlind` (given both, this one).

- `need.together` is `{ count, held? }` while the throw to go is on: `count` (3,000 ms) is how long to count, and
  `held` the side whose baton this client has thrown and not had back.
- **The clock is the host's.** The engine has none here. The server says when a round's count starts, once
  the thrower of every owed side is there. A round that is thrown again has a count of its own.
- **At zero the swing starts by itself.** The aim may be set before and during the count.
- `frame` answers a release with `action` and no recording, and has not applied it. The client sends it
  and applies it, with the other side's, when the server sends them. With no server the client applies it at once.
- `{ type = "togoMiss", side, round }`: that side's thrower let the swing go by. The client sends it, and the server
  makes it for a side that has said nothing in time. Its people or a host may send it, as they may a baton.
- **The verdict.** A miss loses to a baton that leaves the king standing: `how` is `"missed"`, the side's part of the
  result is `{ missed = true }` and has no projectile. With no good baton both throw again, `why` `"missed"`; when
  neither swung there is no recording. If neither swings in the third round or later, Team A goes first.

### The blind throw to go

The throw to go is meant to be blind, but on a pitch an open baton to go reaches the
second thrower before it chooses its own. In a match started with `togo: true,
togoBlind: true` it is thrown by commit and reveal:

1. A person's release does not send the baton. `frame` returns `held: { side, round }`
   and no `action`; the baton is held in the session.
2. The client calls `togoSeal({ salt })` with a fresh salt: 32 to 128 lowercase hex
   characters (16 or more bytes) from the platform's secure random source
   (`crypto.getRandomValues`, `SecRandomCopyBytes`), never reused. It returns
   `{ ok, action, reveal, need }`: `action` is the commitment, already applied here, to send
   now; `reveal` is the reveal, to keep (and send later). The engine makes no salt: it has
   no randomness an opponent could not work out.
3. Every member applies the commitment. `need.blind` is `{ committed: { A, B }, reveal:
   [...], held }` and `need.reveal` lists the sides whose reveal this client holds and may
   send now: once every person's side has committed.
4. Each client sends its reveal; every member applies both, in either order. A reveal is
   refused (`"waiting for the other side's commitment"`) until every person's side has
   committed, and (`"not the baton committed"`) unless it is exactly the baton and salt
   committed. Then the baton is taken as an open one is (its own refusals too), and the
   computer's baton, if any, is made after the people's.

The two actions:

```
{ type: "togoCommit", side: "A" | "B", round, commit: "<64 lowercase hex>" }
{ type: "togoReveal", side: "A" | "B", round, salt: "<32 to 128 lowercase hex>",
  baton: "<the baton action's JSON text, exactly as committed>" }
commit = SHA-256("kubb-togo-commit-1|" + side + "|" + round + "|" + salt + "|" + baton)
```

as lowercase hex, over the UTF-8 bytes. The baton travels as text so that no JSON
re-encoding on the way (a JavaScript `3.0` becoming `3`) changes the bytes committed. It
is at most 3,072 bytes and must decode to `{ type: "togo", side, round, ... }` for the same
side and round.

- **The hash.** The engine's own FNV-1a 32 is too weak for a commitment: a sender could
  find two batons with the same 32-bit commitment in about 65,000 tries and reveal
  whichever suited it once it had seen the other's. The commitment is SHA-256
  (`session/sha256.lua`), in pure Lua 5.4 (64-bit integers and bit operations, masked to 32
  bits), the same bytes on every client with no platform call; `tests/node/trust.test.mjs`
  checks it against Node's own under wasmoon. Hiding comes from the salt (16 bytes or more:
  the opponent cannot try every salt), binding from SHA-256.
- **Refusals** (each `{ ok: false, why, need }`, the match as it was): `"not a blind throw
  to go"` (a commitment or reveal in a match that is not blind), `"not this round"`, `"no
  such side"`, `"thrown"`, `"the computer's"`, `"committed"` (twice), `"not a commitment:
  64 lowercase hex characters"`, `"not committed"`, `"not a salt: ..."`, `"not a baton's
  text"`, `"the baton committed is not this side's baton to go"`; and in a blind match an
  open `togo` from a person is refused, `"blind: commit, then reveal"`.
- **The snapshot** keeps the round's commitments (`togo.commits`) while it is undecided, so
  a restore resumes there. The held baton and the reveals are this client's only, never in
  the snapshot: a client that restarts mid-round must have kept its reveal (store it beside
  the match), or the round waits.
- **A side that commits and never reveals** holds the match: the other side may resign.
- **When to use it**: a client passes `togoBlind: true` in a pitch match's `newMatch` options
  when the match's engine lists `"togoBlind"` in `engineVersion().features`
  (`pitch.features` says the same). Every player of a match runs its major.minor
  (`pitch.mayPlay`), so either all have it or none, and the option is in the start, so every
  member's engine plays the same form. A solo match and a pass and play match keep the open
  form; so does a match on an engine without the feature.

### A lost baton to go

(4.0.15.) Only the client that threw a sealed baton holds what opens it. When that is gone the side
can never reveal. It may then send one of two actions, whichever is open:

```
{ type: "togoRetract", side: "A" | "B", round }   // throw again
{ type: "togoForfeit", side: "A" | "B", round }   // the other side wins the throw to go
```

- **Which.** While the side has committed and its baton is not shown, exactly one is taken.
  `togoRetract` until a person's side opposite has committed, `togoForfeit` from then on, since the
  other baton may have been seen. Against a computer it is always `togoRetract`: the computer's
  baton is made after the people's.
- **`togoRetract`** takes the commitment back. The side owes its baton (`need.owe`), throws, seals
  and commits as before. The snapshot, and so the hash, is the one from before the commitment.
- **`togoForfeit`** decides the throw to go at once: the other side throws first, or has what the game
  mode gives the winner (Baseball Kubb's choice of bat). There is no recording, and a baton the
  other side has not shown stays unseen. The game file's line is `"throw to go: Team A forfeit"`.
- **A baton found after all** and revealed first stands: both actions are then refused, `"thrown"`.
  A reveal after the forfeit is refused, `"no throw to go"`.
- **Refused** (`{ ok: false, why, need }`, the match as it was): `"no throw to go"`, `"not a blind
  throw to go"`, `"not this round"`, `"no such side"`, `"thrown"`, `"not committed"`; `togoRetract`
  once the other side has committed, `"too late"`; `togoForfeit` before, `"too early"`.
- **Sent by** a person of that side, never a host standing in.
- **Send one only when every member** on the pitch, watchers too, announces it (`"togoRetract"`,
  `"togoForfeit"`) in `me.features`. An engine without it refuses the action, and its match goes out
  of step.

### The computer's reasons

`reasons()` gives the computer's reasons for its last choice, when the last action the
session applied was the computer's throw: `{ kind: "baton" | "toss", play, facts, text,
side, seq }`. `play` is the play's id in core/plays (absent when no play covers it),
`facts` the facts it chose by (the target, the lane, how far the line passes the king, ...),
`text` the play's sentence with its facts in it, `side` the computer's side and `seq` the
throw. `{}` after a person's action (a throw, a raise, a baton to go) and after a restore.
It is read only, made again from the throw's set-up and seed when asked, so every client
gives the same reasons whoever threw; never in the snapshot or hash. The raise's reasons
(`cpu.raise`) are not given.

### What the engine cannot do

- **Know that `from` is genuine.** The engine believes the member id it is handed. The
  pitch server must authenticate its members (a member's id must be unforgeable on the
  wire, its `m` stamped from the connection, not the message): that is the server's next
  change. Until then a member who can send as another member's id can act as them.
- **Tell a cheat from a good player.** A throw a program chooses well inside the dial's
  bounds passes, whoever made it.
- **Prove the match was played from a snapshot alone.** Only a rebuild from the start and
  the log proves it; the shape check refuses only what the engine never writes.
- **Know presence.** A host may stand in for either side; only the server knows whether
  that side's player was connected.

## A race on a server

Since 4.2.0 (`modes/speed/served.lua`; why it is so: docs/notes/races.md "A race on a server"). A match of
turns needs little of its own: the server checks and plays a person's throw with
`applyFrom { check: true, recording: false }` and the computers' with `cpuPlay { most: 1 }`, each once the last
throw's `seconds` are over, and an app takes `setControl { cpu: false }`. In a race everything happens
at once, so:

**The server** restores the match's start and calls `setControl { server: true }`. `now` is ms since GO on its
own clock.

| Call | Returns |
|---|---|
| `serve { now, most? }` | `{ acts, next, over }`: the computers' throws, landings, marks and close due by `now`, at most `most` (16). `next`: when to call again, ms since GO |
| `serveAct { a, from, ctx, now }` | `{ ok, acts, next, over }`: a person's `throw`, or their leaving (`resign`, or `leave`), checked as `applyFrom` does with `check`. Refused: `ok: false`, `refused`, `why`, and `lane` and `state`, for its sender alone |
| `serveGone { lane, now }` | `{ ok, acts, next, over }`: a person who has gone is out |

Each of `acts` is `{ a, lane, state, last, landing, nextAt?, events }`: the action for the log, and the lane as it
is after it. Send each to every app, in order. `state` is a text: pass it on as it is (a number read
and written again by JavaScript is not always the same text). `ctx.host` is an id no member has. Whoever
joins or comes back is given `snapshot`, then every act after it.

**An app** restores the snapshot and calls `setControl { served: true, me }` (a watcher's `me` has no lane).

- `frame` as ever. `actions` has this lane's own throws alone: send them. `landed: true` says that a kubb
  landed in this lane this frame; read `view` again.
- `take { a, lane, state, last, landing, nextAt, events }` for each of the server's acts, in order. `changed` says
  the pitch is not what this app had: read `view` again. It is false for nearly every answer to this app's own
  throw. `held` says a throw is being worked out, and that the act is taken when it is done.
- After a refusal: `take { lane, state, reset: true }`.
- Marks, the close and the computers' throws are never an app's to send.

## Sliced throws

A throw is computed whole at the release: the world is run to rest in the call that makes
or applies the throw, and so is every throw a checked `applyFrom`, `cpuPlay`, `rebuild`
and a replay's `replayFinish` compute. Under wasmoon that is 3 to 86 ms with the physics as
1.5 ships it and up to 320 ms with the faithful pieces (docs/notes/physics.md "The cost
where it runs"), three times that on a phone: the page or the app stops at the release.
A throw lasts seconds and is computed many times faster than real time, so a client can
instead have it computed a few milliseconds a frame, ahead of the picture, and play the
recording from the start while its tail is computed. Opt in per call; a call without
`slice` computes the throw whole.

**What is guaranteed.** Slicing changes when the work is done, never what is computed.
The job runs the very code the call runs, in the same order, in a coroutine
(`session/slice`) that stops only between physics steps (`core/playback.advance`, which
always takes at least one step) and between a few other units: the computer's throws in
`cpuPlay`, the actions of a `rebuild` and a replay's finish, the releases a forged throw's
check tries (`check.throw`), and the bodies of a recording as it is written. So the
recording, the result, the need, the snapshot and the hash are the unsliced call's,
whatever the budgets and however the slices fall: `make slices` plays five golden matches
(a computer match, a person's short batons, the throw to go, `cpuPlay` with raising by
hand, a match applied through `applyFrom` with the check and rebuilt) with every throw
sliced one step a slice, at a zero budget and at random budgets, and compares every hash
and every recording with the unsliced run, and that run with tests/golden/hashes.json;
`make slices-all` does the same for every golden match (28, 1,134 actions, about 5 minutes).

### The calls

| Call | Argument | Returns |
| --- | --- | --- |
| `frame` | `{ ..., slice }` | On the release: `{ event, action, dial, inFlight: true, flight }` at once (the action is the one to send); no `recording`, `need`, `camera` or `aim` yet. Without a release, as without `slice`. |
| `apply` | `{ a: <action>, slice }` (the action itself is unsliced) | `{ inFlight, flight }`, or apply's answer when the first slice completed it |
| `applyFrom` | `{ a, from, ctx, check, slice }` | `{ inFlight, flight }`, or applyFrom's answer |
| `cpuPlay` | `{ at?, recordings?, most?, slice }` | `{ inFlight, flight }`, or cpuPlay's `{ steps, need, view }` |
| `rebuild` | `{ ..., slice }` | `{ inFlight, flight }`, or rebuild's answer (with `use`, the rebuilt match becomes the session when it completes, not before) |
| `replayStep`, `replayFinish` | `{ slice }` | `{ inFlight, flight }`, or their answer |
| `advance` | `{ budgetMs }` or `{ steps }` (absent: the default) | In flight: `{ inFlight: true, flight }`. Complete: the call's own answer, exactly what the unsliced call returns (through the wide view and a view from one side as that call would be), merged with the first answer's fields (a frame's `action` and `event`), with `flight.done = true`. No job: `{ idle: true }`. |
| `finish` | none | The job run to its end now, no budget: its answer, as `advance`'s that completes it. `{ idle: true }` with no job. |
| `flight` | none | `{ inFlight, flight }` without running anything, or `{ idle: true }`. |

- **`slice`** is `true` (the default budget), `{ budgetMs }` (milliseconds on the host's
  clock) or `{ steps }` (physics steps, the other units counting one each). The call runs
  the first slice before it returns, so a throw that fits in it comes back complete.
- **The clock** is the host's, `__kubbClock` (a global function returning milliseconds,
  as `neighbours.advance` reads it: `performance.now` on the web, a monotonic clock on the
  iPhone). With no clock, `budgetMs` falls back to a count: `slice.tune.steps` (64) a slice.
  A slice stops when the next step, as long as the last, would end more than half of it
  past the budget, so a slice runs over by at most about half a step; and it always takes
  one step, so a zero budget still makes progress. It cannot stop inside a step: with the
  faithful pieces the dearest single steps (a struck pile, the islands' eight substeps)
  are 5 to 10 ms under wasmoon on a desktop, so that is a slice's floor there.
- **`flight`** = `{ method, kind, done, steps, slices, units, worstMs, totalMs, computed?,
  frames? }`: the job's figures so far (`worstMs` its longest slice, on the host's clock),
  and while a throw shown here is being computed, `computed`, the seconds of it computed so
  far, and `frames`, its recorded frames.

### While it is in flight

One job at a time per Lua state, bound to the session it runs on. Until it completes:

| Call | Answers |
| --- | --- |
| `showAt { t }` | The throw so far: pieces exactly as the finished throw has them at any `t` up to `computed`; past it, the newest computed frame, with `held: true`. Always `provisional: true`, `computed`, and `done: false`. The camera and `burst` are worked out from the throw as far as it has run (the Playdate's rule, core/burstpick: a struck piece moving fast enough is falling; the first hit once computed), so they can differ from the finished throw's only where the end decides (a burst taken back, the impact camera's half circle round a piece that stands after all); from one side's end (`setView`) the end camera is fitted to the launch and the planned landing until the throw is complete. Between throws of a job, or in a throw not shown here (a rebuild's, a baton to go's), `{ pending: true, held: true, provisional: true, done: false, t: 0, computed: 0 }`: nothing to draw. Once complete, `showAt` is the unsliced throw's, camera and all. |
| `need`, `view` | The match as it was before the job, with `inFlight: true`. |
| `aim`, `aimState`, `recording`, `sheet`, `reasons`, `replayInfo`, `engineVersion`, `scenes`, `setWide`, `setView`, `setImpacts`, `setClient`, `checkStart`, `renameStart`, and the `pitch.`, `room.`, `names.`, `neighbours.` and `record.` calls | As always (`recording` is the last completed throw's). |
| `apply`, `applyFrom`, `cpuPlay`, `togoSeal` | Refused as an action is: `{ ok: false, inFlight: true, why, need }`, nothing changed. A resignation is an `apply`: send it once the throw is complete. |
| `snapshot`, `hash` | Refused with an error: the match is between two states, and a snapshot taken now would be the state before an action already made and sent. Take it once the job completes (`finish` first, if it must be now). |
| `frame` (a second release among them), the aim calls (`setTarget`, `setArc`, ...), `replayStep`, `replayBack`, `replayRewind`, `replayEnd`, `checkThrow`, `checkPunish`, `reportThrow`, `useTune`, `setControl` | Refused with an error: `a <method> is in flight: advance or finish it first`. |
| `new`, `restore`, `restorePractice`, `replayLoad` | Taken: they replace the session, and the job goes with it (it is dropped, never completed). |

A client that goes to the background or closes mid-throw calls `finish`: the throw
completes synchronously, as an unsliced throw does at the release. Where a host has no frames to
give (a hidden tab's timer, the computer's turn played unattended), call without `slice`.

### Throws worked out ahead (4.0.12)

In a race a computer's next throw is fixed, by the seed and its own lane, as soon as its last one is
recorded, seconds before it is due. `Session:throwAhead(action)` sets out that throw's world without
making the throw: a `session/slice` job that runs it to rest and changes nothing a view, a need, a
snapshot or a hash reads. When the throw is made (`applyThrow`), a world of the same launch, stance,
target and set-up is taken as far as it got, and the rest of it is run; any other is dropped. Worlds
share no state between steps, so any number can be in progress, their steps in any order.

A race does this itself in `frame { slice }` and, behind this client's own throw, in `advance`
(`Race:workAhead`, `race.AHEAD`; [docs/notes/races.md](notes/races.md)). The clock only decides when the
work is done. The actions, their order and their hashes are those of a race whose throws are worked
out whole (tests/lua/session/test_mode_speed_ahead.lua, tests/node/race-ahead.test.mjs).

### The cost (wasmoon 1.16.0 under Node, an Apple M4 Pro; `make slicebench`)

`tools/slicebench.mjs` (the pointer tune, so the faithful set) steps each of
tools/impactbench.lua's throws a slice a frame and plays the picture from the release at
60 frames a second, slowed around the hit as the clients play it; and plays three computer
matches through `kubbCall` sliced and unsliced. The phone is estimated by giving each slice
a third of the budget (a phone's browser about three times slower spends the same
milliseconds on a third of the steps).

**The longest slice** (ms; tools/impactbench.lua's throws, 3 runs each, the worst):

| throw | off, 2 / 4 / 8 ms | faithful, 2 / 4 / 8 ms | faithful, whole (as today) |
| --- | --- | --- | --- |
| lone flight, 8 m base, a match's miss and drill | 2.0 / 4.0 / 8.0 | 2.1 / 4.1 / 8.0 | 5 to 17 ms |
| cluster from 5 m and 1 m, drive 1.5 m | 2.0 / 4.0 / 8.0 | 3.9 / 4.4 / 8.3 | 38 to 87 ms |
| core/bench, with debris | 2.3 / 4.1 / 8.1 | 2.8 / 4.6 / 8.3 | 72 to 77 ms |
| a match's hit | 2.0 / 4.0 / 8.0 | 6.0 / 6.2 / 10.1 | 27 ms |
| touching column of six struck | 2.9 / 5.3 / 8.2 | 10.8 / 10.2 / 10.4 | 166 ms |
| pile of seven struck | 2.7 / 4.5 / 8.3 | 9.7 / 9.6 / 11.9 | 298 ms |

A slice cannot stop inside a step: with the faithful set a struck pile's dearest steps (the
islands' eight substeps) cost 5 to 10 ms each under wasmoon here, so that is its floor
whatever the budget (impactbench's "worst frame", four steps, is 27 and 35 ms for the
column and the pile). Through the session (three computer matches, 69 throws, every call
timed through `kubbCall` with its answer's encoding): the longest call is 3.8, 5.4 and 9.2
ms at 2, 4 and 8 ms with the faithful set (3.8, 5.6 and 8.8 off), and no call of 2,368 ran
more than 2 ms over its budget, where the unsliced release took 9.6 ms at the median and
37 ms at worst (5.4 and 13 off). The recording's arrays grow as Lua's tables do; no slice
shows it (the plain throws' slices end within 0.1 ms of the budget).

**Ahead of the picture.** With one slice a 60 Hz frame and the picture from the release at
real time (slowed round the hit, as the clients play it), the least lead of the computation
over the picture, s of the throw (negative: the picture would have to hold that long):

| throw (faithful) | desktop, 2 / 4 / 8 ms | phone (est.), 2 / 4 / 8 ms | complete at, desktop 4 ms / phone 4 ms |
| --- | --- | --- | --- |
| cluster from 5 m | 0.50 / 0.53 / 0.57 | 0.27 / 0.47 / 0.52 | 0.17 / 0.43 s of a 1.68 s throw |
| cluster from 1 m | 0.22 / 0.25 / 0.33 | 0.15 / 0.20 / 0.22 | 0.23 / 0.70 s of 1.18 s |
| drive 1.5 m | 0.20 / 0.23 / 0.28 | -0.32 / 0.17 / 0.22 | 0.38 / 1.16 s of 1.27 s |
| core/bench | 0.83 / 0.87 / 0.88 | 0.39 / 0.70 / 0.85 | 0.28 / 0.85 s of 1.78 s |
| a match's hit | 0.80 / 0.80 / 0.83 | 0.65 / 0.75 / 0.80 | 0.12 / 0.27 s of 1.57 s |
| column of six, struck at the start | -0.04 / -0.01 / -0.01 | -1.02 / -0.27 / -0.01 | 0.68 / 1.47 s of 1.45 s |
| pile of seven, struck at the start | -0.54 / -0.12 / -0.01 | -1.42 / -0.77 / -0.36 | 1.01 / 1.83 s of 1.18 s |

With the physics off every row keeps ahead on the desktop, and on the phone all but the
two struck at the start at 2 ms (-0.23 and -0.63 s). The column and the pile are struck at
t = 0 here; a thrown baton reaches a pile after 0.2 to 0.9 s of flight, which costs almost
nothing (the lone flight: 7 ms whole) and is that much more lead.

**The bookkeeping.** The slices of a throw together take what the whole throw takes, within
the runs' noise (a few per cent either way: a clock read after every step, and a
coroutine's resume a slice). Through the session one step a slice costs 27 us a slice more
than the unsliced throw (the `advance` call through the door, its answer and the resume);
at 2, 4 and 8 ms the sliced calls of a throw take 5, 4 and 4% more than the unsliced
release (faithful; 9, 8 and 7% off).

## The frame (per-frame call pattern)

A browser makes one or two calls a frame:

1. **Aiming** (`need.kind == "throw"`): `frame({ dt, arm, plan, move, walk })` once a
   frame, and the aim calls (`setTarget`, `setStance`, ...) when input asks. Draw
   `view().items` (cache them; they change only after a throw), `out.aim`, `out.camera`
   and `out.dial`. When this browser plays the side, send `aimState()` to the pitch a few
   times a second; the others call `showAim(state)` when it arrives and keep calling
   `frame({ dt })` for their camera.
2. **The release**: `out.action` is set. Send it to the pitch, then play the recording.
3. **Playback**: `showAt(t)` once a frame with `t += dt * out.speed` (the returned
   `speed`: 1, slowing to the recording's `slow.rate` around the hit), until `done`.
   Draw `items`, `camera`, and the `burst` named ("clean", "king", ...). Skipping is
   `showAt(recording.duration)`.
4. **Then** `view()` and `need()` once, and back to 1, or to the raise or punishment
   screen, or the end.

A computer side runs through `frame({ dt })` as well: its aim shows for `cpuThink`, its
arm plays on the dial, and on release the browser with `cpu: true` gets the `action`.
Other browsers see the same think and arm and then hold at the release until the action
arrives.

Calls are cheap: `frame` is well under a millisecond; the release (the whole throw is
simulated to rest) is a few milliseconds natively. The release can instead
return at once and the throw be computed a few milliseconds a frame (`frame { slice }`,
then `advance` each frame before `showAt`; "Sliced throws", above).

### Example: a practice throw

```js
const engine = await Engine.create({ sources, wasmUrl });
let view = engine.newPractice({ surface: "grass" });
// each frame, while aiming:
const out = engine.frame({ dt, arm: pointerOnDial ? armDegrees : null });
draw(view.items, out.camera, out.aim, out.dial);
if (out.event === "release") {
  const rec = out.recording;
  let t = 0;
  // each frame, while playing back:
  const p = engine.showAt(t);
  draw(p.items, p.camera, null, p.dial, p.burst);
  t += dt * p.speed;
  // when p.done:
  view = engine.view(); // the flag, the verdicts, the circle on the next kubb
}
```

### Example: a match between two browsers

```js
// Browser 1 (hosts, plays A, throws for the computer)
a.newMatch({ seed: 42, cpu: "B", teams, start, raising: "hand" });
a.setControl({ sides: ["A"], cpu: true });
pitch.send({ type: "start", snapshot: a.snapshot() });

// Browser 2 (joins, a spectator here)
b.restore(msg.snapshot);
b.setControl({ sides: [], cpu: false });

// Browser 1, a frame of its own throw or the computer's:
const out = a.frame({ dt, arm });
if (out.action)
  pitch.send({ type: "action", action: out.action, hash: a.hash().hash });

// Browser 2, on that message:
const r = b.apply(msg.action); // the same recording, byte for byte
if (b.hash().hash !== msg.hash) resync(); // never happens unless a message was lost
play(r.recording);
```

Raising and punishment by hand work the same: the side's own browser sends `{ type:
"raise", choice }` or `{ type: "punish", x, y }`, everyone applies it. A late joiner
restores from any browser's current `snapshot()` and applies what follows; the tests
prove it stays in step.

## Determinism

Every browser runs the same wasm and the same Lua, so the same action on the same state
gives the same floats everywhere. What the session adds:

- **The action path is the remote path.** The actor's own throw is turned into JSON and
  back before it is applied (`json.decode(json.encode(action))` in `Session:frame`), so
  the actor and every other browser run exactly the same numbers. JSON numbers are read
  back with their kind: `F` makes floats, `I` integers (JavaScript writes 3.0 as 3).
- **No sequential random stream.** The Playdate's match keeps random generators that
  advance as the game goes; the web's every random draw is seeded from the match seed
  and a counter, so restoring needs no generator state:
  `mix(seed, purpose, n) = ((seed * 0x9E3779B1) ~ (purpose * 0x85EBCA6B) ~ (n *
0xC2B2AE35)) & 0x7fffffff`, fed to `core/autothrow.rng`. Purposes: 1 the computer's
  choice (n = throws so far), 2 the wind's turn (n = turn), 3 the gusts (n = throws); 21
  the pitch (n = 0; "The pitch").
  The computer chooses with `autothrow.choose(setup, rng, cpuScatter)`, with no level,
  as the Playdate's match does.
- **JSON is deterministic.** Sorted keys, integers as integers, floats as the shortest
  text that reads back to the same double (with `.0` when integral), so equal states
  give equal text and equal hashes.
- **The snapshot is the state before the throw is set up.** It holds `{ v, opts, save
(core/save.pack of the match), throws, finish, resignPending, side, lastThrower, mem
(the aim memory the set-up reads), settle }`; `restore` unpacks it and runs the same
  set-up (`advance`) again, so the restored throw is the very throw the others have.
  The aim memory is normalised (floats, booleans) as it is captured, so the acting
  browser and a restored one hold identical values. Cards are not in it; they are
  recomputed.

Native Lua and wasmoon are not mixed in one match: the desktop libm may round sin and
cos differently from the wasm's (docs/DETERMINISM.md). The tests check each on its own.

Measured (cpu against cpu, 228 throws, 28 turns): snapshots average 8.4 KB, at most
13.2 KB. A baton throw's recording is about 12 KB of JSON (142 frames, 2 moving bodies);
a big knock is larger, since every moving body has 7 numbers a frame.

## The recording

What a throw did, for the renderer and for a replay:

```
{
  frameDt, frames, duration, poseScale, seq,
  projectile { id, kind, how, long? },   // how: "baton" | "drill" | "lob"; long: see items
  items   [{ id, kind, team, x, y, z, qw, qx, qy, qz, toppled }],   // the pitch at the release
  bodies  [{ id, kind, team, start, frames, poses, touchT, toppleT, thrown, long? }],
  launch  { x, y, speed, loft, swivel, tilt, tumble, legal },
  landing { x, y, T },
  result  { flag, legal, down, toppled [ids], hit, distance, landX, landY,
            restCm, restText, restX, restY,
            verdicts { power, release, steady, side?, powerV, releaseV, sideV? }, back, stop,
            arrival? { att, turn },          // 1.8.0: how a baton met the first piece it touched
            blast? { t, x, y, r }, shieldHit? { t, x, y, z, id },   // 4.0.2: a game mode's throw
            ruling { text, short, code, n, parts [{ code, n }], winner } },  // matches
  timeline {
    firstContact { t, x, y, z, with }, firstHit { t, x, y, z, with },
    touches [{ id, kind, t }],
    bursts  [{ kind, id, start, anchor { x, y, z }, sure, takenBack, second? }],
    slow    { hit, from, full, to, rate },
    contacts [{ t, a, b, idA, idB, strength }], batonLanding { t, strength, surface },
    impacts  [{ t, x, y, id, with, thrown, speed, strength }],   // only while setImpacts is on
  },
  marker { x, y, r }                       // a drill's circle
}
```

`result.flag` is the throw's words for a baton: `"HELICOPTER"` (an illegal baton by the
standard rules), `"<n> DOWN"`, `"MISS"`; none for a kubb thrown in (its `restText` is its
line). `down` is the pieces it toppled.

`result.arrival` is how a baton met the first piece it touched, read from the world as
the contact was found (`throw.arrivalOf`): `att`, its attitude in its turning plane folded to a
line, degrees to the hundredth (0 upright, 90 level and end on, under 90 not yet turned level,
over 90 turned past it), and `turn`, a word for it: `"SQUARE"` within 20 degrees of level,
`"SHORT"` under, `"PAST"` over. Absent for a kubb thrown in and for a baton that touched no
piece. It is the flight's, the same on every client, and in no action or hash of its own.

`bodies` holds every body that moved, from its first moving frame. `poses` is a flat
array of integers, 7 a frame (`x y z qw qx qy qz` times `poseScale`, 1e5): pose j is
frame `start + j`, at time `(start + j) * frameDt`. Before `start` a body is where
`items` has it; after its last pose it stays there. Each drawable
`showAt` frame includes `projectileIds`, identifying the thrown piece among the
posed items, including during a sliced flight. A combined throw to go lists the
participating batons in A then B order. Changing the view preserves these IDs. `showAt` does this interpolation and
the cameras for you; the raw track is for a renderer that wants it. `slow` is the
playback speed curve: full speed until `from`, `rate` from `hit` to `full`, back to full
speed by `to`. `bursts` are known in full at the release (see below), so `sure` is true
and `takenBack` false on the web; the fields stay so the format matches render/burst.

A match's `ruling` carries codes beside its words, so a reader need not parse
the English: `parts` one `{ code, n? }` per part of the line, `code` and `n` the first
part's, `winner` the side that won when the throw ended the match. A baton's codes:
`miss`, `kingMiss`, `field` (n kubbs), `base` (n), `helicopter`, `ownHalf`, `baseEarly`,
`pushedOut`, `kingWin`, `kingEarly`, `resigned`. A kubb's: `inForNow`, `outForNow`,
`ownHalfOut`, then at the round's last kubb `in` (n thrown), `rethrow` (n), `punish`
(n), `lowered`, `rescue` (n), `ownHalf`, or `kingKubb` (the king toppled).

`timeline.contacts` lists wood-on-wood strikes in physics time
(seconds from release). Each `{t, a, b, idA, idB, strength}` gives both body
kinds and IDs. Keep the first positive normal impulse per unordered pair per
throw. Of its points in that same solver step use the largest peak impulse,
divided by 2 N·s and capped at 1. Rolling or later collisions of that same
pair stay quiet. Another pair has its own strike. `timeline.batonLanding` is
the thrown baton's first positive ground impulse, even if it struck wood first.
It gives `{t, strength, surface}` using the same curve and first-step peak.
Kubb throws have no baton landing. These fields and dial crossings are
presentation only. Old recordings may omit them. Snapshots and actions are
unchanged.

### Ground impacts

A scene may ring, puff or spray where something meets the ground (the Techno
scene's catalogue entry has `ring: true`). `setImpacts({ on: true })` asks for it: from the
next throw each recording's `timeline.impacts` lists, for the throw being shown, each time
a piece met the ground hard enough to matter, in time order:

- `t`: seconds from the release, the clock `contacts`, `touches`, `slow` and `showAt` use
  (play a ring at `t` as the playback reaches it, slow motion included);
- `x`, `y`: where, in the recording's frame like `firstContact` and the result's spots
  (the wide view un-turns them with the rest); the ground is `z = 0`;
- `id`, `with`: the piece and its kind, `"baton"`, `"kubb"` or `"king"`; `thrown`: it is the
  thrown piece (a baton or a thrown kubb) rather than one knocked over;
- `speed`: how fast it came down onto the ground (m/s, along the ground's normal), at
  least `throw.tune.impactSpeed` (0.8); `strength`: its push on the ground in the
  strike's step over 2 N s, capped at 1, the scale `contacts` uses. Scale a ring by
  either.

One strike is one impact: a piece's touches within `impactGap` (0.12 s) of its first make
one, at the point of the strongest push. A piece that bounces strikes again. At most
`impactMax` (64) a throw. The world reports every ground contact of any piece striking
faster than `restitutionSpeed` (`w.onGround`, set only while impacts are on); nothing is
gathered when they are off, and nothing here is in a snapshot, an action or a hash.

A worked example (scene `neon`, seed 1016, the computer both sides, the first baton that
felled a kubb: a direct hit on b1 at 0.87 s, whose slow motion runs from 0.77 to 1.14 s):

```
{ t: 0.954, x: -2.02, y:  8.22, id: "b1",     with: "kubb",  thrown: false, speed: 1.41, strength: 0.25 }
{ t: 1.121, x: -1.98, y:  8.47, id: "b1",     with: "kubb",  thrown: false, speed: 1.05, strength: 0.20 }
{ t: 1.292, x: -2.04, y:  8.73, id: "b1",     with: "kubb",  thrown: false, speed: 1.26, strength: 0.22 }
{ t: 1.300, x: -2.35, y:  9.87, id: "baton1", with: "baton", thrown: true,  speed: 2.86, strength: 0.37 }
{ t: 1.533, x: -2.64, y: 10.72, id: "baton1", with: "baton", thrown: true,  speed: 3.80, strength: 0.24 }
{ t: 1.558, x: -2.00, y:  8.98, id: "b1",     with: "kubb",  thrown: false, speed: 1.13, strength: 0.05 }
{ t: 1.750, x: -2.96, y: 11.06, id: "baton1", with: "baton", thrown: true,  speed: 2.07, strength: 0.09 }
```

The kubb strikes the floor at 0.95 s, a tenth of a second after the hit and inside the
slow motion, and tumbles on along the throw three more times; the baton carries on, meets
the floor beyond the base line at 1.30 s and skips twice. A Techno renderer draws seven
rings, the strongest (by `speed`) the baton's skip at 1.53 s.

## Scenes

The engine owns the scenes (core/scenes; Jamie, 2026-11-21: "a Scene should
have an allowed set of surfaces and pitch types"). `scenes()` returns the catalogue:

| id | name | surfaces (default first) | sets | flags |
| --- | --- | --- | --- | --- |
| `day` | Park | grass | classic | |
| `beach` | Beach | sand | classic | |
| `night` | Camping | grass | classic | dark |
| `tournament` | Tournament | grass | usa | |
| `court` | Court | foam | classic | still |
| `snow` | Snow | snow | minnesota | |
| `bw` | Black & White | grass | classic | mono |
| `neon` | Techno | grid | classic | dark, ring |
| `mars` | Mars | regolith | nasa | still |

The three rows are identified by `group` (`everyday`, `demanding`, `unreal`) in
display order. `still` is true for Court and Mars. Their games use no wind. The
pitch descriptor includes board or rock geometry for renderers.

`choices` is the option keys a scene leaves to the player (`[]` for every scene: a
scene, its surface and its set are one unit): show a Surface row (or a Kubbs row) only where it names one, or
build the card from `pitch.optionRows` (docs/PITCH.md). `dark`: a night sky, draw light on
dark. `ring`: a ground impact rings ("Ground impacts"). `mono`: black and white only (the
Playdate's own look). `sweden` and `wisconsin` are in no scene; an older match or save
that carries them still loads and draws them. The stored ids of three scenes are older
than their names: `day` is Park, `night` Camping, `neon` Techno.

`grid` is the Techno scene's floor, a fourth surface (docs/notes/physics.md "The grid"):
flat and electronic, the same throw doing the same thing every time, pieces gliding
farther than on grass and stopping dead when slow. A client needs nothing for it beyond
drawing its scene; the game file's Surface line reads `Grid`.

## Wood

The pieces as 3D models (core/wood.lua; Jamie, 2026-12-04: "the models themselves should be
in the engine"). No session is needed and a job in flight does not refuse them.

- When `engineVersion.features` includes `pieceGeometry` after `useTune`, read
  `wood.geometry` once per engine. The dictionary keys are kubb, king, baton and
  stake. Each entry contains its size, `outline` (unique mesh vertices in local
  meters, triples in x, y, z order), `static` and for moving pieces `mass` (kg),
  `center` (m) and principal `inertia` (kg m²). Blocks carry `sideRadius`,
  `endRadius`, `section` and `endSection` (x, y, outward x, outward y).
  The King also supplies `crownDepth`, `crownTip` and `crownGroove` in
  meters and a normalized `crownProfile`. See [piece checks](PIECES.md).
- `kubbCall("wood.piece", { kind, set, look, team })` -> `{ kind, size, mesh, paint }`.
  `kind` is `kubb`, `king`, `baton` or `stake`. `size` is the piece as the
  engine plays it with the tune in force. The 3.2 pointer and touch tunes
  return `{ w, h, bevel, sideRadius, endRadius }` for a block, with `bevel = 0`.
  Batons and stakes return `{ length, r, rim }`. All lengths are in meters.
  A stake is the part above the ground, with core/pitch's radius and the
  world's `stakeHeight` tall, its rims eased `wood.stakeRim` (2 mm); stand it with its middle
  at half its length. Its paint is the scene's stake tones (`look` names the scene).
- `mesh`: one piece of wood in the engine's local frame (z the long axis, centred), as flat
  arrays: `positions` and `normals` (x, y, z each), `uvs` (u, v), `indices` (0-based, three
  per triangle, counter-clockwise from outside) and `parts` (per triangle: 0 the sides, 1
  the top end, 2 the foot). In 3.2 the Kubb and King have rounded sides
  and end returns. The King has two grooves in each direction, giving
  nine tips. Drawing and contact read the same profiles from `core/piece.lua`.
  The solver uses analytic surfaces and sampled contacts. The mesh is a
  triangulation for drawing. See [model limits](PIECES.md#ownership) for
  the crown and ground approximations. A baton has flat ends with rounded
  rims. On a block's sides u runs once round it and v runs from the foot
  (0) to the top (1). On each end u, v
  are x, y across it. On a baton u runs round it and v from one end to the other.
- `paint`: `{ light, roughness, sides, top, foot }` (a baton's has `sides` only). `light` is
  `lit` (shade it with the scene) or `unlit` (its colours as they are: Camping, Black &
  White, Techno). Each part is `{ base, rects }`, each rect `[u0, u1, v0, v1, rgb]` painted in
  order over the base; colours are 0xrrggbb integers. What it paints: a set's bands (the
  head band over the top), the king's carved crown in the crown's colour (its sides from the
  notches' bottom up, and its carved top), Techno's and Black & White's line down each corner, the baton's rings.
- `kubbCall("wood.sets")` -> `{ sets, order, names }`: each painted set's `bands` (`[from,
  to, rgb]`, of the height from the foot), `head`, and the `detail` and `emblem` a flat
  client draws; `order` every set id, classic (plain wood) first, and `names` each one's
  name to show.
- `kubbCall("wood.field", { advantageY })` -> core/field's `describe`: the
  pitch's painted lines as `lines` (`[x0, y0, x1, y1]`, each along an axis, `lineWidth` m
  wide: the sidelines, the baselines, the centre line's dashes, then the advantage line's
  when given), the `stakes` (`{ x, y }`), and `halfWidth`, `length`,
  `center`, `stakeRadius` and `stakeHeight`, in world metres (y from Team A's baseline).
- `kubbCall("wood.palette", { scene })` -> `{ scene, palette }` (core/palette.lua):
  what the scene paints, the web's values. An id the catalogue does not have answers Park's
  (`scene` says which). With no scene, `{ scenes }`, every scene's. A palette is
  `{ ground, wood, stake, ink, kingMark }` (Black & White adds `batonShade`): `ground`'s
  `pitch`, `rough`, `speck`, `sky`, `haze`, `line` and a scene's own (`stripe`, `edge`,
  `rim`, `glow`, `floor`, `grid`, `sheen`, with `gridEvery` in m, `gridAlpha`, `reflect`,
  and the flags `noSpeck` and `mono`); `wood` and `stake` are a flat renderer's tones (`top`,
  `light`, `shade`, `end`, `endShade`, `grain`, `grainShade`, `ring`, `bevel`, and `halo` for
  a glowing piece). Every colour is an 0xrrggbb integer; a key ending in `Alpha` is that
  colour's opacity, present only where it is not opaque. The 3D pieces' own paint stays
  `wood.piece`'s.
- A palette also has the rest of what the web paints the scene with, at its
  values (src/render/palette.js and its scenes' modules, 2026-12-08), for a client that
  draws as much: `sky` (`top`, `low`, Camping's `mid`: the sky's gradient, where
  `ground.sky` is what the ground fades to), `cone` (the Kid line's cones, unused: the paint stays so a served look agrees with 2.1.0: `cone`, `band`,
  `ink`; Park, Beach, Snow, Tournament), Camping's `kingWood` (the king's glowing tones) and
  `baton` (a baton by moonlight), Techno's `team` (`A` and `B`: `lit`, `dim` while the
  piece lies, `deep`, `dimDeep`), `kingDim` and `baton` (`edge`, `body`, `core`), and
  `scenery`: what stands round the pitch and the scene's effects, by the web's names (Park's
  trees, kite and bench, Beach's sun, sea and umbrellas, Camping's moon, stars, dust and
  woods, Techno's sparks and arena, Snow's banks and pines, Tournament's neighbours, cards
  and tents). A list in `scenery` is colours a renderer takes in turn.
- `palette.linesRead(id, ground)` (core) says why a ground's field lines would not read, or
  nil: at least 3:1 (`palette.LINE_CONTRAST`) against the pitch and any stripes, a
  see-through pitch measured over its floor, Mars's kept 2.8 (`palette.LINE_KEPT`), Black &
  White not measured. The bundled palette keeps it (test_wood) and `look.apply` refuses a
  look that breaks it.
- Under a served look (`look.apply`, "Look" below) `wood.palette`,
  `wood.sets` and `wood.piece` answer with its colours.

## Look

How the game looks, as one document a host serves (session/look.lua; Jamie, 2026-12-08:
"judiciously move those static definition items into data that we serve"): the scenes'
colours (`wood.palette`) and the pieces' paint (`wood.sets`, the bare wood, the king's crown,
Camping's glow and Techno's light), so a client is recoloured from the web without a
release and keeps what it bundles as the fallback. Feature `"servedLook"`. No session is
needed and a job in flight does not refuse them.

- `kubbCall("look.doc")` -> the look in force (the bundled one until `look.apply` takes
  another): `{ format, scenes, sets, pieces, hash }`.
- `kubbCall("look.make", { over })` -> `{ ok, why, look }`: the bundled look with `over`, a
  part of a look with no `hash` (its text or the object; `{}` or none: the bundled look),
  laid over it, checked as `look.apply` checks, and hashed. Changes nothing. A host that
  serves a look writes it with this (the web's build), never by hand, so its hash is the
  engine's.
- `kubbCall("look.check", { look })` -> `{ ok, why, hash }`: whether `look.apply` would take
  it. Changes nothing.
- `kubbCall("look.apply", { look })` -> `{ ok, why, served, hash }`: lays a served look (its
  text, as the web serves it, or the object) over the bundled one; then `wood.palette`,
  `wood.sets` and `wood.piece` answer with it. A second call replaces the first; `{ look:
  null }` or `{}` goes back to the bundled look. `ok` false and `why` when the look is
  refused: then nothing changes, and the look in force stays whole (never part of one).
  `served` says whether the look in force is a host's; `hash` is its hash.

The document (`format` 1):

- `scenes`: `{ <scene id> = <a palette, as wood.palette has it> }`.
- `sets`: `{ <set id> = { bands, head, detail, detailRgb, emblem, emblemRgb } }`, as
  `wood.sets` has them (classic is plain wood and is not a set).
- `pieces`: `{ wood, marsWood, crown, neon = { body, team = { A, B }, king, baton }, night =
  { kubb, king, baton, crown } }`: the bare wood, Mars's, the king's crown in the daylit
  scenes, Techno's dark body and lit edges, and Camping's glow (core/wood's `WOOD`,
  `MARS_WOOD`, `CROWN`, `neon`, `night`).
- `hash`: FNV-1a 32, 8 hex digits, of the canonical JSON of the other fields (keys sorted,
  no spaces, a whole number written without a point, as the engine writes them).

What `look.apply` (and `look.make` for its part) takes, strictly:

- only the fields above, `format` 1, and a `hash` that matches;
- only scene and set ids this engine has, and in each only the keys the bundled entry has;
  a part may leave any key out (the bundled value stays);
- a colour an integer 0 to 0xffffff; a key ending in `Alpha`, and `reflect`, a number 0 to 1;
- a list of colours (in a scene's `scenery`) whole: an array as long as the
  bundled one, each a colour;
- every field line still readable on the pitch under it (`palette.linesRead`: 3:1, Mars's 2.8, a see-through pitch over its floor);
- what is not paint (`gridEvery`, the flags `noSpeck` and `mono`) only as the bundled look
  has it;
- a set's `bands` a list of 1 to 8 `[from, to, rgb]` with 0 <= from < to <= 1, its
  `detail` one of `stars`, `cross`, `wave`, `cheese` and its `emblem` one of `star`, `cross`,
  `northstar`, `cheese` (the kinds the renderers draw);
- text at most 64 KB.

What a served look cannot change: the pieces' shapes (block, king, baton, stake, the
crown's cut, the bevel), the widths of the lines and rings the paint draws, a scene's
surface, which sets a scene offers, the ground and its things, and anything a match reads.
Nothing in the physics, the rules, a snapshot, a hash or a replay reads the paint
(`tests/node/look.test.mjs` plays golden matches under a recoloured look and finds every
hash), so a look moves no hash, and two clients under different looks share a match.
A new scene, set, key, detail or emblem is an engine release first; a served look made by a
newer engine that has one is refused whole by an engine without it, which keeps its
bundled look.

## Badges

What a player earns across their matches, worked out the same way by the api and every
client (session/badges.lua, session/badgefacts.lua; docs/BADGES.md has the badges, their
levels and the facts in full). No session is needed, none is touched, and a job in flight
does not refuse them. Nothing a match reads changes: no hash moves.

- `kubbCall("badges.facts", { setup | start, h0?, log, engine?, names?, checkCpu?,
  checkThrows?, date, where, series? })` -> `{ ok, match, seats }` or `{ ok = false, why }`:
  the match played again from a replay's inputs, and each seat's facts as a flat record the
  api keeps. `date` `"YYYY-MM-DD"`, the day it was played; `where` `"pitch"` or `"device"`;
  `series` the pitch document's best of, with this game in it. Refused when the log does
  not rebuild on this engine or is not over at its end.
- `kubbCall("badges.count", { matches, season? })` -> `{ badges = [ { id, family, count,
  level?, next? } ], levels, adornment }`: one player's badges from their records,
  oldest first (Win streak reads the order).
- `kubbCall("badges.diff", { before, after })` -> `{ changes = [ { id, family, name, from?,
  to } ], adornment = { from, to } }`: the levels gained (never lost).
- `kubbCall("badges.season", { date } | { season })` -> `{ ok, season, start, ends }`: a season
  starts on the first Monday of its month.
- `kubbCall("badges.adornment", { levels })` -> `{ step }`: 0 to 3, at 10, 30 and 60 levels.
- `kubbCall("badges.list")` -> every badge's id, family, name, words and level counts.

## Banter (3.2.1)

The bots' emotes: when a computer player plays a match with a person in it, it reacts to
the moments that mean something with an emote from the catalog (session/banter.lua). One
decision for every client, so a bot behaves alike on the web, the Apple apps and Android.
Nothing a match reads changes: no hash moves, and the draws are a hash of the match seed
and where the match stands, never a throw's stream, so every client of a shared pitch
draws the same for the same actions.

- `banter {}` -> `{ emote = { side, player, name, level, id, delay, moment, withPerson } }` or `{}`:
  call it after each action has been applied (after a run of the computer's throws is
  fine: it reads every baton since its last call). `side` and `player` are the bot's,
  `id` the emote, `delay` the milliseconds to wait after the throw has settled before
  showing it, `moment` what it reacts to, `withPerson` whether the bot's side has a person
  on it (a device playing that side shows it at the near place, else the far). The first
  call of a fresh match may greet.
- `banter { emote = "<id>", side?, now }` -> the same, an answer to the person's emote
  `id`, sent from `side` (default: a side with a person) at `now` (milliseconds, the
  client's clock).
- `banterIds {}` -> `{ ids }`: every emote a bot may send (a client checks them against its
  catalog and drops one it does not know).
- Nothing in a replay, in practice, or in a match of bots alone. Its memory (the caps, how
  far a side fell behind) is kept beside the session, never in its snapshot or hash, and
  starts again with each new session or restore: the call that makes the session records
  where the match stands, so the first `banter` after an action (or a `cpuPlay`) still
  reads it. A session made before anything was thrown may greet on its first call; one
  restored part way through says nothing about what came before.

What a bot says (banter.MOMENTS, banter.ANSWERS; each a chance and a short list a level):

| Moment | When |
| --- | --- |
| hello | The match's first call, before anything is thrown: the bot across from a person greets. |
| king | The king toppled to win: the winner's bot celebrates, the loser's tips its crown. |
| early | The king toppled early (the thrower loses), by a baton or by a thrown kubb in the inkast. |
| kingMiss | A king shot that missed. |
| triple, double | Three or more, or two, field kubbs with one baton. |
| base | A base kubb, when two or fewer are left in that half (the king is coming into reach). |
| miss | The turn's last baton missed with field kubbs still standing (the other side gets the line). A person well behind (two base kubbs or more) is never teased: beginner and club encourage, pro says nothing. |
| penalty | A penalty kubb in an inkast. |
| comeback | A side that trailed by three base kubbs is level or ahead. |
| answer | The person sent an emote: a greeting back for a greeting, a grin for a tease, comfort for a sorrow. |

- **Who**: the bot that threw reacts to its own throw; to a person's throw the bot across
  the pitch reacts, and a bot teammate cheers when no bot is across.
- **By level**: beginner is friendly and chatty, club sporty with some cheek, pro cool and
  sparing (lower chances, drier emotes). A king is answered nine times in ten or more.
- **Caps**: one small reaction a side a turn, two actions apart; the big moments (hello,
  king, early, triple, comeback) may break them. An answer at most every 6 seconds a bot,
  never to the same emote twice running.
- **Clients**: play it at the bot's place with the bot's name, as an emote from that seat,
  after `delay`; drop it if a person's throw has started by then. Bots own no chips and earn
  nothing: nothing is counted, tallied or sent to a pitch server.

## The pitch

Under the pointer and touch tunes (the web and the iPhone; `world.tune.ground`, put in by
tune/faithful.lua) a match is played on a pitch of its own: a place with a material and
what stands on it (core/ground; docs/notes/physics.md "The pitch"). Every pitch is exactly
flat, the plane z = 0. The core's defaults keep the plane with the surface's texture,
which is what the Playdate plays on.

- **One pitch a match, from its seed.** `mix(seed, 21, 0)` (purpose 21,
  `session.GROUND_PURPOSE`) seeds it; the scene sets its patches (core/scenes entries'
  `ground`: their share and scale, and the obstacles) and the surface its material
  (`world.surfaces[...].field`). Both sides, every throw, every client, a restored match, a
  replay and a `rebuild` stand on the same pitch. Practice plays seed 0's pitch of its scene. Black & White takes
  Park's (it plays grass alone). The Tournament's neighbouring pitches
  play on the plane (they are scenery).
- **It never changes during a match.** Nothing a throw does marks the ground: the
  pitch at the last throw is the pitch at the first, and a snapshot carries no ground state.
  Fetch `ground` once a match (and again after `new`, `restore`, a practice surface change or
  a replay of another match).
- **What it does.** Each surface's own contact (how sand, grass, snow, foam, grid and
  regolith stop, grip and return wood), and where the scene has them, the material's patches
  (harder and softer ground, thicker and thinner turf) set each contact's friction, bounce
  and yield and a lying piece's drag. There is no fall, relief or root: a kubb set down stands plumb on z = 0. The drilled kubb is not caught by rule on
  this ground (`world.tune.deadLanding = 0`): it stops, skids, kicks or tumbles by its
  contact.
- **Drawing it.** Feature `"ground"` in `engineVersion().features`. `ground({ step })`
  returns `{ on = false }` where the tune keeps the plane, else `{ on = true, pitch = { seed,
  scene, surface, flat, x0, y0, step, nx, ny, top, bottom, h, slopeX, slopeY, hard, thick }
  }`: the field sampled every `step` m (0.25 unless given; 0.1 to 1) from (x0, y0) =
  (-3.5, -3.5) to (3.5, 11.5), the pitch and a margin round it, in pitch coordinates (Team
  A's world frame: x across, y from A's baseline to B's), row by row along y, each row along
  x (sample (i, j), counted from 0, is index j nx + i + 1). `hard` and `thick` are the
  material in hundredths, -100 (soft, thin) to 100 (hard, thick), 0 everywhere on a pitch
  of one material (Beach, Court, Techno). All integers. `flat` is always true, `top` and
  `bottom` are 0 and every entry of `h`, `slopeX` and `slopeY` (a height in mm and its
  change in mm a metre) is 0: they are kept, one a sample, so a client that reads them
  still works (docs/CLIENTS.md "1.11.0"). Cache this grid for the installed
  pitch. A client in Team B's view frame turns it as it turns everything (core/frame). The
  pieces' heights (`z` in the items and the recording) are on the plane z = 0.
- **Fixed obstacles.** A pitch with fixed boxes includes `pitch.obstacles`. Each entry
  has `id`, `kind`, centre `x, y, z` and half-extents `hx, hy, hz`, all dimensions in
  metres. The boxes align with the pitch axes. A client draws these once with the pitch,
  using the same half turn for side B as it uses for the ground. A throw's `firstHit`
  and recording touches may identify one by its id. Court's four boards use this
  list. The six pins are the usual stake items.

## Tunables

A host changes the game only through a tune: `tune/<name>.lua`, each value with its
reason in a comment, chosen once by `useTune` (see "Starting"), whose `tune.apply()` puts
its values into the core's tables. The pointer tune (`tune/pointer.lua`, the web's) is:

- **core/swing**: `swingStartDps` 300 (core 200: a pointer let down by hand drifts back
  at 300 to 400 deg/s), `speedWindow` 3 frames (core 2: at 60 fps two frames are 33 ms and
  one empty coalesced pointer frame would read as a stop), `releaseStopDps` 150 (kept),
  `fullFlickDps` 1200 (core 1000: a pointer flicks faster than a crank; set by the browser sweeps in the web's docs/CLIENT.md), `pullFrames` 3
  (the same 50 ms as the core's 2 device frames), `roughFull` 4.0 (core 3.0: coalesced
  events make an honest drag look rough), `maxSamples` 600 (10 s at 60 fps).
- **core/autothrow** uses `plan.timedLaunch` on Standard in 3.2. The
  computer chooses the aim and makes its skill errors in the controls
  before release. See `tests/lua/session/test_shared_hand.lua`.
- **The dial** (`tune.dial`): `pressArmDeg` 30 (a press within 30 degrees behind 6 counts
  as starting at the bottom; a crank has to cross 6, a finger lands anywhere),
  `upFeedS` 0.25 and `upFeedDt` 1/60 (lifting the pointer while swinging forward feeds
  stopped frames until the core's stop test releases).
- **The throw** (`tune.throw`): `frameDt` 1/60 (a recorded pose for every displayed
  frame), `slewDt` 1/60 (the impact camera's slew is integrated in fixed steps so it is a
  function of shown time), `burstLift` 0.12, `cpuThink` 0.9 and `cpuScatter` 1.0 (the
  Playdate's), `poseDecimals` 5.
- `throw.tune` in `session/throw.lua` copies scenes/throw.lua's own tune (walk speed,
  pitch half-width, snap radius, the arc's points, the impact camera's swing) unchanged.

`tune/pointer.lua` applies `tune/faithful.lua` and `tune/faithfulplan.lua`.
These set the [3.2 pieces, contact and throw plan](PIECES.md). The touch tune
uses the same settings. A core-only Playdate build uses its own defaults.

## Differences from the Playdate

- **The whole throw is known at the release.** The Playdate simulates the flight while
  it plays it, paced by the device; the web runs it to rest in the release call and
  plays the recording back in real time (or a slice a frame ahead of the
  picture, "Sliced throws": then, until the throw is complete, `showAt` decides as the
  Playdate does and the finished throw's answer replaces it). So bursts are decided with the end known: a
  burst is shown only for a piece that ends toppled (never shown and then taken back),
  and a later king fall is a second burst.
- **Real-time playback.** `showAt(t)` is a pure function of shown time: the impact
  camera's slew toward the hit is integrated in fixed `slewDt` steps from the start, not
  frame by frame, so every browser shows the same picture at the same `t`, and seeking
  works.
- **Absolute pointer aim.** The dial takes the pointer's angle each frame instead of the
  crank's change; a press inside the dead zone arms at once (`pressArmDeg`); lifting the
  pointer while swinging forward releases; lifting it while winding lets the arm down.
  The circle and the stance can be placed directly (`setTarget`, `setStance`) as well as
  moved by keys.
- **Seeded draws instead of running generators** (see "Determinism").
- **Actions.** Every change to a match is an action any browser can apply; the Playdate
  has one player at one device.
- **Cards don't block.** The handoff, pass and settle cards are in `need.card` for the
  screen to show; no call waits on them.
- **The computer's think and swing** play the same, but a browser that does not throw
  for the computer holds at the release until the action arrives.

Not carried over: the Playdate's device pacing, frame telemetry and time budget; render
bursts' provisional states; the readout and trace overlays; the sheet viewer; saving to
the datastore and the persisted history (the web keeps its own); the how-to; the raise
screen's crank-tip camera and look-around (the web gets the poses and draws its own);
the sequential random generators.

## Tests

- `make test-session`: `tests/lua/session/` under desktop Lua 5.4, in a Lua state of
  its own (it loads the pointer tune, which changes the core's tables): the host's calls,
  aim and dial, practice throws and the drill, matches, raising and punishment, snapshot
  and restore, resigning, a change of thrower, replays, the wide view, and
  (`test_check.lua`) a server's checks: the computer's throws made again, a person's
  dial and touch throws held to `checkThrow` and the forged cases refused, a renamed
  start, and a replay's document against a real pitch's.
- `make test-wasm`: `tests/node/session.test.mjs` under wasmoon, loaded from the bundle:
  the host's calls, a practice throw, the multiplayer proof (one Lua state plays a whole
  match with the computer on one side and scripted dial swings on the other, a second
  only applies its actions, a third restores mid-match; after every action the
  recordings are identical and the hashes equal) and a replay.
- Names: `tests/lua/session/test_names.lua` (desktop) and `tests/node/names.test.mjs`
  (wasmoon) check the `names.*` calls, the same fingerprint of 300 seeds' names on both,
  and a JavaScript check built from `names.words` alone against `names.valid`.
- Neighbours: `tests/lua/session/test_neighbours.lua` (desktop) and
  `tests/node/neighbours.test.mjs` (wasmoon): opening, the first recordings and their
  pace, a client's model from the events alone equal to `view` after every call, a match
  ending and the next setting out, the budget, the same events from slices of any size
  (a crowded raise searched in slices among them), and the player's session's snapshots
  and recordings unchanged by neighbours run in the same Lua state. The wasmoon test pins
  one seed's events by their hash.
- Badges: `tests/lua/session/test_badges.lua` (desktop) and
  `tests/node/badges.test.mjs` (wasmoon): the season rule, counting, `diff`, the adornment,
  and a match's facts against its sheet, the same text in two Lua states (docs/BADGES.md
  "Tests").
- Computer players: `tests/lua/session/test_computers.lua`: names, the throwing order
  with mixed teams, each computer at its own level, team decisions, the thrower action,
  no Kid and the refusals, the match's `cpu` option, the game file and names.check, one device,
  and a host change mid-throw.
- A shared match you do not have to trust: `tests/lua/session/test_trust.lua`
  (each attack of the security review refused: a throw, a raise and a baton to go for the
  other side, a resignation for the other team, an observer's action, a forged computer
  throw, a throw off the dial, a forged head, an impossible board, a start that is not a start, a 1.4 snapshot and another
  match engine's snapshot; the blind throw to go's lies; and honest play taken, rebuilt
  and in step), `tests/lua/session/test_honest.lua` (the Gym's recorded hand through the
  live check), `tests/lua/pitch/test_decide_verify.lua` (decide's verify and
  `tests/pitch/vectors-1.5/`) and `tests/node/trust.test.mjs` (the calls from the bundle
  under wasmoon, between two Lua states, and SHA-256 against Node's).
- `make golden-check`: the golden hashes, the gate for hash-neutral changes
  (docs/DETERMINISM.md). m20 and m21 are a person with a computer partner and a
  team of computers at mixed levels. Every throw and baton to go of the corpus
  is held to the live check as it is played; m28 and m29 are the checked apply with a
  rebuild and the blind throw to go.

For private throw reports, `reportThrow` returns the last action sequence, result and
settled piece poses in the thrower’s frame. After an opening throw to go, the report
includes both batons and the king in the recording’s frame, including when both sides
must throw again. An opening round has no action sequence. For practice it also returns
`practiceBefore`, opaque engine JSON for the pitch immediately before that throw.
Pass it to `restorePractice { checkpoint }` and then `apply` the recorded throw
action to reproduce its contacts even when the full practice history is unavailable.
