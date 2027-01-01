# The Kubb Engine

The Kubb Engine runs the rules, physics, computer players and scoring for
Kubb: Throwing Wood in pure Lua 5.4, with the physics also in C
([docs/NATIVE.md](docs/NATIVE.md)). Clients handle input, drawing, storage
and networking. The [session](docs/SESSION.md) and [shared pitch](docs/PITCH.md)
use one JSON interface, `kubbCall`. [Record mode](docs/RECORD.md) scores a
real game in Planet Kubb Notation.

The game is at [throwingwood.com](https://throwingwood.com/), where the
[engine page](https://throwingwood.com/engine/) explains the engine without the code.

## Releases

Vendor the newest [tag](https://github.com/jthingelstad/kubb-engine/tags) and verify the
files against its `engine.json`. The [changelog](CHANGELOG.md) says what changed in each
release and the [client guide](docs/CLIENTS.md) what a client does to take it. Clients play
a match together only on the same major.minor version.

- [Timed release](docs/SESSION.md#arc-and-timed-release-32) explains POWER
  and steering. People and the computer share the same timed launch.
  [Slider controls](docs/SESSION.md#the-controls) cover ARC, TILT and SPIN.
- [Piece dimensions and checks](docs/PIECES.md) explain what comes from the
  rules, what we estimated and where contact and rest still need measurements.
  `core/piece.lua` defines the profiles. `core/wood.lua` supplies meshes and paint.
- [Determinism](docs/DETERMINISM.md) explains how to check a release against
  recorded matches on the reference platform.

The core was extracted from the Playdate game (`throwingwood-playdate`, `source/core/`) and the
session and the pitch from the web game (`throwingwood-web`, `lua/web/` and
`src/net/`), at the commits recorded in `engine.json`.

## Layout

- `core/`: rules, physics, throws, computer players, matches, notation,
  [names](docs/NAMES.md), scenes, pieces and camera data.
- `pitch/`: a shared pitch's document, its reducers, who acts, the pitch's engine.
- `session/`: the session and its API (`session/api.lua`), the pitch's calls too.
- `tune/`: a host's values for the core's tune tables (`tune/pointer.lua`, the web's;
  `tune/touch.lua`, the same physics with touch input calibration).
- `version.lua`: the engine's version.

## Clients

Five clients run this engine unchanged:

- the Playdate game (`throwingwood-playdate`),
- the browser version at play.throwingwood.com (`throwingwood-web`),
- the iPhone and iPad app (`throwingwood-apple`), with its Apple TV app,
- the Android app (`throwingwood-kotlin`), with its desktop build for Steam,
- Kubb: Pitchside (`pitchside`), which scores real games in record mode.

Each vendors a tagged release (`vX.Y.Z`) byte for byte and never edits its copy: the
Playdate takes `core/`, the native physics and the modes it plays, the web, the iPhone, Android and Pitchside the whole engine, as files or as
the bundle (`make bundle`: `build/kubb-engine-sources.json`, one JSON module map, and its
sha256). `engine.json` holds the engine's name and version, a sha256 for every engine
Lua file and the bundle's, so a client can check its copy.

- [CHANGELOG.md](CHANGELOG.md): every release, newest first, each with whether its throws
  changed, what it shares a match with and what a client must do.
- [docs/CLIENTS.md](docs/CLIENTS.md): what each client does to take the newest release, and
  release by release.
- [docs/VERSIONING.md](docs/VERSIONING.md): the version rules.
- [docs/MODES.md](docs/MODES.md): game modes, and how one is added.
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
- `make lint`: the linter and type checker; needs `lua-language-server`
  (docs/AGENT-REFERENCE.md "The linter").
- `make golden`: rewrite the golden hashes (only with a minor version bump);
  `make golden-native`: how far desktop Lua agrees with them.
- `make bundle`: the engine as one JSON file in `build/`.
- `make manifest`: rewrite `engine.json`'s hashes after an intended change.
- `make games`: 500 seeded rules-only games and 17 physics matches (5 standard, 5
  with computer players in teams at mixed levels, 5 on the core's defaults and 2
  with the blind throw to go), every one gated.
- `make physfuzz`: the physics fuzzer (a measuring tool).
- `make realgames`: optional; needs a pk-kubb-score checkout (`PK_KUBB_SCORE`).
- `make batonvalue`: optional, the same checkout; the batons a position costs
  (docs/notes/real-games.md "Baton value").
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
