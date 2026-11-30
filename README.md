# The Kubb Engine

The rules, physics, notation and session of Kubb: Throwing Wood, as pure Lua 5.4: the
rules engine (`core/rules`), the physics (`core/world`, `core/collide`, `core/body`; the pitch a match is played on,
`core/ground`), the
throw and the computer player (`core/throwplan`; `core/read`, `core/plays`, `core/cpu` and
`core/autothrow`, docs/notes/computer-player.md), matches
(`core/match`) and the Planet Kubb Notation writer (`core/notation`, `core/gamefile`);
the session (`session/`), a practice pitch or a match behind one door, `kubbCall`,
with JSON in and out (docs/SESSION.md); and the pitch (`pitch/`), a shared pitch's
document and who acts in it, behind the same door (docs/PITCH.md); and generated names for
players and teams (`core/namegen`, `core/namewords`, docs/NAMES.md); and the scenes a match
is played in and the surfaces and kubb sets each allows (`core/scenes`,
docs/notes/scenes.md); and record mode, a real game scored throw by throw and written as
Planet Kubb Notation, behind the same door (`core/record`, docs/RECORD.md; since 1.1.0).
It has no drawing,
input, network or file access; a client supplies those.

The core was extracted from the Playdate game (`playdate-kubb`, `source/core/`) and the
session and the pitch from the web game (`kubb.thingelstad.xyz`, `lua/web/` and
`src/net/`), at the commits recorded in `engine.json`.

## Layout

- `core/`: rules, physics, notation.
- `pitch/`: a shared pitch's document, its reducers, who acts, the pitch's engine.
- `session/`: the session and its API (`session/api.lua`), the pitch's calls too.
- `tune/`: a host's values for the core's tune tables (`tune/pointer.lua`, the web's;
  `tune/touch.lua`, the pointer's with the touch pendulum's constants).
- `version.lua`: the engine's version.

## Clients

Four clients run this engine unchanged:

- the Playdate game (`playdate-kubb`),
- the browser version at throwingwood.com (`kubb.thingelstad.xyz`),
- the iPhone and iPad app (`throwingwood-ios`),
- Kubb: Pitchside (`pitchside`), which scores real games in record mode.

Each vendors a tagged release (`vX.Y.Z`) byte for byte and never edits its copy: the
Playdate takes `core/`, the web, the iPhone and Pitchside the whole engine, as files or as
the bundle (`make bundle`: `build/kubb-engine-sources.json`, one JSON module map, and its
sha256). `engine.json` holds the engine's name and version, a sha256 for every engine
Lua file and the bundle's, so a client can check its copy.

- [CHANGELOG.md](CHANGELOG.md): every release, newest first, each with whether its throws
  changed, what it shares a match with and what a client must do.
- [docs/CLIENTS.md](docs/CLIENTS.md): what each client does to take the newest release, and
  release by release.
- [docs/VERSIONING.md](docs/VERSIONING.md): the version rules.
- [docs/DETERMINISM.md](docs/DETERMINISM.md): why the reference results are wasm's.
- [docs/SECURITY.md](docs/SECURITY.md): who the engine trusts in a shared match, what it
  checks, what it cannot, and how to report a problem.

## Loading

Every module uses Playdate's `import "core/<name>"` and stores itself on the global
table `tw` (made in `core/tw.lua`). On the desktop, `tests/lua/run.lua` defines an
`import` that loads `<repo>/<name>.lua` once, the same way. A host loads the session
with `import "session/api"`, then calls `useTune` and, if it likes, `setClient` before
the first match (docs/SESSION.md "Starting").

## Tests

Needs Lua 5.4 and Node; run `npm ci` once (wasmoon, for the wasm tests).

- `make test`: the core's Lua tests (`tests/lua/`), the session's
  (`tests/lua/session/`) and the pitch's (`tests/lua/pitch/`, with the frozen vectors in
  `tests/pitch/vectors/`), the notation gate over `tests/fixtures/games/`, its refusal
  cases (`tests/fixtures/bad/`) and record mode's games (`tests/fixtures/record/`), the session under wasmoon, the golden hashes, the
  `engine.json` check, the play reference's check (`make refcheck`) and the names check.
- `make golden`: rewrite the golden hashes (only with a minor version bump);
  `make golden-native`: how far desktop Lua agrees with them.
- `make bundle`: the engine as one JSON file in `build/`.
- `make manifest`: rewrite `engine.json`'s hashes after an intended change.
- `make games`: 500 seeded rules-only games and 15 physics matches (5 standard, 5 Kid, 5
  with computer players in teams at mixed levels), every one gated.
- `make physfuzz`: the physics fuzzer (a measuring tool).
- `make realgames`: optional; needs a pk-kubb-score checkout (`PK_KUBB_SCORE`).
- `make batonvalue`: optional, the same checkout; the batons a position costs
  (docs/notes/real-games.md "Baton value").
- `make value`: the computer's value table (`core/valuedata.lua`) from 300 Gym matches a
  level, printed beside the real games' when that checkout is there; then `make manifest`
  (docs/notes/computer-player.md "Value and the turn planner").
- `make sync-notation`: refresh `tests/vendor/pk-kubb-score/` from that checkout's latest
  tag, or `PKTAG=`.
- `make names`: rewrite `tests/names/`, every generated name, after a change to the
  words (docs/NAMES.md); `make test` fails while they are stale.
- `make gym`: the Kubb Gym's scorecard (docs/notes/gym.md), a measuring tool.
- `make mjref`: optional; needs a Python with `mujoco` and `numpy` (`MJPY`).

The notes in `docs/notes/` explain the rules engine, the physics and the tools.

## License

The engine is under the [MIT license](LICENSE). The Planet Kubb Notation test tools
are also MIT-licensed. Their [vendor notes](tests/vendor/pk-kubb-score/README.md#license)
include the Peggy attribution.
