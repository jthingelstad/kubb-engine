#!/bin/sh
# build/native/kubblua.cjs: build/native/kubblua (build.sh) as WebAssembly, for node: Lua 5.4 on
# Emscripten's musl with the physics in C. It is how the C is timed and checked in the form the
# web needs. It is not the web's runtime: that is wasmoon, and has no C of ours in it yet.
# Needs emcc (EM_CONFIG when Homebrew's guesses its folders wrong) and KUBB_RUNTIME, as build.sh does.
#   V8 has to be told to optimise from the start: the benchmark is one long call, and the
#   first, quick version of a function is kept until it is called again.
#   node --no-liftoff --no-wasm-tier-up build/native/kubblua.cjs tools/physbench.lua
set -e
cd "$(dirname "$0")/../.."
R=${KUBB_RUNTIME:?"the folder that holds CLua (throwingwood-kotlin/engine/src/main/cpp)"}
mkdir -p build/native
set --
for f in "$R"/CLua/lua/*.c; do
	case $f in */lua.c | */luac.c) ;; *) set -- "$@" "$f" ;; esac
done
emcc -O3 -ffp-contract=off -fno-strict-aliasing -w -I"$R/CLua/include" native/phys.c native/main.c "$@" \
	-sSUPPORT_LONGJMP=emscripten -sNODERAWFS=1 -sNODE_HOST_ENV=1 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=1MB \
	-sENVIRONMENT=node -o build/native/kubblua.cjs
