# The physics in C

The engine is Lua. One part of it, the world's step (`core/world`, `core/collide`, `core/body` and what
they call), is also there in C, because it is nearly all of what a throw costs. A client that builds the C
gets the same throws, to the last bit, in about a tenth of the time. A client that does not runs the Lua,
as before.

## One source

`native/phys_gen.h` is made from the Lua by `tools/native/emit.mjs`: it reads the functions a step reaches,
works out what each value is, and writes the same arithmetic in the same order in C. So a change to the
physics is made in the Lua, once:

1. Change `core/*.lua`.
2. `make native-gen`. It stops, saying where, at Lua it cannot put in C; `tools/native/schema.mjs` names the
   tables and their fields, so a new field goes there.
3. `make native-test`, then the checks any physics change needs (AGENTS.md "Versions").

The rest of `native/` is written by hand: `phys.c` carries a world between Lua and C, `phys_base.h` has Lua's
arithmetic (its floored division, its `nil`), `phys_view.h` and `phys_hand.h` the pitch's material and the
few functions the emitter does not make.

`make native-check` and `make native-gen` also compare the parsed Lua functions implemented
by hand with the fingerprints in `REVIEWED` in `tools/native/schema.mjs`. A mismatch stops
both commands before writing the header. Compare the named function with its C equivalent,
update the C and the tests as needed, then replace just that fingerprint with the one
printed and rerun the checks. The fingerprints cover the bodies and signatures of those
functions. Review changes to constants they read outside their bodies separately.

`main.c` is a small Lua for the desk and is not for clients.

On a processor without an instruction for them (plain x86-64), `floor`, `ceil` and `sqrt` become calls to the maths
library: link one, with `-fno-math-errno` for `sqrt`. They are exact in every library, so any will do.

## How it is used

The host opens the module before it loads the engine, which leaves it on the global `kubbPhysics`:

```c
int kubb_physics_open(lua_State *L);   // pushes the module's table too: lua_pop(L, 1)
```

`core/world` takes it when it is there (`world.native` is then true; set it false to run the Lua).
`world.run` and `playback.advance` then hand over a whole throw or a slice of one. The world's tables are
read once, the steps run in C, and what changed is written back. The world's listeners (`onContact`,
`onGround`) hear impacts in order once a step succeeds. Each callback receives the original Lua
bodies with their poses and velocities from the instant of the impact. A checkpoint before
the next step keeps Lua from repeating any callback already delivered.

The built-in throw listener sets `w.skipLandingFor` to itself once it has heard the
baton's first landing, or immediately when throwing a kubb. C checks the identity at
the start of each step. All points of the first landing still count toward its peak.
Only later `onContact` calls without a second body are skipped for that listener.
Pair contacts, `onGround` effects and replacement listeners keep their full stream.

The module also exposes `kubbPhysics.fnv(text)` to the session. It computes the same
eight-digit FNV-1a checksum as `session/fnv.lua` over every byte. The Lua function
remains available when the native module or its checksum is absent.

The Lua runs a world instead when the C says no (more pieces than its tables hold, a value it does not
know), when a step is being timed (`world.prof`) or a tool has put its own `world.step` in. Nothing is
written back in that case, so the Lua starts from the same world. If a throw gets more contacts than the
tables hold partway, that step is dropped, the world goes back to the last one kept and the Lua carries on
from there. The same applies if a step needs more than 96 callbacks. The queue starts at
four entries on the first impact, grows only as needed, and is reused. A failed step
discards its pending callbacks. Playback also trims the Lua pose arrays to the
checkpoint. If a slice ends before Lua has replayed the failed step, `pb.luaUntil`
keeps subsequent slices in Lua until they have crossed it.

The default capacities in `tools/native/schema.mjs` are 256 contacts per substep,
28 ground slots per piece and 24 warm entries. The 64-body limit is unchanged.
The peak indices in the desktop comparison were 34 for contacts and 19 for warm
entries. Keep room for other games and for the rows of a rounded piece. Count
contacts across the whole step separately when deciding to checkpoint a crowd.

Crown edge storage is allocated per distinct edge table in a world. The next call reuses
the storage and reads the tables anew. On arm64 the fixed context is 1.80 MiB, down from
4.40 MiB in 4.3.1. One crown profile adds 32 KiB, and four queued impacts add 35 KiB.
The context releases both allocations when the module is collected.

`playback.advance` gives C its first clock reading. C reads it once between steps, so
a counting clock with a budget of 64 advances 64 steps in one call during a long flight. A clock that looks at the world itself
sees it only when the slice ends.

## Building it

C11, one file, `native/phys.c`, with the Lua 5.4 headers. The flags matter: they keep every sum as the Lua
does it.

    -O2 -ffp-contract=off -fno-builtin -fno-strict-aliasing

It calls the maths library the Lua beside it calls, which must be musl's for a match shared between devices
(docs/DETERMINISM.md).

## On the web

The runtime keeps a module's source in Lua until it compiles the module on first
import. It then drops that source string. The import registry still prevents
duplicate execution, and modules imported later retain their text until needed.

`native/web/kubb.wasm` is Lua 5.4 with the C in it, one WebAssembly module, and `native/web/runtime.mjs` is
the little JavaScript that drives it: `createLua(module)` (`openLua`, a promise, on a page), `boot(sources)`, `call(method, text)`. The browser,
node and a Cloudflare Worker take the same two files; each brings the `WebAssembly.Module` its own way. It
replaces wasmoon in a client. It needs WebAssembly exceptions (Safari 15.2, Chrome 95, Firefox 100).

The module's C was made from one engine's Lua, so `boot` gives it to that engine (`ENGINE` in `runtime.mjs`,
bumped with the version) and no other. A client that carries several engines runs them all on the newest's
module, the older ones with their physics in Lua. `{ physics: false }` leaves the C out of any.

It is built by hand and kept here, so no client needs a compiler. After a change to `native/`:

    KUBB_RUNTIME=<the folder with CLua> tools/native/web.sh && make manifest

`make manifest-check` fails while the module was built from other C.

## What holds it to the Lua

- `make native-check`: the C is what the Lua makes now. In `make test`.
- `make native-test`: every golden match, a game of Kubb 99 and one of each other mode, played both ways;
  the hash after every action agrees and no world is refused or handed back partway. Then in three matches every seventh step is
  taken both ways from the same world and every field compared. The matches are also
  played by a C built with hardly any room, so that the Lua takes over partway through nearly every throw. Then
  `native-web-test`: `kubb.wasm` gives every hash of the golden corpus and of each mode's. In CI, in three jobs.
- `tests/native/bridge.lua` compares callback order and body state on a throw and an
  overflowing step, checks counted budgets, and exercises shared and distinct crowns.
  It runs under both desktop builds and the WebAssembly module.
- `make golden-check` runs the Lua under wasmoon, the reference, as ever.

## How fast it is

`tools/physbench.lua` times only the physics, over whole seeded games between computer players.
On an M4 Mac, with the Lua and maths the apps build (2026-12-27), a throw from release to rest:

| Game | Typical, Lua | Typical, C | Slowest in ten, Lua | Slowest in ten, C | Whole game, Lua | Whole game, C |
|---|---|---|---|---|---|---|
| Kubb 99, eight players | 8.1 ms | 1.3 ms | 39 ms | 2.6 ms | 4.23 s | 0.37 s |
| Kubb 99, four players | 8.0 ms | 1.3 ms | 35 ms | 2.4 ms | 2.71 s | 0.24 s |
| Kubb, two pros | 21.5 ms | 1.4 ms | 68 ms | 4.0 ms | 2.28 s | 0.15 s |
| Kubb on the beach | 17.4 ms | 1.6 ms | 48 ms | 3.2 ms | 1.06 s | 0.07 s |

The same tool says so for any machine:

    KUBB_RUNTIME=<the folder with CLua and CMusl> tools/native/build.sh
    build/native/kubblua tools/physbench.lua
    KUBB_LUA=1 build/native/kubblua tools/physbench.lua

As WebAssembly, on the same Mac under node 26 (2026-12-27): the web's wasmoon 1.16 running the Lua, and Lua with
the C built by `tools/native/wasm.sh`. The digests agree with each other and with the table above.

| Game | Typical, wasmoon | Typical, C | Slowest in ten, wasmoon | Slowest in ten, C | Whole game, wasmoon | Whole game, C |
|---|---|---|---|---|---|---|
| Kubb 99, eight players | 12.9 ms | 1.3 ms | 60 ms | 3.0 ms | 6.7 s | 0.57 s |
| Kubb 99, four players | 13.1 ms | 1.3 ms | 56 ms | 2.7 ms | 4.4 s | 0.27 s |
| Kubb, two pros | 34 ms | 1.6 ms | 112 ms | 4.2 ms | 3.7 s | 0.16 s |
| Kubb on the beach | 29 ms | 1.6 ms | 77 ms | 3.3 ms | 1.7 s | 0.08 s |

V8 keeps the quick first version of a function until it is called again, and the benchmark is one long call, so
both were run with `--no-liftoff --no-wasm-tier-up`. Without them the same Lua takes up to half as long
again in one build as in another. On a busy machine count instructions (`/usr/bin/time -l`), not time.

