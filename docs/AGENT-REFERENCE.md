# Agent reference

Detail kept out of [`AGENTS.md`](../AGENTS.md) so each session loads less. The rules are
in `AGENTS.md`; this page is the reference behind them. Read the section named there
before working in the part it covers.

## CI

CI (`.github/workflows/validate.yml`)
runs `make test`, the terrain rest fixtures and `make games` as parallel jobs: the session's
and the Node tests in shards. The strength gate has a runner per level pair. Session files use measured
times (`tests/ci/session-seconds.json`; a run warns when a file outgrows its number) and the
longest run in parts, every nth test (`PARTS`); other Node files go round robin (`tests/ci/shard.mjs`, which
also proves each file is in exactly one shard), the fuzz runs and the games folders under
`make -j`. The golden matches run in shards by match name (`tests/golden/golden.mjs --check
--shard i/n`, balanced by `tests/ci/golden-seconds.json`), each match in a fresh Lua state, and
the version rule once beside them (`--rule`), and the core's corpus (`tests/golden/core.mjs`,
the core's defaults) beside the last shard; `make golden-check` plays them all in one state.
The Gym's quick scorecard runs a job per level and thrower. The `tools` job (`make tools-smoke`,
`tests/ci/tools-smoke.mjs`) runs every tool this file names once at its smallest input, side by
side, and fails when a tool named here has no run (or no line saying which check runs it). The budget is five minutes of
wall clock for a full run: a session file that takes much more than 150 s on Actions is split
(the kingtrap and log budget files are), and `tests/ci/session-seconds.json` and
`tests/ci/golden-seconds.json` are refreshed from a run's times when they drift. The required
check is the last job, `validate`, which passes only when every
job did. A pull request that changes only Markdown outside `docs/reference/` and the code
folders skips the jobs and `validate` passes at once.

## The linter

`make lint` (`tools/lint.mjs`, CI's `lint` job) runs `lua-language-server` over the engine, the
tests and the tools on types `tools/types.lua` makes from the loaded engine, so nothing is annotated by hand.
It fails on a global nobody defines, a field an engine module does not have (`tw.world.stpe`,
`plan.tune.aimHieght`), a write to a module's setting that the module never reads, and, in the engine's
files, more arguments than an engine function takes and a method no file defines. It does not report
what it cannot know: a value that may be nil, a field of a game's own table. Each run must also find
every mistake in `tests/fixtures/lint/planted.lua`. A line that reads a missing field on purpose ends
in `---@diagnostic disable-line: undefined-field`. `node tools/lint.mjs --unused` lists the locals
nothing uses. An editor with the Lua language server reads the same settings from `.luarc.json`,
and the types once `make lint` has run.

Install the checker with `brew install lua-language-server`. It is not in `make test`, which needs only Lua and
Node. CI pins its version and sha256 in `validate.yml`.

The JavaScript and Python have `make lint-tools`, in the same CI job: oxlint and ruff, at
versions pinned in its script, which `npx` and `pipx` fetch on first use. The rules are named in
`.oxlintrc.json` and `ruff.toml`: names that do not exist, code nothing uses, promises nobody
waits for, comparisons that cannot be true. No style and no layout. What was there when it
came is excused by file at the end of each; new code is not.

## The physics in C

`make native-check` (in `make test`) fails when `native/phys_gen.h` is not what `core/*.lua` makes now;
`make native-test` builds it and holds it to the Lua (CI's three `physics in C` jobs run them);
`tools/physbench.lua` times it. All in [NATIVE.md](NATIVE.md).

## Layout

- `core/`: the rules, physics and notation (the Playdate vendors this part).
- `session/`: the platform-neutral session behind one door, `kubbCall` (from the web's
  `lua/web/`; docs/SESSION.md). Pure Lua like the core; tables keep their `tw.web.*`
  names so the web adopts it with path changes only.
- `pitch/`: a shared pitch's document and reducers, who acts, the pitch's engine, behind
  `kubbCall("pitch.<name>")` (`room.` and `tw.room` are aliases; docs/PITCH.md). Pure like
  the core. The web's `src/net/lobby.js`, `seats.js` and `sync.js` are wrappers over it, so
  the Lua is the source of truth. Its deliberate differences from the JavaScript the vectors were
  recorded from are listed in docs/PITCH.md; any other difference is a bug.
- `core/modes`, `modes/` (since 4.0.0): the registry of game modes and the modes themselves,
  one folder each, listed in `modes/list.lua` (docs/MODES.md). The Playdate never carries `modes/`.
- `core/profile` (since 3.3.2): named tune profiles a client chooses once at setup
  (`tw.profile.use(name)`), so a client never writes into the engine's tables. `handheld` is
  the Playdate's: three cheaper computer and name settings, and the caches `core/carrycache`
  and `core/raisecache` in front of `flight.speedForCarry` and raising's checks. No profile is
  the default and what the goldens play; `tests/lua/test_profile.lua` checks every field a
  profile names and that each cache gives the engine's own answers.
- `core/record` and `session/record`: record mode, a real game scored throw by throw
  (Kubb: Pitchside), behind `kubbCall("record.<name>")` (since 1.1.0; docs/RECORD.md). It
  counts as pk-kubb-score's `kubb.js` counts and warns instead of refusing; it is not
  `tw.rules` and uses no physics. `tests/fixtures/record/games.lua` holds its games;
  `make test-node` gates the file of each (`tools/recordgames.lua`).
- `tune/`: a host's values for the core's tune tables, chosen by the host's `useTune`
  call (`pointer` for the web). `tune/touch.lua` calibrates the pendulum in `session/touch.lua`; both inputs share the CPU and physics tune.
- `core/wood` and `core/palette`: what the clients draw, as data (docs/SESSION.md "Wood"):
  the pieces' 3D models and paint (`wood.piece`, the sets' paint `wood.sets`, the king's
  carved crown) and the scenes' colours (`wood.palette`, the web's values). The engine
  draws nothing and no hash reads them; a client reads them rather than keeping its own
  copy. `session/look` (1.13.12) serves the two as one document a host can recolour
  (`look.make`, `look.apply`; docs/SESSION.md "Look"): paint only, checked strictly, never
  read by a match. `core/watch`: the TV camera for the other side's throws (drawing only).
- `version.lua`: the engine's version (not in `core/`).

## Tests and tools

- Lua tests: `tests/lua/test_<thing>.lua`, with `test(name, fn)`, `expect.eq`,
  `expect.near`, `expect.truthy`. Pinned physics cases: `tests/lua/physcases/`. The
  session's are `tests/lua/session/`, run in a Lua state of their own (`make
  test-session`: they load the pointer tune, which changes core tables).
- The pitch's tests are `tests/lua/pitch/` (`make test-pitch`) and
  `tests/node/pitch.test.mjs`: the web's unit tests ported, the differences, the `room.`
  alias, and the vectors in `tests/pitch/vectors/`. The vectors are a frozen corpus,
  recorded from the web's JavaScript at the commit engine.json's `pitchFrom.commit`
  names; they cannot be made again (the web's modules call the engine). Never edit
  them. `tests/fixtures/room-0.8.2/` is 0.8.2's `room/lobby.lua`, verbatim.
- `tests/node/session.test.mjs` runs the session under wasmoon (pinned to 1.16.0, the
  version the web ships) from the bundle; `tests/golden/` holds the golden driver and
  corpus.
- The game file is Planet Kubb Notation 2 in its canonical form (pk-kubb-score's
  `docs/notation-2.md`); pk-kubb-score owns the notation and its grammar, the engine its
  writer (`core/notation`), the rules and its statistics. Positions are converted to the
  notation's frame in one place, `notation.toPitch` (docs/notes/rules-engine.md
  "Positions").
- Notation gate: every game file the engine writes must pass the pk-kubb-score grammar's
  canonical form, be unchanged by its canonical writer, give zero `kubb.js` warnings and
  the same winner, and its position lines must read back as the places the score sheet
  kept (`make games`; tools write those beside each game as `<name>.places.json`).
- `tests/vendor/pk-kubb-score/` holds copies of a tagged pk-kubb-score release's parser,
  canonical writer and reader (`SOURCE` names the tag and commit). Never edit them; `make
  sync-notation` refreshes them from a pk-kubb-score checkout (read only) at its latest
  tag, or `PKTAG=`. Something the engine needs that the notation lacks is raised there,
  never worked around here.
- Generated names (docs/NAMES.md): `core/namewords` is the content policy for every
  player and team name. A change to a word list needs `make names`, and a person reads
  the new names in the diff before it merges; a near miss goes into
  `tests/names/blocklist.txt`. Remove a word only for safety, and say so.
- `tests/fixtures/traces/device-*.jsonl` are crank traces recorded on a Playdate,
  replayed through `core/swing` by `test_swing`.
- Measuring tools (`tools/physfuzz.lua`, `clusters.lua`, `realgames.mjs` and the rest)
  change nothing in the engine. A change to how the computer plays follows
  docs/notes/computer-player.md, "How a play gets in": built switched off, proven in the
  Gym side against side, then switched on in its own pull request. What the game is (its
  levels and modes, and when a client takes a new tag) is Jamie's call.
- **Measuring tools** (`tools/`; each file's header gives its flags, and the note named
  says what it found; a tool named here gets a smoke run in `tests/ci/tools-smoke.mjs`, and a
  tool that nothing names or runs is deleted, git keeps it). They change nothing in the engine. `meterprobe` (the person's
  meter), `handprobe` (a person's release), `aimprobe` (where batons meet a lone
  kubb), `arrivalprobe` (how batons arrive) and `kingtrap` (a new player's early kings):
  docs/notes/throw.md. `driveprobe` (the drive), `columnprobe` (kubb on kubb, also through
  MuJoCo with `tools/mjref`), `impactbench` and `releasecost` (a step's and a release's
  cost under wasmoon), `terrainrest` (natural rest): docs/notes/physics.md. `heliprobe`
  (the computer's helicopters): docs/notes/computer-player.md. `batonvalue` (`make
  batonvalue`, the batons a position costs): docs/notes/real-games.md. `trustcheck` (the
  live check over the corpus) and `slicebench` (`make slicebench`): docs/SESSION.md.
- **The calls** (`tools/calls.mjs`, since 3.3.1): `list` prints every call `kubbCall`
  answers; `make manifest` writes them into `engine.json`'s `calls` with the release each
  arrived in, and `make manifest-check` holds that they only grow within a major
  (docs/VERSIONING.md). `history` probes every `v*` tag (how `since` was seeded).
- **The pieces a tool measures** (`tools/pieces.lua`): every tool that loads the core by
  itself applies `tune/faithful.lua` and `tune/faithfulplan.lua` first, so it measures what
  the web and the iPhone play; `--core` measures the core's defaults (what the Playdate
  plays), `--pieces` the pieces alone. Tools that go through the session get the set from
  the pointer tune. `make fuzz-check` and `make games` run both.
- **Sliced throws** (docs/SESSION.md "Sliced throws"): `make slices` (in `make test`) plays
  seven golden matches with every throw sliced against the unsliced run; `make slices-all`
  every simulated golden match.
- `docs/reference/PLAY.md` and `play-levels.json`: how kubb is played at beginner, club
  and pro, with a target range per Gym row and its basis (measured, owner, coach or
  estimate). `node tools/realtiers.mjs <real games dir> --json` reproduces the measured
  block. Guidance for the computer player and the Gym, not a rule.
- The play reference's layers (`docs/reference/README.md`): `sources.json` lists every
  source, `observations/` records what each one says with no conclusions, `plays/` holds
  one choice per situation with the observations behind it, and `QUESTIONS.md` holds what
  sources disagree on and what only Jamie can answer. `make refcheck` (in `make test`)
  fails on a play that cites nothing or an anchor that does not exist. Originals
  (magazine PDFs, transcripts, captions) never go in the repository. Read a phase's plays
  before changing how the computer player decides in it, and name the play in the pull
  request.
- `node tools/watch.mjs <youtube link or id> --kind lesson|match|talk [--transcript]`: a
  video model's account of a public kubb video, saved privately outside the repository
  (`$KUBB_SOURCES/video`), for writing an observation from by hand. It needs
  `GEMINI_API_KEY` in the environment and never prints or stores it; on Otto run it as
  `node --env-file=.env tools/watch.mjs ...`, where `.env` (ignored) is rendered from
  `.env.tpl` out of 1Password (docs/reference/README.md, "A video").
- The strength gate (`tests/node/strength.mjs`, run by `strength.test.mjs`, `strength-pro.test.mjs`
  and `strength-core.test.mjs`, in `make test`): fixed Gym versus
  seeds that fail if club stops beating beginner, or pro stops beating club
  (docs/notes/gym.md "The strength gate"). A change that trips it is re-measured, not
  loosened to pass.
- The Kubb Gym (`make gym`, `node tools/gym.mjs`; docs/notes/gym.md): seeded matches by
  the computer and a human thrower fitted from recorded swings, forensics on every throw,
  anomalies with a replay command each, the real-games comparison on one page; `gym
  compare` two refs or scorecards, `gym sweep` one tuning number. Recorded matches are
  private: pass their folder (`--records`, `fit`, `bank`), never copy them into the repo;
  only `tools/gym/human-model.json`'s counts and quantiles live here.

## Notes

`docs/notes/` holds the subsystem notes (rules engine, physics, physics fuzz, the
reference engine, real games, headless games, the throw, the Kubb Gym, the computer
player, scenes, Kid mode, the Tournament's neighbouring pitches, and races, the lanes of Speed
Kubb's games). Read the note before changing
the part it covers. `docs/SESSION.md` is the session's API, `docs/PITCH.md` the pitch's, `docs/RECORD.md`
record mode's,
`docs/VERSIONING.md` and `docs/DETERMINISM.md` the version rules and the reference
platform, `CHANGELOG.md` the release notes, `docs/CLIENTS.md` what each client (web,
iPhone, Android, Playdate, Pitchside) does to take the newest release and each release before it,
and `docs/SECURITY.md` the trust model (who the engine believes in a shared match, what it
checks, what is the pitch server's job). Code comments also
cite `docs/DESIGN.md` and `docs/PLAYERS.md`, which are in `throwingwood-playdate`, and the
session's cite `docs/CLIENT.md`, which is in `throwingwood-web`.
