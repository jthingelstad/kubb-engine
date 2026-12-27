# The Kubb Engine

The rules, physics, notation and session of Kubb: Throwing Wood, in pure Lua 5.4. Five
clients vendor it byte for byte at a tagged release: the Playdate game (`throwingwood-playdate`,
`core/` only), and with the whole engine (core, pitch, session and tune) the web game
(`throwingwood-web`, at play.throwingwood.com), the iPhone app (`throwingwood-apple`, with
its Apple TV and Vision Pro apps), the Android app (`throwingwood-kotlin`, with its desktop
build for Steam) and Kubb: Pitchside (`pitchside`, record mode).
`CLAUDE.md` is a symlink to this file. `README.md` says what is here.
Where everything stands (releases, the queue, what waits on Jamie) is `STATE.md` in the
private `throwingwood` repo. The web is the reference client: a protocol, api or wording
change starts there. In the 3.2 session, POWER sets the backswing
and the release tap steers. ARC sets the launch angle. A generated sweep is a timed
touch stroke. The computer uses the same launch on Standard. Playdate takes only
the core and keeps the crank. See [the controls](docs/SESSION.md#the-controls)
and [the 3.2 model](docs/PIECES.md) before using earlier experiments as guidance.

Reference behind these rules (CI's jobs, the layout, every test and tool, the notes map):
[docs/AGENT-REFERENCE.md](docs/AGENT-REFERENCE.md). Read its section before working in a
part it covers.

## Repo and pull requests

- GitHub: `jthingelstad/kubb-engine` is public. Keep account ids, email addresses, device
  serial numbers, home-directory paths and personal details out of files, commit messages
  and pull requests.
- Changes reach `main` only through a pull request. Merges are rebase merges; branches
  are deleted on merge.
- Run `npm ci` once, then focused checks during development. CI runs the complete suite
  for code changes. Before release run `make test` and `make games`. A merge reuses a green PR
  only at the same base and tree. Scheduled runs cover new main revisions once. The required check is `validate` (jobs and
  shards: docs/AGENT-REFERENCE.md "CI"). Session test files must run on
  their own (each is a process in CI): shared helpers go in `tests/lua/session/helpers.lua`.
- Codex reviews every pull request. Read its inline findings and fix or answer each one
  before calling the work done. Jamie's standing approval: merge your own pull request once CI is
  green and Codex is handled; tag the release on `main` after it merges.
- Other sessions may share this checkout. Do side work in a `git worktree`.

## The pure core rule

- `core/` is pure Lua 5.4. No `playdate.*`, no `CoreLibs`, no browser or iOS APIs
  (`test_harness` fails the build on `playdate`).
- The physics also runs in C (`native/`, docs/NATIVE.md), made from the Lua: change the Lua, then
  `make native-gen` and `make native-test`. Never edit `native/phys_gen.h`.
- No `os.*`, `io.*` or `math.random` in `core/`: times and random seeds are passed in,
  so the same inputs give the same results on every client.
- A person's plan and measured swing determine the release, including inkasts. A seed
  may define the pitch or the computer's hand. Do not draw an error for a person's
  throw, even from a replayable seed. Derive landing and contact from the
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
- Bump the version in `version.lua`, `engine.json` and `native/web/runtime.mjs` together (`make test` checks).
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
- `engine.json` holds the name, version, the throwingwood-playdate commit the core was extracted
  from, the web commits the session and the pitch came from, a sha256 per engine Lua
  file (by path) and the bundle's sha256. After an intended change run `make manifest` and commit the
  result; `make test` fails while they disagree.

## Tests and tools: the rules

The full list (test layout, the pitch's tests, every measuring tool, the play reference,
the Gym) is docs/AGENT-REFERENCE.md "Tests and tools".

- Lua tests: `tests/lua/test_<thing>.lua`, with `test(name, fn)`, `expect.eq`,
  `expect.near`, `expect.truthy`.
- The pitch vectors (`tests/pitch/vectors/`) are a frozen corpus that cannot be made
  again: never edit them.
- Notation: pk-kubb-score owns the notation and its grammar; the engine its writer
  (`core/notation`). Every game file the engine writes must pass the notation gate
  (`make games`). Never edit `tests/vendor/pk-kubb-score/` (`make sync-notation`
  refreshes it, read only). Something the engine needs that the notation lacks is raised
  there, never worked around here.
- Generated names (docs/NAMES.md): a change to a word list needs `make names`, and a
  person reads the new names in the diff before it merges; a near miss goes into
  `tests/names/blocklist.txt`. Remove a word only for safety, and say so.
- Measuring tools change nothing in the engine. A change to how the computer plays follows
  docs/notes/computer-player.md, "How a play gets in": built switched off, proven in the
  Gym side against side, then switched on in its own pull request. Read a phase's plays
  (`docs/reference/`) before changing how the computer player decides in it, and name the
  play in the pull request. What the game is (its levels and modes, and when a client
  takes a new tag) is Jamie's call.
- The strength gate (in `make test`): a change that trips it is re-measured, not loosened
  to pass. `make refcheck` (in `make test`) fails on a play that cites nothing.
- Private material stays out: recorded matches are passed by folder, never copied into
  the repo (only `tools/gym/human-model.json`'s counts and quantiles live here); originals
  (magazine PDFs, transcripts, captions) never go in the repository; `tools/watch.mjs`
  needs `GEMINI_API_KEY` and never prints or stores it.

## Notes

`docs/notes/` holds the subsystem notes. Read the note before changing the part it covers
(the list, and the other docs: docs/AGENT-REFERENCE.md "Notes").
