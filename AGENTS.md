# The Kubb Engine

The rules, physics, notation and session of Kubb: Throwing Wood, in pure Lua 5.4. Four
clients vendor it byte for byte at a tagged release: the Playdate game (`playdate-kubb`,
`core/` only), and with the whole engine (core, pitch, session and tune) the web game
(`kubb.thingelstad.xyz`, at throwingwood.com), the iPhone app (`throwingwood-ios`, with
its Apple TV and Vision Pro apps) and
Kubb: Pitchside (`pitchside`, record mode).
`CLAUDE.md` is a symlink to this file. `README.md` says what is here.

## Repo and pull requests

- GitHub: `jthingelstad/kubb-engine` is public. Keep account ids, email addresses, device
  serial numbers, home-directory paths and personal details out of files, commit messages
  and pull requests.
- Changes reach `main` only through a pull request. Merges are rebase merges; branches
  are deleted on merge.
- Before opening a pull request run `npm ci` once, then `make test` (and `make games` for
  a change to the rules, notation or physics). CI (`.github/workflows/validate.yml`)
  runs `make test` (less `make slices`) and `make games` as parallel jobs: the session's
  and the Node tests in shards. The strength gate has its own runner for its native
  worker pool. Other files are dealt from the sorted file list (`tests/ci/shard.mjs`, which
  also proves each file is in exactly one shard), the fuzz runs and the games folders under
  `make -j`. The required check is the last job, `validate`, which passes only when every
  job did. A pull request that changes only Markdown outside `docs/reference/` and the code
  folders skips the jobs and `validate` passes at once. Session test files must run on
  their own (each is a process in CI): shared helpers go in `tests/lua/session/helpers.lua`.
- Codex reviews every pull request. Read its inline findings and fix or answer each one
  before calling the work done.
- Other sessions may share this checkout. Do side work in a `git worktree`.

## The pure core rule

- `core/` is pure Lua 5.4. No `playdate.*`, no `CoreLibs`, no browser or iOS APIs
  (`test_harness` fails the build on `playdate`).
- No `os.*`, `io.*` or `math.random` in `core/`: times and random seeds are passed in,
  so the same inputs give the same results on every client.
- A person's measured swing supplies the entire release, including inkasts and Kid
  mode. A seed may define the pitch or the computer's hand. Do not draw an error for
  a person's throw, even from a replayable seed. Derive landing and contact from the
  material and the motion. For aim calibration, measure where the body actually rests
  and evaluate the prediction on separate throws. Report the command and seed.
- Give each scene plausible, distinct play at ordinary client speed. Start with the
  simplest contact model that expresses its material, and measure a whole throw
  through natural rest before investing in finer ground detail.
- Every pitch is the plane z = 0 (since 1.11.0); the things standing on it (Mars's rocks,
  the Court's boards) are boxes. Derive a contact normal from the same geometry that
  supplies the contact point, and check it in both pitch frames when changing the geometry.
  After changing ground contact, follow moving drops to rest in both pitch frames and check a
  complete seeded match for throws that reach the time cap with bodies still awake before refreshing goldens. Keep the six isolated Beach and Mars launches in the required
  natural-rest check (`node tools/terrainrest.mjs --fixtures`). Diagnostics deciding whether bodies
  settled should read the engine's completion reason because `world.isAtRest` also stops at a deadline.
- Every module uses `import "core/<name>"` (no `.lua`), runs once, returns nothing, and
  stores itself on the global `tw` (`tw.vec`, `tw.rules`). `tests/lua/run.lua` provides
  `import` on the desktop.
- Playdate floats are 32-bit and desktop doubles: test outcomes with tolerances.
- Hot physics paths (`core/world`, `core/collide`) make no tables or closures per step;
  a change there should keep `tools/physdump.lua`'s output bit-identical, or say why not.

## Layout

- `core/`: the rules, physics and notation (the Playdate vendors this part).
- `session/`: the platform-neutral session behind one door, `kubbCall` (from the web's
  `lua/web/`; docs/SESSION.md). Pure Lua like the core; tables keep their `tw.web.*`
  names so the web adopts it with path changes only.
- `pitch/`: a shared pitch's document and reducers, who acts, the pitch's engine, behind
  `kubbCall("pitch.<name>")` (`room/` and `room.<name>` before 0.13; `room.` and `tw.room`
  stay as aliases; docs/PITCH.md). Pure like the core. It began as the web's
  `src/net/lobby.js`, `seats.js` and `sync.js`, which are now wrappers over it, so the Lua
  is the source of truth. Its deliberate differences from the JavaScript the vectors were
  recorded from are listed in docs/PITCH.md; any other difference is a bug.
- `core/record` and `session/record`: record mode, a real game scored throw by throw
  (Kubb: Pitchside), behind `kubbCall("record.<name>")` (since 1.1.0; docs/RECORD.md). It
  counts as pk-kubb-score's `kubb.js` counts and warns instead of refusing; it is not
  `tw.rules` and uses no physics. `tests/fixtures/record/games.lua` holds its games;
  `make test-node` gates the file of each (`tools/recordgames.lua`).
- `tune/`: a host's values for the core's tune tables, chosen by the host's `useTune`
  call (`pointer` for the web). `tune/touch.lua` calibrates the pendulum in `session/touch.lua`; both inputs share the CPU and physics tune.
- `version.lua`: the engine's version (not in `core/`).

## Versions, golden hashes and releases (docs/VERSIONING.md)

- **Anything that changes a golden hash needs a minor version bump and `make golden`,
  in the same pull request.** That is any physics, rules, tune or session change that
  alters what a seeded match does. `make golden-check` (in `make test` and CI) is the
  gate: it passing is what hash-neutral means, and only hash-neutral changes may be a
  patch. It also holds the bump: against the base (CI's base branch, locally the
  merge-base with `origin/main`) `make golden` refuses and the check fails when a hash
  moves without a major.minor above the newest release the base contains (its newest `v*`
  tag; an unreleased minor on `main` may take several pull requests) (`tests/golden/rule.mjs`). A format change an older client cannot read is a major bump; fields that only
  add, inside a match pinned to its major.minor, go with the minor (docs/VERSIONING.md).
- Bump the version in `version.lua` and `engine.json` together (`make test` checks).
- The golden corpus is generated under wasmoon only, the reference platform
  (docs/DETERMINISM.md). Stock desktop Lua is for logic tests, never for hashes.
- A release's notes go in `CHANGELOG.md` at the root, newest first: a `## X.Y.Z (date)`
  section that opens with its Throws, Shares a match with and For clients lines, then the
  notes. What it asks of each client goes in docs/CLIENTS.md (its own section, and
  "Taking the newest release").
- After the release's pull request merges, tag `vX.Y.Z` on `main` and push the tag.
  Tags are never moved.

## Vendoring and engine.json

- Clients copy a tagged release byte for byte and never edit the copy. A fix belongs
  here, then each client moves to the new tag.
- `engine.json` holds the name, version, the playdate-kubb commit the core was extracted
  from, the web commits the session and the pitch came from, a sha256 per engine Lua
  file (by path) and the bundle's sha256. After an intended change run `make manifest` and commit the
  result; `make test` fails while they disagree.

## Tests and tools

- Lua tests: `tests/lua/test_<thing>.lua`, with `test(name, fn)`, `expect.eq`,
  `expect.near`, `expect.truthy`. Pinned physics cases: `tests/lua/physcases/`. The
  session's are `tests/lua/session/`, run in a Lua state of their own (`make
  test-session`: they load the pointer tune, which changes core tables).
- The pitch's tests are `tests/lua/pitch/` (`make test-pitch`) and
  `tests/node/pitch.test.mjs`: the web's unit tests ported, the differences, the `room.`
  alias, and the vectors in `tests/pitch/vectors/`. The vectors are a frozen corpus,
  recorded from the web's JavaScript at the commit engine.json's `pitchFrom.commit`
  names; they cannot be made again (the web's modules now call the engine). Never edit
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
- `lua5.4 tools/meterprobe.lua [--n 400] [--parts perfect,honest,hand,drill] [--meter kid]
  [--hands 3,2,1]`: the person's meter (or the Kid meter, 0.15) measured at a lone kubb (a
  perfect swing, steady swings inside both bars, the Gym's recorded hand scaled x2, x1 and
  x0.5, or the scales given) and on an inkast spot (docs/notes/throw.md "The person's
  meter", "The Kid meter").
- `lua5.4 tools/driveprobe.lua [--n 200] [--plan] [--stand] [--lofts ...]` (0.16): a baton
  swept from the default arc down to a drive into the two hand-written group positions
  (`tests/fixtures/drive/positions.lua`), with a seeded jitter: kubbs felled, two or more,
  where the baton rests (docs/notes/throw.md "The drive").
- `lua5.4 tools/columnprobe.lua [--only layout] [--kind baton|push|pile] [--game] [--set
  ...] [--trace <case id> [--z]]`: kubb on kubb, the columns and piles of
  `tests/fixtures/contact/columns.lua` struck by a baton or by their front kubb, kubbs
  toppled per layout and strike; the same cases go through MuJoCo with `tools/mjref`
  `--cases column` and `column.py` (docs/notes/physics.md "A blow down a column").
- `lua5.4 tools/arrivalprobe.lua [--parts arrival,sweep] [--weights engine,real] [--set plan.square=0|1]`: how batons arrive at
  a kubb (attitude, turns), and what each attitude passes on when set (docs/notes/throw.md "How batons arrive").
- `lua5.4 tools/aimprobe.lua [--n 100] [--ranges 1,2,...,8] [--who clean,kid,beginner,club,pro,centre,hand]
  [--core | --pieces]` (2026-11-28): where each thrower's batons meet a lone kubb (the kubb or the turf
  first, how high or how short, the attitude) and what a miss looks like, thrown as the session throws
  (docs/notes/throw.md "The aim with the real pieces").
- `lua5.4 tools/handprobe.lua [--n 400] [--who centre,bars,hand] [--targets base8,field4,col4,off4,lone3,...]
  [--square]` (1.8.0): a person's batons on the standard meter from a perfect swing, the fitted hand inside the
  bars and the whole hand: the turn, lean and cant at release, helicopters, the attitude at the first touch, and
  kubbs felled at a lone kubb and a pair (docs/notes/throw.md "The arm's release").
- **The pieces a tool measures** (1.7.0, `tools/pieces.lua`): since the pointer and touch tunes put in
  the faithful set, every tool that loads the core by itself (the probes above and below, physfuzz,
  physmatch, clusters, columnprobe, grazeprobe, impactbench, tools/mjref and the Gym's workers) applies
  tune/faithful.lua and tune/faithfulplan.lua first by default, so it measures what the web and the
  iPhone play; `--core` measures the core's defaults (what the Playdate plays), `--pieces` the pieces
  alone, and `--faithful` (the flag before 1.7.0) is the default. Tools that go through the session
  (`useTune "pointer"`: trustcheck, slicebench, the golden and slices drivers) get the set from the
  tune. `make fuzz-check` and `make games` run both the web's and the core's.
- `lua5.4 tools/heliprobe.lua [--n 1000] [--throws 300] [--levels ...] [--targets king,base,field2,...]
  [--set autothrow.tune.tiltApart=0] [--core]` (2026-11-28; the hand on since 1.7.0, 0 is 1.5's): the computer's batons at a lone king, base
  or field kubb through `autothrow.choose`: helicopters, mean tilt, hits, and the misses by kind
  (docs/notes/computer-player.md "Rare helicopters").
- `node tools/batonvalue.mjs <games dir> [--json] [--tiers]` (`make batonvalue`): the batons a
  position costs, from scored games or the Gym's, beside Hodges' 2014 table, with bootstrap
  intervals and by tier (docs/notes/real-games.md "Baton value").
- `node tools/impactbench.mjs [--reps 4] [--jitter 4] [--core] [--set world.islandSub=0.5]` (or
  `lua5.4 tools/impactbench.lua`, the same file natively): the physics step's cost under wasmoon, the
  web's Lua, per throw (ms a step, the dearest four steps, the whole throw, which the clients compute
  at release) for perfbench's throws, a lone flight, a struck column and a pile (docs/notes/physics.md
  "The cost where it runs").
- `node tools/releasecost.mjs [scene] [baton|king|inkast]` (1.10.0; groundgivebench before): one ordinary
  dial release in seeded match 77 through the session under wasmoon (the opening baton at a base kubb, an
  opening baton aimed at the king, or the first inkast): the release's whole cost, its replay, where the
  piece rests and the snapshot's size.
- Sliced throws (1.7.0, docs/SESSION.md "Sliced throws"): `make slices` (in `make test`) plays five
  golden matches with every throw sliced (one step a slice, a zero budget, random budgets) against the
  unsliced run, hash by hash and recording by recording; `make slices-all` every golden match (about 5
  minutes). `node tools/slicebench.mjs` (`make slicebench`; the pointer tune's pieces): the longest slice at 2, 4 and
  8 ms under wasmoon, how far ahead of the picture the computation stays, and the bookkeeping's cost.
- `lua5.4 tools/trustcheck.lua [--parts golden,hand] [--matches 4] [--hands 2,1,0.5]` (1.5.0): the
  live check (`applyFrom`'s `check`) over every throw of the golden corpus and of the Gym's
  recorded hand, which must refuse none, and its cost per action (docs/SESSION.md "The live
  check").
- `lua5.4 tools/kingtrap.lua [--seeds 20] [--turns 3] [--scenes ...] [--kid] [--off]` (1.13.0): the
  scripted new player, a person against club who only swings at the middle of the power band
  with the aim the session offers, every scene: batons at field kubbs offered a line through the
  king, early kings, and kubbs thrown in that came to rest in bounds; `--off` measures the aim
  offered before 1.13.0 (docs/notes/throw.md "The king out of the line (1.13.0)").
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
- The strength gate (`tests/node/strength.test.mjs`, in `make test`): fixed Gym versus
  seeds that fail if club stops beating beginner, pro club, or a child the Kid computer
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
player, scenes, Kid mode, and the Tournament's neighbouring pitches, built in 0.15.1). Read the note before changing
the part it covers. `docs/SESSION.md` is the session's API, `docs/PITCH.md` the pitch's, `docs/RECORD.md`
record mode's,
`docs/VERSIONING.md` and `docs/DETERMINISM.md` the version rules and the reference
platform, `CHANGELOG.md` the release notes, `docs/CLIENTS.md` what each client (web,
iPhone, Playdate, Pitchside) does to take the newest release and each release before it,
and `docs/SECURITY.md` the trust model (who the engine believes in a shared match, what it
checks, what is the pitch server's job). Code comments also
cite `docs/DESIGN.md` and `docs/PLAYERS.md`, which are in `playdate-kubb`, and the
session's cite `docs/CLIENT.md`, which is in `kubb.thingelstad.xyz`.
