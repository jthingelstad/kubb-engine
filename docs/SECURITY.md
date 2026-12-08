# Security and trust

What the Kubb Engine believes, what it checks, and what it cannot check. Written for a
client engineer wiring the engine into a game, and for a player who wants to know how far
an online match can be trusted. Every call named here is described in full in
docs/SESSION.md ("A shared match you do not have to trust", "What a server can prove",
"Names") and docs/PITCH.md ("A match you do not have to trust"); the releases that brought
them are 1.4.2 and 1.5.0 in [CHANGELOG.md](../CHANGELOG.md).

## In short

In an online match there is no referee holding the real game. Every player's own copy of
the engine plays the whole match, every action from every player, and the copies agree
because the engine gives the same result from the same inputs on every device
(docs/DETERMINISM.md). Since 1.5.0 each copy also checks what it is sent: that the player
who sent an action may make it, that a person's throw is one the throwing dial could make,
that the computer's throw is the computer's own, and that a match it is handed was really
played from its start. A copy that is sent something it refuses says the match is out of
step and stops, rather than going along with it. The blind throw to go keeps each side's
baton secret until both have thrown.

What it cannot do is know who is really at the other end: that is the pitch server's job.
And it cannot tell a program that throws well inside what the dial allows from a player
who throws well.

## Who the engine trusts

The engine is pure Lua with no network, files or clock of its own (README.md). It trusts:

- **The client that runs it**: the calls it makes, the time stamps and seeds it passes in,
  and the tune it loads. A client that lies to its own engine fools only itself; every
  other member's engine checks what it sends.
- **The sender id it is handed.** `applyFrom`'s `from` is the member id the pitch says sent
  the action (the pitch server's `m` on a relayed `act` frame), and `ctx.host` is the host
  as the client last heard it. The engine believes both.
- **Its own work**: a snapshot it made, the device's own kept match. A local resume uses
  the plain `restore`.

It does not trust, and checks:

- an action from another player;
- a match state another player offers (a head snapshot on a resync or a gap);
- a snapshot, replay, kept match or share that came from outside, and the names in it.

## An action from another player

Apply every action another member committed with `applyFrom`, never `apply`:

```
applyFrom({ a: <the action>, from: <the sender's member id>, ctx: { host }, check: true })
```

- **Who sent it.** The engine refuses an action whose sender may not make it
  (`refused: "sender"`): a throw or raise for the other side, a resignation for a side the
  sender is not on, anything from a member who plays neither side and is not a host. The
  rule is `pitch.actorsFor`'s for every set of connected members at once, so it never reads
  presence and every client decides the same. The match's people come from its start (each
  player's `key`, which `pitch.matchOptions` sets to the member id). The computer's actions
  are the host's.
- **`check: true`, the live check.** A person's throw and baton to go must be one the dial
  could make (`checkThrow`'s bounds, worked out from the code that makes a throw;
  `refused: "dial"`), and the computer's throw is made again from the snapshot and compared
  field for field (`refused: "computer"`, `why` naming the first field that differs). With
  it the computer's throw is taken from any player when it is exactly the engine's own, and
  refused from the host when it is not.
- **A refusal changes nothing**: `{ ok: false, refused, why, need }`, the snapshot and hash
  as they were. It is not a resync: the match is out of step. Show it, stay on the last
  good state, stop sending actions for that match and offer to leave. Never adopt the head.
- **The cost**: about 2 ms for the computer's throw, under 1 ms for a person's honest throw,
  up to about 40 ms for a forged one (desktop Lua; docs/SESSION.md "The live check").
  Honest play passes: every throw of the golden corpus and of the Gym's recorded hand is held
  to it, and none is refused.
- **Sliced (1.7.0)**: `applyFrom({ ..., slice })` runs the same checks and the throw as a
  job, a few milliseconds a frame (docs/SESSION.md "Sliced throws"). It changes nothing the
  checks decide or what is applied: the sender is checked when it starts, the live check
  runs in the job's first slices (a forged throw's search stops between the releases it
  tries) and a refusal still changes nothing. While it is in flight the match takes no
  other action (`apply`, `applyFrom`, `cpuPlay` and `togoSeal` answer `{ ok: false,
  inFlight }`) and gives no snapshot or hash: queue what arrives and apply it in order
  once the job completes, as during a playback.
- **Before anything changes**, even without `check` (1.4.2): a throw's and a baton to go's
  numbers must be finite and inside plain bounds (`session.throwProblem`), every action's
  `at` is a stamp a clock can show, and a resignation's `side` is `"A"`, `"B"` or absent.

## A state you are offered

A client out of step (a gap, a hash that differs, a resync's `full: true` answer) used to
take the head snapshot the last actor uploaded. Now:

- **`pitch.decide` with `verify: true`** answers `"rebuild"` where it answered `"adopt"` for
  another member's snapshot.
- **`rebuild`** makes the match again from its start (`meta.setup` or the first snapshot,
  with `h0`) and its log, every action through `applyFrom` with its sender, and stops at
  the first refused one (`outOfStep`, `refusedAt`). With `head: { h, snap }`, `verified` is
  true only when the rebuilt match is that head. Take the head only when it is verified;
  otherwise stay on the rebuilt state (`use: true`). A forged finished match handed as the
  start is an error, and a forged head is never verified.
- Rebuilding needs the whole log, so keep it for the whole match. A client that joined part
  way cannot rebuild until the pitch server sends the log on a full resync.

## A snapshot or replay from outside

- **`restore({ snap, names: "check", strict: true })`** for every snapshot that came from
  someone else: on entering a pitch match, on every resync, joining part way. Every
  `restore` holds the snapshot to the engine's shape first (`session/shape.lua`); `strict`
  also refuses a top-level field the engine never writes; `names: "check"` refuses a
  snapshot whose names the engine does not allow. A refused restore changes nothing.
- **The snapshot names its engine** (1.5.0): `engine: { name, match }`. A snapshot of
  another engine or another major.minor, or one with no engine (every one before 1.5), is
  refused with a why that says which engine to restore it on.
- **`names.check`** (`{ snap }`, `{ replay }` or `{ document, members }`) walks a whole
  snapshot, replay or pitch document: every name, id and line against what the engine
  makes, and the two copies of each name compared. A mismatch is a sign of forgery. Show a
  refusal's `place`, never its `text`, which is what the sender wrote.
- **`names.extend`** (1.13.11) widens the name checks to a newer release's words, given by
  the host as data (docs/NAMES.md "Words from the host"). Only the host's own fetch from
  the web gives them, never a pitch, a peer or a match; its hash proves the file whole,
  not who sent it.
- **`replayLoad({ ..., names: "check" })`** for a replay, kept match, embed or share. A
  server checking a shared match against the computer adds `checkCpu` (each computer throw
  made again) and `checkThrows` (each person's throw held to the dial's bounds).
- **Names in the pitch**: `pitch.cleanName` treats invalid UTF-8 as empty and drops control,
  direction-override and zero-width characters; game-file headers go through
  `notation.cleanName`, so a crafted save cannot write a second header line (1.4.2).
- The shape check refuses what the engine never writes, but a well-formed "over, Team A
  won" snapshot is well formed: only a rebuild from the log proves a match was played.

## The blind throw to go

The throw to go decides who throws first: one baton each at the king. It is meant to be
blind, but on a pitch the second thrower used to receive the first baton before choosing
its own. In a match started with `togo: true, togoBlind: true` (when the match's engine
lists `togoBlind` in `engineVersion().features`) each side commits first and reveals after:

- `togoSeal({ salt })`, with a fresh salt from the platform's secure random source, gives
  the commitment (`togoCommit`, a SHA-256 of the side, round, salt and baton) to send now
  and the reveal (`togoReveal`) to keep, beside the saved match, until both sides have
  committed.
- A reveal is refused until every person's side has committed, and unless it is exactly
  the baton and salt committed. The commitment is SHA-256 (`session/sha256.lua`, pure Lua):
  the engine's own 32-bit hash would let a sender find two batons with one commitment.
- It protects the choice, not the throw's quality: neither side can see the other's baton
  before throwing its own, or swap its baton after seeing the other's. A side that commits
  and never reveals holds the match; the other side may resign. Pass and play and solo
  matches keep the open form.

## The caps

Limits that keep a hostile input from crashing an engine or making it work without end:

- **An action's numbers** (1.4.2): finite; launch and swing within 10,000; a stance or
  target within 1,000 m; a verdict within 1,000; a stamp's year 1 to 9999, month 1 to 12,
  day 1 to 31, hour 0 to 23, minute 0 to 59. A baton to go keeps only the fields the engine
  reads, of the type it writes them.
- **A replay or rebuild log**: at most 10,000 actions (refused before anything is set out),
  and it stops at turn 2,001.
- **A snapshot's shape**: nesting to 24, at most 200,000 values, a turn up to 2,000, batons
  up to 6, throws up to 10,000, settle counts up to 10, a round up to 1,000, exactly the
  kubbs a game has, teams of 1 to 6 named players.
- **The blind throw to go**: a commitment is 64 lowercase hex characters, a salt 32 to 128,
  a revealed baton's text at most 3,072 bytes.
- **A name**: at most 16 UTF-16 units in the pitch (`cleanName`), 16 characters for a
  generated name (`names.words().max`).

## What the engine cannot do

- **Know that the sender is genuine.** The engine believes the `from` it is handed.
  Authenticating members is the pitch server's job: a member id unforgeable on the wire, and
  `m` stamped from the connection, never from the message. Until the server does that, a
  member who can send as another member's id can act as them.
- **Know who is connected.** A host may stand in for either side (that is how a match goes
  on when a player leaves). Only the server knows whether that side's own player was there,
  so refusing a host's action for a side whose member is connected is the server's job too.
- **Tell a cheat from a good player.** A throw a program chooses well inside the dial's
  bounds passes, whoever made it. The bounds are the largest the engine can give, not a
  likely spread (a legal baton can reach about 57 m/s from an overpowered full backswing at
  a near target).
- **Prove the options were fair.** `checkStart` proves a start is a fresh match made from
  its own options; the options (names, seed, levels) are whatever the sender chose.
- **Prove a series' score.** A best-of series (1.13.1, docs/PITCH.md "Best of and play
  again") counts each game from the winner a player's client wrote with `backToLobby`, a
  lobby write like any other: a member who writes a false winner is believed by the
  document. Each game's match is still checked move by move, and a client that played it
  knows its own result (`need.winner`) and can compare.
- **Prove a match was played from a snapshot alone.** Only a rebuild from the start and the
  log does.
- **Protect a match pinned to an older minor.** A match runs on the engine major.minor it
  was started on (docs/VERSIONING.md "Playing together"). On a match pinned to 1.4 or
  older, `applyFrom`, the live check, `rebuild`, the blind throw to go and the snapshot's
  engine do not exist; 1.4.2's refusals exist only from 1.4.2, and `names.check` and the
  strict name doors from 0.13.4. A client feature-detects (`engineVersion().features`,
  `pitch.features`) and keeps the older behaviour there.

## Reporting a problem

Open an issue on the repository, `jthingelstad/kubb-engine` on GitHub, or write through the
game's support page, https://throwingwood.com/support/. Say which engine version
(`engineVersion`) and which client, and what you saw. A problem that would let one player
cheat others or harm them before it is fixed is better sent through the support page than
posted in a public issue.
