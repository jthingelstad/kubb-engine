# Determinism

An online match stays in step because every client applies the same actions to the same
state and gets the same floats: after each action the session's hash (FNV-1a of the
snapshot text) must be equal everywhere. How the session keeps its own part
deterministic (seeded draws, deterministic JSON, the action path as the remote path) is
in docs/SESSION.md "Determinism". This file is about the platform under it.

## The reference platform is wasm with musl's libm

The physics calls `sin`, `cos`, `atan2`, `sqrt`, `exp` and the like thousands of times a
throw, and libm implementations differ in the last bit. One ulp in a launch angle grows
into a different landing within a few throws.

The reference results are **wasmoon 1.16.0**: Lua 5.4 built to WebAssembly with
Emscripten, whose libm is musl's portable C, and WebAssembly's floating point is IEEE
754 with no fused multiply-add unless asked for. Every browser runs those same bytes, so
the web agrees with itself everywhere. The golden corpus (`tests/golden/hashes.json`) is
generated and checked under it.

A native host (the iPhone app, a native server) that must agree with the web links
musl's generic math functions instead of the system's, built with

    -O2 -ffp-contract=off -U__FP_FAST_FMA -fno-builtin -std=c99

(no contraction into fused multiply-adds, no compiler built-ins in place of the library
calls), and Lua 5.4 itself with `-ffp-contract=off`. It proves itself against the golden
corpus before it plays anyone. The Playdate's 32-bit floats never agree with either; it
plays alone.

## Stock native Lua is for logic tests only

The desktop `lua5.4` links the system libm. The Lua tests (`make test-lua`,
`make test-session`) run on it and check outcomes with tolerances, never against the
golden hashes. `make golden-native` plays the golden matches under it and counts how
many actions agree with the reference. The one measurement here is of engine 0.2.0 and
its corpus; the figures for today's engine and corpus differ, and the conclusion stands. On macOS with Apple's libm
(measured 2026-11-17, engine 0.2.0, 12 matches, 453 actions):

- every match starts on the same hash, and 75 actions agree before each match's first
  difference (the first one is the 4th action of the first match);
- 141 of 453 actions agree index for index (save.pack rounds positions, so a match
  sometimes falls back into step for a while).

The differences are one-ulp results of trigonometric functions, not a bug in the
engine. Other system libms (glibc) are not measured here and need not agree either. So: never share a match between stock native Lua
and wasm, and never regenerate the corpus anywhere but under wasmoon (`make golden`).

## The gate

`make golden-check` (in `make test` and CI) runs `tests/golden/drive.lua`
through `kubbCall` under wasmoon. It compares the hash after each action
with the corpus and checks winners and turn counts. It prints how many matches and actions
the corpus holds (`golden: N matches, M actions, every hash and result as recorded`): read
the count there, not here, so this page never falls behind. Match numbers are stable. Numbers
18 and 19 are retired with Kid mode, which the engine no longer has (see `tests/golden/rule.mjs`).

- 1–12 cover computer opponents on grass, sand and snow with both starting
  sides and three winds.
- 13–17 include scripted short baton throws, manual and automatic raising,
  computer levels and grid play. The computer can also throw at close
  range. `tests/lua/session/test_shared_hand.lua` checks the timed release
  on both sides at distances inside two meters.
- 20–29 cover teams, the throw to go, resignations, the King in the field,
  record mode, match checks and rebuilding.
- 30–34 cover Court, Mars, Camping and two Beach matches.
- 35–36 cover Kubb Stacking (3.3.0): the computer on both sides, and a person raising by hand
  against it, whose raise stands the kubbs touching it on top.
- 37 is a person who throws at the baseline kubb they are offered, from one end across
  (3.3.3). In every other match the driver's person aims at the kubb nearest them
  (`throw.tune.endFirst` false): a target is the person's choice, carried by the action, so
  what the engine offers is no part of what a hash proves.

The core's corpus (since 3.3.1), `tests/golden/core-hashes.json`, holds the other path: the
core's defaults with no tune applied, what the Playdate plays (it vendors `core/` alone), which
the main corpus never reaches because its matches play on the web's tune. `tests/golden/coredrive.lua`
plays four of `tools/physmatch.lua --core`'s matches (seed 1, games 1 to 4 on grass, sand,
snow and grass) out under wasmoon with only `core/` loaded, and hashes the game file and every
body's place and orientation at rest after each throw. `make golden-check` checks it too
(alone: `make golden-core-check`), and `make golden` rewrites it under the same version rule,
so a change to the core's defaults is a minor, decided on purpose.

A passing comparison is the [hash-neutrality check](VERSIONING.md).
The hashes do not depend on the frame time
the host feeds `frame` (1/60 s and 1/4 s give the same corpus).
