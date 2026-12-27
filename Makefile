# The Kubb Engine: desktop targets. Lua 5.4 and Node (`npm ci` first, for wasmoon);
# nothing else for `make test`.

LUA  ?= lua5.4
NODE ?= node
# only for `make lint`
LUA_LS ?= lua-language-server
# pk-kubb-score (for realgames and sync-notation): $PK_KUBB_SCORE, else a sibling checkout.
PKSCORE := $(or $(PK_KUBB_SCORE),$(CURDIR)/../pk-kubb-score)

.PHONY: names names-check slices slices-all slicebench tools-smoke test test-lua test-session test-pitch test-node test-wasm golden-check golden golden-core-check golden-core golden-native bundle manifest manifest-check refcheck games realgames batonvalue physfuzz fuzz-check fuzz-grass fuzz-sand fuzz-snow fuzz-core-grass fuzz-core-sand fuzz-core-snow games-rules games-phys games-mixed games-core games-togo gym mjref sync-notation clean

test: test-lua test-session test-pitch test-node test-wasm golden-check slices manifest-check refcheck names-check fuzz-check native-check

# The core's tests, then the session's in a Lua state of their own: the session's
# tests load the pointer tune, which changes the core's swing and autothrow tables.
test-lua:
	"$(LUA)" tests/lua/run.lua

# The local suite and CI use these same files. Direct input runs in its own Lua state.
SESSION_TESTS = tests/lua/session/test_*.lua
DIRECT_TESTS = tests/lua/session/direct/test_*.lua
WASM_TESTS = tests/node/*.test.mjs

test-session:
	"$(LUA)" tests/lua/run.lua $(SESSION_TESTS)
	"$(LUA)" tests/lua/run.lua $(DIRECT_TESTS)

# The linter and type checker (tools/lint.mjs; CI's `lint` job): misspelled locals, module
# functions, settings and methods, and calls with too many arguments. Needs
# lua-language-server, so it is not part of `make test` (docs/AGENT-REFERENCE.md "The linter").
.PHONY: lint
lint:
	LUA="$(LUA)" LUA_LS="$(LUA_LS)" "$(NODE)" tools/lint.mjs

# The linters for the JavaScript and Python (CI's `lint` job; docs/AGENT-REFERENCE.md "The linter").
.PHONY: lint-tools
lint-tools:
	tools/lint-tools.sh

.PHONY: list-session-tests list-node-tests
list-session-tests:
	@printf '%s\n' $(SESSION_TESTS) $(DIRECT_TESTS)

list-node-tests:
	@printf '%s\n' $(WASM_TESTS)

# The pitch's calls (docs/PITCH.md) under desktop Lua: the web's unit tests ported, the
# deliberate differences, and every vector in tests/pitch/vectors/ (a frozen corpus).
test-pitch:
	"$(LUA)" tests/lua/run.lua tests/lua/pitch/test_*.lua

# The notation gate over the fixture games and its refusals, then over every file record
# mode writes in its tests (tests/fixtures/record/games.lua; docs/RECORD.md).
test-node:
	"$(NODE)" tests/node/notation-gate.mjs tests/fixtures/games
	"$(NODE)" tests/node/gate-rejects.mjs
	"$(NODE)" tools/realgames.mjs tests/fixtures/games tests/fixtures/games > /dev/null
	rm -rf build/recordgames
	"$(LUA)" tools/recordgames.lua --out build/recordgames
	"$(NODE)" tests/node/notation-gate.mjs build/recordgames

# The session under wasmoon (the reference platform), loaded from the bundle, and the
# Node tests, the strength gate among them (tests/node/strength.test.mjs, docs/notes/gym.md).
test-wasm:
	LUA="$(LUA)" "$(NODE)" --test $(WASM_TESTS)

# The golden hashes (docs/DETERMINISM.md): tests/golden/drive.lua's matches under
# wasmoon must give every hash in tests/golden/hashes.json. A change that moves one
# needs a minor version bump and `make golden`, which rewrites the corpus on purpose.
# Both hold the version rule (tests/golden/rule.mjs): `make golden` refuses to move a hash
# unless version.lua's major.minor is above the newest release (v* tag) reachable from the
# base (GOLDEN_BASE, else the merge-base with origin/main, else the newest v* tag), and the
# check fails on a corpus newer than the engine or on hashes moved against the base without
# that bump.
# The core's corpus beside it (tests/golden/core.mjs, tests/golden/core-hashes.json): the
# core's defaults with no tune, what the Playdate plays, under the same rule; both targets
# do both, and golden-core-check / golden-core one alone.
# `make golden-native` plays the same matches under desktop Lua and says how many
# actions agree: stock native Lua is for logic tests only.
golden-check: golden-core-check
	"$(NODE)" tests/golden/golden.mjs --check

# Does Kubb here play exactly as release REF (docs/VERSIONING.md "Two lines")? Run before a 4.0.x tag.
REF ?= v3.3.3
.PHONY: golden-as
golden-as:
	"$(NODE)" tests/golden/golden.mjs --as $(REF)

golden: golden-core
	"$(NODE)" tests/golden/golden.mjs --write

golden-core-check:
	"$(NODE)" tests/golden/core.mjs --check

golden-core:
	"$(NODE)" tests/golden/core.mjs --write

# Sliced throws (docs/SESSION.md "Sliced throws"): the golden driver's matches with every
# call that computes a throw sliced, under one step a slice, a zero budget and random
# budgets, each against the unsliced run action by action (hashes and recordings) and the
# unsliced run against the golden corpus. `make slices` (in `make test`) plays a sample of
# seven matches, including Camping and Beach; `make slices-all` every match (several minutes).
slices:
	"$(NODE)" tests/slices/equivalence.mjs

slices-all:
	"$(NODE)" tests/slices/equivalence.mjs --all

# Every tool docs/AGENT-REFERENCE.md names, once at its smallest input, side by side
# (tests/ci/tools-smoke.mjs; CI's `tools` job): proves each still runs, measures nothing.
tools-smoke:
	LUA="$(LUA)" "$(NODE)" tests/ci/tools-smoke.mjs

# The sliced path's cost under wasmoon (tools/slicebench.mjs): the longest slice at 2, 4
# and 8 ms, the time to complete against the throw's own length, the bookkeeping.
slicebench:
	"$(NODE)" tools/slicebench.mjs

golden-native:
	@mkdir -p build
	"$(LUA)" tests/golden/native.lua > build/golden-native.json
	"$(NODE)" tests/golden/golden.mjs --compare build/golden-native.json

# The engine as one artifact: build/kubb-engine-sources.json and its .sha256.
bundle:
	"$(NODE)" tools/bundle.mjs

# engine.json: a sha256 per engine Lua file and for the bundle, the version (checked
# against version.lua), and since 3.3.1 every call kubbCall answers with the release it
# arrived in (tools/calls.mjs). `make manifest` rewrites the hashes and the calls after an
# intended change; `make manifest-check` (part of `make test`) fails on a mismatch or on a call
# of the base or its release gone within a major.
manifest:
	"$(NODE)" tools/manifest.mjs write

manifest-check:
	"$(NODE)" tools/manifest.mjs check

# Every generated name (core/namegen, docs/NAMES.md): `make names` writes
# tests/names/<kind>.txt from core/namewords, so a pull request that changes the
# words shows every name it adds or takes away; `make names-check` (part of
# `make test`) fails while the files and the words disagree.
names:
	"$(LUA)" tools/names.lua --write

names-check:
	"$(LUA)" tools/names.lua --check

# The play reference (docs/reference/README.md): every play cites an entry that exists,
# every observed source has its observation, every question a play names is asked.
# It reads docs/reference and changes nothing.
refcheck:
	"$(NODE)" tools/refcheck.mjs

# Headless games: GAMES_N seeded random games through the rules engine
# (tools/games.lua, no physics) into build/games, then the notation gate over
# all of them. Then PHYS_N matches with real physics (tools/physmatch.lua) into
# build/physgames, gated the same way, and PHYS_N with computer players
# in teams at mixed levels (0.17.0) into build/physgames-mixed. Same seed, same files.
# physmatch plays the web's and the iPhone's pieces (tools/pieces.lua, 1.7.0); PHYS_N more
# with --core, the Playdate's, into build/physgames-core.
GAMES_N    := 500
GAMES_SEED := 1
PHYS_N     := 5

# One target a folder, in this order, each writing only its own, so `make -j` (CI) can
# run the five side by side.
games: games-rules games-phys games-mixed games-core games-togo
games-rules:
	@rm -rf build/games
	"$(LUA)" tools/games.lua --n $(GAMES_N) --seed $(GAMES_SEED) --out build/games
	"$(NODE)" tests/node/notation-gate.mjs build/games
games-phys:
	@rm -rf build/physgames
	"$(LUA)" tools/physmatch.lua --n $(PHYS_N) --seed $(GAMES_SEED) --out build/physgames
	"$(NODE)" tests/node/notation-gate.mjs build/physgames
games-mixed:
	@rm -rf build/physgames-mixed
	"$(LUA)" tools/physmatch.lua --n $(PHYS_N) --seed $(GAMES_SEED) --mixed --out build/physgames-mixed
	"$(NODE)" tests/node/notation-gate.mjs build/physgames-mixed
games-core:
	@rm -rf build/physgames-core
	"$(LUA)" tools/physmatch.lua --n $(PHYS_N) --seed $(GAMES_SEED) --core --out build/physgames-core
	"$(NODE)" tests/node/notation-gate.mjs build/physgames-core
games-togo:
	@rm -rf build/togogames
	"$(LUA)" tools/togogames.lua --n 2 --seed $(GAMES_SEED) --out build/togogames
	"$(NODE)" tests/node/notation-gate.mjs build/togogames

# Real games against the engine's own (tools/realgames.mjs, docs/notes/real-games.md):
# REAL_N physics matches into build/realgames, then the same figures from them
# and from the games people scored in a pk-kubb-score checkout (read only).
# Optional: needs that checkout, so it is not part of `make test` or CI.
REAL_N       := 150
REAL_SEED    := 2
REAL_SCATTER := 1
REAL_LEVEL   := pro

realgames:
	@test -d "$(PKSCORE)/games" || { echo "realgames: no games folder in a pk-kubb-score checkout (set PK_KUBB_SCORE)"; exit 1; }
	@rm -rf build/realgames
	"$(LUA)" tools/physmatch.lua --n $(REAL_N) --seed $(REAL_SEED) --scatter $(REAL_SCATTER) --level $(REAL_LEVEL) --out build/realgames
	"$(NODE)" tools/realgames.mjs "$(PKSCORE)/games" build/realgames

# Baton value (tools/batonvalue.mjs, docs/notes/real-games.md "Baton value"): the batons a
# position costs, counted from the games people scored in a pk-kubb-score checkout (read
# only), for all teams and by tier, beside Hodges' 2014 table. Optional, like realgames.
# On the Gym's games: node tools/batonvalue.mjs <gym --out dir>/cpu-pro-grass/games
batonvalue:
	@test -d "$(PKSCORE)/games" || { echo "batonvalue: no games folder in a pk-kubb-score checkout (set PK_KUBB_SCORE)"; exit 1; }
	"$(NODE)" tools/batonvalue.mjs "$(PKSCORE)/games" --tiers

# The physics fuzzer (tools/physfuzz.lua, docs/notes/physics-fuzz.md). A
# measuring tool; its pinned cases and the small fixed-seed gate below are part of
# `make test`.
N       := 2000
SEED    := 1
SURFACE := Grass

physfuzz:
	"$(LUA)" tools/physfuzz.lua --n $(N) --seed $(SEED) --surface $(SURFACE)

# The fixed-seed physics fuzz gate (part of `make test` and CI; docs/notes/physics-fuzz.md
# "The CI check"): 300 throws a surface, seed 1, the per-step checks only (no mirror
# or 480 Hz runs). The throws are fixed, so a count moves only when the physics, the
# throw or a check changes; each ceiling is the count measured at 1.5.0 plus a margin
# for another platform's maths (about half again, at least 3), and finite (NaN, escape,
# impossible speed or spin) is held at zero. A pull request that moves a count on purpose
# sets the ceiling again and says why (1.5.0: the square arrival took penetration from
# 17/19/13 to 0/1/2; 1.7.0: the computer's tilt apart from its shake took sand's energy
# from 4 to 6, ceiling 9; docs/notes/physics-fuzz.md "The CI check"). Since 1.7.0 the fuzzer
# throws the web's and the iPhone's pieces by default (tools/pieces.lua); the --core runs hold
# the Playdate's to the same ceilings.
FUZZ := "$(LUA)" tools/physfuzz.lua --n 300 --seed 1 --only energy,penetration,rest,finite --top 5
# One target a run, in this order, so `make -j` (CI) can run the six side by side.
fuzz-check: fuzz-grass fuzz-sand fuzz-snow fuzz-core-grass fuzz-core-sand fuzz-core-snow
fuzz-grass:
	$(FUZZ) --surface grass --max energy=3,penetration=3,rest=3,finite=0
fuzz-sand:
	$(FUZZ) --surface sand --max energy=9,penetration=3,rest=3,finite=0
fuzz-snow:
	$(FUZZ) --surface snow --max energy=3,penetration=3,rest=3,finite=0
fuzz-core-grass:
	$(FUZZ) --core --surface grass --max energy=3,penetration=3,rest=3,finite=0
fuzz-core-sand:
	$(FUZZ) --core --surface sand --max energy=9,penetration=3,rest=3,finite=0
fuzz-core-snow:
	$(FUZZ) --core --surface snow --max energy=3,penetration=3,rest=3,finite=0

# The Kubb Gym (tools/gym.mjs, docs/notes/gym.md): seeded matches by the computer
# and the human thrower, every throw's forensics, the anomalies, the real-games
# comparison on one page. A measuring tool, not part of `make test`. GYM is passed
# through: make gym GYM="--full --json build/gym.json".
GYM ?=

gym:
	LUA="$(LUA)" PK_KUBB_SCORE="$(PKSCORE)" "$(NODE)" tools/gym.mjs $(GYM)

# The reference-engine comparison (tools/mjref, docs/notes/reference-engine.md).
# Optional: MJPY is a Python with mujoco and numpy (python3 -m venv <dir>, then
# <dir>/bin/pip install mujoco numpy; make mjref MJPY=<dir>/bin/python).
MJPY  ?= python3
MJREF := build/mjref
# MJARGS=--core: the core's pieces (the Playdate's); the default is the web's (tools/pieces.lua)
MJARGS ?=

mjref:
	@mkdir -p $(MJREF)
	"$(LUA)" tools/mjref/export.lua $(MJREF) $(MJARGS)
	"$(LUA)" tools/mjref/ours.lua $(MJREF) $(MJARGS)
	"$(MJPY)" tools/mjref/mjsim.py $(MJREF)
	"$(MJPY)" tools/mjref/compare.py $(MJREF)

# Refresh the vendored notation parser, canonical writer and reader from a release
# of pk-kubb-score: the files as they are at tag PKTAG (default: the checkout's latest
# tag), whatever its working tree holds, and SOURCE records the tag and its commit.
# Then show what changed. Review, run `make test` and `make games`, commit.
PKTAG ?= $(shell git -C "$(PKSCORE)" describe --tags --abbrev=0 2>/dev/null)
PKVENDOR := tests/vendor/pk-kubb-score

sync-notation:
	@test -n "$(PKTAG)" || { echo "sync-notation: no release tag in $(PKSCORE) (set PKTAG)"; exit 1; }
	"$(NODE)" tools/sync-notation.mjs "$(PKSCORE)" "$(PKTAG)" "$(PKVENDOR)"
	git --no-pager diff --stat -- $(PKVENDOR)

clean:
	rm -rf build

# The physics in C (docs/NATIVE.md). `native-gen` makes native/phys_gen.h from core/*.lua;
# `native-check` fails when it is not what the Lua makes now. `native` builds it for the
# desktop Lua with the C compiler here, and `native-test` holds it to the Lua, bit for bit.
.PHONY: native native-gen native-check native-test native-test-full native-test-tight native-web-test
CC ?= cc
NATIVE_PARTS ?= 7
LUA_INC ?= $(firstword $(wildcard /opt/homebrew/opt/lua@5.4/include/lua5.4 /usr/include/lua5.4 /usr/local/include/lua5.4))
NATIVE_LINK := $(if $(filter Darwin,$(shell uname)),-bundle -undefined dynamic_lookup,-shared -lm)
NATIVE_SRC := native/phys.c native/phys_gen.h native/phys_base.h native/phys_hand.h native/phys_view.h

native-gen:
	"$(NODE)" tools/native/emit.mjs

native-check:
	"$(NODE)" tools/native/emit.mjs --check

native: build/native/kubbphys.so build/native/tight/kubbphys.so
build/native/tight/kubbphys.so: NATIVE_ROOM = -DCAP_contacts=12
build/native/kubbphys.so build/native/tight/kubbphys.so: $(NATIVE_SRC)
	@mkdir -p $(@D)
	$(CC) -std=gnu11 -O2 -fPIC -ffp-contract=off -fno-builtin -fno-strict-aliasing -Wall -Wno-unused -Wno-parentheses -Wno-unknown-warning-option -Wno-parentheses-equality \
		-I"$(LUA_INC)" $(NATIVE_ROOM) native/phys.c -o $@ $(NATIVE_LINK)

native-test: native-test-full native-test-tight native-web-test
native-test-full: native
	seq 1 $(NATIVE_PARTS) | LUA_CPATH="$(CURDIR)/build/native/?.so" xargs -P $(NATIVE_PARTS) -I{} "$(LUA)" tests/native/same.lua {}/$(NATIVE_PARTS)
native-test-tight: native
	seq 1 $(NATIVE_PARTS) | KUBB_TIGHT=1 LUA_CPATH="$(CURDIR)/build/native/tight/?.so" xargs -P $(NATIVE_PARTS) -I{} "$(LUA)" tests/native/same.lua {}/$(NATIVE_PARTS)
# What the web and the pitch server run (native/web/kubb.wasm), over every golden match and mode,
# and a part of them again with its physics in Lua.
native-web-test:
	seq 1 $(NATIVE_PARTS) | xargs -P $(NATIVE_PARTS) -I{} "$(NODE)" tests/native/web.mjs {}/$(NATIVE_PARTS)
	"$(NODE)" tests/native/web.mjs 1/8 --lua
