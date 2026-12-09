# Versioning

The engine has one version, `major.minor.patch`, in `version.lua` (`tw.engine.version`,
the API's `engineVersion` call) and in `engine.json`; `make test` fails when they differ.
It names the whole engine: `core/`, `pitch/` (`room/` before 0.13), `session/`, `tune/` and `version.lua`.

## Versions follow the release (from 2.0)

From the 2.0 release the engine is versioned by release, not by feature (the owner,
2026-12-08: "Lets use the 2.0.0 release as the starting point"; "lets sync engine version
with app version"). The engine's major.minor is the app release that ships it: the next
engine minor is 2.1.0, released in app 2.1.0, and a release takes at most one new engine
minor. Work that moves hashes collects on `main` under that one unreleased minor (the gate
below already allows this) and is tagged when the release is cut. Hash-neutral fixes
between releases stay patches of the released minor (2.1.1, ...). App 2.0.0 ships engine
1.13.10, so there is no engine 2.0; 1.13 is the 2.0 release's engine.

A client's label shows only the app's version when the engine has the same number
("2.1.0"), and both when they differ ("2.1.1 (2.1.0)", "2.0.0 (1.13.10)").

Engines overlap again from 2.0 (the owner, 2026-12-08: "now a requirement with 2.0 and
going forward"): a client keeps the previous release's engine playable beside the newest,
so the App Store build and the one after it share a pitch while people update. "Carrying
several engines" below is changed as that lands in each client.

## What each part means

- **Major**: a format change. The snapshot (`session.snapshotVersion`), an action's
  shape, or a document format a client stores or sends (the recording, the game file
  the session writes, the pitch's document in a way an older client cannot read) changes, so an old client cannot read what a new one writes.
  A format change an older client cannot read is a major; fields that only add, inside
  a match pinned to its major.minor, go with the minor. A major may also be declared:
  the owner names a release the next major with no format change (1.0.0, 2026-11-22: the
  released engine, the one the App Store build ships). A declared major is a minor in all
  else: it may move hashes, it shares no match with the minor before it (a match is
  shared on the same major.minor), and what clients call only grows across it.
- **Minor**: anything that can change a hash. Any physics, rules, tune or session change
  that alters what a seeded match does: a constant, an order of operations, a rounding,
  a new random draw. If it is not proven hash-neutral, it is a minor change.
- **Patch**: proven hash-neutral. `make golden-check` (part of `make test` and CI)
  replays the golden corpus, `tests/golden/hashes.json`, under wasmoon and every hash
  matches: comments, docs, tools, tests, refactors that give the same numbers.

A served look (docs/SESSION.md "Look", since 1.13.12) is no part of the version: it is data
a host lays over the engine's paint, it moves no hash, and recolouring a scene or a set from
the web needs no release. A change to the bundled paint itself (core/palette, core/wood's
paint) is a patch.

A change that moves a golden hash needs a minor bump (or major) and `make golden`, which
rewrites the corpus on purpose, in the same pull request. Never run `make golden` to
make a failing check pass without bumping the version.

The gate enforces it (`tests/golden/rule.mjs`). Against the base the change is made from
(CI: the pull request's base branch; locally the merge-base with `origin/main`, else the
newest `v*` tag), `make golden` refuses to move a hash unless `version.lua`'s major.minor
is higher than the newest released one, the newest `v*` tag the base contains (the base's
own version when no tag is reachable), and never below the base's; `make golden-check`
fails when `hashes.json` moves a hash without that bump or claims a version newer than the
engine. So while `main` carries an unreleased minor (1.5.0 over v1.4.2) each pull request
into it may move hashes, and once v1.5.0 is tagged a 1.5.x patch may not. The corpus's `"version"` is the engine that last
moved a hash, so it may be older than the engine: 1.4.0 added without moving one, and 1.4.x
passes on the 1.3.0 corpus. Adding a golden match moves no hash; removing one does, with
one exception the owner made: a match `rule.mjs` lists in `RETIRED`, retired with a feature
the engine no longer has, is dropped without moving a hash when every other match plays as
recorded. Its one use: 2.1.1 removed Kid mode (Jamie, 2026-12-09) and with it m18 and m19,
the Kid matches; no 2.1 client could share a Kid match, so 2.1.0 and 2.1.1 still agree on
every match they share. It is not a way to make a change look hash-neutral.

## Playing together

A match belongs to the engine major.minor it was started on, for its whole life: its
play, its replay, its embed, its highlight reel, a share's check and its score sheet.
Two clients share an online match only when both carry that engine (and load the same
tune; docs/SESSION.md "Starting"). Patch versions may differ.

The pitch enforces it: START writes `match.engine` and refuses while a player names
another engine, and a client joining a running match checks with `pitch.mayPlay`
(docs/PITCH.md "Engines in one match"). When clients carry several engines, the next
match runs on the pitch's engine, the newest that the host and every player carry
(`pitch.engineFor`), and a client that carries several speaks down to it so a client
that carries one agrees. Records of a match name the engine it was played on
(`replayOf` carries `engine`), so a replay knows which engine reproduces it.

Old matches are not carried forward (the owner, 2026-12-01: "Just drop backward
compatibility and playing saved games as a requirement until we get further along"). From
1.10.0 an engine need not load, migrate or replay a match, save, pitch document or
recording from an earlier minor; it refuses one cleanly (the snapshot's engine tag, `mayPlay`,
`engineFor`), and code that served only older minors' state is removed.

## Carrying several engines

A client carries an engine only while we have decided it is supported, never because it
was once released (the owner, 2026-11-21: "We should only support engines that we decide
are worth supporting not just ones that have published so that we can push players to
the new engines"). **The supported set today is the newest minor alone.** With backward
compatibility suspended (the owner, 2026-12-01, above), the web, the iPhone app (and its
Apple TV and Vision Pro apps) and the Playdate each carry the newest engine and no other;
Pitchside keeps its own tag for record mode and shares no match. This suspends the rule of
2026-11-22, under which the web also carried the engines of the current App Store,
TestFlight Beta and TestFlight Dev builds of the iPhone app, until the owner puts it back
(the web's docs/ENGINES.md). The machinery below lets a client carry more than one, each
at that minor's last tag, byte for byte, and load only the one a page needs; it is not a
promise to keep any engine past that rule. How a pitch picks between engines is the pitch's (docs/PITCH.md).

- **The principle.** A match runs, replays, renders and is checked on its own
  `match.engine`. A client that carries it uses it; one that does not says so, as
  `mayPlay` does. A kept match from an engine a client no longer carries is not
  replayed on another: the client says it was made on an older version.
- **The supported set is a decision.** An engine is in it because we said so, and leaves
  when we say so: not when the last kept match on it has aged out, and not while some
  superseded build is still in someone's hands. A player on a client with no supported engine
  in common is told to update (`engineFor`'s `missing`), and a kept match or replay from
  an engine no longer carried says it was made on an older version and cannot be
  replayed. Dropping a minor is a client's release, never the engine's. (Until
  2026-11-21 the rule was a window: a minor stayed a year after its last match. That is
  gone.)
- **What clients call only grows.** One client code base drives every
  engine it carries, so from one minor to the next the session's and the pitch's calls,
  their arguments and their results only gain: no call, field or value a client relies
  on is renamed, removed or changes meaning. A client feature-detects anything newer
  (a call that answers `{"error": "unknown call ..."}`, a field that is absent) and does
  without it on an older engine. The pitch's document grows the same way: new top-level
  keys only, which `lobbyOf` keeps, because a watcher on another engine writes its own
  seat. A change that cannot keep to this is a major version.

## What a client shows

Every client shows its own version with the engine's beside it, in one form:

    <app version> (<engine version>)        0.9.8 (0.8.1)

- The app's version comes first. The engine's full version (`engineVersion`, read from
  the vendored copy at run time, never typed a second time) is in the parentheses, and
  nothing else is.
- A client that carries several engines shows the newest it carries, the one a new
  match against the computer plays on. Where it shows detail it lists the others after
  the label ("Also plays 0.7.4").
- A platform's build number is not part of the label. Where it is shown it stands
  apart, as "build 114".
- The label is for a person reading the app and for a private feedback report. It is
  never on the pitch's wire or in a kept match, replay or share: those name only the
  engine the match was played on, and say nothing of which client played.

## Releases and vendoring

- A release is a tag `vX.Y.Z` on `main`, made after the pull request that sets
  `version.lua` and `engine.json` to `X.Y.Z` has merged. Tags are never moved.
- Clients (the Playdate game, the web game, the iPhone app and Kubb: Pitchside) vendor a
  tagged release byte for byte and never edit their copy: the Playdate takes `core/`; the
  web, the iPhone and Pitchside take the bundle (`make bundle`: one JSON module map of
  every engine Lua file and its sha256) or the files themselves.
- Each client checks its copy against that tag's `engine.json`: a sha256 per file
  (keyed by path, `core/world.lua`) and the bundle's. A fix belongs here, then each
  client moves to the new tag.

## Release notes

The release notes are in [CHANGELOG.md](../CHANGELOG.md) at the repository's root, one
section per release, newest first. Each opens with whether its throws changed (a golden
hash moved), which releases it shares a match with and what a client must do; what each
client changes, release by release, is [docs/CLIENTS.md](CLIENTS.md). A citation
elsewhere of docs/VERSIONING.md with a release number (`docs/VERSIONING.md "1.5.0"`, "under
0.11.0", "the 1.5.0 entry") means that release's section of CHANGELOG.md.
