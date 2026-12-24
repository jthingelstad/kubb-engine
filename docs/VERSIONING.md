# Versioning

The engine has one version, `major.minor.patch`, in `version.lua` (`tw.engine.version`,
the API's `engineVersion` call) and in `engine.json`; `make test` fails when they differ.
It names the whole engine: `core/`, `modes/`, `pitch/`, `session/`, `training/`, `tune/` and `version.lua`.

## Versions follow the release

The engine's major.minor follows the app release that introduces it, from app 2.1 on
(app 2.0 carries engine 1.13), with one exception. App 4.0 introduces engine
4.1.0. The web preview already used 4.0, and the new Kubb hand changes
seeded games. A release takes
at most one new engine minor. Work that moves hashes collects on `main`
under that unreleased minor until the release is tagged. Hash-neutral fixes
between releases can ship as patches.

A client's label shows only the app's version when the engine has the same number
("2.1.0"), and both when they differ ("2.1.1 (2.1.0)", "2.0.0 (1.13.10)").

The full clients (the web, the Apple apps, Android and its desktop build) carry 3.3
and 3.2 side by side, and a match runs on the engine it was made with (Jamie, 2026-12-20:
"bundle the 3.2 engine as well as the 3.3 engine in all these releases"). Dropping an engine
is Jamie's call. See the [adoption steps](CLIENTS.md#330) and
[compatibility rules](#carrying-several-engines).

## Two lines

Since 2026-12-21 the engine has two lines (Jamie: "we will probably do a 3.3 and maybe even a
3.4 release on the current Apple apps and the Android preview", with game modes on 4.0):

- **`release/3`**, cut from v3.3.2, carries every 3.x: fixes, and 3.4 if there is one. It is
  what the apps ship. Nothing about game modes goes into it.
- **`main`** carries 4.x. The 4.0 preview added [game modes](MODES.md) and
  preserved the Kubb behavior of its last 3.x merge. For a 4.0.x patch run
  `make golden-as REF=v3.3.4` against that release. The comparison uses the
  release's own minor in snapshots. From 4.1 the computer uses the timed
  hand in ordinary Kubb too. Test against the new 4.1 golden games.

A fix shared by both lines goes into `release/3` first, by pull request, and is merged forward to
`main`, never the other way. 3.x tags are cut on `release/3`, 4.x tags on `main`. CI runs on both,
and on a pull request into either the version rule compares with that branch. For the local
check on a 3.x change name the base: `GOLDEN_BASE=origin/release/3 make golden-check`. If a forward merge moves
hashes, raise the minor on `main` as well. A game mode's own rules are pinned by its `rev`
([MODES.md](MODES.md#preview-revisions)), not by the minor.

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
  replays the golden corpus, `tests/golden/hashes.json`, and the core's,
  `tests/golden/core-hashes.json` (the core's defaults, what the Playdate plays), under
  wasmoon and every hash matches: comments, docs, tools, tests, refactors that give the same numbers.

The aim a person is offered (the first target, the stance behind it) is not something a match
does: the person throws, and the action carries the target and the stance they threw with. An
offer may change in a patch when nothing of it reaches the snapshot except through an action,
and `tests/node/patch-pair.test.mjs` shows it, playing one match between this engine and a
released patch (3.3.3).

What clients call is data since 3.3.1: `engine.json`'s `calls`, every method `kubbCall`
answers with the release it arrived in (`since`; tools/calls.mjs). `make manifest-check` holds
it: within a major the list only grows and a call's `since` never changes, against the base and
the newest release it contains. Only a major removes a call.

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

A client opens a supported older match with its original engine minor. A newer
engine need not load, migrate or replay an earlier minor's state. The snapshot's
engine tag, `mayPlay` and `engineFor` guard that boundary.

## Carrying several engines

Each release specifies which minors clients carry. The web, Apple and Android clients
carry 3.3 beside 3.2 (above) and no earlier minor, not even to replay. The tag itself changes
no installed app or service. Playdate takes one core at a time. Pitchside uses its own
record-mode tag.

- Play, check and replay a match only with its recorded minor. Preserve the
  result when that minor is unavailable. Explain why the game cannot be
  resumed or replayed. If players have no common minor, [the pitch](PITCH.md)
  reports who needs to update via `engineFor`.
- When a release supports multiple minors, expose only features the selected
  engine offers. Check for absent fields or an unknown call. Keep calls,
  arguments, results and pitch documents compatible across supported clients.
  Keep new top-level pitch keys through `lobbyOf` because a watcher on another
  engine can write its own seat. An incompatible format requires a major bump.

## What a client shows

Show the app version alone when it equals the engine version. Otherwise show both.

    <app version> (<engine version>)        0.9.8 (0.8.1)

- When both appear, the app's version comes first. The engine's full version (`engineVersion`, read from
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
- Clients (the Playdate game, the web game, the Apple apps, Android with its desktop build,
  and Kubb: Pitchside) vendor a tagged release byte for byte and never edit their copy: the
  Playdate takes `core/`; the web, the Apple apps, Android and Pitchside take the bundle
  (`make bundle`: one JSON module map of every engine Lua file and its sha256) or the files
  themselves.
- The manifest check (`make manifest-check`) holds the notes: when `version.lua` is above the
  newest release the base contains, `CHANGELOG.md` needs a `## X.Y.Z (date)` section and
  docs/CLIENTS.md a `## X.Y.Z` section (what a client does, or that it does nothing).
- Each client checks its copy against that tag's `engine.json`: a sha256 per file
  (keyed by path, `core/world.lua`) and the bundle's. A fix belongs here, then each
  client moves to the new tag.

## A patch to an older minor

`main` carries the newest minor, so a hash-neutral fix for an older one that clients still
carry (a 3.2.x while `main` is on 3.3) ships from a release branch, not from `main`.
`release/3.2` is the one there is, cut from v3.2.1 for 3.2.2. The steps:

1. Branch `release/3.2` from the newest tag of that minor: `git switch -c release/3.2 v3.2.1`
   (the branch is long-lived; later 3.2 patches go on it too), and push it.
2. Make the fix in a pull request into `release/3.2`, with `version.lua` and `engine.json` at
   3.2.2, `make manifest`, a `## 3.2.2 (date)` section in `CHANGELOG.md` and a `## 3.2.2`
   section in docs/CLIENTS.md. The fix must be hash-neutral: `make golden-check` against 3.2's
   corpus, which the branch carries.
3. CI runs on the pull request as on any (the workflow's `pull_request` trigger has no branch
   filter, and pushes to `release/**` are checked too). The golden rule reads its base from
   `GOLDEN_BASE`, which CI sets to `HEAD^1`, the `release/3.2` tip; the newest `v*` tag that
   contains is v3.2.1, so a moved hash is refused, as it must be for a patch. Locally set
   `GOLDEN_BASE=origin/release/3.2` (`readBase` otherwise falls back to the merge-base with
   `origin/main`, which is v3.2.1's commit while the branch has no release of its own). The
   manifest check reads the same base for the calls and the release notes.
4. Tag `v3.2.2` on `release/3.2` after the pull request merges, and push the tag. The tag is
   not on `main`; nothing in the rule needs it there (`newestRelease` reads only tags reachable
   from a base, and `tests/node/golden-rule.test.mjs` walks the tags in version order, v3.2.1,
   v3.2.2, v3.3.0).
5. Bring the fix forward: the same change in a pull request into `main` if the newer minor
   needs it, and the `3.2.2` sections into `main`'s `CHANGELOG.md` and docs/CLIENTS.md, in
   version order, so `main` keeps the whole history.
6. Clients take `v3.2.2` in place of v3.2.1 beside 3.3 (the web's `vendor:sync -- --tag`
   for its older engine, Apple's `OLDER`, Android's lock): docs/CLIENTS.md's section says how.

Branch protection for `release/*` (requiring `validate`) is a repository setting, Jamie's to
make when the branch is first pushed.

## Release notes

The release notes are in [CHANGELOG.md](../CHANGELOG.md) at the repository's root, one
section per release, newest first. Each opens with whether its throws changed (a golden
hash moved), which releases it shares a match with and what a client must do; what each
client changes, release by release, is [docs/CLIENTS.md](CLIENTS.md). A citation
elsewhere of docs/VERSIONING.md with a release number (`docs/VERSIONING.md "1.5.0"`, "under
0.11.0", "the 1.5.0 entry") means that release's section of CHANGELOG.md.
